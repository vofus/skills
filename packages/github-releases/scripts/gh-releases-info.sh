#!/usr/bin/env bash
# gh-releases-info.sh — Основной оркестратор: информация о релизах GitHub репозитория
#
# Usage:
#   gh-releases-info.sh --repo owner/repo [options]
#   gh-releases-info.sh --search "query" [options]
#
# Options:
#   --repo OWNER/REPO      Repository (required if not --search)
#   --search QUERY         Search for repository by query
#   --period N             Period in days (default: 7)
#   --from DATE            Start date (YYYY-MM-DD)
#   --to DATE              End date (YYYY-MM-DD)
#   --count N              Number of latest releases (overrides --period)
#   --compact              Show only summary
#   --verbose              Show full details with refs
#   --no-changelog         Skip CHANGELOG.md parsing
#   --help, -h             Show help
#
# Examples:
#   gh-releases-info.sh --repo vercel/ai
#   gh-releases-info.sh --repo vercel/ai --period 30
#   gh-releases-info.sh --repo vercel/ai --count 5 --verbose
#   gh-releases-info.sh --search "next.js" --period 14
#   gh-releases-info.sh --repo fastify/fastify --from 2026-06-01 --to 2026-07-01

set -euo pipefail

# ── Аргументы ──────────────────────────────────────────────
REPO=""
SEARCH_QUERY=""
PERIOD=7
FROM_DATE=""
TO_DATE=""
COUNT=""
COMPACT=false
VERBOSE=false
INCLUDE_CHANGELOG=true

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo)
      REPO="$2"
      shift 2
      ;;
    --search)
      SEARCH_QUERY="$2"
      shift 2
      ;;
    --period)
      PERIOD="$2"
      shift 2
      ;;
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
    --compact)
      COMPACT=true
      shift
      ;;
    --verbose)
      VERBOSE=true
      shift
      ;;
    --no-changelog)
      INCLUDE_CHANGELOG=false
      shift
      ;;
    --help|-h)
      echo "GitHub Releases Info — информация о релизах GitHub репозитория"
      echo ""
      echo "Usage: gh-releases-info.sh --repo owner/repo [options]"
      echo "       gh-releases-info.sh --search \"query\" [options]"
      echo ""
      echo "Options:"
      echo "  --repo OWNER/REPO      Repository (required if not --search)"
      echo "  --search QUERY         Search for repository by query"
      echo "  --period N             Period in days (default: 7)"
      echo "  --from DATE            Start date (YYYY-MM-DD)"
      echo "  --to DATE              End date (YYYY-MM-DD)"
      echo "  --count N              Number of latest releases (overrides --period)"
      echo "  --compact              Show only summary"
      echo "  --verbose              Show full details with refs"
      echo "  --no-changelog         Skip CHANGELOG.md parsing"
      exit 0
      ;;
    *)
      echo "Error: unexpected argument '$1'" >&2
      exit 1
      ;;
  esac
done

# ── Валидация ──────────────────────────────────────────────
if [[ -z "$REPO" ]] && [[ -z "$SEARCH_QUERY" ]]; then
  echo "Error: either --repo or --search is required" >&2
  exit 1
fi

if [[ -n "$REPO" ]] && [[ -n "$SEARCH_QUERY" ]]; then
  echo "Error: --repo and --search are mutually exclusive" >&2
  exit 1
fi

if [[ -n "$REPO" ]] && ! echo "$REPO" | grep -qE '^[a-zA-Z0-9_.-]+/[a-zA-Z0-9_.-]+$'; then
  echo "Error: invalid repository format '$REPO'. Expected: owner/repo" >&2
  exit 1
fi

# ── Проверка зависимостей ──────────────────────────────────
for cmd in curl jq python3; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "Error: $cmd is required" >&2; exit 1; }
done

# ── Функции ────────────────────────────────────────────────
calculate_from_date() {
  if [[ -n "$FROM_DATE" ]]; then
    echo "$FROM_DATE"
    return
  fi
  # Calculate from date based on period
  python3 -c "
from datetime import datetime, timedelta
d = datetime.now() - timedelta(days=$PERIOD)
print(d.strftime('%Y-%m-%d'))
"
}

# ── Шаг 1: Определение репозитория ────────────────────────
if [[ -n "$SEARCH_QUERY" ]]; then
  echo "🔍 Поиск репозитория: $SEARCH_QUERY" >&2
  echo "" >&2

  SEARCH_RESULT=$("$SCRIPT_DIR/gh-search.sh" "$SEARCH_QUERY" --limit 5)
  echo "$SEARCH_RESULT"

  echo "" >&2
  read -r -p "Выберите репозиторий (owner/repo): " REPO

  if [[ -z "$REPO" ]]; then
    echo "Error: no repository selected" >&2
    exit 1
  fi

  echo "" >&2
