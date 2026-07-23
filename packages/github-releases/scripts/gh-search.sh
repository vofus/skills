#!/usr/bin/env bash
# gh-search.sh — Поиск GitHub репозитория по названию/запросу
#
# Usage:
#   gh-search.sh <query> [--limit N]
#
# Output:
#   Список репозиториев в формате:
#     N. owner/repo — description
#        URL: https://github.com/owner/repo
#
# Exit codes:
#   0 — успех
#   1 — ошибка (нет результатов, API ошибка, невалидный ввод)

set -euo pipefail

# ── Аргументы ──────────────────────────────────────────────
QUERY=""
LIMIT=5

while [[ $# -gt 0 ]]; do
  case "$1" in
    --limit)
      LIMIT="$2"
      shift 2
      ;;
    --help|-h)
      echo "Usage: gh-search.sh <query> [--limit N]"
      echo ""
      echo "Search GitHub repositories by query."
      echo ""
      echo "Arguments:"
      echo "  query          Search query (repo name, description, etc.)"
      echo "  --limit N      Number of results (default: 5)"
      exit 0
      ;;
    *)
      if [[ -z "$QUERY" ]]; then
        QUERY="$1"
      else
        echo "Error: unexpected argument '$1'" >&2
        exit 1
      fi
      shift
      ;;
  esac
done

if [[ -z "$QUERY" ]]; then
  echo "Error: query is required" >&2
  echo "Usage: gh-search.sh <query> [--limit N]" >&2
  exit 1
fi

# ── Проверка зависимостей ──────────────────────────────────
command -v curl >/dev/null 2>&1 || { echo "Error: curl is required" >&2; exit 1; }

# Проверяем jq, fallback на python3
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

# Формируем headers
HEADERS=("-H" "Accept: application/vnd.github.v3+json")
if [[ -n "$GITHUB_TOKEN" ]]; then
  HEADERS+=("-H" "Authorization: token $GITHUB_TOKEN")
fi

# URL encode query
ENCODED_QUERY=$(python3 -c 'import urllib.parse, sys; print(urllib.parse.quote(sys.argv[1]))' "$QUERY" 2>/dev/null || echo "$QUERY")

echo "Searching GitHub for: $QUERY" >&2
echo "" >&2

# Запрос к API
RESPONSE=$(curl -s "${HEADERS[@]}" \
  "${API_BASE}/search/repositories?q=${ENCODED_QUERY}&sort=stars&order=desc&per_page=${LIMIT}")

# Проверка на ошибку API
if echo "$RESPONSE" | grep -q '"message"' && echo "$RESPONSE" | grep -q '"status": "403"'; then
  echo "Error: GitHub API rate limit exceeded" >&2
  echo "Set GITHUB_TOKEN environment variable for higher limits" >&2
  exit 1
fi

if echo "$RESPONSE" | grep -q '"message"'; then
  ERROR_MSG=$(echo "$RESPONSE" | $JSON_PARSER -r '.message // "Unknown error"' 2>/dev/null || echo "Unknown error")
  echo "Error: GitHub API error — $ERROR_MSG" >&2
  exit 1
fi

# Парсим результаты
TOTAL=$(echo "$RESPONSE" | $JSON_PARSER -r '.total_count // 0' 2>/dev/null || echo "0")

if [[ "$TOTAL" -eq 0 ]]; then
  echo "No repositories found for: $QUERY" >&2
  exit 1
fi

echo "Found $TOTAL repositories. Showing top $LIMIT:" >&2
echo ""

# Вывод списка для выбора
echo "$RESPONSE" | $JSON_PARSER -r '
  .items[] |
  "[\(.full_name)]" + " — " + (if .description then .description[:100] else "No description" end) +
  "\n   URL: \(.html_url)"
' 2>/dev/null

exit 0
