# SNOWATMOSFER: отдельная система WebRTC-звонков

Сервер принимает WebSocket-сигналы, проверяет Supabase-сессию и право звонка между принятыми друзьями, выдаёт короткоживущие TURN-учётные данные coturn. Service role key и TURN secret находятся только на VPS.

## Что понадобится

- VPS с Ubuntu 22.04/24.04, публичным IPv4 и root-доступом.
- Поддомен calls.example.com с A-записью на IP VPS.
- Порты TCP 80/443, UDP/TCP 3478, TCP/UDP 5349 и UDP 49160-49200.
- Docker Engine + Compose plugin.

## 1. Установить Docker

На Ubuntu:
```bash
sudo apt update
sudo apt install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

## 2. DNS и сертификат

Создай DNS A-запись calls.example.com -> публичный IPv4 VPS. Сначала выпусти сертификат Let's Encrypt (порты 80/443 на время выпуска должны быть свободны):
```bash
sudo apt install -y certbot
sudo certbot certonly --standalone -d calls.example.com
```
Перед запуском замени `calls.example.com` в `call-server/Caddyfile` на свой поддомен. Скопируй сертификат в каталог проекта:
```bash
mkdir -p certs
sudo cp /etc/letsencrypt/live/calls.example.com/fullchain.pem certs/
sudo cp /etc/letsencrypt/live/calls.example.com/privkey.pem certs/
sudo chown -R "$USER":"$USER" certs
chmod 600 certs/privkey.pem
```
Caddy в compose использует эти сертификаты для WSS; coturn — для TURN/TLS. При продлении повторяй копирование и перезапускай сервисы.

## 3. Настроить сервер

Скопируй папку call-server на VPS, перейди в неё и создай .env:
```bash
cp .env.example .env
nano .env
```
Заполни:
- SUPABASE_URL — URL проекта Supabase.
- SUPABASE_ANON_KEY — anon/public key проекта.
- SUPABASE_SERVICE_ROLE_KEY — service_role key из Supabase Project Settings → API. Только в .env на VPS; никогда не добавляй в HTML или GitHub.
- TURN_SECRET — длинная случайная строка. Один и тот же секрет используется Node и coturn.
- TURN_REALM и TURN_TLS_HOST — calls.example.com.
- TURN_PUBLIC_IP — публичный IPv4 VPS.
- ALLOWED_ORIGINS — https://valody031-byte.github.io.

Сгенерировать секрет: `openssl rand -hex 32`. Важно: в docker-compose.yml Compose подставляет TURN_SECRET/TURN_REALM/TURN_PUBLIC_IP из локального файла .env; env_file также передаёт их контейнерам.

## 4. Firewall

Открой порты на сервере и в панели VPS-провайдера:
```bash
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw allow 3478/udp
sudo ufw allow 3478/tcp
sudo ufw allow 5349/tcp
sudo ufw allow 5349/udp
sudo ufw allow 49160:49200/udp
```

## 5. Запуск

```bash
docker compose up -d --build
docker compose logs -f
```
Проверь: `curl https://calls.example.com/health` должен вернуть JSON с `ok:true`.

## 6. Подключить сайт

В messenger.html в блоке звонков замени адреса:
```js
const CALL_SERVER_HTTP = 'https://calls.example.com';
const CALL_SERVER_WS = 'wss://calls.example.com/ws';
```
на свой поддомен, если используешь другое имя. Тот же домен должен стоять в Caddyfile, TURN_REALM и TURN_TLS_HOST в `.env`. После этого закоммить messenger.html и дождись GitHub Pages.

## Важно

- Сервер не хранит аудио/видео. Медиа идёт напрямую между браузерами или через TURN relay.
- Если UDP заблокирован, TURN/TLS через TCP 5349 может помочь, но будет медленнее.
- Быстрые 1-3 секунды нельзя обещать для любой сети; TURN устраняет многие NAT-проблемы, но не сетевые ограничения.
- Не публикуй .env, service_role key или TURN_SECRET.
