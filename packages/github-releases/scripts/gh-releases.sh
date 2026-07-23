#!/usr/bin/env bash
# gh-releases.sh — Получение списка релизов GitHub репозитория
#
# Usage:
#   gh-releases.sh <owner/repo> [options]
#
# Options:
#   --from DATE      Filter releases published since DATE (ISO 8601: YYYY-MM-DD)
#   --to DATE        Filter releases published before DATE (ISO 8601: YYYY-MM-DD)
#   --count N        Number of latest releases to fetch (default: 10)
#   --all            Include prerelease and draft releases
#   --json           Output as JSON (default)
#   --human          Output in human-readable format
#   --help, -h       Show help
#
# Output (JSON):
#   Array of release objects: tag_name, name, published_at, body, html_url,
#   prerelease, draft, changes_count
#
# Exit codes:
#   0 — успех
#   1 — ошибка (репо не найдено, API ошибка, невалидный ввод)

set -euo pipefail

# ── Аргументы ──────────────────────────────────────────────
REPO=""
FROM_DATE=""
TO_DATE=""
COUNT=10
INCLUDE_ALL=false
OUTPUT_FORMAT="json"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --from)
      FROM_DATE="$2"
      shift 2
      ;;
    --to)
      TO_DATE="$2"
      shift 2
      ;;
    --count)
      COUNT="$2"
      shift 2
      ;;
    --all)
      INCLUDE_ALL=true
      shift
      ;;
    --json)
      OUTPUT_FORMAT="json"
      shift
      ;;
    --human)
      OUTPUT_FORMAT="human"
      shift
      ;;
    --help|-h)
      echo "Usage: gh-releases.sh <owner/repo> [options]"
      echo ""
      echo "Get GitHub repository releases with optional date/count filtering."
      echo ""
      echo "Arguments:"
      echo "  owner/repo       Repository in owner/name format"
      echo ""
      echo "Options:"
      echo "  --from DATE      Filter: published since DATE (YYYY-MM-DD)"
      echo "  --to DATE        Filter: published before DATE (YYYY-MM-DD)"
      echo "  --count N        Number of latest releases (default: 10)"
      echo "  --all            Include prerelease and draft releases"
      echo "  --json           Output as JSON (default)"
      echo "  --human          Output in human-readable format"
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
  echo "Usage: gh-releases.sh <owner/repo> [options]" >&2
  exit 1
fi

# Валидация owner/repo формата
if ! echo "$REPO" | grep -qE '^[a-zA-Z0-9_.-]+/[a-zA-Z0-9_.-]+$'; then
  echo "Error: invalid repository format '$REPO'. Expected: owner/repo" >&2
  exit 1
fi

# Валидация дат
if [[ -n "$FROM_DATE" ]]; then
  if ! echo "$FROM_DATE" | grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'; then
    echo "Error: invalid date format '$FROM_DATE'. Expected: YYYY-MM-DD" >&2
    exit 1
  fi
fi

if [[ -n "$TO_DATE" ]]; then
  if ! echo "$TO_DATE" | grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'; then
    echo "Error: invalid date format '$TO_DATE'. Expected: YYYY-MM-DD" >&2
    exit 1
  fi
fi

if [[ "$COUNT" -lt 1 ]] || [[ "$COUNT" -gt 100 ]]; then
  echo "Error: --count must be between 1 and 100" >&2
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

echo "Fetching releases for: $REPO" >&2

# Формируем URL с параметрами
URL="${API_BASE}/repos/${REPO}/releases"
PARAMS=""

# Параметр since (GitHub API фильтрует по дате)
if [[ -n "$FROM_DATE" ]]; then
  PARAMS="?since=${FROM_DATE}T00:00:00Z"
fi

# Limit
if [[ -n "$PARAMS" ]]; then
  PARAMS="${PARAMS}&per_page=${COUNT}"
else
  PARAMS="?per_page=${COUNT}"
fi

URL="${URL}${PARAMS}"

# Запрос к API
RESPONSE=$(curl -s "${HEADERS[@]}" "$URL")

# Проверка на ошибку API
if echo "$RESPONSE" | grep -q '"message"' && echo "$RESPONSE" | grep -q '"status": "404"'; then
  echo "Error: repository '$REPO' not found" >&2
  exit 1
fi

if echo "$RESPONSE" | grep -q '"message"'; then
  ERROR_MSG=$(echo "$RESPONSE" | $JSON_PARSER -r '.message // "Unknown error"' 2>/dev/null || echo "Unknown error")
  echo "Error: GitHub API error — $ERROR_MSG" >&2
  exit 1