fi

echo "📦 Получение информации о релизах для: $REPO" >&2
echo "" >&2

# ── Шаг 2: Расчёт параметров ──────────────────────────────
if [[ -n "$COUNT" ]]; then
  # Если --count задан, используем его
  RELEASES_COUNT="$COUNT"
  if [[ -z "$FROM_DATE" ]]; then
    # from_date не нужен при --count
    :
  fi
else
  # Иначе рассчитываем from_date из period
  FROM_DATE=$(calculate_from_date)
  RELEASES_COUNT=20  # Загружаем больше, чтобы отфильтровать по дате
fi

if [[ -n "$TO_DATE" ]]; then
  echo "   Период: $FROM_DATE → $TO_DATE" >&2
else
  echo "   Период: $FROM_DATE → сегодня ($PERIOD дней)" >&2
fi

if [[ -n "$COUNT" ]]; then
  echo "   Количество: $COUNT последних релизов" >&2
fi
echo "" >&2

# ── Шаг 3: Получение релизов ──────────────────────────────
echo "Загрузка релизов..." >&2

RELEASES_JSON=$(
  "$SCRIPT_DIR/gh-releases.sh" "$REPO" \
    --from "$FROM_DATE" \
    --to "$TO_DATE" \
    --count "$RELEASES_COUNT" \
    --json 2>/dev/null
) || {
  echo "Error: не удалось получить релизы для '$REPO'" >&2
  exit 1
}

RELEASES_COUNT_ACTUAL=$(echo "$RELEASES_JSON" | jq 'length')
echo "   Найдено релизов: $RELEASES_COUNT_ACTUAL" >&2
echo "" >&2

if [[ "$RELEASES_COUNT_ACTUAL" -eq 0 ]]; then
  echo "📭 В выбранном периоде нет релизов." >&2
  exit 0
fi

# ── Шаг 4: Загрузка CHANGELOG (опционально) ───────────────
CHANGELOG_FILE=""
if [[ "$INCLUDE_CHANGELOG" == "true" ]]; then
  echo "Проверка CHANGELOG.md..." >&2
  CHANGELOG_FILE=$(mktemp /tmp/gh-changelog-XXXXXX.json)
  "$SCRIPT_DIR/gh-changelog.sh" "$REPO" --json 2>/dev/null > "$CHANGELOG_FILE" || true

  if [[ -s "$CHANGELOG_FILE" ]]; then
    CL_COUNT=$(jq 'length' "$CHANGELOG_FILE" 2>/dev/null || echo "0")
    if [[ "$CL_COUNT" -gt 0 ]]; then
      echo "   CHANGELOG.md найден ($CL_COUNT секций)" >&2
    else
      echo "   CHANGELOG.md пуст или не содержит секций" >&2
      rm -f "$CHANGELOG_FILE"
      CHANGELOG_FILE=""
    fi
  else
    echo "   CHANGELOG.md не найден — используем только release body" >&2
    rm -f "$CHANGELOG_FILE"
    CHANGELOG_FILE=""
  fi
fi

# ── Шаг 5: Категоризация ──────────────────────────────────
echo "Категоризация изменений..." >&2

CLASSIFIED_JSON=$(
  if [[ -n "$CHANGELOG_FILE" ]]; then
    echo "$RELEASES_JSON" | "$SCRIPT_DIR/gh-classify.sh" --changelog "$CHANGELOG_FILE" 2>/dev/null
  else
    echo "$RELEASES_JSON" | "$SCRIPT_DIR/gh-classify.sh" 2>/dev/null
  fi
)

# ── Шаг 6: Форматирование и вывод ─────────────────────────
echo ""
echo "════════════════════════════════════════════════════════"
echo ""

if [[ "$COMPACT" == "true" ]]; then
  echo "$CLASSIFIED_JSON" | "$SCRIPT_DIR/gh-format-ru.sh" --compact 2>/dev/null
else
  echo "$CLASSIFIED_JSON" | "$SCRIPT_DIR/gh-format-ru.sh" --verbose 2>/dev/null
fi

echo ""
echo "════════════════════════════════════════════════════════"

# ── Cleanup ────────────────────────────────────────────────
if [[ -n "$CHANGELOG_FILE" ]] && [[ -f "$CHANGELOG_FILE" ]]; then
  rm -f "$CHANGELOG_FILE"
fi

exit 0
