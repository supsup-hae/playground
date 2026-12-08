(() => {
 'use strict';
 const path={
  letter:['M3 6h18v12H3z','m3 7 9 6 9-6'],
  tree:['m12 3 5 6h-2l5 6h-3l3 4H4l3-4H4l5-6H7z','M12 19v3'],
  send:['m3 10 18-6-6 17-4-7z','m11 14 10-10'],
  qr:['M3 3h6v6H3zM15 3h6v6h-6zM3 15h6v6H3z','M15 15h3v3h3v3h-6z'],
  screen:['M3 4h18v12H3z','M12 16v4m-5 0h10'],
  archive:['M4 5h16v4H4z','M6 9v10h12V9m-8 4h4'],
  download:['M12 3v12m-4-4 4 4 4-4M5 16v4h14v-4'],
  calendar:['M4 6h16v14H4z','M8 3v5m8-5v5M4 11h16m-12 4h2m4 0h2'],
  spark:['m12 3 2.3 6.7L21 12l-6.7 2.3L12 21l-2.3-6.7L3 12l6.7-2.3z'],
  menu:['M4 6h16M4 12h16M4 18h16'],
  play:['m8 5 11 7-11 7z'],
  pause:['M9 5v14m6-14v14'],
  next:['m5 6 10 6-10 6zM18 5v14'],
  repeat:['M20 8a8 8 0 1 0 0 8M20 4v5h-5'],
  exit:['M11 4H5v16h6m-1-8h10m-4-4 4 4-4 4'],
  check:['m5 12 4 4 10-10'],
  snow:['M12 3v18M4 7l16 10M4 17 20 7m-8-4-2 2m2-2 2 2m-2 16-2-2m2 2 2-2'],
  lock:['M6 11h12v9H6zM9 11V7a3 3 0 0 1 6 0v4'],
  copy:['M8 8h12v12H8zM16 8V4H4v12h4']
 };
 const ns='http://www.w3.org/2000/svg';
 function icon(el,kind){
   if(!el||!path[kind]||el.querySelector(':scope > .post-action-icon'))return;
   const svg=document.createElementNS(ns,'svg');
   for(const [att,value] of Object.entries({class:'post-action-icon',viewBox:'0 0 24 24',fill:'none',stroke:'currentColor','stroke-width':'1.65','stroke-linecap':'round','stroke-linejoin':'round','aria-hidden':'true',focusable:'false'}))svg.setAttribute(att,value);
   svg.dataset.icon=kind;
   for(const d of path[kind]){const p=document.createElementNS(ns,'path');p.setAttribute('d',d);svg.append(p);}
   el.classList.add('post-has-icon');el.prepend(svg);
 }
 const mappings={
  'form[action="/create"] button':'calendar','form[action="/logout"] button':'exit',
  'a[href="/account"]':'letter','form[action="/login"] button':'letter','[data-google-continue]':'send',
  '#my-trees a[href$="/manage"]':'tree','#my-trees a[href$="/export"]':'download',
  '#share':'qr','#projector-link':'screen','#publish':'spark','#previous-cue':'play','#next-cue':'next',
  '#scene-settings':'spark','#review-notes':'archive','#copy-invite':'copy','#invite h2':'qr',
  '#snow-launch':'snow','#compose':'letter','#craft form .primary':'send'
 };
 for(const [sel,k] of Object.entries(mappings))document.querySelectorAll(sel).forEach(el=>icon(el,k));
 const guest=document.querySelector('[data-view="craft"]');
 if(guest){const mark=guest.querySelector('.tool-mark');if(mark){mark.innerText='';icon(mark,'letter');}}
 const consolePanel=document.querySelector('#console');
 if(consolePanel){
   icon(consolePanel.querySelector('summary'),'archive');
   for(const el of consolePanel.querySelectorAll('.stage-actions > button, .stage-links > button, .sub-actions > :is(button,a)')){
     const s=el.textContent.trim();
     const k=/미리 ?보기/.test(s)?'play':s.includes('다시 불러오기')||s.includes('새로고침')?'repeat':s.includes('다음')?'next':s.includes('파일로 저장')||s.includes('내보내기')?'download':s.includes('상영 링크')||s.includes('상영 주소')||s.includes('큰 화면 주소')?'screen':s.includes('초대 링크')?'qr':s.includes('초대 멈추기')||s.includes('참여 중지')||s.includes('마감')?'lock':null;
     if(k)icon(el,k);
   }
 }
 const dynamic={'#compose':'letter','#craft form .primary':'send','#next-cue':'next','#console summary':'archive'};
 for(const [selector,kind] of Object.entries(dynamic)){
   const el=document.querySelector(selector);
   if(el)new MutationObserver(()=>icon(el,kind)).observe(el,{childList:true});
 }
 const pauseCue=document.querySelector('#pause-cue');
 if(pauseCue){
   const refreshPause=()=>{
     const want=pauseCue.textContent.includes('이어서')?'play':'pause';
     const cur=pauseCue.querySelector(':scope > .post-action-icon');
     if(cur&&cur.dataset.icon===want)return;
     cur?.remove();icon(pauseCue,want);
   };
   refreshPause();
   new MutationObserver(refreshPause).observe(pauseCue,{childList:true});
 }
 const toggle=document.querySelector('#winter-panel-toggle');
 if(toggle){
   const refresh=()=>icon(toggle,'menu');
   refresh();new MutationObserver(refresh).observe(toggle,{childList:true});
 }
 const tree=document.querySelector('#atelier'),panel=tree?.querySelector('#atelier-window');
 const chapter=panel?.querySelector('.winter-craft-chapter');
 const craft=panel?.querySelector('#craft');
 if(chapter&&craft){
   let prev='';
   const observe=()=>{
     if(panel.hidden||craft.hidden){prev='';return}
     const step=craft.dataset.step||'tray';
     icon(chapter,step==='write'?'letter':step==='tray'?'tree':'spark');
     if(prev===step)return;
     prev=step;
     chapter.classList.remove('post-chapter-enter');
     requestAnimationFrame(()=>chapter.classList.add('post-chapter-enter'));
   };
   new MutationObserver(observe).observe(chapter,{childList:true});
   observe();
 }
 const toast=tree?.querySelector('.toast');
 if(toast){
   const stamp=()=>{
      if(/^편지를 (잘 )?(받았어요|걸었어요)/.test(toast.textContent.trim())) {icon(toast,'check');toast.classList.add('post-confirmed');}
      else {toast.querySelector(':scope > .post-action-icon')?.remove();toast.classList.remove('post-confirmed');}
   };
   new MutationObserver(stamp).observe(toast,{childList:true,subtree:true,characterData:true});
 }
})();
