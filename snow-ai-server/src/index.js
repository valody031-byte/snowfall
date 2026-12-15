// SNOW Helper backend — deterministic checks and confirmed GitHub pull requests.
const ALLOWED_ORIGIN="https://valody031-byte.github.io";
const corsHeaders={"Access-Control-Allow-Origin":ALLOWED_ORIGIN,"Access-Control-Allow-Methods":"POST, OPTIONS","Access-Control-Allow-Headers":"Content-Type, Authorization","Access-Control-Max-Age":"86400"};
const json=(data,status=200)=>new Response(JSON.stringify(data),{status,headers:{...corsHeaders,"Content-Type":"application/json; charset=utf-8"}});
function safePath(path){
 if(typeof path!=="string"||path.length>180||path.startsWith("/")||path.includes(String.fromCharCode(92)))return false;
 const parts=path.split("/");
 if(parts.some(p=>!p||p==="."||p===".."||! /^[A-Za-z0-9_.-]+$/.test(p)))return false;
 if(parts.includes(".github")||parts.includes("node_modules")||path==="wrangler.toml")return false;
 return [".html",".css",".js",".json",".md"].some(ext=>path.endsWith(ext));
}
async function requireOwner(request,env){
 const auth=request.headers.get("Authorization")||"";
 if(!auth.startsWith("Bearer "))throw new Error("Сначала войди в аккаунт владельца сайта.");
 const response=await fetch(env.SUPABASE_URL+"/auth/v1/user",{headers:{apikey:env.SUPABASE_ANON_KEY,Authorization:auth}});
 if(!response.ok)throw new Error("Сессия истекла. Войди заново.");
 const user=await response.json();
 if(!user?.id||user.app_metadata?.role!=="owner")throw new Error("Эта функция доступна только владельцу сайта.");
 return user;
}
async function github(env,path,options={}){
 const response=await fetch("https://api.github.com"+path,{...options,headers:{Accept:"application/vnd.github+json",Authorization:"Bearer "+env.GITHUB_TOKEN,"X-GitHub-Api-Version":"2022-11-28","Content-Type":"application/json",...(options.headers||{})}});
 const data=await response.json().catch(()=>({}));
 if(!response.ok)throw new Error(data.message||"Не удалось обратиться к GitHub.");
 return data;
}
function decodeFile(content){const binary=atob(content.replace(/\s/g,""));return new TextDecoder().decode(Uint8Array.from(binary,c=>c.charCodeAt(0)));}
function encodeFile(content){const bytes=new TextEncoder().encode(content);let binary="";for(const b of bytes)binary+=String.fromCharCode(b);return btoa(binary);}
function b64url(bytes){let s="";for(const b of bytes)s+=String.fromCharCode(b);return btoa(s).replace(/\+/g,"-").replace(/\//g,"_").replace(/=+$/g,"");}
function unb64url(value){const base=value.replace(/-/g,"+").replace(/_/g,"/");const s=atob(base+"=".repeat((4-base.length%4)%4));return Uint8Array.from(s,c=>c.charCodeAt(0));}
async function sign(value,secret){const key=await crypto.subtle.importKey("raw",new TextEncoder().encode(secret),{name:"HMAC",hash:"SHA-256"},false,["sign"]);return b64url(new Uint8Array(await crypto.subtle.sign("HMAC",key,new TextEncoder().encode(value))));}
async function makeProposal(change,secret){const payload=b64url(new TextEncoder().encode(JSON.stringify({exp:Date.now()+15*60*1000,change})));return payload+"."+await sign(payload,secret);}
async function readProposal(token,secret){
 const [payload,signature]=String(token||"").split(".");
 if(!payload||!signature||await sign(payload,secret)!==signature)throw new Error("Предложение недействительно. Подготовь его заново.");
 const data=JSON.parse(new TextDecoder().decode(unb64url(payload)));
 if(data.exp<Date.now())throw new Error("Время подтверждения истекло. Подготовь изменение заново.");
 const c=data.change;
 if(!c||!safePath(c.path)||typeof c.content!=="string"||c.content.length>250000)throw new Error("Недопустимое изменение.");
 return c;
}
async function getRepoFile(env,path,branch){
 const repo=env.GITHUB_REPO||"valody031-byte/snowfall";
 const file=await github(env,"/repos/"+repo+"/contents/"+path.split("/").map(encodeURIComponent).join("/")+"?ref="+encodeURIComponent(branch));
 return {sha:file.sha,content:decodeFile(file.content)};
}
async function analyze(env){
 const repo=env.GITHUB_REPO||"valody031-byte/snowfall";
 const meta=await github(env,"/repos/"+repo);
 const branch=meta.default_branch||"main";
 const {content}=await getRepoFile(env,"index.html",branch);
 const checks=[];
 const add=(ok,good,bad)=>checks.push(ok?"✓ "+good:"⚠ "+bad);
 add(/<meta[^>]+name=["']viewport["'][^>]+content=/i.test(content),"Мобильный viewport найден.","Не найден meta viewport — мобильная версия может отображаться неправильно.");
 add(/<title>[^<]+<\/title>/i.test(content),"Заголовок страницы найден.","Проверь заголовок страницы <title>.");
 add(/id=["']assistantPanel["']/.test(content),"Блок SNOW помощника присутствует.","Блок SNOW помощника не найден.");
 const ids=[...content.matchAll(/\bid=["']([^"']+)["']/g)].map(m=>m[1]);
 const duplicates=ids.filter((id,i)=>ids.indexOf(id)!==i);
 add(!duplicates.length,"Повторяющихся HTML id не обнаружено.","Повторяются HTML id: "+[...new Set(duplicates)].slice(0,8).join(", "));
 add(!/YOUR-WORKER\.workers\.dev/.test(content),"Адрес backend указан или не используется.","Адрес Worker не настроен — серверные проверки и GitHub PR пока недоступны.");
 add(!/console\.(?:error|warn)\(/.test(content),"В исходнике нет явных console.error/console.warn.","В коде есть console.error или console.warn — проверь, не скрывают ли они проблему.");
 return {reply:"Автоматическая проверка репозитория "+repo+" ("+branch+"):\n\n"+checks.join("\n")+"\n\nЭто статические проверки HTML, а не полноценный запуск сайта в браузере."};
}
async function createPullRequest(env,change){
 const repo=env.GITHUB_REPO||"valody031-byte/snowfall";
 const meta=await github(env,"/repos/"+repo);
 const base=meta.default_branch||"main";
 const ref=await github(env,"/repos/"+repo+"/git/ref/heads/"+base);
 const branch="snow-helper/fix-"+Date.now();
 await github(env,"/repos/"+repo+"/git/refs",{method:"POST",body:JSON.stringify({ref:"refs/heads/"+branch,sha:ref.object.sha})});
 const existing=await getRepoFile(env,change.path,base);
 await github(env,"/repos/"+repo+"/contents/"+change.path.split("/").map(encodeURIComponent).join("/"),{method:"PUT",body:JSON.stringify({message:"SNOW helper: update "+change.path,content:encodeFile(change.content),branch,sha:existing.sha})});
 const pr=await github(env,"/repos/"+repo+"/pulls",{method:"POST",body:JSON.stringify({title:"SNOW помощник: изменение "+change.path,head:branch,base,body:"Изменение подготовлено SNOW помощником после подтверждения владельца.\n\nФайл: "+change.path+"\n\nПроверьте diff перед объединением."})});
 return {url:pr.html_url,number:pr.number,branch};
}
export default{
 async fetch(request,env){
  if(request.method==="OPTIONS")return new Response(null,{status:204,headers:corsHeaders});
  if(request.method!=="POST")return json({error:"Используй POST."},405);
  const origin=request.headers.get("Origin");if(origin&&origin!==ALLOWED_ORIGIN)return json({error:"Origin запрещён."},403);
  try{
   await requireOwner(request,env);
   const body=await request.json();
   const route=new URL(request.url).pathname;
   if(route==="/analyze")return json(await analyze(env));
   if(route==="/propose"){
    const path=String(body.path||"").trim(),find=String(body.find||""),replace=String(body.replace??"");
    if(!safePath(path))return json({error:"Разрешены только файлы HTML, CSS, JS, JSON или MD в репозитории."},400);
    if(!find||find.length>100000||replace.length>100000)return json({error:"Укажи точный фрагмент для поиска и замену (до 100 000 символов)."},400);
    if(/(?:api[_-]?key|access[_-]?token|secret|password)\s*[:=]/i.test(find+"\n"+replace))return json({error:"Похоже, в тексте есть секретные данные. Удали их перед продолжением."},400);
    const repo=env.GITHUB_REPO||"valody031-byte/snowfall";const meta=await github(env,"/repos/"+repo);const branch=meta.default_branch||"main";
    const file=await getRepoFile(env,path,branch);const first=file.content.indexOf(find);
    if(first<0)return json({error:"Такой фрагмент не найден в файле. Скопируй его из GitHub без изменений."},404);
    if(file.content.indexOf(find,first+find.length)>=0)return json({error:"Фрагмент встречается несколько раз. Сделай запрос точнее, чтобы не изменить не то место."},400);
    const content=file.content.slice(0,first)+replace+file.content.slice(first+find.length);
    if(content===file.content)return json({reply:"Текст совпадает — изменений нет.",proposal:null});
    const proposal=await makeProposal({path,content},env.PROPOSAL_SECRET);
    return json({reply:"Нашёл точное совпадение. Изменение подготовлено, но пока ничего не отправлено в GitHub.",summary:"Файл: "+path+"\nНайденный фрагмент встречается один раз.\nРазмер нового файла: "+content.length+" символов.",proposal});
   }
   if(route==="/apply"){
    const change=await readProposal(body.proposal,env.PROPOSAL_SECRET);
    const pullRequest=await createPullRequest(env,change);
    return json({reply:"Готово! Создан отдельный Pull Request. Основной сайт не изменён — проверь изменения и сам реши, объединять ли их.",pullRequest});
   }
   return json({error:"Неизвестный адрес запроса."},404);
  }catch(error){return json({error:error.message||"Внутренняя ошибка помощника."},400);}
 }
};
