# AGENTS.md

> Инструкции для ИИ-агентов, работающих в этом репозитории.

## Project Overview

Монорепозиторий для разработки [Agent Skills](https://agentskills.io/specification) — самодостаточных пакетов возможностей для ИИ-кодировочных агентов (pi, Cursor, Claude Code, Cline и 40+ других).

**Namespace:** `@vofus-skills`
**Установка всех скиллов:** `npx skills add vofus-skills/my-skills -g`
**Установка отдельного скилла:** `npx skills add vofus/skills --skill <skill-name> -g`

## Technology Stack

| Технология | Роль |
|---|---|
| **npm workspaces** | Монорепозиторий, управление пакетами |
| **Node.js** | Runtime для скриптов скиллов |
| **Bash** | Helper-скрипты (create, build) |
| **npx skills CLI** | Дистрибуция скиллов для всех агентов |
| **npm publish** | Публикация отдельных пакетов на npm |

## Repository Structure

```
my-skills/
├── package.json                    # workspace root (@vofus-skills/monorepo)
├── AGENTS.md                       # ← этот файл
├── templates/
│   ├── skill-template.md           # шаблон SKILL.md нового скилла
│   └── package-json-template.json  # шаблон package.json скилла
├── scripts/
│   ├── create-skill.sh             # создание нового пакета-скилла
│   └── build.sh                    # сборка skills/ для публикации мета-пакета
├── plans/                          # файлы планов (PLAN-*.md)
├── skills/                         # генерируется build.sh, не коммитить
│   └── <skill-name>/
│       └── SKILL.md
└── packages/
    └── <skill-name>/
        ├── package.json            # name: "@vofus-skills/<skill-name>"
        ├── SKILL.md                # frontmatter + инструкции для агента
        ├── scripts/                # опционально: helper-скрипты скилла
        ├── references/             # опционально: доки, загружаемые по требованию
        └── assets/                 # опционально: шаблоны, конфиги
```

## Skill Conventions

### Naming

- **Директория:** `packages/<skill-name>` — lowercase, kebab-case
- **npm-пакет:** `@vofus-skills/<skill-name>`
- **SKILL.md name:** совпадает с `<skill-name>` (max 64 chars, `[a-z0-9-]`, без ведущих/конечных `-`, без `--`)

### SKILL.md Frontmatter

```yaml
---
name: <skill-name>
description: >-
  What this skill does and when to use it. Be specific — this determines
  when the agent loads the skill. Max 1024 chars.
license: MIT
---
```

**Обязательные поля:** `name`, `description`
**Рекомендуемые:** `license`

### Description Best Practices

Хорошее описание определяет, когда агент загрузит скилл.

**Хорошо:**
```yaml
description: >-
  Extracts text and tables from PDF files, fills PDF forms, and merges
  multiple PDFs. Use when working with PDF documents.
```

**Плохо:**
```yaml
description: Helps with PDFs.
```

### Skill Structure

Минимальный скилл:
```
packages/my-skill/
├── package.json
└── SKILL.md
```

Полноценный скилл:
```
packages/my-skill/
├── package.json
├── SKILL.md
├── scripts/
│   └── process.sh
├── references/
│   └── api-reference.md
└── assets/
    └── template.json
```

### package.json Скилла

```json
{
  "name": "@vofus-skills/my-skill",
  "version": "1.0.0",
  "description": "Short description matching SKILL.md description",
  "license": "MIT",
  "files": [
    "SKILL.md",
    "scripts",
    "references",
    "assets"
  ],
  "pi": {
    "skills": ["./"]
  },
  "publishConfig": {
    "access": "public"
  }
}
```

**Ключевые поля:**
- `pi.skills: ["./"]` — указывает pi, что корень пакета содержит SKILL.md
- `files` — только файлы скилла (исключает devDependencies, тесты)
- `publishConfig.access: "public"` — обязательно для scoped-пакетов (`@vofus-skills/*`)

## Development Workflow

### Создание нового скилла

```bash
./scripts/create-skill.sh <skill-name>
```

Скрипт создаёт:
- `packages/<skill-name>/package.json`
- `packages/<skill-name>/SKILL.md`
- `packages/<skill-name>/scripts/`
- `packages/<skill-name>/references/`

### Локальная разработка

Скиллы в `packages/` автоматически доступны через npm workspaces. Для тестирования в агентах:

```bash
# Symlink в ~/.agents/skills/ (универсальная директория для всех агентов)
ln -sf $(pwd)/packages/<skill-name> ~/.agents/skills/<skill-name>

# Или для pi конкретно
ln -sf $(pwd)/packages/<skill-name> ~/.pi/agent/skills/<skill-name>
```

### Публикация на npm

```bash
# Отдельный скилл
cd packages/<skill-name>
npm version <new-version>
npm publish

# Мета-пакет (все скиллы)
npm run build          # собирает skills/
cd skills-package     # или как настроено
npm publish
```

### Дистрибуция через npx skills

```bash
# Установка ВСЕХ скиллов из репо для ВСЕХ обнаруженных агентов
npx skills add vofus-skills/my-skills -g

# Установка конкретного скилла
npx skills add vofus-skills/my-skills -g --skill <skill-name>

# Установка для конкретного агента
npx skills add vofus-skills/my-skills -g --agent pi
```

`npx skills` CLI (Vercel) клонирует GitHub-репо, обнаруживает директории с `SKILL.md` и создаёт symlink в `~/.agents/skills/` для каждого установленного агента.

## Distribution Summary

| Метод | Команда | Что устанавливает | Куда |
|---|---|---|---|
| **npx skills** | `npx skills add vofus-skills/my-skills -g` | Все скиллы из репо | `~/.agents/skills/` (все агенты) |
| **npm (один)** | `npm i -g @vofus-skills/planning` | Один скилл | `node_modules` → pi discovers via `pi.skills` |
| **npm (все)** | `npm i -g @vofus-skills` | Мета-пакет со всеми | `node_modules` → pi discovers via `pi.skills` |

## Agent Rules

### При создании нового скилла

1. Используй `./scripts/create-skill.sh <name>` для генерации структуры
2. Заполни `SKILL.md` по `templates/skill-template.md`
3. Убедись, что `name` в frontmatter совпадает с именем директории
4. `description` должен быть конкретным (что делает + когда использовать)
5. Проверь валидацию: имя 1-64 chars, `[a-z0-9-]`, без `-` на концах, без `--`
6. Добавь строку о новом скилле в таблицу «Скиллы» в `README.md`

### При редактировании скилла

1. Читай существующий `SKILL.md` полностью перед изменениями
2. Относительные пути в SKILL.md — относительно директории скилла
3. Не меняй `name` в frontmatter после создания
4. Обновляй `version` в `package.json` при содержательных изменениях

### При публикации

1. `npm version patch|minor|major` в директории пакета
2. Убедись, что `files` в package.json покрывает все файлы скилла
3. `npm publish` — scoped-пакеты требуют `publishConfig.access: "public"`

### Планы разработки

- Планы сохраняются в `plans/` с именем `PLAN-{NNNN}-{slug}.md`
- Перед созданием плана — проверь существующие в `plans/`
- Статусы: `In Progress` → `Complete` / `On Hold`

## Validation Checklist

Перед коммитом нового скилла:

- [ ] `SKILL.md` существует и содержит valid frontmatter
- [ ] `name` — lowercase, kebab-case, 1-64 chars, `[a-z0-9-]`
- [ ] `description` — конкретный, ≤1024 chars
- [ ] `package.json` содержит `pi.skills: ["./"]`
- [ ] `package.json` содержит `publishConfig.access: "public"`
- [ ] `package.json` содержит `files` с перечислением файлов скилла
- [ ] `name` в SKILL.md совпадает с `<skill-name>` в `@vofus-skills/<skill-name>`
- [ ] Новая строка добавлена в таблицу «Скиллы» в `README.md`
