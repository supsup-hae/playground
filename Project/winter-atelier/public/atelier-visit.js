(() => {
 'use strict';
 function element(tag,css,txt){
  const el=document.createElement(tag);
  if(css)el.className=css;
  if(txt)el.textContent=txt;
  return el;
 }
 function anchor(url,txt,css){
  const a=element('a',css,txt);a.href=url;return a;
 }
 const view=document.documentElement.dataset.winterUi;
 const root=document.querySelector('#atelier');
 const main=document.querySelector('main');
 if(main && !document.documentElement.hasAttribute('data-projector')){
  if(!main.id)main.id='visit-main';
  main.tabIndex=-1;
  document.body.prepend(anchor('#'+main.id,'본문으로 건너뛰기','visit-skip'));
 }
 if(view==='home'){
  const owner=document.querySelector('#my-trees');
  const create=main?.querySelector('form[action="/create"]');
  if(owner&&create)create.after(anchor('#my-trees','기존 나무 관리','visit-quick'));
 }
 if(view==='account'){
  const form=document.querySelector('form[action="/login"]');
  if(form){
   form.after(anchor('/','편지나무 홈으로','visit-quick'));
  }
 }
 if(view==='create'){
  const date=document.querySelector('input[type="date"]');
  const form=date?.form;
  if(date&&form){
   const help=element('p','visit-create-help','편지는 고른 날 밤 12시까지 받아요(한국 시간). 첫 점등은 개설자가 원하는 순간에 켤 수 있어요.');
   help.id='visit-date-help';
   const original=[...form.children].find(el=>el.tagName==='P');
   if(original)original.replaceWith(help);else date.after(help);
   date.setAttribute('aria-describedby',[date.getAttribute('aria-describedby'),help.id].filter(Boolean).join(' '));
  }
 }
 if(view==='arrival'&&!main?.classList.contains('visit-recovery')&&main?.querySelector('[role="status"]')){
  const sub=element('p','visit-arrival-help','받은 링크로 들어오면 개설자 로그인이 필요하지 않아요.');
  main.append(sub,anchor('/','편지나무 홈으로','visit-quick'));
 }
 const owner=root?.dataset.role==='manager';
 if(owner){
  const desk=root.querySelector('#console');
  const sections=desk?.querySelector('.stage-actions');
  if(desk&&sections){
   desk.prepend(anchor('/','내 나무 목록','visit-owner-back'));
   const help=element('p','visit-owner-steps');
   const show=()=>{
    const live=desk.querySelector('#stage-status')?.textContent.trim();
    const publish=desk.querySelector('#publish');
    const text=live==='상영 중'?'상영용 주소에서 현재 편지를 볼 수 있어요. 다음 편지로 넘기거나 잠시 멈출 수 있어요.':
     live==='일시정지'?'잠시 멈춰 있어요. 준비되면 이어서 상영할 수 있어요.':
     publish?.disabled?'초대 QR을 나누고 첫 편지를 기다려요. 편지가 도착하면 첫 점등을 할 수 있어요.':'편지를 미리보고, 모두 준비되면 첫 점등을 눌러요.';
    if(text!==help.textContent)help.textContent=text;
   };
   sections.before(help);show();
   const obs=new MutationObserver(show);
   const indicator=desk.querySelector('#stage-status'),publish=desk.querySelector('#publish');
   if(indicator)obs.observe(indicator,{childList:true,subtree:true,characterData:true});
   if(publish)obs.observe(publish,{attributes:true,attributeFilter:['disabled','hidden']});
  }
 }
 const dialog=document.querySelector('dialog#invite');
 const copy=dialog?.querySelector('#copy-invite');
 if(copy){
  const help=element('p','visit-invite-help','복사가 안 되면 주소 칸을 길게 눌러 직접 복사할 수 있어요.');
  help.id='visit-invite-help';
  const input=dialog.querySelector('#invite-url');
  if(input){input.setAttribute('aria-describedby',[input.getAttribute('aria-describedby'),help.id].filter(Boolean).join(' '));input.after(help);}
  const result=element('p','visit-copy-result');result.setAttribute('role','status');
  copy.parentElement.after(result);
  const refresh=()=>{
   const label=copy.textContent.trim();
   const text=label==='복사했어요'?'초대 링크를 복사했어요.':label.includes('선택한 주소')?'주소를 선택했어요. 기기의 복사 메뉴를 눌러 주세요.':'';
   if(result.textContent!==text)result.textContent=text;
  };
  new MutationObserver(refresh).observe(copy,{childList:true,subtree:true,characterData:true});
  refresh();
 }
 // A keyboard or assistive-technology user returning from the paper should
 // land on its reopen button, not on the ornament preview canvas.
 if(root?.dataset.role==='member'){
  const craft=root.querySelector('#craft');
  const back=craft?.querySelector('.return');
  craft?.addEventListener('click',event=>{
   if(event.detail===0 && back?.contains(event.target) && craft.dataset.step==='inspect'){
    const compose=craft.querySelector('#compose');
    if(compose && !compose.hidden)compose.focus();
   }
  });
 }
 const note=root?.querySelector('[data-role="member"] #note') || (root?.dataset.role==='member' ? root.querySelector('#note'):null);
 if(note&&note.maxLength>0){
  const counter=element('span','visit-count');
  counter.id='visit-count';
  note.after(counter);
  note.setAttribute('aria-describedby',[note.getAttribute('aria-describedby'),counter.id].filter(Boolean).join(' '));
  const feedback=root.querySelector('#letter-feedback');
  if(feedback&&!feedback.getAttribute('aria-live')&&!feedback.getAttribute('role'))feedback.setAttribute('aria-live','polite');
  const send=note.form?.querySelector('.primary');
  if(feedback && send){
   const sending='편지를 보내고 있어요. 잠깐만 기다려 주세요.';
   const syncSend=()=>{
    if(send.disabled && note.value.trim() && !feedback.textContent)feedback.textContent=sending;
    else if(!send.disabled && feedback.textContent===sending)feedback.textContent='';
   };
   new MutationObserver(syncSend).observe(send,{attributes:true,attributeFilter:['disabled']});
  }

  const sync=()=>{
   const len=note.value.length;
   counter.textContent=len+' / '+note.maxLength;
   counter.setAttribute('aria-label','입력 '+len+'자, 최대 '+note.maxLength+'자');
   counter.toggleAttribute('data-close-limit',len>=note.maxLength-10);
  };
  note.addEventListener('input',sync);
  note.form?.addEventListener('reset',()=>requestAnimationFrame(sync));
  new MutationObserver(sync).observe(root.querySelector('#craft'),{attributes:true,attributeFilter:['data-step','hidden']});
  sync();
 }
 if(document.documentElement.hasAttribute('data-projector')){
  const hold=document.querySelector('.await-light');
  const h=hold?.querySelector('h1'),p=hold?.querySelector('p');
  if(h&&p){
   h.setAttribute('aria-live','polite');
   hold.prepend(element('span','visit-stage-mark'));
   const mark=hold.querySelector('.visit-stage-mark');mark?.setAttribute('aria-hidden','true');
   const update=()=>{
    const ended=/종료|끝났/.test(h.textContent);
    hold.toggleAttribute('data-show-ended',ended);
    const text=ended?'함께해 주셔서 고마워요.':'개설자가 불을 켜면, 나뭇가지에 걸어 둔 편지가 한 통씩 피어나요.';
    if(p.textContent!==text)p.textContent=text;
   };
   new MutationObserver(update).observe(h,{childList:true,characterData:true,subtree:true});update();
  }
 }
})();
