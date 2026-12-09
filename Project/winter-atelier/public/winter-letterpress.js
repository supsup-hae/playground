/* Winter Atelier · letterpress layer: numbered stamp steps for the guest craft window,
   and a small pop when the keeper says something new. Behaviour stays in the tree script. */
(() => {
 'use strict';
 const panel=document.querySelector('#atelier #atelier-window');
 const craft=panel?.querySelector('#craft');
 const chapter=panel?.querySelector('.winter-craft-chapter');
 if(panel&&craft&&chapter){
  const steps=document.createElement('ol');steps.className='lp-steps';steps.setAttribute('aria-label','편지 걸기 단계');
  const names=[['tray','장식'],['inspect','꾸미기'],['write','편지']];
  const marks=names.map(([,label],i)=>{const li=document.createElement('li');li.textContent=(i+1)+' '+label;steps.append(li);return li});
  chapter.classList.add('lp-replaced');
  const head=panel.querySelector('.panel-head'),close=head?.querySelector('.panel-close');
  if(head&&close)head.insertBefore(steps,close);else chapter.after(steps);
  let shown='';
  const sync=()=>{
   const hide=panel.hidden||craft.hidden;steps.hidden=hide;if(hide){shown='';return}
   const step=craft.dataset.step||'tray',at=Math.max(0,names.findIndex(([key])=>key===step));
   if(shown===step)return;shown=step;
   marks.forEach((li,i)=>{const state=i<at?'done':i===at?'now':'todo';li.dataset.state=state;
    if(state==='now')li.setAttribute('aria-current','step');else li.removeAttribute('aria-current')});
  };
  for(const el of [craft,panel])new MutationObserver(sync).observe(el,{attributes:true,attributeFilter:['hidden','data-step']});
  sync();
 }
 // The next-step button lives in a dock under the scrolling part of the window, so it is never pushed
 // off screen on short phones. Whatever still overflows gets a faded edge and a "more below" chip.
 const scroller=panel?.querySelector('.panel-scroll'),compose=panel?.querySelector('#compose');
 if(panel&&scroller&&compose){
  const dock=document.createElement('div');dock.className='lp-dock';
  scroller.after(dock);dock.append(compose);
  const more=document.createElement('button');more.type='button';more.className='lp-more';more.tabIndex=-1;
  more.setAttribute('aria-hidden','true');more.innerHTML='<span>아래로 더 있어요</span><b>↓</b>';
  more.onclick=()=>scroller.scrollBy({top:Math.max(80,scroller.clientHeight*.7),behavior:'smooth'});
  panel.append(more);
  let queued=0;
  const check=()=>{queued=0;
   dock.hidden=compose.hidden;
   const left=scroller.scrollHeight-scroller.clientHeight-scroller.scrollTop-(parseFloat(getComputedStyle(scroller).paddingBottom)||0);
   const on=!panel.hidden&&left>16;panel.toggleAttribute('data-lp-more',on);
   if(on)panel.style.setProperty('--lp-more-bottom',Math.max(0,panel.clientHeight-scroller.offsetTop-scroller.offsetHeight)+'px');
  };
  const later=()=>{if(!queued)queued=requestAnimationFrame(check)};
  scroller.addEventListener('scroll',later,{passive:true});
  new ResizeObserver(later).observe(scroller);
  if(craft)new ResizeObserver(later).observe(craft);
  new MutationObserver(later).observe(panel,{attributes:true,subtree:true,attributeFilter:['hidden','data-step']});
  addEventListener('resize',later);check();
 }
 // On phones the guest window stops above the keeper's speech bubble, wherever the bubble sits (it rises once the sled is found).
 const room=document.querySelector('#atelier-window'),bubble=document.querySelector('#speech');
 if(room&&bubble){
  const narrow=matchMedia('(max-width:760px)');
  const clear=()=>{
   let gap=0;
   if(narrow.matches&&!room.hidden&&bubble.offsetParent&&!document.documentElement.hasAttribute('data-keyboard-open'))gap=Math.max(0,Math.round(innerHeight-bubble.getBoundingClientRect().top+8));
   room.style.setProperty('--lp-speech-clear',gap+'px');
  };
  new ResizeObserver(clear).observe(bubble);
  new MutationObserver(clear).observe(room,{attributes:true,attributeFilter:['hidden']});
  new MutationObserver(clear).observe(document.body,{attributes:true,attributeFilter:['class']});
  for(const el of [bubble,bubble.parentElement].filter(Boolean))new MutationObserver(clear).observe(el,{attributes:true,attributeFilter:['hidden','style','class']});
  addEventListener('resize',clear);narrow.addEventListener('change',clear);clear();
 }
 const speech=document.querySelector('#speech'),say=speech?.querySelector('#say');
 if(speech&&say){
  let last=say.textContent;
  new MutationObserver(()=>{
   const now=say.textContent;if(now===last||!now.trim())return;last=now;
   speech.classList.remove('lp-pop');void speech.offsetWidth;speech.classList.add('lp-pop');
  }).observe(say,{childList:true,characterData:true,subtree:true});
 }
})();
