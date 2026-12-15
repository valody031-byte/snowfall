const corsHeaders = {
  "Access-Control-Allow-Origin": "https://valody031-byte.github.io",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization",
  "Access-Control-Max-Age": "86400"
};

const json = (data, status = 200) => new Response(JSON.stringify(data), {
  status, headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8" }
});

function safePath(path) {
  if (typeof path !== "string" || path.length > 180 || path.startsWith("/") || path.includes("\\\\")) return false;
  const parts = path.split("/");
  if (parts.some(part => !part || part === "." || part === ".." || !/^[A-Za-z0-9_.-]+$/.test(part))) return false;
  if (parts.includes(".github") || parts.includes("node_modules")) return false;
  if (parts[parts.length - 1] === "wrangler.toml") return false;
  return [".html", ".css", ".js", ".json"].some(ext => path.endsWith(ext));
}

async function requireOwner(request, env) {
  const auth = request.headers.get("Authorization") || "";
  if (!auth.startsWith("Bearer ")) throw new Error("Войди в аккаунт владельца SNOWATMOSFER.");
  const response = await fetch(env.SUPABASE_URL + "/auth/v1/user", {
    headers: { apikey: env.SUPABASE_ANON_KEY, Authorization: auth }
  });
  if (!response.ok) throw new Error("Сессия истекла. Войди в аккаунт заново.");
  const user = await response.json();
  if (!user?.id || user.app_metadata?.role !== "owner") {
    throw new Error("SNOW AI доступен только владельцу сайта.");
  }
  return user;
}

async function ai(env, messages, jsonMode = false) {
  const response = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    headers: { Authorization: "Bearer " + env.OPENAI_API_KEY, "Content-Type": "application/json" },
    body: JSON.stringify({
      model: env.OPENAI_MODEL || "gpt-4.1-mini",
      messages,
      temperature: 0.2,
      ...(jsonMode ? { response_format: { type: "json_object" } } : {})
    })
  });
  const data = await response.json();
  if (!response.ok) throw new Error(data.error?.message || "Ошибка подключения к ИИ.");
  return data.choices?.[0]?.message?.content || "";
}

async function github(env, path, options = {}) {
  const response = await fetch("https://api.github.com" + path, {
    ...options,
    headers: {
      Accept: "application/vnd.github+json",
      Authorization: "Bearer " + env.GITHUB_TOKEN,
      "X-GitHub-Api-Version": "2022-11-28",
      "Content-Type": "application/json",
      ...(options.headers || {})
    }
  });
  const data = await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(data.message || "GitHub API вернул ошибку.");
  return data;
}

function b64url(bytes) {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).split("+").join("-").split("/").join("_").replace(/=+$/g, "");
}
function unb64url(value) {
  const base = value.replace(/-/g, "+").replace(/_/g, "/");
  const binary = atob(base + "=".repeat((4 - base.length % 4) % 4));
  return Uint8Array.from(binary, c => c.charCodeAt(0));
}
async function sign(value, secret) {
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  return b64url(new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(value))));
}
async function makeProposal(changes, secret) {
  const payload = b64url(new TextEncoder().encode(JSON.stringify({ exp: Date.now() + 15 * 60 * 1000, changes })));
  return payload + "." + await sign(payload, secret);
}
async function readProposal(token, secret) {
  const [payload, signature] = String(token || "").split(".");
  if (!payload || !signature || await sign(payload, secret) !== signature) throw new Error("Предложение недействительно. Запусти анализ заново.");
  const data = JSON.parse(new TextDecoder().decode(unb64url(payload)));
  if (data.exp < Date.now()) throw new Error("Время подтверждения истекло. Запусти анализ заново.");
  if (!Array.isArray(data.changes) || !data.changes.length || data.changes.length > 5) throw new Error("Некорректный список изменений.");
  for (const item of data.changes) {
    if (!safePath(item.path) || typeof item.content !== "string" || item.content.length > 250000) throw new Error("Недопустимый файл или слишком большой размер.");
  }
  return data.changes;
}

async function readSite(env) {
  const repo = env.GITHUB_REPO || "valody031-byte/snowfall";
  const meta = await github(env, "/repos/" + repo);
  const branch = meta.default_branch || "main";
  const file = await github(env, "/repos/" + repo + "/contents/index.html?ref=" + encodeURIComponent(branch));
  const html = new TextDecoder().decode(Uint8Array.from(atob(file.content.replace(/\\n/g, "")), c => c.charCodeAt(0)));
  return { repo, branch, html: html.slice(0, 85000) };
}

