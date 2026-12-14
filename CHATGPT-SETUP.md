# ChatGPT для SNOWATMOSFER

Интеграция использует OpenAI Responses API через Supabase Edge Function. Ключ OpenAI хранится только в секретах Supabase и никогда не попадает в браузер или GitHub.

## Что уже предусмотрено в коде

- Кнопка ChatGPT видна только аккаунту с `app_metadata.role = "owner"`.
- Сервер повторно проверяет JWT и роль владельца — скрыть кнопку в браузере недостаточно для доступа.
- История последних сообщений хранится локально в браузере владельца.
- OpenAI API key хранится в секрете Supabase.

## Однократная настройка

Нужны Supabase CLI и API-ключ OpenAI. Создай API-ключ в https://platform.openai.com/api-keys. Использование API оплачивается отдельно от подписки ChatGPT; проверь биллинг и лимиты проекта OpenAI.

Открой PowerShell в корне скачанного репозитория:

```powershell
supabase login
supabase link --project-ref veymprtsfnrhbfkcuhcs
$env:OPENAI_API_KEY = Read-Host "Вставь OpenAI API key"
supabase secrets set OPENAI_API_KEY="$env:OPENAI_API_KEY"
Remove-Item Env:OPENAI_API_KEY
supabase functions deploy snow-chatgpt --project-ref veymprtsfnrhbfkcuhcs
```

Вставляй ключ только в запрос PowerShell, не отправляй его в чат и не добавляй в GitHub. Если команда `supabase` не найдена, сначала установи Supabase CLI по официальной инструкции: https://supabase.com/docs/guides/cli.

После успешного deploy открой https://valody031-byte.github.io/snowfall/messenger.html, обнови страницу через Ctrl+F5 и войди аккаунтом владельца. В боковом меню появится «ChatGPT».

## Если не отвечает

- `Сервер ChatGPT ещё не настроен` — не добавлен секрет или функция не развёрнута.
- `Ключ OpenAI недействителен` — создай новый API key и обнови секрет.
- `Лимит или баланс исчерпан` — проверь API billing/usage в OpenAI Platform.
- `ChatGPT доступен только владельцу` — в Supabase Auth у аккаунта должно быть `app_metadata.role = owner`.
