# SNOW Helper server

Небольшой сервер для SNOW помощника. Это **не ИИ**: подсказки на сайте работают по готовым правилам, а сервер проверяет HTML и создаёт Pull Request с точечной заменой текста в GitHub.

## Возможности
- Проверка владельца через Supabase Auth.
- Статические проверки основного `index.html`.
- Точная замена выбранного фрагмента в файле GitHub.
- Подготовка подписанного предложения на 15 минут.
- Создание отдельной ветки и Pull Request только после нажатия «Подтвердить».
- Основная ветка не изменяется автоматически.

## Cloudflare Worker: секреты и переменные

Создай Worker с именем `snow-helper-server`. В Settings → Variables and Secrets добавь:

**Secrets**
- `GITHUB_TOKEN` — fine-grained GitHub token только для репозитория `valody031-byte/snowfall`, права Contents: Read and write, Pull requests: Read and write, Metadata: Read-only.
- `SUPABASE_ANON_KEY` — публичный anon key проекта Supabase (не service role key).
- `PROPOSAL_SECRET` — случайная длинная строка не короче 32 символов.

**Обычные переменные**
- `SUPABASE_URL` = `https://veymprtsfnrhbfkcuhcs.supabase.co`
- `GITHUB_REPO` = `valody031-byte/snowfall`

Вставь содержимое файла `src/index.js` в Worker и нажми Deploy. Скопируй адрес вида `https://snow-helper-server.<твой-аккаунт>.workers.dev`.

Затем в `index.html` замени значение `SNOW_HELPER_API_URL` на адрес Worker. Секреты нельзя помещать в HTML, GitHub или сообщения.

## Как помощник меняет файлы
1. Владелец входит на сайт.
2. Указывает путь к файлу, точный старый фрагмент и новый текст.
3. Сервер проверяет, что старый фрагмент найден ровно один раз.
4. Помощник показывает сводку.
5. Только после нажатия кнопки подтверждения создаётся ветка и Pull Request.
6. Владелец проверяет изменения на GitHub и сам решает, нажимать ли Merge.

Помощник не запускает сайт в настоящем браузере и не может обнаружить все возможные ошибки. Автоматический анализ — статическая проверка основного HTML.
