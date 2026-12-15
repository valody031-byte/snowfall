# SNOW AI server

Защищённый backend для SNOWATMOSFER. Разворачивается на Cloudflare Workers.

## Что умеет
- Чат с ИИ через OpenAI API.
- Анализирует текущий `index.html` в GitHub.
- Готовит предложение изменений.
- После отдельного подтверждения создаёт ветку и Pull Request.
- Не меняет основную ветку автоматически: владелец проверяет PR и сам нажимает Merge.

## Секреты Worker

В Cloudflare Worker → Settings → Variables and Secrets добавь именно как **Secret**:
- `OPENAI_API_KEY` — ключ OpenAI API.
- `GITHUB_TOKEN` — GitHub token с доступом Contents: Read and write и Pull requests: Read and write только к репозиторию `valody031-byte/snowfall`.
- `SUPABASE_ANON_KEY` — тот же публичный anon key, который уже используется сайтом.
- `PROPOSAL_SECRET` — случайная длинная строка (не менее 32 символов).

Переменная:
- `SUPABASE_URL` = `https://veymprtsfnrhbfkcuhcs.supabase.co`.

Не вставляй секреты в GitHub, HTML или сообщения чата.

## Развёртывание
1. Создай Worker с именем `snow-ai-server`.
2. Загрузи содержимое `src/index.js` как Worker code или подключи этот каталог через Wrangler.
3. Добавь переменные и Secrets из списка выше.
4. Deploy. Скопируй адрес Worker вида `https://snow-ai-server.<account>.workers.dev`.
5. В `index.html` замени `SNOW_AI_API_URL` на этот адрес и закоммить изменение.
6. В Supabase Auth → URL Configuration добавь `https://valody031-byte.github.io` в Site URL / Redirect URLs, если его там ещё нет.

## Права GitHub
Создай fine-grained personal access token с доступом только к репозиторию `valody031-byte/snowfall`:
- Contents: Read and write
- Pull requests: Read and write
- Metadata: Read-only

## Ограничения первой версии
Анализируется основной `index.html`. ИИ может предложить до пяти файлов с расширениями html/css/js/json. Любое изменение проходит через отдельный Pull Request. Перед слиянием обязательно проверь diff.