fi

# ── Обработка зависимостей от jq/python3 ──────────────────
if [[ "$JSON_PARSER" == "jq" ]]; then
  # ── jq path ──────────────────────────────────────────────
  # Фильтруем: исключаем prerelease и draft (если не --all)
  if [[ "$INCLUDE_ALL" == "true" ]]; then
    FILTERED="$RESPONSE"
  else
    FILTERED=$(echo "$RESPONSE" | jq '[.[] | select(.prerelease == false and .draft == false)]')
  fi

  # Фильтруем по to_date (после получения, т.к. API не поддерживает until)
  if [[ -n "$TO_DATE" ]]; then
    FILTERED=$(echo "$FILTERED" | jq --arg to "$TO_DATE" '
      [.[] | select((.published_at[:10] | . <= $to) or (.published_at == null))]
    ')
  fi

  # Формируем выходной JSON
  RESULT=$(echo "$FILTERED" | jq '[
    .[] | {
      tag_name: .tag_name,
      name: .name,
      published_at: .published_at,
      body: (if (.body | length) > 2000 then .body[:2000] + "...[truncated]" else .body end),
      html_url: .html_url,
      prerelease: .prerelease,
      draft: .draft
    }
  ]')

  RELEASES_COUNT=$(echo "$RESULT" | jq 'length')

  if [[ "$OUTPUT_FORMAT" == "human" ]]; then
    echo ""
    echo "Releases for $REPO ($RELEASES_COUNT found):"
    echo "────────────────────────────────────────"
    echo "$RESULT" | jq -r '
      .[] |
      "📦 \(.tag_name)  (\(.published_at[:10]))" +
      (if .prerelease then "  ⚠️ prerelease" else "" end) +
      "\n   \(.html_url)" +
      (if (.body | length) > 0 then "\n   " + (.body[:200] | gsub("\n"; " ")) else "" end) +
      (if (.body | length) > 200 then "\n   ...[more]" else "" end)
    '
    echo ""
  else
    echo "$RESULT"
  fi

else
  # ── python3 fallback path ────────────────────────────────
  # Парсим JSON через python3
  if [[ "$INCLUDE_ALL" == "true" ]]; then
    FILTERED="$RESPONSE"
  else
    FILTERED=$(echo "$RESPONSE" | python3 -c '
import sys, json
data = json.load(sys.stdin)
print(json.dumps([r for r in data if not r.get("prerelease", False) and not r.get("draft", False)]))
')
  fi

  if [[ -n "$TO_DATE" ]]; then
    FILTERED=$(echo "$FILTERED" | python3 -c "
import sys, json
to_date = '$TO_DATE'
data = json.load(sys.stdin)
result = [r for r in data if (r.get('published_at', '')[:10] <= to_date) or r.get('published_at') is None]
print(json.dumps(result))
")
  fi

  RESULT=$(echo "$FILTERED" | python3 -c '
import sys, json

data = json.load(sys.stdin)
result = []
for r in data:
    body = r.get("body", "") or ""
    if len(body) > 2000:
        body = body[:2000] + "...[truncated]"
    result.append({
        "tag_name": r.get("tag_name", ""),
        "name": r.get("name", ""),
        "published_at": r.get("published_at", ""),
        "body": body,
        "html_url": r.get("html_url", ""),
        "prerelease": r.get("prerelease", False),
        "draft": r.get("draft", False)
    })
print(json.dumps(result, indent=2))
')

  RELEASES_COUNT=$(echo "$RESULT" | python3 -c 'import sys, json; print(len(json.load(sys.stdin)))')

  if [[ "$OUTPUT_FORMAT" == "human" ]]; then
    echo ""
    echo "Releases for $REPO ($RELEASES_COUNT found):"
    echo "────────────────────────────────────────"
    echo "$RESULT" | python3 -c '
import sys, json
data = json.load(sys.stdin)
for r in data:
    tag = r["tag_name"]
    date = r["published_at"][:10] if r["published_at"] else "unknown"
    pre = "  ⚠️ prerelease" if r.get("prerelease") else ""
    print(f"📦 {tag}  ({date}){pre}")
    print(f"   {r[\"html_url\"]}")
    body = r.get("body", "") or ""
    body_clean = body.replace("\n", " ")[:200]
    if body_clean:
        print(f"   {body_clean}")
        if len(body) > 200:
            print("   ...[more]")
    print()
'
  else
    echo "$RESULT"
  fi
fi

exit 0
