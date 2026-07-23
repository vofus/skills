---
name: github-releases
description: >-
  Получает информацию о последних релизах GitHub-репозитория: описание изменений,
  разбитых по категориям (новые возможности, исправления, breaking changes),
  с ссылками на PR и commits. Принимает ссылку или название репозитория (с поиском),
  настраиваемый период. Вывод на русском языке. Используйте когда нужно узнать
  что нового в релизах любого GitHub проекта.
license: MIT
---

# GitHub Releases Info

Скилл для получения информации о последних релизах GitHub-репозитория с категоризацией изменений.

## Когда использовать

- Пользователь спрашивает о последних изменениях/релизах конкретного GitHub проекта
- Нужно узнать что нового в версии библиотеки/фреймворка
- Сравнение релизов между периодами
- Подготовка changelog-обзора для команды

## Быстрый старт

### Основные команды

```bash
# Последние релизы за 1 неделю (по умолчанию)
./scripts/gh-releases-info.sh --repo owner/repo

# Конкретный период
./scripts/gh-releases-info.sh --repo owner/repo --period 30

# Количество релизов
./scripts/gh-releases-info.sh --repo owner/repo --count 5

# Поиск репозитория по названию
./scripts/gh-releases-info.sh --search "next.js"

# Подробный вывод со ссылками на PR
./scripts/gh-releases-info.sh --repo owner/repo --verbose

# Компактный вывод (только сводка)
./scripts/gh-releases-info.sh --repo owner/repo --compact

# Диапазон дат
./scripts/gh-releases-info.sh --repo owner/repo --from 2026-06-01 --to 2026-07-01
```

### Примеры вывода

```
📦 Релиз: v5.10.0
   📅 Дата: 05 июл 2026
   🔗 Ссылка: https://github.com/fastify/fastify/releases/tag/v5.10.0

   📊 Сводка:
      Всего изменений: 16
      ✨ Новые возможности: 1
      🐛 Исправления: 3
      📝 Документация: 9

   📋 Детали:
   ────────────────────────────────────────

   ✨ Новые возможности:
      • feat: introduce log controller layer by @Eomm (#6580)

   🐛 Исправления:
      • fix: clear socket._meta on reply.hijack() (#6810)
      • fix: use ContentType to detect json and charset (#6830)

   📝 Документация:
      • docs(type-providers): clarify as const usage (#6772)
      ...
```

## Аргументы

| Аргумент | Описание | Обязательный |
|---|---|---|
| `--repo OWNER/REPO` | Репозиторий в формате owner/name | Да* |
| `--search QUERY` | Поиск репозитория по названию | Да* |
| `--period N` | Период в днях (по умолчанию: 7) | Нет |
| `--count N` | Количество последних релизов | Нет |
| `--from DATE` | Начальная дата (YYYY-MM-DD) | Нет |
| `--to DATE` | Конечная дата (YYYY-MM-DD) | Нет |
| `--verbose` | Подробный вывод со всеми ссылками | Нет |
| `--compact` | Компактный вывод (только сводка) | Нет |
| `--no-changelog` | Пропустить парсинг CHANGELOG.md | Нет |

\* — требуется `--repo` ИЛИ `--search`

## Как это работает

Скилл состоит из 6 модульных скриптов:

```
scripts/
├── gh-releases-info.sh   # Оркестратор (главная точка входа)
├── gh-search.sh          # Поиск репозитория
├── gh-releases.sh        # Получение списка релизов
├── gh-changelog.sh       # Парсинг CHANGELOG.md
├── gh-classify.sh        # Категоризация изменений
└── gh-format-ru.sh       # Форматирование на русском
```

**Пайплайн обработки:**
1. `gh-releases-info.sh` парсит аргументы пользователя
2. Если нужно — `gh-search.sh` находит репозиторий
3. `gh-releases.sh` загружает релизы через GitHub API
4. `gh-changelog.sh` (опционально) загружает CHANGELOG.md
5. `gh-classify.sh` категоризирует изменения
6. `gh-format-ru.sh` форматирует вывод на русском

## Зависимости

- `curl` — HTTP-запросы
- `jq` или `python3` — парсинг JSON
- GitHub API (без авторизации: 60 запросов/час, с `GITHUB_TOKEN`: 5000/час)

## Категоризация

Скрипт автоматически определяет категории изменений:

| Категория | Индикаторы |
|---|---|
| ✨ Новые возможности | `feat:`, `[FEATURE]`, add, introduce, new |
| 🐛 Исправления | `fix:`, `[BUGFIX]`, fix, resolve, patch |
| ⚠️ Breaking changes | `BREAKING CHANGE`, breaking, deprecat, remove, minimum version |
| 📝 Документация | `docs:`, `[DOC]`, documentation, readme |
| 🔧 Рефакторинг | `refactor:`, `[REFACTOR]`, clean up, restructur |
| 📋 Прочее | chore, perf, test, и другое |

## Edge cases

- **CHANGELOG.md не найден** — используется только release body
- **Пустой release body** — релиз показывается без деталей
- **Rate limit API** — проверка `GITHUB_TOKEN`, предупреждение
- **Невалидный owner/repo** — ошибка с подсказкой формата
- **Нет релизов в периоде** — информативное сообщение

## Ссылки

- [Документация GitHub API](references/github-api.md)
- [GitHub Releases API Docs](https://docs.github.com/rest/releases/releases)
- [GitHub Search API Docs](https://docs.github.com/rest/search/search)
