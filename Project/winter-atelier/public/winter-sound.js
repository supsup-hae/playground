// Small touch sounds for the tree page: a lid that slides, glass that rings, paper, pencil, snow and bells.
// Every sound is synthesised once into a buffer (no audio files), then each touch plays that buffer.
// Sounds play only on the device that was touched; the projector stays silent so the room's music carries it.
(()=>{
 'use strict';
 const KEY='winter-sound:off',root=document.documentElement;
 const AC=window.AudioContext||window.webkitAudioContext;
 if(!AC)return;
 let off=false;try{off=localStorage.getItem(KEY)==='1'}catch{}
 const silent=()=>off||root.hasAttribute('data-projector')||document.body?.classList.contains('viewing')||document.hidden;

 // ---------- synthesis (runs on an offline context while a buffer is rendered) ----------
 let c,out,wet,noise;
 const R=(a,b)=>a+Math.random()*(b-a);
 function route(node,rev){node.connect(out);if(rev){const s=c.createGain();s.gain.value=rev;node.connect(s);s.connect(wet)}}
 function nz(t,o){
  const src=c.createBufferSource();src.buffer=noise;
  const f=c.createBiquadFilter();f.type=o.type||'bandpass';f.frequency.setValueAtTime(o.f,t);f.Q.value=o.q??1;
  const a=o.a||.002,hold=o.hold||0;
  if(o.f2)f.frequency.exponentialRampToValueAtTime(o.f2,t+a+hold+o.d);
  const g=c.createGain();g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(o.g,t+a);
  if(hold)g.gain.setValueAtTime(o.g,t+a+hold);g.gain.exponentialRampToValueAtTime(.0001,t+a+hold+o.d);
  src.connect(f);f.connect(g);route(g,o.rev??.6);src.start(t,R(0,1.5));src.stop(t+a+hold+o.d+.05);
 }
 function sn(t,freq,o){
  const osc=c.createOscillator(),g=c.createGain();osc.type=o.type||'sine';osc.frequency.setValueAtTime(freq,t);
  const a=o.a||.002,hold=o.hold||0;
  if(o.to)osc.frequency.exponentialRampToValueAtTime(o.to,t+(o.glide||a+hold+o.d));
  if(o.vib){const l=c.createOscillator(),lg=c.createGain();l.frequency.value=o.vib;lg.gain.value=o.depth||freq*.03;l.connect(lg);lg.connect(osc.frequency);l.start(t);l.stop(t+a+hold+o.d+.1)}
  g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(o.g,t+a);if(hold)g.gain.setValueAtTime(o.g,t+a+hold);g.gain.exponentialRampToValueAtTime(.0001,t+a+hold+o.d);
  let node=g;if(o.lp){const f=c.createBiquadFilter();f.type='lowpass';f.frequency.value=o.lp;g.connect(f);node=f}
  osc.connect(g);route(node,o.rev??.6);osc.start(t);osc.stop(t+a+hold+o.d+.1);
 }
 const glass=(t,f,g=.08,d=.9)=>{[[1,1,1],[2.32,.5,.6],[4.25,.28,.4],[6.63,.15,.25]].forEach(([m,k,dd])=>{sn(t,f*m,{g:g*k,d:d*dd,rev:.9});sn(t,f*m*1.003,{g:g*k*.5,d:d*dd,rev:.9})});nz(t,{f:f*3,q:2,g:g*.6,d:.008})};
 const thud=(t,f=150,g=.35,d=.12)=>{sn(t,f,{to:f*.6,g,d,rev:.3});nz(t,{type:'lowpass',f:500,q:.7,g:g*.6,d:d*.6,rev:.3})};
 const tick=(t,f=3000,g=.12)=>nz(t,{f,q:3,g,d:.006,rev:.3});
 function crackle(t,dur,n,lo,hi,g,shape=x=>Math.sin(Math.PI*x),q=1.2){for(let i=0;i<n;i++){const x=Math.pow(Math.random(),.9);nz(t+x*dur,{f:R(lo,hi),q,g:g*shape(x)*R(.3,1),d:R(.002,.012),rev:.4})}}
 function tine(t,f,g=.07){sn(t,f,{g,d:1.4,rev:.9});sn(t,f*3.98,{g:g*.25,d:.25,rev:.9});sn(t,f*7.1,{g:g*.08,d:.08,rev:.9});tick(t,Math.min(9000,f*6),g*.4)}
 function bellShake(t,count,g){for(let i=0;i<count;i++){const at=t+R(0,.045),f=R(2400,4300);[[1,1],[1.52,.55],[2.14,.35],[2.89,.2]].forEach(([m,k])=>sn(at,f*m,{g:g*k,d:R(.12,.28),rev:.8}))}nz(t,{type:'highpass',f:6000,g:g*1.2,d:.05})}

 // [seconds, loudness, how many takes to keep, draw]. Several takes keep a repeated touch from sounding stamped.
 const SOUNDS={
  gift:[.9,1,1,t=>{tick(t,1800,.18);thud(t+.01,220,.18,.06);nz(t+.06,{f:900,f2:1500,q:2.5,a:.05,g:.16,hold:.18,d:.08});crackle(t+.06,.26,26,500,1400,.09,()=>1,3);thud(t+.36,130,.4,.14)}],
  close:[.7,.8,1,t=>{nz(t,{f:1300,f2:800,q:2.5,a:.03,g:.13,hold:.1,d:.05});thud(t+.17,120,.45,.16)}],
  music:[4.6,1.8,1,t=>{tick(t,2600,.12);const E=1318.5,G=1568,C=1046.5,D=1174.7;[[E,0],[E,.24],[E,.48],[E,.84],[E,1.08],[E,1.32],[E,1.68],[G,1.92],[C,2.16],[D,2.4],[E,2.64]].forEach(([f,d])=>tine(t+.15+d,f));tine(t+2.79,659.25,.05)}],
  bear:[.8,4,1,t=>{nz(t,{type:'lowpass',f:350,g:.22,a:.01,d:.08,rev:.2});sn(t+.02,1500,{to:1900,glide:.1,type:'triangle',g:.08,a:.02,hold:.06,d:.06,vib:28,depth:60,lp:3000});nz(t+.02,{f:1700,q:4,g:.05,a:.02,hold:.06,d:.05});sn(t+.3,1250,{to:1100,type:'triangle',g:.06,a:.02,hold:.08,d:.08,vib:24,depth:50,lp:3000})}],
  train:[2,2.2,1,t=>{[0,.22,.4,.56].forEach((d,i)=>{nz(t+d,{f:R(700,900),q:.8,g:.22-i*.02,a:.008,d:.12,rev:.4});sn(t+d,75,{g:.12,d:.08,rev:.1})});const w=t+.8;[740,932,1110].forEach((f,i)=>sn(w,f,{to:f*1.02,glide:.1,type:'sawtooth',g:.035-i*.008,a:.06,hold:.55,d:.2,lp:2400}));nz(w,{f:900,q:2,g:.06,a:.06,hold:.55,d:.2})}],
  candle:[1.2,2.5,1,t=>{nz(t,{f:900,f2:600,q:.6,a:.12,g:.22,hold:.15,d:.45,rev:.3});nz(t,{type:'lowpass',f:220,q:.8,a:.1,g:.25,d:.5,rev:.1});for(let i=0;i<4;i++)nz(t+.35+i*.07,{type:'lowpass',f:300,g:.12-i*.025,a:.01,d:.05,rev:.1})}],
  cocoa:[.8,2.7,1,t=>{[[0,1],[.16,.7]].forEach(([d,k])=>{[[2150,1],[3720,.6],[5300,.35]].forEach(([f,m])=>sn(t+d,f*R(.99,1.01),{g:.08*k*m,d:.22,rev:.7}));tick(t+d,6000,.1*k)})}],
  lights:[1.1,8,1,t=>{tick(t,2800,.2);tick(t+.035,2000,.14);[2637,3136,3520,2794,3951].forEach((f,i)=>sn(t+.12+i*.11,f,{g:.025,d:.25,rev:.9}))}],
  fire:[1.7,1.6,1,t=>{for(let i=0;i<14;i++)nz(t+R(0,.5),{f:R(1500,4000),q:1,g:R(.08,.2),d:.004,rev:.4});nz(t+.5,{type:'highpass',f:3000,f2:6000,a:.03,g:.12,d:.9,rev:.4})}],
  tree:[1.1,5,2,t=>{crackle(t,.75,150,3000,9000,.11,x=>Math.min(1,x*6)*Math.pow(1-x,1.5));nz(t,{type:'highpass',f:2500,a:.08,g:.035,d:.6})}],
  shed:[1.6,1.4,1,t=>{crackle(t,.35,60,3000,8000,.08,x=>1-x);nz(t+.15,{type:'lowpass',f:1800,f2:500,q:.5,a:.1,g:.2,hold:.3,d:.4,rev:.5});crackle(t+.2,.7,90,500,2000,.12,x=>Math.sin(Math.PI*x),1.5);thud(t+.95,110,.25,.2);nz(t+.95,{type:'lowpass',f:700,g:.15,a:.01,d:.25})}],
  ornament:[1.4,2,2,t=>{const f=R(2200,2500);glass(t,f,.09);glass(t+.1,f*1.25,.05,.7)}],
  bead:[.6,6,2,t=>{[0,.06,.11,.15].forEach((d,i)=>glass(t+d,R(4000,5200),.03*(1-i*.15),.18))}],
  paper:[.8,4,1,t=>{nz(t,{f:1600,q:.5,a:.08,g:.07,d:.25});crackle(t+.02,.16,40,2500,8000,.2);crackle(t+.28,.14,30,2000,7000,.14);nz(t+.42,{type:'lowpass',f:900,g:.1,a:.01,d:.06})}],
  pencil:[.2,5,4,t=>{for(let k=0;k<5;k++)nz(t+k*.012,{f:R(3500,5500),q:1.5,g:R(.04,.08),d:.01,rev:.2});nz(t,{type:'highpass',f:2500,a:.01,g:.025,d:.05,rev:.2})}],
  hang:[1.8,1.2,1,t=>{[3200,5100].forEach(f=>sn(t,f,{g:.05,d:.04,rev:.3}));tick(t,4000,.15);glass(t+.12,2100,.1,1.2);for(let i=0;i<6;i++)sn(t+.3+i*.07,R(3000,6000),{g:.02,d:.2,rev:1})}],
  snow:[.6,4,3,t=>{crackle(t,.28,70,700,2600,.2,x=>Math.sin(Math.PI*x),1.8);nz(t,{type:'lowpass',f:900,a:.04,g:.1,d:.2,rev:.2})}],
  sleigh:[1.5,1.9,1,t=>{[0,.2,.4,.6,.8].forEach((d,i)=>bellShake(t+d,9,.03*(i===4?.6:1)))}],
  moon:[1.6,5,1,t=>{nz(t,{f:3000,f2:700,q:1.2,a:.05,g:.12,d:.6,rev:.8});sn(t,2400,{to:900,g:.025,a:.05,d:.6,rev:.9});[3136,3951,4699,3520,4186].forEach((f,i)=>sn(t+.55+i*.09,f,{g:.03,d:.4,rev:1}))}],
  voice:[.12,6,5,(t,i)=>sn(t,[523,587,659,698,784][i%5],{type:'square',g:.03,d:.045,lp:1800,rev:.2})]
 };

 // ---------- playback ----------
 let ctx=null,master=null;const takes=new Map(),pending=new Map(),last=new Map();
 function render(key,i){
  const [dur,gain,,draw]=SOUNDS[key],rate=Math.min(44100,ctx.sampleRate);
  const oc=new OfflineAudioContext(2,Math.ceil(rate*(dur+.6)),rate);
  c=oc;noise=oc.createBuffer(1,rate*2,rate);const d=noise.getChannelData(0);for(let k=0;k<d.length;k++)d[k]=Math.random()*2-1;
  const comp=oc.createDynamicsCompressor();comp.threshold.value=-14;comp.ratio.value=3;comp.connect(oc.destination);
  out=oc.createGain();out.gain.value=gain*.75;out.connect(comp);
  const ir=oc.createBuffer(2,Math.floor(rate*1.1),rate);
  for(let ch=0;ch<2;ch++){const x=ir.getChannelData(ch);for(let k=0;k<x.length;k++)x[k]=(Math.random()*2-1)*Math.pow(1-k/x.length,3.2)}
  const conv=oc.createConvolver();conv.buffer=ir;wet=oc.createGain();wet.gain.value=.22;wet.connect(conv);conv.connect(out);
  draw(.01,i);c=out=wet=noise=null;
  return oc.startRendering();
 }
 function take(key){
  const list=takes.get(key);if(list&&list.length)return list[Math.floor(Math.random()*list.length)];
  if(!pending.has(key)){
   const n=SOUNDS[key][2];
   pending.set(key,Promise.all(Array.from({length:n},(_,i)=>render(key,i))).then(b=>{takes.set(key,b);return b}).catch(()=>[]));
  }
  return null;
 }
 function unlock(){
  if(!ctx){try{ctx=new AC();master=ctx.createGain();master.connect(ctx.destination)}catch{return}
   // Render the sounds one by one while the page is idle, so the first touch of each one is already in place.
   const queue=Object.keys(SOUNDS);const idle=window.requestIdleCallback||(f=>setTimeout(f,120));
   const next=()=>{const key=queue.shift();if(!key)return;take(key);(pending.get(key)||Promise.resolve()).then(()=>idle(next))};idle(next);
  }
  if(ctx.state==='suspended')ctx.resume().catch(()=>{});
 }
 for(const type of ['pointerdown','touchend','keydown','click'])window.addEventListener(type,unlock,{capture:true,passive:true});
 function play(key,gap=0){
  if(!SOUNDS[key]||silent()||!ctx)return;
  const now=performance.now();if(gap&&now-(last.get(key)||0)<gap)return;last.set(key,now);
  // A sound that cannot start within 300 ms of the touch is dropped: late, it would no longer match the hand.
  const fresh=()=>performance.now()-now<300;
  const start=b=>{if(!b||silent()||!fresh())return;const src=ctx.createBufferSource();src.buffer=b;src.connect(master);src.start()};
  const go=()=>{const buffer=take(key);if(buffer)start(buffer);else pending.get(key)?.then(list=>start(list[0]))};
  // The very first touch of a visit both wakes the audio and asks for its sound.
  if(ctx.state==='running')go();else ctx.resume().then(go).catch(()=>{});
 }
 const api={play,voice(){play('voice',62)},get off(){return off},set off(v){off=!!v;try{localStorage.setItem(KEY,off?'1':'0')}catch{}paint()}};
 window.winterSound=api;

 // ---------- events from the page ----------
 // The snow workshop reports what a hand just did; map those to sounds here so the tree script stays as it is.
 const clue={ball:'snow',rollBall:'snow',pack:'snow',crumble:'snow',lift:'sleigh',jump:'sleigh',santa:'sleigh',train:'sleigh',trainDone:'sleigh',deerPoke:'sleigh'};
 window.addEventListener('keeper:clue',e=>{const k=clue[e.detail];if(k)play(k,k==='snow'?180:400)});
 // Typing a letter: one soft pencil stroke per character, however fast a keyboard composes Korean.
 document.addEventListener('input',e=>{if(e.target.matches?.('#craft :is(#note,#author)')&&e.inputType!=='deleteContentBackward')play('pencil',70)},true);
 // The letter window opening is paper being picked up.
 const watchBench=()=>{const bench=document.querySelector('#atelier .bench');if(!bench)return;let shown=!bench.hidden;
  new MutationObserver(()=>{const now=!bench.hidden;if(now&&!shown)play('paper',600);shown=now}).observe(bench,{attributes:true,attributeFilter:['hidden']})};

 // ---------- the switch ----------
 let btn=null;
 function paint(){if(!btn)return;const label=off?'소리 켜기':'소리 끄기';btn.querySelector('b').textContent=label;btn.title=label;btn.classList.toggle('muted',off)}
 function mount(){
  watchBench();
  if(root.hasAttribute('data-projector')||!document.getElementById('atelier'))return;
  const css=document.createElement('style');
  // Same stamp as the snow-melt button, one row below it; hidden wherever that button is hidden.
  css.textContent=`#sound-toggle{position:fixed;z-index:6;top:calc(max(14px,env(safe-area-inset-top)) + 54px);right:max(15px,env(safe-area-inset-right));display:inline-grid;place-items:center;width:44px;height:44px;padding:0;border:0;border-radius:6px;background:#f6e6c4;color:#2b2118;outline:1.5px dashed #c79a5a;outline-offset:-5px;box-shadow:0 3px 0 #b88f5c;font:19px/1 Potato,system-ui,sans-serif;cursor:pointer}
#sound-toggle b{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%)}
#sound-toggle.muted span{opacity:.45}#sound-toggle.muted:after{content:'';position:absolute;width:26px;height:2px;background:#b5642f;transform:rotate(-45deg);border-radius:1px}
#sound-toggle:hover{background:#fbf1dc}#sound-toggle:focus-visible{box-shadow:0 0 0 3px #ffe7b7}
[data-shared] #atelier[data-role=manager] ~ #sound-toggle{top:calc(max(14px,env(safe-area-inset-top)) + 108px)}
[data-projector] #sound-toggle,#atelier.show ~ #sound-toggle,body.viewing #sound-toggle,body:has(#atelier-window:not([hidden])) #sound-toggle{display:none}`;
  document.head.append(css);
  btn=document.createElement('button');btn.type='button';btn.id='sound-toggle';
  btn.innerHTML='<span aria-hidden="true">♪</span><b></b>';
  btn.addEventListener('click',()=>{api.off=!off;unlock();if(!off)play('bead')});
  document.body.append(btn);paint();
 }
 if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',mount,{once:true});else mount();
})();
