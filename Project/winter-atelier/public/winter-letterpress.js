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
 const speech=document.querySelector('#speech'),say=speech?.querySelector('#say');
 if(speech&&say){
  let last=say.textContent;
  new MutationObserver(()=>{
   const now=say.textContent;if(now===last||!now.trim())return;last=now;
   speech.classList.remove('lp-pop');void speech.offsetWidth;speech.classList.add('lp-pop');
  }).observe(say,{childList:true,characterData:true,subtree:true});
 }
})();