async function createPullRequest(env, changes) {
  const repo = env.GITHUB_REPO || "valody031-byte/snowfall";
  const meta = await github(env, "/repos/" + repo);
  const base = meta.default_branch || "main";
  const ref = await github(env, "/repos/" + repo + "/git/ref/heads/" + base);
  const baseSha = ref.object.sha;
  const branch = "snow-ai/fix-" + Date.now();
  await github(env, "/repos/" + repo + "/git/refs", {
    method: "POST", body: JSON.stringify({ ref: "refs/heads/" + branch, sha: baseSha })
  });

  for (const item of changes) {
    let sha;
    try {
      const existing = await github(env, "/repos/" + repo + "/contents/" + item.path.split("/").map(encodeURIComponent).join("/") + "?ref=" + encodeURIComponent(base));
      sha = existing.sha;
    } catch (error) {
      if (!String(error.message).includes("Not Found")) throw error;
    }
    const content = btoa(unescape(encodeURIComponent(item.content)));
    await github(env, "/repos/" + repo + "/contents/" + item.path.split("/").map(encodeURIComponent).join("/"), {
      method: "PUT",
      body: JSON.stringify({
        message: "SNOW AI: update " + item.path,
        content,
        branch,
        ...(sha ? { sha } : {})
      })
    });
  }

  const pr = await github(env, "/repos/" + repo + "/pulls", {
    method: "POST",
    body: JSON.stringify({
      title: "SNOW AI: предложенные исправления сайта",
      head: branch,
      base,
      body: "Изменения подготовлены SNOW AI и отправлены отдельной веткой. Проверьте diff и тесты перед слиянием.\n\nФайлы:\n" + changes.map(x => "- " + x.path).join("\n")
    })
  });
  return { url: pr.html_url, number: pr.number, branch };
}

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders });
    if (request.method !== "POST") return json({ error: "Используй POST." }, 405);
    const origin = request.headers.get("Origin");
    if (origin && origin !== "https://valody031-byte.github.io") return json({ error: "Origin запрещён." }, 403);
    try {
      await requireOwner(request, env);
      const body = await request.json();
      const route = new URL(request.url).pathname;
      if (route === "/chat") {
        const message = String(body.message || "").slice(0, 6000);
        if (!message.trim()) return json({ error: "Напиши сообщение." }, 400);
        const answer = await ai(env, [
          { role: "system", content: "Ты SNOW AI — русскоязычный помощник-разработчик проекта SNOWATMOSFER. Отвечай понятно, помогай разбирать ошибки HTML/CSS/JavaScript и не утверждай, что изменил файлы без создания pull request." },
          { role: "user", content: message }
        ]);
        return json({ reply: answer });
      }
      if (route === "/analyze" || route === "/propose") {
        const message = String(body.message || (route === "/analyze" ? "Проведи проверку сайта: найди вероятные ошибки, проблемы мобильной версии, авторизации и производительности." : "Исправь найденные ошибки сайта."));
        const site = await readSite(env);
        const system = route === "/analyze"
          ? "Ты старший веб-разработчик. Проанализируй предоставленный index.html проекта SNOWATMOSFER. Найди конкретные вероятные баги, проблемы мобильной адаптации, JS, авторизации, производительности и безопасности. Не выдумывай ошибки. Дай приоритеты и проверяемые рекомендации. Не предлагай раскрывать секреты."
          : "Ты старший веб-разработчик проекта SNOWATMOSFER. Верни строго JSON вида {\\"reply\\":\\"краткое описание и причины\\",\\"changes\\":[{\\"path\\":\\"index.html\\",\\"content\\":\\"ПОЛНОЕ новое содержимое файла\\",\\"reason\\":\\"почему\\\"}]}. Меняй только необходимые файлы. Не включай секреты, токены и ключи. Максимум 5 файлов. Путь каждого файла должен быть относительным. Если правки не нужны, верни пустой changes.";
        const result = await ai(env, [
          { role: "system", content: system },
          { role: "user", content: "Запрос владельца: " + message + "\\n\\nФайл index.html (" + site.html.length + " символов):\\n" + site.html }
        ], route === "/propose");
        if (route === "/analyze") return json({ reply: result });
        let parsed;
        try { parsed = JSON.parse(result); } catch { throw new Error("ИИ вернул некорректный формат. Попробуй ещё раз."); }
        const changes = (parsed.changes || []).filter(x => safePath(x.path) && typeof x.content === "string" && x.content.length <= 250000);
        if (changes.length > 5) throw new Error("ИИ предложил слишком много файлов. Раздели задачу на несколько запросов.");
        if (!changes.length) return json({ reply: parsed.reply || "Изменения не требуются.", changes: [], proposal: null });
        const proposal = await makeProposal(changes, env.PROPOSAL_SECRET);
        return json({ reply: parsed.reply || "Подготовил изменения.", changes: changes.map(x => ({ path: x.path, reason: x.reason || "" })), proposal });
      }
      if (route === "/apply") {
        const changes = await readProposal(body.proposal, env.PROPOSAL_SECRET);
        const pullRequest = await createPullRequest(env, changes);
        return json({ reply: "Готово! Создал отдельную ветку и Pull Request. Основной сайт пока не изменён — проверь изменения и сам нажми Merge на GitHub.", pullRequest });
      }
      return json({ error: "Неизвестный endpoint." }, 404);
    } catch (error) {
      return json({ error: error.message || "Внутренняя ошибка SNOW AI." }, 400);
    }
  }
};
