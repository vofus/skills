#!/usr/bin/env bash
# gh-changelog.sh — Загрузка и парсинг CHANGELOG.md из GitHub репозитория
#
# Usage:
#   gh-changelog.sh <owner/repo> [options]
#
# Options:
#   --ref BRANCH      Branch/tag to read from (default: main)
#   --file PATH       Path to changelog file (default: CHANGELOG.md)
#   --help, -h        Show help
#
# Output:
#   JSON array of changelog sections:
#   [
#     {
#       "version": "1.2.0",
#       "date": "2026-07-01",
#       "changes": ["Feature description #123", "Fix description"]
#     }
#   ]
#
# Exit codes:
#   0 — успех
#   1 — ошибка (репо не найдено, файл не найден, API ошибка)

set -euo pipefail

# ── Аргументы ──────────────────────────────────────────────
REPO=""
REF="main"
FILE_PATH="CHANGELOG.md"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --ref)
      REF="$2"
      shift 2
      ;;
    --file)
      FILE_PATH="$2"
      shift 2
      ;;
    --help|-h)
      echo "Usage: gh-changelog.sh <owner/repo> [options]"
      echo ""
      echo "Load and parse CHANGELOG.md from a GitHub repository."
      echo ""
      echo "Arguments:"
      echo "  owner/repo       Repository in owner/name format"
      echo ""
      echo "Options:"
      echo "  --ref BRANCH     Branch/tag to read from (default: main)"
      echo "  --file PATH      Path to changelog file (default: CHANGELOG.md)"
      exit 0
      ;;
    *)
      if [[ -z "$REPO" ]]; then
        REPO="$1"
      else
        echo "Error: unexpected argument '$1'" >&2
        exit 1
      fi
      shift
      ;;
  esac
done

# ── Валидация ──────────────────────────────────────────────
if [[ -z "$REPO" ]]; then
  echo "Error: owner/repo is required" >&2
  echo "Usage: gh-changelog.sh <owner/repo> [options]" >&2
  exit 1
fi

if ! echo "$REPO" | grep -qE '^[a-zA-Z0-9_.-]+/[a-zA-Z0-9_.-]+$'; then
  echo "Error: invalid repository format '$REPO'. Expected: owner/repo" >&2
  exit 1
fi

# ── Проверка зависимостей ──────────────────────────────────
command -v curl >/dev/null 2>&1 || { echo "Error: curl is required" >&2; exit 1; }

if command -v jq >/dev/null 2>&1; then
  JSON_PARSER="jq"
elif command -v python3 >/dev/null 2>&1; then
  JSON_PARSER="python3"
else
  echo "Error: neither jq nor python3 found" >&2
  exit 1
fi

# ── GitHub API ─────────────────────────────────────────────
GITHUB_TOKEN="${GITHUB_TOKEN:-}"
API_BASE="https://api.github.com"

HEADERS=("-H" "Accept: application/vnd.github.v3+json")
if [[ -n "$GITHUB_TOKEN" ]]; then
  HEADERS+=("-H" "Authorization: token $GITHUB_TOKEN")
fi

echo "Checking for $FILE_PATH in $REPO (ref: $REF)..." >&2

# ── Шаг 1: Проверка наличия файла ─────────────────────────
CONTENTS_URL="${API_BASE}/repos/${REPO}/contents/${FILE_PATH}?ref=${REF}"
CONTENTS_RESPONSE=$(curl -s "${HEADERS[@]}" "$CONTENTS_URL")

# Проверка на ошибку
if echo "$CONTENTS_RESPONSE" | grep -q '"message"'; then
  ERROR_MSG=$(echo "$CONTENTS_RESPONSE" | $JSON_PARSER -r '.message // "Unknown"' 2>/dev/null || echo "Unknown")
  if echo "$ERROR_MSG" | grep -qi "not found"; then
    echo "No $FILE_PATH found in $REPO at $REF" >&2
    echo "Using only release body for change information." >&2
    echo "[]"
    exit 0
  fi
  echo "Error: GitHub API — $ERROR_MSG" >&2
  exit 1
fi

# Получаем download_url и encoding
DOWNLOAD_URL=$(echo "$CONTENTS_RESPONSE" | $JSON_PARSER -r '.download_url // empty' 2>/dev/null || echo "")
ENCODING=$(echo "$CONTENTS_RESPONSE" | $JSON_PARSER -r '.encoding // "utf-8"' 2>/dev/null || echo "utf-8")

if [[ -z "$DOWNLOAD_URL" ]]; then
  echo "Error: could not determine download URL for $FILE_PATH" >&2
  exit 1
fi

