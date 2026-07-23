#!/usr/bin/env bash
# gh-classify.sh — Категоризация изменений релиза
#
# Usage:
#   echo '<release-json>' | gh-classify.sh [--changelog <file>]
#   cat releases.json | gh-classify.sh [--changelog <file>]
#
# Input (stdin):
#   JSON release object OR array of release objects
#
# Options:
#   --changelog FILE   Path to changelog JSON (from gh-changelog.sh)
#   --help, -h         Show help
#
# Output:
#   JSON with categorized changes (single object or array):
#   {
#     "tag_name": "...",
#     "published_at": "...",
#     "html_url": "...",
#     "categories": { "features": [...], "fixes": [...], ... },
#     "summary": { "total": N, "features": N, "fixes": N, ... }
#   }

set -euo pipefail

# ── Аргументы ──────────────────────────────────────────────
CHANGELOG_FILE=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --changelog)
      CHANGELOG_FILE="$2"
      shift 2
      ;;
    --help|-h)
      echo "Usage: echo '<release-json>' | gh-classify.sh [--changelog <file>]"
      echo ""
      echo "Categorize release changes into: features, fixes, breaking, docs, refactoring."
      echo ""
      echo "Options:"
      echo "  --changelog FILE   Path to changelog JSON (from gh-changelog.sh)"
      exit 0
      ;;
    *)
      echo "Error: unexpected argument '$1'. Use stdin for release JSON." >&2
      exit 1
      ;;
  esac
done

# ── Проверка зависимостей ──────────────────────────────────
if command -v jq >/dev/null 2>&1; then
  JSON_PARSER="jq"
elif command -v python3 >/dev/null 2>&1; then
  JSON_PARSER="python3"
else
  echo "Error: neither jq nor python3 found" >&2
  exit 1
fi

# ── Читаем release body из stdin ───────────────────────────
RELEASE_JSON=$(cat)

if [[ -z "$RELEASE_JSON" ]]; then
  echo "Error: no input on stdin. Expected release JSON." >&2
  exit 1
fi

# ── Загружаем changelog если предоставлен ──────────────────
CHANGELOG_JSON="null"
if [[ -n "$CHANGELOG_FILE" ]] && [[ -f "$CHANGELOG_FILE" ]]; then
  CHANGELOG_JSON=$(cat "$CHANGELOG_FILE")
fi

# ── Категоризация через python3 ────────────────────────────
python3 - "$CHANGELOG_JSON" "$RELEASE_JSON" <<'PYTHON_SCRIPT'
import sys, json, re

release_data = json.loads(sys.argv[2])
changelog_raw = sys.argv[1] if len(sys.argv) > 1 else 'null'
changelog = json.loads(changelog_raw) if changelog_raw and changelog_raw != 'null' else None

is_array = isinstance(release_data, list)

def extract_refs(text):
    """Извлечь PR номера, commit hashes, URL из текста."""
    pr_numbers = list(dict.fromkeys(re.findall(r'#(\d+)', text)))
    commit_hashes = list(dict.fromkeys(re.findall(r'\b([0-9a-f]{7,40})\b', text)))[:3]
    pr_urls = [f'https://github.com/pull/{pr}' for pr in pr_numbers]
    return {
        'pr_numbers': pr_numbers,
        'pr_urls': pr_urls,
        'commits': commit_hashes
    }

def classify_item(text):
    """Классифицировать один элемент изменений."""
    text = text.strip()
    if not text:
        return None
    
    refs = extract_refs(text)
    item = {'text': text, 'refs': refs}
    
    # Breaking changes (высокий приоритет)
    breaking_patterns = [
        r'break(ing)?\s*change', r'BREAKING\s+CHANGE', r'\[BREAKING\]',
        r'break(ing)?\s*[:(]', r'deprecat', r'remove(d)?\s+(the|the |a |an )',
        r'no\s+longer\s+support', r'minimum\s+version', r'requires\s+(at\s+least|newer)',
    ]
    for pattern in breaking_patterns:
        if re.search(pattern, text, re.IGNORECASE):
            item['_category'] = 'breaking'
            return item
    
    # Conventional commits префиксы
    conv_patterns = {
        'features': [r'^feat(\(.*?\))?:', r'\[FEATURE\]', r'feat(\(.*?\))\s*:', r'^feature(\(.*?\))?:'],
        'fixes': [r'^fix(\(.*?\))?:', r'\[BUGFIX\]', r'\[FIX\]', r'fix(\(.*?\))\s*:', r'^bugfix(\(.*?\))?:'],
        'docs': [r'^docs(\(.*?\))?:', r'\[DOC\]', r'^documentation(\(.*?\))?:', r'^doc(\(.*?\))?:'],
        'refactoring': [r'^refactor(\(.*?\))?:', r'\[REFACTOR\]', r'^refactor(\(.*?\))\s*:', r'^refactor:'],
    }
    for category, patterns in conv_patterns.items():
        for pattern in patterns:
            if re.search(pattern, text, re.IGNORECASE):
                item['_category'] = category
                return item
    
    # Tag-based категории (ember-style)
    tag_patterns = {
        'features': r'\[FEATURE', 'fixes': r'\[BUGFIX\]|\[FIX', 'breaking': r'\[BREAKING',
        'docs': r'\[DOC', 'refactoring': r'\[INTERNAL\]|\[REFACTOR',
    }
    for category, pattern in tag_patterns.items():
        if re.search(pattern, text, re.IGNORECASE):
            item['_category'] = category
            return item
    
    # Keywords (низкий приоритет)
    keyword_map = {
        'features': [r'^add(ed)?\s', r'^new\s', r'^introduc', r'^implement', r'^support', r'^enable'],
        'fixes': [r'^fix(ed)?\s', r'^resolve(d)?\s', r'^correct', r'^patch', r'^repair'],
        'docs': [r'^doc(umentation)?\s', r'^readme', r'^comment', r'^update\s+doc'],
        'refactoring': [r'^refactor', r'^clean\s+up', r'^restructur', r'^migrat'],
    }
    for category, patterns in keyword_map.items():
        for pattern in patterns:
            if re.search(pattern, text, re.IGNORECASE):
                item['_category'] = category
                return item
    
    item['_category'] = 'other'
    return item

