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
  if(owner&&create)create.after(anchor('#my-trees','내 트리 관리','visit-quick'));
 }
 if(view==='account'){
  const form=document.querySelector('form[action="/login"]');
  if(form){
   form.after(anchor('/','처음으로','visit-quick'));
  }
 }
 if(view==='create'){
  const date=document.querySelector('input[type="date"]');
  const form=date?.form;
  if(date&&form){
   const help=element('p','visit-create-help','정한 날 다음 날 아침 6시(한국 시간)까지 편지를 모으고 불을 켤 수 있어요. 마감 뒤에도 30일 동안 편지를 파일로 저장해 간직할 수 있어요.');
   help.id='visit-date-help';
   const original=[...form.children].find(el=>el.tagName==='P');
   if(original)original.replaceWith(help);else date.after(help);
   date.setAttribute('aria-describedby',[date.getAttribute('aria-describedby'),help.id].filter(Boolean).join(' '));
  }
 }
 if(view==='arrival'&&!main?.classList.contains('visit-recovery')&&main?.querySelector('[role="status"]')){
  const sub=element('p','visit-arrival-help','초대 링크로 찾아오셨다면 로그인 없이 바로 편지를 걸 수 있어요.');
  main.append(sub,anchor('/','처음으로','visit-quick'));
 }
 const owner=root?.dataset.role==='manager';
 if(owner){
  const desk=root.querySelector('#console');
  const sections=desk?.querySelector('.stage-actions');
  if(desk&&sections){
   desk.prepend(anchor('/','내 트리 목록','visit-owner-back'));
   // The owner names the tree here; guests and the screen see the name on their next refresh.
   const state=window.atelierState;
   if(state){
    const form=element('form','visit-tree-name');
    const label=element('label',null,'트리 이름');label.htmlFor='visit-tree-name';
    const input=document.createElement('input');
    Object.assign(input,{id:'visit-tree-name',maxLength:20,placeholder:'예: 우리 팀 송년회',autocomplete:'off',value:state.name||''});
    const save=element('button',null,'저장');save.type='submit';
    const result=element('p','visit-tree-name-result');result.setAttribute('role','status');
    form.append(label,input,save,result);
    form.addEventListener('submit',async event=>{
     event.preventDefault();
     const name=input.value.split(/\s+/).filter(Boolean).join(' ');
     const done=window.winterWait?window.winterWait.busy(save,'저장하는 중'):()=>{};
     save.disabled=true;result.textContent='';
     try{
      const response=await fetch('rename',{method:'POST',headers:{'Content-Type':'application/json'},credentials:'same-origin',body:JSON.stringify({name})});
      if(!response.ok)throw response.status;
      input.value=name;state.name=name||null;
      result.textContent=name?'트리 이름을 바꿨어요.':'트리 이름을 지웠어요.';
      const small=document.querySelector('#atelier header small');
      if(small)small.textContent=name||'트리 관리';
      document.title=name?name+' · 그날 밤에 만나요':'그날 밤에 만나요 · 크리스마스 트리';
     }catch(status){
      result.textContent=status===410?'마감된 트리는 이름을 바꿀 수 없어요.':'저장하지 못했어요. 다시 눌러 주세요.';
     }finally{done();save.disabled=false}
    });
    desk.querySelector('.visit-owner-back').after(form);
   }
   const help=element('p','visit-owner-steps');
   const show=()=>{
    const live=desk.querySelector('#stage-status')?.textContent.trim();
    const publish=desk.querySelector('#publish');
    const text=live==='읽는 중'?'상영 화면에 지금 편지가 환하게 열려 있어요. 다음 편지로 넘기거나 잠깐 멈춰 둘 수 있어요.':
     live==='잠깐 멈춤'?'잠시 편지 읽기를 멈춰 두었어요. 준비되면 이어서 읽을 수 있어요.':
     publish?.disabled?'초대 QR을 손님들에게 건네 보세요. 가지에 편지가 한 통이라도 걸리면 첫 점등을 켤 수 있어요.':'걸린 편지를 미리 살펴보고, 모두가 모이면 첫 점등을 눌러 불을 켜 보세요.';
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
  const help=element('p','visit-invite-help','복사가 안 되면 링크 칸을 길게 눌러 직접 복사할 수 있어요.');
  help.id='visit-invite-help';
  const input=dialog.querySelector('#invite-url');
  if(input){input.setAttribute('aria-describedby',[input.getAttribute('aria-describedby'),help.id].filter(Boolean).join(' '));input.after(help);}
  const result=element('p','visit-copy-result');result.setAttribute('role','status');
  copy.parentElement.after(result);
  const refresh=()=>{
   const label=copy.textContent.trim();
   const text=label==='복사했어요'?'초대 링크를 복사했어요.':label.includes('선택한 링크')?'링크를 선택했어요. 기기의 복사 메뉴를 눌러 주세요.':'';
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
   const sending='편지를 가지로 띄워 보내고 있어요. 잠시만 기다려 주세요.';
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
    const changed=/바뀌었/.test(h.textContent);
    const ended=/종료|끝났/.test(h.textContent);
    hold.toggleAttribute('data-show-ended',ended||changed);
    const text=changed?'트리 주인이 새 상영 링크를 열면 다시 이어서 볼 수 있어요.':ended?'따뜻한 편지를 걸어 주셔서 고마워요.':'트리 주인이 첫 점등을 켜면, 가지에 걸어 둔 편지가 한 통씩 열려요.';
    if(p.textContent!==text)p.textContent=text;
   };
   new MutationObserver(update).observe(h,{childList:true,characterData:true,subtree:true});update();
  }
 }
})();
