#!/usr/bin/env bash
# gh-format-ru.sh — Форматирование информации о релизах на русском языке
#
# Usage:
#   echo '<classify-json>' | gh-format-ru.sh [options]
#
# Input (stdin):
#   JSON from gh-classify.sh with categorized changes
#
# Options:
#   --compact        Show only summary (no details)
#   --verbose        Show full details with all refs
#   --release N      Format release N from array (for multiple releases)
#   --help, -h       Show help
#
# Output:
#   Russian-language formatted release information

set -euo pipefail

# ── Аргументы ──────────────────────────────────────────────
COMPACT=false
VERBOSE=false
RELEASE_INDEX=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --compact)
      COMPACT=true
      shift
      ;;
    --verbose)
      VERBOSE=true
      shift
      ;;
    --release)
      RELEASE_INDEX="$2"
      shift 2
      ;;
    --help|-h)
      echo "Usage: echo '<classify-json>' | gh-format-ru.sh [options]"
      echo ""
      echo "Format release information in Russian."
      echo ""
      echo "Options:"
      echo "  --compact        Show only summary"
      echo "  --verbose        Show full details with all refs"
      echo "  --release N      Format release N from array"
      exit 0
      ;;
    *)
      echo "Error: unexpected argument '$1'" >&2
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

# ── Читаем входные данные ─────────────────────────────────
INPUT_JSON=$(cat)

if [[ -z "$INPUT_JSON" ]]; then
  echo "Error: no input on stdin" >&2
  exit 1
fi

# ── Форматирование через python3 ───────────────────────────
python3 - "$COMPACT" "$VERBOSE" "$RELEASE_INDEX" "$INPUT_JSON" <<'PYTHON_SCRIPT'
import sys, json, re

try:
    data = json.loads(sys.argv[4])
except json.JSONDecodeError as e:
    print(f'Error: invalid JSON input — {e}', file=sys.stderr)
    sys.exit(1)

compact = sys.argv[1] == 'true'
verbose = sys.argv[2] == 'true'
release_idx = sys.argv[3]

MONTHS_RU = {
    'Jan': 'янв', 'Feb': 'фев', 'Mar': 'мар', 'Apr': 'апр',
    'May': 'май', 'Jun': 'июн', 'Jul': 'июл', 'Aug': 'авг',
    'Sep': 'сен', 'Oct': 'окт', 'Nov': 'ноя', 'Dec': 'дек'
}

def format_refs(refs):
    """Форматировать ссылки на PR и commits."""
    if not refs:
        return ''
    parts = []
    pr_numbers = refs.get('pr_numbers', [])
    commits = refs.get('commits', [])
    if pr_numbers:
        pr_links = ', '.join([f'#{n}' for n in pr_numbers[:3]])
        parts.append(f'({pr_links})')
    if commits:
        commit_str = ', '.join([f'`{c}`' for c in commits[:2]])
        parts.append(f'({commit_str})')
    return ' '.join(parts)

def format_release(release, compact, verbose):
    """Форматировать один релиз на русском."""
    tag_name = release.get('tag_name', 'unknown')
    published_at = release.get('published_at', '')
    html_url = release.get('html_url', '')
    categories = release.get('categories', {})
    summary = release.get('summary', {})

    # Форматируем дату
    date_str = ''
    if published_at:
        try:
            from datetime import datetime
            dt = datetime.fromisoformat(published_at.replace('Z', '+00:00'))
            raw = dt.strftime('%d %b %Y')
            for en, ru in MONTHS_RU.items():
                raw = raw.replace(en, ru)
            date_str = raw
        except Exception:
            date_str = published_at[:10]

    lines = []
    lines.append(f'📦 Релиз: {tag_name}')
    if date_str:
        lines.append(f'   📅 Дата: {date_str}')
    if html_url:
        lines.append(f'   🔗 Ссылка: {html_url}')
    lines.append('')

    if summary.get('total', 0) == 0:
        lines.append('   Изменения не найдены.')
        return '\n'.join(lines)

    category_labels = {
        'features': '✨ Новые возможности',
        'fixes': '🐛 Исправления',
        'breaking': '⚠️ Breaking changes',
        'docs': '📝 Документация',
        'refactoring': '🔧 Рефакторинг',
        'other': '📋 Прочее'
    }

    if not compact:
        # Summary
        lines.append('   📊 Сводка:')
        lines.append(f'      Всего изменений: {summary["total"]}')
        for cat_key, cat_label in category_labels.items():
            count = summary.get(cat_key, 0)
            if count > 0:
                lines.append(f'      {cat_label}: {count}')
        lines.append('')

        # Details
        lines.append('   📋 Детали:')
        lines.append('   ' + '─' * 40)

        for cat_key in ['features', 'fixes', 'breaking', 'docs', 'refactoring', 'other']:
            changes = categories.get(cat_key, [])
            if not changes:
                continue
            label = category_labels.get(cat_key, cat_key)
            lines.append('')
            lines.append(f'   {label}:')
            for change in changes:
                text = change.get('text', '')
                refs = change.get('refs', {})
                # Очистка markdown
                text = re.sub(r'\[([^\]]*)\]\([^)]*\)', r'\1', text).strip()
                if verbose:
                    ref_str = format_refs(refs)
                    if ref_str:
                        lines.append(f'      • {text} {ref_str}')
                    else:
                        lines.append(f'      • {text}')
                else:
                    lines.append(f'      • {text}')

        lines.append('')
        lines.append('   ' + '═' * 40)
    else:
        # Compact mode
        lines.append('   📊 Сводка:')
        lines.append(f'      Всего изменений: {summary["total"]}')
        compact_labels = {
            'features': '✨ возможности',
            'fixes': '🐛 исправления',
            'breaking': '⚠️ breaking changes'
        }
        for cat_key in ['features', 'fixes', 'breaking']:
            count = summary.get(cat_key, 0)
            if count > 0:
                label = compact_labels.get(cat_key, cat_key)
                lines.append(f'      {label}: {count}')
        lines.append('')

    return '\n'.join(lines)

# ── Обработка ──────────────────────────────────────────────
if isinstance(data, list):
    if release_idx != '':
        idx = int(release_idx)
        if 0 <= idx < len(data):
            data = data[idx]
        else:
            print(f'Error: release index {idx} out of range (0-{len(data)-1})', file=sys.stderr)
            sys.exit(1)
    else:
        outputs = [format_release(item, compact, verbose) for item in data]
        print('\n' + '═' * 60 + '\n'.join(outputs))
        sys.exit(0)

print(format_release(data, compact, verbose))
PYTHON_SCRIPT

exit 0
