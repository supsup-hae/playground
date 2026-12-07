(() => {
  const outbound = document.querySelector('[data-google-continue]');
  if (outbound) {
    window.setTimeout(() => window.location.replace(outbound.href), matchMedia('(prefers-reduced-motion: reduce)').matches ? 0 : 750);
  }
  const panel = document.querySelector('#console');
  const scene = document.querySelector('#atelier');
  if (!panel || !scene || panel.hidden || scene.dataset.role !== 'manager') return;
  const heading = scene.querySelector(':scope > header');
  if (!heading) return;
  const toggle = document.createElement('button');
  toggle.type = 'button';
  toggle.id = 'winter-panel-toggle';
  toggle.className = 'winter-panel-toggle';
  toggle.setAttribute('aria-controls', 'console');
  const small = matchMedia('(max-width: 760px)');
  let open = !small.matches;
  const update = () => {
    scene.toggleAttribute('data-owner-panel-closed', !open);
    toggle.setAttribute('aria-expanded', String(open));
    toggle.textContent = open ? '관리 접기 ↑' : '관리 열기 ↓';
    if (!open && panel.contains(document.activeElement)) toggle.focus();
  };
  toggle.addEventListener('click', () => { open = !open; update(); });
  small.addEventListener('change', () => { open = !small.matches; update(); });
  heading.append(toggle);
  scene.addEventListener('keydown', event => {
    if (event.key !== 'Escape' || !open || !panel.contains(document.activeElement)
        || document.querySelector('dialog[open]')) return;
    event.preventDefault();
    open = false;
    update();
  });
  update();
})();

/* Snow-post chapters change with the existing UI, not with another state machine. */
(() => {
 const view=document.documentElement.dataset.winterUi;
 if(view==='home'){
  const main=document.querySelector('main'), card=main?.querySelector('.winter-postcard');
  const title=main?.querySelector(':scope > h1');
  if(!title||!card)return;
  const copy=document.createElement('section');
  copy.className='winter-story';
  const bar=document.createElement('span');bar.className='winter-story-seal';
  bar.setAttribute('aria-hidden','true');bar.textContent='✦';
  const words=document.createElement('p');words.className='winter-note-line';words.textContent='특별한 하루에 열어보는, 우리만의 편지나무';
  copy.append(bar,words,title);
  const p=[...main.querySelectorAll(':scope > p')];
  const how=p[1];
  if(p[0]){p[0].classList.add('winter-story-intro');p[0].textContent='오늘 전하고 싶은 말을 나뭇가지에 걸어보세요. 우리가 고른 날, 불을 켜고 그 마음을 함께 읽어요.';copy.append(p[0]);}
  const primary=main.querySelector('form[action="/create"]');
  if(primary)copy.append(primary);
  p.slice(2).forEach(x=>copy.append(x));
  if(how){const extra=document.createElement('details');extra.className='winter-how';const label=document.createElement('summary');label.textContent='편지나무는 어떻게 열리나요?';extra.append(label,how);copy.append(extra);}
  main.prepend(copy);
  return;
 }
 const tree=document.querySelector('#atelier');
 const craft=tree?.querySelector('#craft');
 if(!craft)return;
 const panel=tree.querySelector('#atelier-window');
 const scroller=panel?.querySelector('.panel-scroll');
 if(!scroller)return;
 const chapter=document.createElement('p');chapter.className='winter-craft-chapter';chapter.hidden=true;
 scroller.prepend(chapter);
 const sync=()=>{
  if(panel.hidden||craft.hidden){chapter.hidden=true;return}
  const state=craft.dataset.step||'tray';
  chapter.textContent=state==='tray'?'겨울 우체국 · 장식 고르기':state==='write'?'겨울 우체국 · 편지 쓰기':'겨울 우체국 · 장식 세공';
  chapter.hidden=false;
 };
 for(const element of [craft,panel])new MutationObserver(sync).observe(element,{attributes:true,attributeFilter:['hidden','data-step']});
 sync();
 const toast=tree.querySelector('.toast');
 let lastMail='';
 if(toast)new MutationObserver(()=>{
  const message=toast.textContent.trim();
  if(!/^편지를 (받았어요|걸었어요)/.test(message)){lastMail='';return}
  if(message===lastMail)return;
  lastMail=message;
  tree.classList.remove('winter-mailed');
  requestAnimationFrame(()=>requestAnimationFrame(()=>tree.classList.add('winter-mailed')));
 }).observe(toast,{childList:true,subtree:true,characterData:true});
})();
