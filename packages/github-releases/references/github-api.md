# GitHub API Reference

Документация по используемым API endpoints для скилла `github-releases`.

## Аутентификация

### Без токена (анонимные запросы)
- Лимит: **60 запросов/час**
- Заголовки: `Accept: application/vnd.github.v3+json`

### С токеном (авторизованные запросы)
- Лимит: **5000 запросов/час**
- Установка: `export GITHUB_TOKEN=ghp_xxx`
- Заголовки:
  ```
  Accept: application/vnd.github.v3+json
  Authorization: token ghp_xxx
  ```

### Проверка rate limit
```bash
curl -s "https://api.github.com/rate_limit" | jq '.rate'
# { "limit": 60, "remaining": 58, "reset": 1784809873, "used": 2 }
```

---

## Search Repositories

Поиск репозиториев по названию, описанию, автору.

### Endpoint
```
GET /search/repositories
```

### Параметры
| Параметр | Описание | Пример |
|---|---|---|
| `q` | Поисковый запрос (обязательно) | `next.js` |
| `sort` | Сортировка: `stars`, `updated`, `help-wanted-issues` | `stars` |
| `order` | Порядок: `desc`, `asc` | `desc` |
| `per_page` | Количество результатов (1-100, default: 30) | `5` |

### Примеры

```bash
# Поиск по названию
curl -s "https://api.github.com/search/repositories?q=next.js&sort=stars&per_page=5"

# Поиск с фильтрами
curl -s "https://api.github.com/search/repositories?q=lang:typescript+stars:>10000&sort=stars"

# С авторизацией
curl -s -H "Authorization: token $GITHUB_TOKEN" \
  "https://api.github.com/search/repositories?q=pi-coding-agent"
```

### Ответ (избранные поля)
```json
{
  "total_count": 464397,
  "items": [
    {
      "full_name": "vercel/next.js",
      "description": "The React Framework",
      "html_url": "https://github.com/vercel/next.js",
      "stars": 125000,
      "language": "JavaScript",
      "updated_at": "2026-07-23T10:00:00Z"
    }
  ]
}
```

### Поиск по точному owner/repo
```bash
# Если пользователь ввёл "vercel/next.js" — проверяем точное совпадение
curl -s "https://api.github.com/repos/vercel/next.js" | jq '.full_name'
# "vercel/next.js" — репозиторий существует
```

---

## Releases

### List Releases

Список релизов репозитория.

### Endpoint
```
GET /repos/{owner}/{repo}/releases
```

### Параметры
| Параметр | Описание | Пример |
|---|---|---|
| `per_page` | Количество (1-100, default: 30) | `10` |
| `page` | Номер страницы | `2` |
| `since` | ISO 8601 дата — только релизы после этой даты | `2026-07-01T00:00:00Z` |

**Важно:** API не поддерживает `until`/`to` — фильтрация по верхней границе
производится после получения результатов.

### Примеры

```bash
# Последние 10 релизов
curl -s "https://api.github.com/repos/vercel/ai/releases?per_page=10"

# Релизы после даты
curl -s "https://api.github.com/repos/vercel/ai/releases?since=2026-07-01T00:00:00Z"

# С авторизацией
curl -s -H "Authorization: token $GITHUB_TOKEN" \
  "https://api.github.com/repos/vercel/ai/releases?per_page=5"
```

### Ответ (избранные поля)
```json
[
  {
    "id": 358254479,
    "tag_name": "ai@7.0.35",
    "name": "ai@7.0.35",
    "body": "### Patch Changes\n\n- 7f6650b: Return response piping...",
    "published_at": "2026-07-22T19:10:12Z",
    "html_url": "https://github.com/vercel/ai/releases/tag/ai%407.0.35",
    "prerelease": false,
    "draft": false,
    "author": {
      "login": "github-actions[bot]",
      "id": 41898282
    }
  }
]
```

### Поля body — форматы

