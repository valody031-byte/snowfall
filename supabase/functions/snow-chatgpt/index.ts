import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "https://valody031-byte.github.io",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Метод не поддерживается." }, 405);

  const authorization = req.headers.get("Authorization") || "";
  const token = authorization.startsWith("Bearer ") ? authorization.slice(7) : "";
  if (!token) return json({ error: "Войди в аккаунт владельца." }, 401);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const openaiKey = Deno.env.get("OPENAI_API_KEY");
  if (!supabaseUrl || !supabaseAnonKey || !openaiKey) {
    return json({ error: "Сервер ChatGPT ещё не настроен. Проверь секрет OPENAI_API_KEY." }, 503);
  }

  const supabase = createClient(supabaseUrl, supabaseAnonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data, error: authError } = await supabase.auth.getUser(token);
  if (authError || !data.user) return json({ error: "Сессия истекла. Перезайди в аккаунт." }, 401);
  if (data.user.app_metadata?.role !== "owner") {
    return json({ error: "ChatGPT доступен только владельцу сайта." }, 403);
  }

  let body: { messages?: Array<{ role?: string; content?: string }> };
  try {
    body = await req.json();
  } catch {
    return json({ error: "Некорректный запрос." }, 400);
  }

  if (!Array.isArray(body.messages) || body.messages.length < 1 || body.messages.length > 20) {
    return json({ error: "Отправь от 1 до 20 сообщений." }, 400);
  }

  const messages: Array<{ role: "user" | "assistant"; content: string }> = [];
  for (const item of body.messages) {
    if (!item || !["user", "assistant"].includes(String(item.role))) {
      return json({ error: "Некорректная история диалога." }, 400);
    }
    if (typeof item.content !== "string" || !item.content.trim() || item.content.length > 6000) {
      return json({ error: "Сообщение пустое или слишком длинное." }, 400);
    }
    messages.push({ role: item.role as "user" | "assistant", content: item.content });
  }
  if (messages[messages.length - 1].role !== "user") {
    return json({ error: "Последнее сообщение должно быть от пользователя." }, 400);
  }

  try {
    const response = await fetch("https://api.openai.com/v1/responses", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${openaiKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        model: "gpt-6.2-sol",
        instructions: "Ты ChatGPT — встроенный помощник сайта SNOWATMOSFER. Отвечай естественно, полезно и по-русски, если пользователь не просит другой язык. Учитывай историю диалога. Если не знаешь ответ — честно скажи об этом. Не утверждай, что можешь управлять сайтом или выполнять действия, если это не было реально сделано.",
        input: messages,
        max_output_tokens: 1400,
      }),
    });

    const result = await response.json();
    if (!response.ok) {
      console.error("OpenAI API error:", response.status, result);
      const message = response.status === 401
        ? "Ключ OpenAI недействителен."
        : response.status === 429
        ? "Лимит или баланс OpenAI API исчерпан. Проверь биллинг и лимиты."
        : "OpenAI временно не смог обработать запрос. Попробуй ещё раз.";
      return json({ error: message }, 502);
    }

    const reply = (result.output || [])
      .filter((item: any) => item.type === "message")
      .flatMap((item: any) => item.content || [])
      .filter((part: any) => part.type === "output_text" && typeof part.text === "string")
      .map((part: any) => part.text)
      .join("\n")
      .trim();

    if (!reply) return json({ error: "Модель не вернула текст. Попробуй переформулировать запрос." }, 502);
    return json({ reply });
  } catch (error) {
    console.error("ChatGPT function failed:", error);
    return json({ error: "Не удалось связаться с OpenAI. Проверь интернет и попробуй снова." }, 502);
  }
});
