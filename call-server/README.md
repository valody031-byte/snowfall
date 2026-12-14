# SNOWATMOSFER: отдельная система WebRTC-звонков

Этот сервер нужен отдельно от GitHub Pages. Он принимает WebSocket-сигналы, проверяет Supabase-сессию и право звонка между принятыми друзьями, выдаёт короткоживущие TURN-учётные данные coturn. Ключ service role и TURN secret находятся только на VPS.

## Что понадобится

- VPS с Ubuntu 22.04/24.04, публичным IPv4 и root-доступом.
- Домен или поддомен, например calls.example.com, указывающий A-записью на IP VPS.
- Открытые порты TCP 80/443, UDP/TCP 3478, TCP/UDP 5349 и UDP 49160-49200.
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

Создай DNS A-запись calls.example.com -> публичный IPv4 VPS. На сервере:
```bash
sudo apt install -y certbot
sudo certbot certonly --standalone -d calls.example.com
```
Скопируй сертификат в каталог проекта:
```bash
mkdir -p certs
sudo cp /etc/letsencrypt/live/calls.example.com/fullchain.pem certs/
sudo cp /etc/letsencrypt/live/calls.example.com/privkey.pem certs/
sudo chown -R "$USER":"$USER" certs
chmod 600 certs/privkey.pem
```
При продлении сертификата повторяй копирование и перезапускай coturn.

## 3. Настроить сервер

Скопируй эту папку на VPS, перейди в неё и создай .env:
```bash
cp .env.example .env
nano .env
```
Заполни:
- SUPABASE_URL — URL проекта Supabase.
- SUPABASE_ANON_KEY — anon/public key проекта.
- SUPABASE_SERVICE_ROLE_KEY — service_role key из Supabase Project Settings → API. Только в .env на VPS; никогда не добавляй в HTML или GitHub Pages.
- TURN_SECRET — длинная случайная строка. Один и тот же секрет используется Node и coturn.
- TURN_REALM и TURN_TLS_HOST — calls.example.com.
- TURN_PUBLIC_IP — публичный IPv4 VPS.
- ALLOWED_ORIGINS — https://valody031-byte.github.io.

Сгенерировать секрет можно: `openssl rand -hex 32`.

## 4. TLS для WebSocket и coturn

Caddy должен слушать 80/443 и автоматически выдавать HTTPS для WebSocket. Установи Caddy на VPS или добавь его в отдельный reverse proxy. Пример конфигурации в Caddyfile: calls.example.com reverse_proxy call-server:3000. Если Caddy запускается на хосте, проксируй на 127.0.0.1:3000; в compose выше сервис доступен как call-server:3000 только внутри docker-сети.

coturn использует сертификаты из ./certs. Если firewall включён:
```bash
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw allow 3478/udp
sudo ufw allow 3478/tcp
sudo ufw allow 5349/tcp
sudo ufw allow 5349/udp
sudo ufw allow 49160:49200/udp
```
Также открой те же порты в firewall панели VPS-провайдера.

## 5. Запуск

```bash
docker compose up -d --build
docker compose logs -f
```
Проверь: `curl https://calls.example.com/health` должен вернуть JSON с ok:true.

## 6. Подключить сайт

В messenger.html в блоке звонков замени:
```js
const CALL_SERVER_HTTP = 'https://calls.example.com';
const CALL_SERVER_WS = 'wss://calls.example.com/ws';
```
на свой адрес, если используешь другое имя. После этого закоммить messenger.html и дождись GitHub Pages.

## Важно

- Серверная часть не хранит аудио/видео. Медиа идёт напрямую между браузерами или через TURN relay.
- Если обе сети блокируют UDP, TURN/TLS через TCP 5349 может помочь, но иногда будет медленнее.
- Быстрые 1-3 секунды нельзя обещать для любой сети; TURN устраняет многие NAT-проблемы, но не задержки и ограничения провайдера.
- При изменении пароля Supabase или отключении аккаунта существующая сессия может стать недействительной.
- Не публикуй .env, service_role key или TURN_SECRET.