Разные репозитории используют разные форматы release body:

**1. Conventional Commits** (fastify, vercel/ai):
```markdown
### What's Changed
* feat: add request.mediaType by @user in #6653
* fix: clear socket._meta by @user in #6810
* docs: fix broken links by @user in #6817
```

**2. Tag-based** (ember.js):
```markdown
### CHANGELOG
- [#21303](url) [FEATURE] Build in a default Strict Resolver
- [#21371](url) [BUGFIX] Set type=module
- [#21458](url) [BREAKING] Requires ember-cli v7.0.1+
```

**3. Simple list with PR refs** (next.js):
```markdown
### Misc Changes
- Always consult npm_config_user_agent first: #95879
- Rewrite next-cache-components-optimizer: #94721
```

**4. Table format** (sanity):
```markdown
| @author | fix(releases): use replace... | e68c1a68851086fed99063e28b9531a7fbd065f2 |
```

**5. Minimal** (TypeScript):
```markdown
For release notes, check out the [blog post](url).
```

---

### Get a Release

Получение конкретного релиза по tag.

### Endpoint
```
GET /repos/{owner}/{repo}/releases/{release_id}
GET /repos/{owner}/{repo}/releases/tags/{tag}
```

### Примеры

```bash
# По ID
curl -s "https://api.github.com/repos/vercel/ai/releases/358254479"

# По tag
curl -s "https://api.github.com/repos/vercel/ai/releases/tags/ai%407.0.35"
```

---

## Repository Contents

### Check file existence

Проверка наличия файла (CHANGELOG.md) в репозитории.

### Endpoint
```
GET /repos/{owner}/{repo}/contents/{path}
```

### Параметры
| Параметр | Описание |
|---|---|
| `ref` | Branch, tag, или commit SHA (default: main) |

### Примеры

```bash
# Проверить CHANGELOG.md на main
curl -s "https://api.github.com/repos/vercel/ai/contents/CHANGELOG.md?ref=main"

# Проверить README
curl -s "https://api.github.com/repos/vercel/next.js/contents/CHANGELOG.md?ref=main"
# {"message": "Not Found", ...} — файла нет
```

### Ответ (файл найден)
```json
{
  "name": "CHANGELOG.md",
  "path": "CHANGELOG.md",
  "sha": "abc123...",
  "size": 2807,
  "download_url": "https://raw.githubusercontent.com/vercel/ai/main/CHANGELOG.md",
  "type": "file",
  "encoding": "base64"
}
```

### Ответ (файл не найден)
```json
{
  "message": "Not Found",
  "documentation_url": "https://docs.github.com/rest"
}
```

---

### Download file

Загрузка содержимого файла.

### Примеры

```bash
# Base64-encoded
curl -s "https://raw.githubusercontent.com/vercel/ai/main/CHANGELOG.md" | base64 -d

# Или напрямую (raw)
curl -sL "https://raw.githubusercontent.com/vercel/ai/main/CHANGELOG.md"
```

---

## Error Responses

### Rate Limit Exceeded (403)
```json
{
  "message": "API rate limit exceeded for...",
  "documentation_url": "https://docs.github.com/rest/overview/resources-in-the-rest-api#rate-limiting"
}
```

### Not Found (404)
```json
{
  "message": "Not Found",
  "documentation_url": "https://docs.github.com/rest"
}
```

### Validation Error (422)
```json
{
  "message": "Validation Failed",
  "errors": [{"field": "q", "code": "invalid"}]
}
```

---

## Best Practices

1. **Проверяйте `GITHUB_TOKEN`** — если токен есть, используйте авторизацию
2. **Кэшируйте результаты** — не запрашивайте один и тот же репозиторий часто
3. **Обрабатывайте 403** — rate limit, предложите пользователю установить токен
4. **Graceful degradation** — если CHANGELOG.md нет, используйте release body
5. **Ограничивайте body** — release body может быть большим, ограничивайте вывод
