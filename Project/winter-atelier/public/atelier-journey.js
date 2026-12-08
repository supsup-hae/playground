(() => {
 'use strict';
 const make=(name,klass,txt)=>{
  const node=document.createElement(name);
  if(klass)node.className=klass;
  if(txt)node.textContent=txt;
  return node;
 };
 const card=document.querySelector('html[data-winter-ui=home] .winter-postcard');
 if(card){
  const pre=card.querySelector('pre'),foot=card.querySelector('figcaption');
  if(pre && foot){
   card.removeAttribute('aria-hidden');
   for(const node of [pre,foot,card.querySelector('.winter-postcard-top')])node?.setAttribute('aria-hidden','true');
   const scenes=[
    {key:'path',label:'트리 만들기',title:'날짜를 정하면 초대장이 준비돼요',desc:'함께할 사람들에게 초대 링크나 QR을 건네 보세요.'},
    {key:'letter',label:'편지 걸기',title:'가지마다 작은 편지가 모여요',desc:'QR로 찾아온 손님이 장식을 골라 짧은 편지를 걸어요.'},
    {key:'glow',label:'첫 점등',title:'그날 밤, 트리에 첫 불이 켜져요',desc:'트리 주인이 불을 밝히면, 걸어 둔 편지가 하나씩 열려요.'}
   ];
   const picture=make('div','journey-picture');
   pre.before(picture); picture.append(pre);
   const trail=make('div','journey-trail');trail.setAttribute('aria-hidden','true');
   [['18%','81%'],['26%','75%'],['35%','72%'],['46%','65%'],['52%','56%']].forEach(([x,y],i)=>{
     const p=make('span','journey-trail-point');p.style.setProperty('--x',x);p.style.setProperty('--y',y);p.style.setProperty('--stagger',i*45+'ms');trail.append(p);
   });picture.append(trail);
   const part=make('section','journey-reader');
   part.setAttribute('aria-label','트리 미리보기');foot.after(part);
   const label=make('p','journey-label','미리보기');part.append(label);
   const list=make('div','journey-tabs');list.setAttribute('role','tablist');list.setAttribute('aria-label','이용 방법 세 단계');
   const panel=make('div','journey-panel');panel.id='journey-preview';
   panel.setAttribute('role','tabpanel');panel.tabIndex=0;
   const heading=make('h2','journey-heading'),body=make('p','journey-copy');
   panel.append(heading,body);part.append(list,panel);
   const tabs=scenes.map((s,i)=>{
    const t=make('button','journey-tab',s.label);
    t.type='button';t.id='journey-preview-tab-'+s.key;t.setAttribute('role','tab');t.setAttribute('aria-controls',panel.id);
    t.addEventListener('click',()=>activate(i));list.append(t);return t;
   });
   let current=-1;
   function activate(n,focus=false){
    if(current!==n){
     current=n;const s=scenes[n];
     card.dataset.journeyScene=s.key;
     tabs.forEach((t,i)=>{t.setAttribute('aria-selected',String(i===n));t.tabIndex=i===n?0:-1;});
     panel.setAttribute('aria-labelledby',tabs[n].id);
     heading.textContent=s.title;body.textContent=s.desc;
    }
    if(focus)tabs[n].focus();
   }
   list.addEventListener('keydown',(e)=>{
    if(!tabs.includes(e.target))return;
    const keys={ArrowLeft:(current+2)%3,ArrowRight:(current+1)%3,Home:0,End:2};
    if(!Object.hasOwn(keys,e.key))return;
    e.preventDefault();activate(keys[e.key],true);
   });
   activate(0);
  }
 }
 const craft=document.querySelector('#atelier[data-role="member"] #craft');
 const note=craft?.querySelector('#note');
 const writer=note?.closest('form');
 if(note&&writer){
  const hint=make('details','journey-prompt');
  hint.append(make('summary',null,'첫 문장이 망설여질 때'));
  const examples=make('div','journey-examples');
  const status=make('p','journey-prompt-status');
  status.setAttribute('role','status');
  const buttons=['올 한 해 가장 기억에 남는 순간은…','마음속에 담아 둔 고마운 이야기는…','다가올 새해에는 함께…'].map((text)=>{
   const b=make('button','journey-sentence',text);b.type='button';
   b.addEventListener('click',()=>{
    if(note.value.trim())return;
    note.value=text+' ';
    note.dispatchEvent(new Event('input',{bubbles:true}));
    status.textContent='첫 문장을 적어 두었어요. 이 뒤에 마음을 이어 써 보세요.';
    hint.open=false;
    note.focus({preventScroll:true});
   });
   examples.append(b);return b;
  });
  const sync=()=>buttons.forEach(b=>{b.disabled=Boolean(note.value.trim());});
  hint.append(examples);
  const host=note.parentElement?.closest('label')||note;
  host.before(hint);
  host.after(status);
  note.addEventListener('input',sync);
  writer.addEventListener('reset',()=>{status.textContent='';requestAnimationFrame(sync);});
  hint.addEventListener('toggle',sync);
  sync();
 }
})();
