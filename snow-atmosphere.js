/* SNOWATMOSFER — subtle snowfall, capped for mobile and paused in background tabs. */
(()=>{'use strict';
try{
 if(document.querySelector('.sa-live-atmosphere'))return;
 const reduce=matchMedia('(prefers-reduced-motion: reduce)').matches;
 const low=document.documentElement.classList.contains('sa-lite-mode');
 const mobile=matchMedia('(max-width:700px)').matches||('ontouchstart'in window);
 const count=reduce?0:(low?10:(mobile?18:34));
 const layer=document.createElement('div');layer.className='sa-live-atmosphere';layer.setAttribute('aria-hidden','true');
 const aurora=document.createElement('div');aurora.className='sa-aurora';layer.appendChild(aurora);
 const canvas=document.createElement('canvas');layer.appendChild(canvas);
 (document.body||document.documentElement).prepend(layer);
 if(!count)return;
 const ctx=canvas.getContext('2d',{alpha:true});if(!ctx)return;
 let w=0,h=0,dpr=1,raf=0,last=0,flakes=[];
 const rand=(a,b)=>a+Math.random()*(b-a);
 function resize(){dpr=Math.min(window.devicePixelRatio||1,1.25);w=window.innerWidth;h=window.innerHeight;canvas.width=Math.round(w*dpr);canvas.height=Math.round(h*dpr);ctx.setTransform(dpr,0,0,dpr,0,0);flakes=Array.from({length:count},()=>({x:rand(0,w),y:rand(-h,h),r:rand(.7,2.1),v:rand(.22,.72),drift:rand(-.22,.22),phase:rand(0,6.28),alpha:rand(.25,.72)}));}
 function draw(t){raf=0;if(document.hidden)return;if(t-last<32){raf=requestAnimationFrame(draw);return;}last=t;ctx.clearRect(0,0,w,h);for(const f of flakes){f.y+=f.v;f.x+=f.drift+Math.sin(t*.00035+f.phase)*.12;if(f.y>h+4){f.y=-5;f.x=rand(0,w);}if(f.x<-5)f.x=w+4;if(f.x>w+5)f.x=-4;ctx.beginPath();ctx.arc(f.x,f.y,f.r,0,Math.PI*2);ctx.fillStyle='rgba(226,246,255,'+f.alpha+')';ctx.fill();}raf=requestAnimationFrame(draw);}
 function start(){if(!raf&&!document.hidden)raf=requestAnimationFrame(draw)}
 function stop(){if(raf){cancelAnimationFrame(raf);raf=0}}
 resize();start();
 window.addEventListener('resize',resize,{passive:true});
 document.addEventListener('visibilitychange',()=>document.hidden?stop():start(),{passive:true});
 window.addEventListener('pagehide',stop,{once:true});
}catch(_){/* Visual effects must never interrupt the site. */}
})();
/* Reliable auth entry fallback + premium elastic scroll on touch and desktop. */
(()=>{'use strict';try{
 const modal=document.getElementById('authModal'),login=document.getElementById('loginOpen'),register=document.getElementById('registerOpen'),loginTab=document.getElementById('authLoginTab'),registerTab=document.getElementById('authRegisterTab');
 if(modal&&login&&loginTab)login.addEventListener('click',()=>{modal.classList.add('open');loginTab.click();});
 if(modal&&register&&registerTab)register.addEventListener('click',()=>{modal.classList.add('open');registerTab.click();});
 [login,register].forEach(b=>{if(b){b.type='button';b.style.pointerEvents='auto';b.style.position='relative';b.style.zIndex='6';}});
 const root=document.documentElement;if(matchMedia('(prefers-reduced-motion: reduce)').matches)return;
 if(!document.getElementById('scrollLensTop')){const t=document.createElement('div'),b=document.createElement('div');t.id='scrollLensTop';b.id='scrollLensBottom';t.setAttribute('aria-hidden','true');b.setAttribute('aria-hidden','true');document.body.append(t,b);}
 let py=scrollY,pt=performance.now(),raf=0,fade=0,release=0;
 const paint=()=>{raf=0;const now=performance.now(),y=scrollY,dt=Math.max(8,now-pt),d=y-py;py=y;pt=now;if(Math.abs(d)<.15)return;const v=Math.max(-1,Math.min(1,d/dt*1.65)),s=.10+Math.abs(v)*.82;root.style.setProperty('--elastic-top',v>0?s.toFixed(2):'.08');root.style.setProperty('--elastic-bottom',v<0?s.toFixed(2):'.08');root.classList.toggle('scroll-lens-down',v>0);root.classList.toggle('scroll-lens-up',v<0);root.classList.add('scroll-lens-active');clearTimeout(fade);clearTimeout(release);fade=setTimeout(()=>{root.style.setProperty('--elastic-top','.04');root.style.setProperty('--elastic-bottom','.04');root.classList.remove('scroll-lens-down','scroll-lens-up');release=setTimeout(()=>root.classList.remove('scroll-lens-active'),430);},115);};
 const onScroll=()=>{if(!raf)raf=requestAnimationFrame(paint);};addEventListener('scroll',onScroll,{passive:true});addEventListener('touchmove',onScroll,{passive:true});
 }catch(e){console.warn('SNOWATMOSFER interaction fallback:',e);}})();
