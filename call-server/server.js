import http from 'node:http';
import crypto from 'node:crypto';
import { URL } from 'node:url';
import { createClient } from '@supabase/supabase-js';
import { WebSocketServer, WebSocket } from 'ws';

const {
  SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY,
  TURN_SECRET, TURN_REALM, TURN_PUBLIC_IP, TURN_TLS_HOST,
  ALLOWED_ORIGINS = 'https://valody031-byte.github.io', PORT = '3000'
} = process.env;

for (const [name, value] of Object.entries({
  SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY,
  TURN_SECRET, TURN_REALM, TURN_PUBLIC_IP
})) {
  if (!value) throw new Error('Missing required environment variable: ' + name);
}

const admin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
  auth: { persistSession: false, autoRefreshToken: false }
});
const origins = new Set(ALLOWED_ORIGINS.split(',').map(x => x.trim()).filter(Boolean));
const clients = new Map(); // user id -> authenticated WebSocket
const calls = new Map();   // call id -> { a, b, createdAt }
const pendingAuth = new WeakMap();

function json(res, status, body) {
  res.writeHead(status, {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
    'access-control-allow-origin': '*'
  });
  res.end(JSON.stringify(body));
}
function makeTurnCredentials(userId) {
  // coturn REST API: username is an expiry timestamp + user id.
  const expiry = Math.floor(Date.now() / 1000) + 60 * 60;
  const username = `${expiry}:${userId}`;
  const credential = crypto.createHmac('sha1', TURN_SECRET).update(username).digest('base64');
  const host = TURN_TLS_HOST || TURN_REALM;
  return [
    { urls: [`stun:${host}:3478`, `stun:${host}:3478?transport=udp`] },
    { urls: [`turn:${host}:3478?transport=udp`, `turn:${host}:3478?transport=tcp`], username, credential },
    { urls: [`turns:${host}:5349?transport=tcp`], username, credential }
  ];
}
async function authenticate(token) {
  const { data, error } = await admin.auth.getUser(token);
  if (error || !data?.user) throw new Error('AUTH_INVALID');
  return data.user;
}
async function isAllowedPair(fromId, toId) {
  if (!fromId || !toId || fromId === toId) return false;
  const [friend, block] = await Promise.all([
    admin.from('community_friend_requests').select('id').eq('status', 'accepted')
      .or(`and(requester_id.eq.${fromId},addressee_id.eq.${toId}),and(requester_id.eq.${toId},addressee_id.eq.${fromId})`).limit(1),
    admin.from('community_user_blocks').select('blocker_id')
      .or(`and(blocker_id.eq.${fromId},blocked_id.eq.${toId}),and(blocker_id.eq.${toId},blocked_id.eq.${fromId})`).limit(1)
  ]);
  if (friend.error) throw friend.error;
  if (block.error) throw block.error;
  return !!friend.data?.length && !block.data?.length;
}
function send(ws, data) {
  if (ws?.readyState === WebSocket.OPEN) ws.send(JSON.stringify(data));
}
function relay(ws, type, body) {
  const { userId } = ws;
  const callId = String(body.call_id || '');
  const room = calls.get(callId);
  if (!room || (room.a !== userId && room.b !== userId)) throw new Error('CALL_NOT_FOUND');
  const peerId = room.a === userId ? room.b : room.a;
  const peer = clients.get(peerId);
  if (peer?.readyState === WebSocket.OPEN) {
    send(peer, { type: 'signal', from_user: userId, to_user: peerId, call_id: callId, kind: type, payload: body.payload || {} });
  }
}
async function handleMessage(ws, raw) {
  let msg;
  try { msg = JSON.parse(raw.toString()); } catch { return; }
  if (!ws.userId) {
    if (msg.type !== 'auth' || typeof msg.token !== 'string') {
      send(ws, { type: 'error', code: 'AUTH_REQUIRED', message: 'Сначала нужна авторизация.' });
      ws.close(4401, 'Authentication required'); return;
    }
    try {
      const user = await authenticate(msg.token);
      ws.userId = user.id;
      const previous = clients.get(user.id);
      if (previous && previous !== ws) previous.close(4001, 'Replaced by a newer session');
      clients.set(user.id, ws);
      send(ws, { type: 'auth:ok', user_id: user.id });
    } catch {
      send(ws, { type: 'error', code: 'AUTH_INVALID', message: 'Сессия истекла. Войди снова.' });
      ws.close(4401, 'Invalid token');
    }
    return;
  }
  if (msg.type === 'ping') { send(ws, { type: 'pong', at: Date.now() }); return; }
  if (msg.type === 'call:start' || msg.type === 'call:resume') {
    const peerId = String(msg.to_user || '');
    const callId = String(msg.call_id || '');
    if (!/^[0-9a-f-]{36}$/i.test(callId) || !(await isAllowedPair(ws.userId, peerId))) {
      send(ws, { type: 'error', code: 'NOT_ALLOWED', message: 'Звонки доступны только взаимным друзьям.' }); return;
    }
    if (msg.type === 'call:start' && clients.get(peerId)?.readyState !== WebSocket.OPEN) {
      send(ws, { type: 'error', code: 'PEER_OFFLINE', message: 'Собеседник сейчас не в сети.' }); return;
    }
    const existing = calls.get(callId);
    if (existing && !((existing.a === ws.userId && existing.b === peerId) || (existing.b === ws.userId && existing.a === peerId))) {
      send(ws, { type: 'error', code: 'CALL_CONFLICT', message: 'Идентификатор звонка уже занят.' }); return;
    }
    calls.set(callId, existing || { a: ws.userId, b: peerId, createdAt: Date.now() });
    send(ws, { type: 'call:ready', call_id: callId });
    const peer = clients.get(peerId);
    if (peer?.readyState === WebSocket.OPEN) send(peer, { type: 'peer:reconnected', call_id: callId, user_id: ws.userId });
    return;
  }
  if (msg.type === 'call:offer' || msg.type === 'call:answer' || msg.type === 'call:ice' ||
      msg.type === 'call:reject' || msg.type === 'call:busy' || msg.type === 'call:hangup' || msg.type === 'call:restart') {
    const kind = msg.type.slice(5);
    relay(ws, kind, msg);
    if (kind === 'hangup' || kind === 'reject') calls.delete(String(msg.call_id));
    return;
  }
  if (msg.type === 'call:close') {
    const id = String(msg.call_id || '');
    const room = calls.get(id);
    if (room && [room.a, room.b].includes(ws.userId)) calls.delete(id);
  }
}
const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://localhost');
  if (req.method === 'GET' && url.pathname === '/health') return json(res, 200, { ok: true, service: 'snowatmosfer-call-server' });
  if (req.method === 'OPTIONS' && url.pathname === '/ice-servers') {
    res.writeHead(204, { 'access-control-allow-origin': '*', 'access-control-allow-methods': 'GET,OPTIONS', 'access-control-allow-headers': 'authorization' }); return res.end();
  }
  if (req.method === 'GET' && url.pathname === '/ice-servers') {
    try {
      const token = (req.headers.authorization || '').replace(/^Bearer\s+/i, '');
      if (!token) return json(res, 401, { error: 'AUTH_REQUIRED' });
      const user = await authenticate(token);
      return json(res, 200, { iceServers: makeTurnCredentials(user.id), expiresIn: 3600 });
    } catch (e) { return json(res, 401, { error: e.message || 'AUTH_INVALID' }); }
  }
  return json(res, 404, { error: 'NOT_FOUND' });
});
const wss = new WebSocketServer({ noServer: true, maxPayload: 256 * 1024 });
server.on('upgrade', (req, socket, head) => {
  const origin = req.headers.origin;
  if (!origins.has(origin) || new URL(req.url, 'http://localhost').pathname !== '/ws') {
    socket.write('HTTP/1.1 403 Forbidden\r\n\r\n'); socket.destroy(); return;
  }
  wss.handleUpgrade(req, socket, head, ws => wss.emit('connection', ws, req));
});
wss.on('connection', ws => {
  ws.isAlive = true;
  ws.on('pong', () => { ws.isAlive = true; });
  ws.on('message', raw => handleMessage(ws, raw).catch(err => {
    console.error('Signaling error:', err);
    send(ws, { type: 'error', code: 'SIGNALING_ERROR', message: 'Не удалось обработать сигнал звонка.' });
  }));
  ws.on('close', () => {
    if (ws.userId && clients.get(ws.userId) === ws) {
      clients.delete(ws.userId);
      for (const [id, room] of calls) {
        if (room.a === ws.userId || room.b === ws.userId) {
          const peerId = room.a === ws.userId ? room.b : room.a;
          send(clients.get(peerId), { type: 'peer:disconnected', call_id: id, user_id: ws.userId });
        }
      }
    }
  });
  ws.on('error', err => console.warn('WebSocket client error:', err.message));
});
const heartbeat = setInterval(() => {
  for (const ws of wss.clients) {
    if (!ws.isAlive) { ws.terminate(); continue; }
    ws.isAlive = false; ws.ping();
  }
}, 25000);
server.listen(Number(PORT), '0.0.0.0', () => console.log(`Call signaling server listening on :${PORT}`));
process.on('SIGTERM', () => { clearInterval(heartbeat); server.close(() => process.exit(0)); });
