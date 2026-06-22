---
name: planning
description: >-
  Structured planning workflow for software tasks. Use when the user asks to plan,
  create a plan, break down a task, create a checklist, track progress, or mentions
  planning, tasks, milestones, or phased work. Covers: analysis, plan creation,
  clarification, approval, file persistence, task tracking, and progress reporting.
license: MIT
---

# Planning Skill

Structured workflow for planning and executing software tasks.

## When to Use

Load this skill when the user:
- Asks to plan a feature, refactoring, migration, or any multi-step task
- Wants to break work into phases or milestones
- Mentions creating a checklist, task list, or tracking progress
- Says "plan this", "составь план", "разбей на задачи", "давай спланируем"

## Workflow

The planning process has 6 phases. Follow them in order unless the user skips steps.

### Phase 1: Analysis

Before writing a plan, understand the context:

1. Read relevant source files the user references
2. Explore project structure if needed (`bash ls`, `bash find`)
3. Identify constraints, dependencies, existing patterns
4. Summarize your understanding back to the user

**Ask clarifying questions if requirements are ambiguous.** Don't guess.

### Phase 2: Plan Draft

Create a structured plan covering:

- **Goal** — what will be achieved
- **Scope** — what's in and out of scope
- **Architecture/Approach** — key technical decisions
- **Tasks** — ordered, specific, testable steps
- **Risks** — potential problems and mitigations
- **Definition of Done** — how we know it's complete

Present the plan as markdown. Number tasks sequentially.

### Phase 3: Clarification

After presenting the plan:

- Wait for user feedback
- Answer questions, adjust the plan
- Repeat until the user explicitly approves

**Never start executing without explicit approval.**

### Phase 4: Save Plan

When the user approves (says "утверждаю", "approve", "сохраняй", "ok", "давай"):

1. Determine the plan directory:
   - Check AGENTS.md / CLAUDE.md for a planning directory instruction
   - If found, use that directory (create it if it doesn't exist)
   - If not found, default to `plans/` in the project root (create it if it doesn't exist)
   - If the user specifies a path explicitly, use that
2. Determine the sequential number:
   - List existing plan files in the directory (`bash ls {plan-dir}/PLAN-*.md`)
   - Extract the numbers from filenames matching `PLAN-{number}-{slug}.md`
   - Find the largest number and add 1
   - If no plans exist, start with `0001`
   - Format as 4-digit zero-padded string (e.g., "0001", "0042", "0100")
3. Save the plan as `PLAN-{number}-{slug}.md` where:
   - `number` — the 4-digit sequential number (e.g., "0001")
   - `slug` — lowercase kebab-case name derived from the task (e.g., "add-pagination", "auth-refactor")
   - Example: `PLAN-0001-add-pagination.md`
3. Use the plan template at `assets/plan-template.md` in this skill's directory
4. All tasks start as `- [ ]` (unchecked)
5. Set status to `In Progress`

### Phase 5: Execution

As the user works through tasks:

1. User says "выполни задачу N", "next task", "продолжай"
2. Read the plan file (e.g., `PLAN-0001-{slug}.md`) to find the current task
3. Execute the task (read files, edit code, run commands)
4. After completing: update the task to `- [x]` in the plan file
5. Report what was done and ask to continue to the next task
6. If a task reveals new subtasks, add them to the plan and inform the user

### Phase 6: Progress Tracking

When the user asks about progress ("прогресс?", "статус?", "как дела?"):

1. Read the plan file (e.g., `PLAN-0001-{slug}.md`)
2. Show a summary: total tasks, completed, remaining, current status
3. Highlight any blockers or notes

## Commands

The user can say:

| Phrase | Action |
|---|---|
| "планируем: <задача>" | Start Phase 1 (Analysis) |
| "составь план" | Start Phase 2 (Plan Draft) |
| "утверждаю" / "approve" | Phase 4 — Save plan to file |
| "выполни задачу N" | Phase 5 — Execute task N |
| "следующая задача" / "next" | Phase 5 — Execute next unchecked task |
| "прогресс?" / "статус?" | Phase 6 — Report progress |
| "пауза" / "on hold" | Set plan status to "On Hold" |
| "заверши план" / "done" | Set plan status to "Complete" |
| "добавь задачу: <описание>" | Append a new task to the plan file |
| "убери задачу N" | Remove task N from the plan file |
| "перенеси задачу N после M" | Reorder tasks in the plan file |

## Finding Plans

When the user asks about a plan ("прогресс?", "статус?", "продолжай"):

1. Check AGENTS.md for the plan directory (default `plans/` if not specified)
2. List files in that directory (`bash ls plans/`)
3. If there's only one plan with status "In Progress" — use it
4. If multiple active plans — ask the user which one
5. If no active plans — inform the user

## Rules

1. **Always read the plan file** before modifying it — never assume its current state
2. **Use `edit` not `write`** when updating the plan file — preserve notes and history
3. **One task at a time** — complete and mark before moving on (unless user says otherwise)
4. **Update immediately** — mark tasks done right after completing them
5. **Add notes** — if a decision was made during execution, record it in the "Notes" section
6. **Ask before big changes** — if a task requires significant changes beyond the plan, ask first
7. **Keep tasks atomic** — each task should be completable in one agent turn

## File Naming

- Format: `PLAN-{number}-{slug}.md`
- Number: 4-digit zero-padded sequential number, auto-incremented from the largest existing plan in the directory +1 (starts at `0001`)
- Slug: lowercase, kebab-case, short and descriptive
- Examples: `PLAN-0001-add-pagination.md`, `PLAN-0002-auth-refactor.md`, `PLAN-0003-migrate-esm.md`
- If the user gives a clear name, derive the slug from it
- If the name is vague, propose a slug and confirm

All plan files live in `plans/` by default, or in the directory specified in AGENTS.md.
