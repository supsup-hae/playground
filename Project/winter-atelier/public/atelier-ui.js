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
  const words=document.createElement('p');words.className='winter-note-line';words.textContent='우리끼리 편지를 걸어 두는 크리스마스 트리';
  copy.append(bar,words,title);
  const p=[...main.querySelectorAll(':scope > p')];
  const how=p[1];
  if(p[0]){p[0].classList.add('winter-story-intro');p[0].textContent='전하고 싶은 마음을 편지에 담아 트리 가지에 걸어 두어요. 약속한 날 밤, 불이 켜지면 다 같이 열어 읽어요.';copy.append(p[0]);}
  const primary=main.querySelector('form[action="/create"]');
  if(primary)copy.append(primary);
  p.slice(2).forEach(x=>copy.append(x));
  if(how){const extra=document.createElement('details');extra.className='winter-how';const label=document.createElement('summary');label.textContent='어떻게 꾸미고 읽나요?';extra.append(label,how);copy.append(extra);}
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
  chapter.textContent=state==='tray'?'장식 고르기':state==='write'?'편지 쓰기':'장식 꾸미기';
  chapter.hidden=false;
 };
 for(const element of [craft,panel])new MutationObserver(sync).observe(element,{attributes:true,attributeFilter:['hidden','data-step']});
 sync();
 const toast=tree.querySelector('.toast');
 let lastMail='';
 if(toast)new MutationObserver(()=>{
  const message=toast.textContent.trim();
  if(!/^편지를 (잘 )?(받았어요|걸었어요)/.test(message)){lastMail='';return}
  if(message===lastMail)return;
  lastMail=message;
  tree.classList.remove('winter-mailed');
  requestAnimationFrame(()=>requestAnimationFrame(()=>tree.classList.add('winter-mailed')));
 }).observe(toast,{childList:true,subtree:true,characterData:true});
})();
