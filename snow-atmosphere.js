/* SNOWATMOSFER — subtle snowfall, capped for mobile and paused in background tabs. */
(()=>{'use strict';
try{
 if(document.querySelector('.sa-live-atmosphere'))return;
 const reduce=matchMedia('(prefers-reduced-motion: reduce)').matches;
 const low=document.documentElement.classList.contains('sa-lite-mode');
 const mobile=matchMedia('(max-width:700px)').matches||('ontouchstart'in window);
 const count=mobile?8:(reduce?6:(low?8:20));
 const layer=document.createElement('div');layer.className='sa-live-atmosphere';layer.setAttribute('aria-hidden','true');
 const aurora=document.createElement('div');aurora.className='sa-aurora';layer.appendChild(aurora);
 const canvas=document.createElement('canvas');layer.appendChild(canvas);
 (document.body||document.documentElement).prepend(layer);
 if(!count)return;
 const ctx=canvas.getContext('2d',{alpha:true});if(!ctx)return;
 let w=0,h=0,dpr=1,raf=0,last=0,flakes=[];
 const rand=(a,b)=>a+Math.random()*(b-a);
 function resize(){dpr=Math.min(window.devicePixelRatio||1,1.25);w=window.innerWidth;h=window.innerHeight;canvas.width=Math.round(w*dpr);canvas.height=Math.round(h*dpr);ctx.setTransform(dpr,0,0,dpr,0,0);flakes=Array.from({length:count},()=>({x:rand(0,w),y:rand(-h,h),r:rand(.7,2.1),v:rand(.22,.72),drift:rand(-.22,.22),phase:rand(0,6.28),alpha:rand(.25,.72)}));}
 function paint(){ctx.clearRect(0,0,w,h);for(const f of flakes){ctx.beginPath();ctx.arc(f.x,f.y,f.r,0,Math.PI*2);ctx.fillStyle='rgba(226,246,255,'+f.alpha+')';ctx.fill();}}
 function draw(t){raf=0;if(document.hidden)return;if(t-last<32){raf=requestAnimationFrame(draw);return;}last=t;ctx.clearRect(0,0,w,h);for(const f of flakes){f.y+=f.v;f.x+=f.drift+Math.sin(t*.00035+f.phase)*.12;if(f.y>h+4){f.y=-5;f.x=rand(0,w);}if(f.x<-5)f.x=w+4;if(f.x>w+5)f.x=-4;ctx.beginPath();ctx.arc(f.x,f.y,f.r,0,Math.PI*2);ctx.fillStyle='rgba(226,246,255,'+f.alpha+')';ctx.fill();}raf=requestAnimationFrame(draw);}
 function start(){if(!raf&&!document.hidden)raf=requestAnimationFrame(draw)}
 function stop(){if(raf){cancelAnimationFrame(raf);raf=0}}
 resize();if(reduce||low){paint();}else{start();}
 window.addEventListener('resize',resize,{passive:true});
 document.addEventListener('visibilitychange',()=>document.hidden?stop():start(),{passive:true});
 window.addEventListener('pagehide',stop,{once:true});
}catch(_){/* Visual effects must never interrupt the site. */}
})();

/* Liquid Magnifier: liquid-glass edge lenses, visible only while the page scrolls. */
(()=>{'use strict';
 try{
  if(document.getElementById('sa-liquid-magnifier'))return;
  const reduce=matchMedia('(prefers-reduced-motion: reduce)').matches;
  const root=document.createElement('div');root.id='sa-liquid-magnifier';root.className='sa-liquid-magnifier';root.setAttribute('aria-hidden','true');
  root.innerHTML='<div class="sa-liquid-edge sa-liquid-top"></div><div class="sa-liquid-edge sa-liquid-bottom"></div>';
  (document.body||document.documentElement).appendChild(root);
  let hideTimer=0,lastY=window.scrollY,lastT=0,raf=0,pending=0;
  const edges=root.querySelectorAll('.sa-liquid-edge');
  function show(y){
   const now=performance.now(),dt=Math.max(16,now-lastT),speed=Math.min(1,Math.abs(y-lastY)/dt*2.8);
   const down=y>=lastY;
   root.classList.toggle('sa-liquid-down',down);
   root.classList.add('sa-liquid-active');
   root.style.setProperty('--sa-liquid-power',String(.72+speed*.48));
   root.style.setProperty('--sa-liquid-stretch',String(1+speed*.13));
   lastY=y;lastT=now;
   clearTimeout(hideTimer);hideTimer=setTimeout(()=>root.classList.remove('sa-liquid-active'),420);
  }
  function schedule(){pending=window.scrollY;if(!raf)raf=requestAnimationFrame(()=>{raf=0;show(pending)})}
  window.addEventListener('scroll',schedule,{passive:true});
  window.addEventListener('wheel',schedule,{passive:true});
  window.addEventListener('touchmove',schedule,{passive:true});
  window.addEventListener('pagehide',()=>{clearTimeout(hideTimer);if(raf)cancelAnimationFrame(raf)},{once:true});
  if(reduce)root.classList.add('sa-liquid-reduced');
 }catch(_){}
})();
