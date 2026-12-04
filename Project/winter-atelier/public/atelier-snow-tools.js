window.openSnowWorkshop = function ({weather,quiet,paused,outdoor}) {
 const launch=document.getElementById('snow-launch');
 if(!launch)return;
 const panel=document.createElement('section');
 panel.id='snow-tools';
 panel.hidden=true;
 panel.dataset.snowSurface='';
 panel.setAttribute('role','dialog');
 panel.setAttribute('aria-labelledby','snow-tools-title');
 panel.innerHTML=`
 <div class="snow-title"><h2 id="snow-tools-title">눈 놀이</h2><button class="snow-close" type="button" aria-label="눈 놀이 닫기">×</button></div>
 <div class="snow-pair" role="group" aria-label="눈 놀이 도구">
   <button type="button" data-snow-mode="sweep" aria-pressed="true"><span class="snow-pict" aria-hidden="true">///</span>눈 쓸기</button>
   <button type="button" data-snow-mode="roll" aria-pressed="false"><span class="snow-pict" aria-hidden="true">··oO</span>눈 굴리기</button>
 </div>
 <p class="snow-help"></p>
 <button class="snow-build" type="button">눈사람 빚기</button>
 <button type="button" class="snow-perch" hidden>도구 막대 위에 올리기</button>
 <div class="snow-extra"><button type="button" data-sweep>한 줌 쓸기</button><button type="button" data-clear>눈밭 비우기</button></div>
 <details class="snow-clues"><summary>겨울의 비밀 · 힌트 보기</summary>
 <details><summary>목도리 속 방울</summary><p>눈덩이 셋을 포개고 눈사람을 여러 번 톡톡 두드려 보세요. 아홉 번째엔 방울이 울려요.</p></details>
 <details><summary>언덕 너머로</summary><p>썰매를 좌우로 밀다가 경사 끝에서 손을 놓아 보세요.</p></details>
 <details><summary>밤하늘의 손님</summary><p>설원이나 숲에서 사슴이 지나가면 썰매를 들어 가까이 가져가 보세요. 하늘 사슴 연출이 켜져 있어야 해요.</p></details></details>
 <p class="snow-scope">눈사람과 바닥 눈은 이 브라우저에 저장돼요.</p>`;
 const notice=document.createElement('output');
 notice.className='snow-notice';notice.setAttribute('aria-live','polite');
 document.body.append(panel,notice);
 let timer;
 function report(text){
  if(!text)return;
  notice.textContent=text;
  clearTimeout(timer);timer=setTimeout(()=>{notice.textContent=''},3200);
 }
 const engine=window.AtelierSnow({
  surfaces:()=>Array.from(document.querySelectorAll('[data-snow-surface]')).filter(el=>el.getClientRects().length),
  weather,quiet,paused,outdoor,storageKey:'atelier:snow:v1:'+location.pathname,onStatus:report
 });
 const help=panel.querySelector('.snow-help');
 const hints={sweep:'창 위의 눈을 옆으로 쓸어 보세요. 눈 덮인 가지를 톡 누르면 아래로 떨어져요.',roll:'눈가루가 도톰하게 모인 곳을 누르고 옆으로 굴려요. 눈사람 위에 살짝 놓으면 붙고, 높이 들어 놓으면 부서져요.'};
 help.textContent=hints.sweep;
 let moved=false;
 function place(x,y){
  panel.style.left=Math.max(8,Math.min(innerWidth-panel.offsetWidth-8,x))+'px';
  panel.style.top=Math.max(8,Math.min(innerHeight-panel.offsetHeight-8,y))+'px';
 }
 function align(){
  if(panel.hidden)return;
  const box=launch.getBoundingClientRect();
  if(moved){place(panel.offsetLeft,panel.offsetTop);return}
  const above=box.top-panel.offsetHeight-12;
  place(box.right-panel.offsetWidth,above>=8?above:box.bottom+12);
 }
 function close(restoreFocus=false){
  if(panel.hidden)return;
  panel.hidden=true;launch.setAttribute('aria-expanded','false');engine.refresh();
  if(restoreFocus)launch.focus();
 }
 launch.addEventListener('click',()=>{
  if(!panel.hidden){close(true);return}
  panel.hidden=false;launch.setAttribute('aria-expanded','true');moved=false;align();engine.refresh();panel.querySelector('[aria-pressed=true]').focus({preventScroll:true});
 });
 panel.querySelector('.snow-close').onclick=()=>close(true);
 window.addEventListener('atelier:close-snow',()=>close());
 window.addEventListener('keydown',e=>{if(e.key==='Escape'&&!panel.hidden){e.preventDefault();e.stopImmediatePropagation();close(true)}},true);
 window.addEventListener('resize',align);
 panel.querySelectorAll('details').forEach(d=>d.addEventListener('toggle',()=>{if(!panel.hidden){align();engine.refresh()}}));
 const handle=panel.querySelector('.snow-title');
 let drag=null;
 handle.addEventListener('pointerdown',e=>{
  if(e.defaultPrevented||e.target.closest('button')||innerWidth<641||e.button!==0)return;
  drag={id:e.pointerId,x:e.clientX-panel.offsetLeft,y:e.clientY-panel.offsetTop};handle.setPointerCapture(e.pointerId);
 });
 handle.addEventListener('pointermove',e=>{if(drag&&drag.id===e.pointerId){moved=true;place(e.clientX-drag.x,e.clientY-drag.y);engine.refresh()}});
 handle.addEventListener('lostpointercapture',()=>{drag=null});
 for(const b of panel.querySelectorAll('[data-snow-mode]')){
  b.onclick=()=>{
   const mode=b.dataset.snowMode;
   engine.setMode(mode);
   for(const option of panel.querySelectorAll('[data-snow-mode]'))option.setAttribute('aria-pressed',String(option===b));
   help.textContent=hints[mode];report(hints[mode]);close(true);
  };
 }
 const perch=panel.querySelector('.snow-perch'),dock=document.querySelector('.tabs[data-snow-surface]');
 if(dock){perch.hidden=false;perch.onclick=()=>{close(true);engine.perchSnowman(dock)}}
 panel.querySelector('.snow-build').onclick=()=>{close(true);engine.makeSnowman()};
 panel.querySelector('[data-sweep]').onclick=()=>engine.sweepSurface();
 let confirmUntil=0, resetTimer;
 const clear=panel.querySelector('[data-clear]');
 clear.onclick=()=>{
  if(Date.now()<confirmUntil){
   clearTimeout(resetTimer);confirmUntil=0;clear.textContent='눈밭 비우기';engine.reset();return;
  }
  confirmUntil=Date.now()+5000;clear.textContent='눈사람도 모두 비울까요?';
  resetTimer=setTimeout(()=>{clear.textContent='눈밭 비우기';confirmUntil=0},5000);
 };
 return engine;
};