def parse_release_body(body_text):
    """Парсить release body и извлекать список изменений."""
    changes = []
    lines = body_text.split('\n')
    current_section = None
    
    in_updated_deps = False
    deps_indent = 0
    
    for line in lines:
        stripped = line.strip()
        
        # Отслеживаем секцию "Updated dependencies" (игнорируем)
        if re.match(r'^[-*]\s+Updated dependencies', stripped):
            in_updated_deps = True
            deps_indent = len(stripped) - len(stripped.lstrip())
            continue
        if in_updated_deps:
            # Если строка имеет меньший отступ — вышли из секции
            current_indent = len(line) - len(line.lstrip()) if line.strip() else 999
            if line.strip() and current_indent <= deps_indent:
                in_updated_deps = False
            else:
                continue  # пропускаем строки внутри "Updated dependencies"
        
        # Заголовки секций
        if re.match(r'^#{1,3}\s', stripped):
            section_names = {'misc': 'other', 'other': 'other', 'changes': 'other',
                           'what': 'other', 'changed': 'other'}
            for name in section_names:
                if name in stripped.lower():
                    current_section = section_names[name]
                    break
            else:
                current_section = 'other'
            continue
        
        # List items
        if re.match(r'^[\-\*]\s', stripped):
            item = classify_item(stripped[2:].strip())
            if item:
                if current_section and current_section != 'other':
                    item['_category'] = current_section
                changes.append(item)
            continue
        
        # Table rows (sanity-style: @author | message | commit)
        if '|' in stripped and stripped.startswith('@'):
            parts = [p.strip() for p in stripped.split('|')]
            if len(parts) >= 2:
                message = parts[1]
                item = classify_item(message)
                if item:
                    changes.append(item)
            continue
        
        # Продолжение предыдущего пункта
        if stripped and not re.match(r'^#{1,3}\s', stripped) and not re.match(r'^\s*$', stripped):
            if changes and changes[-1]['text'].endswith(('.', ',', ':')):
                changes[-1]['text'] += ' ' + stripped
    
    return changes

def classify_release(release, changelog):
    """Категоризировать один релиз."""
    body = release.get('body', '') or ''
    tag_name = release.get('tag_name', 'unknown')
    published_at = release.get('published_at', '')
    html_url = release.get('html_url', '')
    
    # Парсим release body
    release_changes = parse_release_body(body)
    
    # Объединяем с changelog если есть
    changelog_changes = []
    if changelog:
        for section in changelog:
            for change in section.get('changes', []):
                if isinstance(change, dict):
                    text = change.get('text', '')
                    existing_refs = change.get('refs', {})
                else:
                    text = str(change)
                    existing_refs = {}
                
                refs = extract_refs(text)
                # Merge refs
                all_pr = list(dict.fromkeys(existing_refs.get('pr_numbers', []) + refs.get('pr_numbers', [])))
                all_commits = list(dict.fromkeys(existing_refs.get('commits', []) + refs.get('commits', [])))[:3]
                
                item = {
                    'text': text,
                    'refs': {
                        'pr_numbers': all_pr,
                        'pr_urls': [f'https://github.com/pull/{pr}' for pr in all_pr],
                        'commits': all_commits
                    }
                }
                
                classified = classify_item(text)
                if classified:
                    item['_category'] = classified['_category']
                
                changelog_changes.append(item)
    
    # Объединяем: release body имеет приоритет
    all_changes = release_changes + changelog_changes
    
    # Дедупликация по первым 50 символам текста
    seen = set()
    unique = []
    for change in all_changes:
        key = change['text'][:50]
        if key not in seen:
            seen.add(key)
            unique.append(change)
    all_changes = unique
    
    # Распределяем по категориям
    categories = {}
    for change in all_changes:
        cat = change.pop('_category', 'other')
        if cat not in categories:
            categories[cat] = []
        categories[cat].append(change)
    
    # Filter empty categories
    categories = {k: v for k, v in categories.items() if v}
    
    summary = {'total': len(all_changes)}
    for cat in ['features', 'fixes', 'breaking', 'docs', 'refactoring', 'other']:
        summary[cat] = len(categories.get(cat, []))
    
    return {
        'tag_name': tag_name,
        'published_at': published_at,
        'html_url': html_url,
        'categories': categories,
        'summary': summary
    }

# ── Обработка ──────────────────────────────────────────────
if is_array:
    results = [classify_release(r, changelog) for r in release_data]
    print(json.dumps(results, indent=2, ensure_ascii=False))
else:
    result = classify_release(release_data, changelog)
    print(json.dumps(result, indent=2, ensure_ascii=False))
PYTHON_SCRIPT

exit 0
