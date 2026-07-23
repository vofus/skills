# @vofus-skills

Монорепозиторий [Agent Skills](https://agentskills.io/specification) — самодостаточных пакетов возможностей для ИИ-кодировочных агентов (pi, Cursor, Claude Code, Cline и 40+ других).

## Скиллы

| Скилл | Описание |
|---|---|
| **planning** | Структурированный workflow планирования задач: анализ, создание плана, чек-листы, отслеживание прогресса |
| **github-releases** | Информация о последних релизах GitHub-репозитория: изменения по категориям, ссылки на PR и commits |

## Установка

### Все скиллы

```bash
npx skills add vofus/skills -g
```

Устанавливает все скиллы глобально в `~/.agents/skills/` и создаёт симлинки для всех обнаруженных кодовых агентов.

### Отдельный скилл

```bash
npx skills add vofus/skills --skill <skill-name> -g
```

Устанавливает конкретный скилл. Флаг `-g` опционален — при его наличии скилл устанавливается глобально в `~/.agents/skills/`.

**Примеры:**

```bash
# Установить planning
npx skills add vofus/skills --skill planning -g

# Установить github-releases
npx skills add vofus/skills --skill github-releases -g
```

## Для разработчиков

Инструкции по созданию, разработке и публикации скиллов — см. [AGENTS.md](./AGENTS.md).