# ── Шаг 2: Загрузка содержимого ───────────────────────────
if [[ "$ENCODING" == "base64" ]]; then
  RAW_CONTENT=$(curl -s "${HEADERS[@]}" "$DOWNLOAD_URL" | base64 -d 2>/dev/null || curl -s "${HEADERS[@]}" "$DOWNLOAD_URL")
else
  RAW_CONTENT=$(curl -s "${HEADERS[@]}" "$DOWNLOAD_URL")
fi

if [[ -z "$RAW_CONTENT" ]]; then
  echo "Error: empty $FILE_PATH" >&2
  echo "[]"
  exit 0
fi

echo "Loaded $FILE_PATH (${#RAW_CONTENT} chars)" >&2

# ── Шаг 3: Парсинг CHANGELOG ──────────────────────────────
# Используем python3 для надёжного парсинга markdown
PARSED=$(echo "$RAW_CONTENT" | python3 -c '
import sys, json, re

content = sys.stdin.read()
lines = content.split("\n")

sections = []
current_section = None
current_changes = []

# Паттерны для заголовков секций
# H2: ## 1.2.0 (2026-07-01) или ## [1.2.0] - 2026-07-01
# H1: # Changelog (пропускаем)
version_pattern = re.compile(
    r"^#{1,3}\s+"           # 1-3 hash symbols + space
    r"(.+?)"                # version/caption (lazy)
    r"(?:\s*[-–—]\s*)"      # optional separator
    r"(\d{4}-\d{2}-\d{2})" # date (optional)
    r"[:.]?\s*$"            # optional colon/dot
)

date_only_pattern = re.compile(
    r"^#{1,3}\s+"
    r"(\d{4}-\d{2}-\d{2})"
    r"[:.]?\s*$"
)

# Паттерн для list items в changelog
# - text #123
# - [TEXT] description #123
# * text by @user in PR-url
item_pattern = re.compile(r"^[\-\*]\s+(.+)$")

def parse_item(text):
    """Parse a single changelog item, extracting PR/commit refs."""
    text = text.strip()
    if not text:
        return None
    
    # Remove inline links but keep PR numbers
    # [text](url) -> text
    text = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", text)
    
    # Extract PR numbers: #123
    pr_refs = re.findall(r"#(\d+)", text)
    
    # Extract commit hashes: 7-40 hex chars
    commit_refs = re.findall(r"\b([0-9a-f]{7,40})\b", text)
    
    # Extract author: @username
    author = re.search(r"@([a-zA-Z0-9_-]+)", text)
    
    # Extract PR URL: github.com/.../pull/123
    pr_url_match = re.search(r"github\.com/[^/\s]+/[^/\s]+/pull/(\d+)", text)
    
    return {
        "text": text,
        "pr_numbers": pr_refs,
        "pr_url": f"https://github.com/pull/{pr_url_match.group(1)}" if pr_url_match else None,
        "commits": commit_refs[:3],  # max 3 commits
        "author": author.group(1) if author else None
    }

i = 0
while i < len(lines):
    line = lines[i]
    
    # Проверяем заголовок секции
    m = version_pattern.match(line)
    if m:
        # Сохраняем предыдущую секцию
        if current_section:
            current_section["changes"] = current_changes
            sections.append(current_section)
        
        version = m.group(1).strip()
        date = m.group(2) if m.group(2) else None
        
        # Очищаем version от мусора
        version = re.sub(r"^v", "", version)
        version = re.sub(r"^[^\d]", "", version)
        if not version:
            version = date or "unknown"
        
        current_section = {
            "version": version,
            "date": date,
            "changes": []
        }
        current_changes = []
        i += 1
        continue
    
    m = date_only_pattern.match(line)
    if m:
        if current_section:
            current_section["changes"] = current_changes
            sections.append(current_section)
        
        date = m.group(1)
        current_section = {
            "version": date,
            "date": date,
            "changes": []
        }
        current_changes = []
        i += 1
        continue
    
    # Проверяем list item
    m = item_pattern.match(line)
    if m and current_section:
        parsed_item = parse_item(m.group(1))
        if parsed_item and parsed_item["text"]:
            current_changes.append(parsed_item)
    
    i += 1

# Сохраняем последнюю секцию
if current_section:
    current_section["changes"] = current_changes
    sections.append(current_section)

# Если секций нет, но есть содержимое — создаём одну секцию "Unknown"
if not sections and current_changes:
    sections = [{
        "version": "unknown",
        "date": None,
        "changes": current_changes
    }]

# Ограничиваем количество секций (последние 10)
if len(sections) > 10:
    sections = sections[:10]

print(json.dumps(sections, indent=2, ensure_ascii=False))
')

echo "$PARSED"

exit 0
