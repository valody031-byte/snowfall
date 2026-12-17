(()=>{'use strict';
const SUPABASE_URL='https://veymprtsfnrhbfkcuhcs.supabase.co';
const SUPABASE_KEY='eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZleW1wcnRzZm5yaGJma2N1aGNzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTcxNjgyNTQsImV4cCI6MjExMjc0NDI1NH0.pVyljx6v3dHaD4fYcXYwZWP5Wsm4NR-6KjEHmAR81mo'.replace(/\\s/g,'');
const cleanUrl=value=>String(value||'').replace(/["\\\\]/g,'');
const applySettings=s=>{
 s=s||{};
 const applyNavigation=(items,selector,mode)=>{
  const nav=document.querySelector(selector);if(!nav||!Array.isArray(items))return;
  const old=Array.from(nav.children).filter(el=>el.matches('a')),used=new Set();
  items.forEach((item,index)=>{
   let el=old.find(a=>!used.has(a)&&((a.dataset.navKey||'')===item.key));
   if(!el)el=old[index]&&!used.has(old[index])?old[index]:null;
   if(el)used.add(el);else el=document.createElement('a');
   el.href=item.href||'#';el.dataset.navKey=item.key||('custom-'+index);
   if(mode==='bottom'){el.className=index===0?'active':'';el.innerHTML='<span class="nav-icon">'+(item.icon||'✦')+'</span><span></span>';el.querySelector('span:last-child').textContent=item.label||'Раздел';}
   else el.textContent=item.label||'Раздел';
   nav.appendChild(el);
  });
  old.forEach(el=>{if(!used.has(el))el.remove()});
 };
 if(s.navigation){if(Array.isArray(s.navigation.main))applyNavigation(s.navigation.main,'header nav[aria-label="Основная навигация"]','main');if(Array.isArray(s.navigation.bottom))applyNavigation(s.navigation.bottom,'#snowBottomNav','bottom');}
 if(s.accent){document.documentElement.style.setProperty('--accent',s.accent);document.documentElement.style.setProperty('--blue',s.accent);}
 if(location.pathname.endsWith('/messenger.html')){
  if(s.messengerBackground){document.body.style.setProperty('background-image','linear-gradient(180deg,rgba(3,10,22,.58),rgba(4,15,30,.70)),url("'+cleanUrl(s.messengerBackground)+'")','important');document.body.style.setProperty('background-size','cover','important');document.body.style.setProperty('background-position','center','important');document.body.style.setProperty('background-attachment','fixed','important');}
  const h=document.querySelector('.hero h1'),sub=document.querySelector('.hero p');
  if(h&&s.messengerTitle)h.textContent=s.messengerTitle;
  if(sub&&s.messengerSubtitle)sub.textContent=s.messengerSubtitle;
 }else if(location.pathname.endsWith('/')||location.pathname.endsWith('/index.html')){
  if(s.homeBackground)document.documentElement.style.setProperty('background','#071426 url("'+cleanUrl(s.homeBackground)+'") center center / cover fixed no-repeat','important');
  const h=document.querySelector('.hero-copy h1'),p=document.querySelector('.hero-copy .lead');
  if(h&&s.homeTitle)h.textContent=s.homeTitle;
  if(p&&s.homeSubtitle)p.textContent=s.homeSubtitle;
 }
};
const start=async()=>{
 if(!window.supabase?.createClient)return;
 const sb=window.supabase.createClient(SUPABASE_URL,SUPABASE_KEY,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}});
 const [{data:row},{data:session}]=await Promise.all([sb.from('snow_site_settings').select('settings').eq('id',1).maybeSingle(),sb.auth.getSession()]);
 let lastSettings=JSON.stringify(row?.settings||{});
 applySettings(row?.settings||{});
 const refreshSettings=async()=>{
  try{
   const {data,error}=await sb.from('snow_site_settings').select('settings').eq('id',1).maybeSingle();
   if(error)return;
   const serialized=JSON.stringify(data?.settings||{});
   if(serialized!==lastSettings){lastSettings=serialized;applySettings(data?.settings||{});}
  }catch(error){console.warn('Live settings refresh:',error.message);}
 };
 if(session?.session?.user?.app_metadata?.role==='owner'&&!document.getElementById('snowSiteEditorLink')){
  const a=document.createElement('a');a.id='snowSiteEditorLink';a.href='site-editor.html';a.textContent='✎ Мой дизайн';
  a.style.cssText='position:fixed;right:16px;bottom:16px;z-index:99999;padding:11px 15px;border-radius:999px;background:linear-gradient(135deg,#dff7ff,#79caff);color:#08233c;font:800 13px system-ui;text-decoration:none;box-shadow:0 8px 28px #0007;border:1px solid #ffffff88';document.body.appendChild(a);
 }
 // Realtime keeps already-open pages in sync after a successful publish.
 sb.channel('snow-site-settings-live').on('postgres_changes',{event:'*',schema:'public',table:'snow_site_settings',filter:'id=eq.1'},payload=>{
  const next=payload.new?.settings;if(next){lastSettings=JSON.stringify(next);applySettings(next);}
 }).subscribe();
 // Polling is a fallback if Realtime is not enabled for this Supabase table.
 window.setInterval(refreshSettings,8000);
};
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',()=>start().catch(e=>console.warn('Site settings:',e.message)),{once:true});
else start().catch(e=>console.warn('Site settings:',e.message));
})();