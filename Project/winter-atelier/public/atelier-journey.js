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
    {key:'path',label:'숲으로',title:'눈길 끝의 우체국',desc:'날짜를 고르면, 함께할 사람들에게 나눠줄 초대장이 생겨요.'},
    {key:'letter',label:'편지 걸기',title:'가지에 걸린 마음',desc:'손님은 QR로 들어와 장식을 고르고, 짧은 편지를 매달아요.'},
    {key:'glow',label:'첫 점등',title:'불이 켜지는 밤',desc:'개설자가 불을 켜는 순간, 걸어 둔 마음을 함께 읽어요.'}
   ];
   const picture=make('div','journey-picture');
   pre.before(picture); picture.append(pre);
   const trail=make('div','journey-trail');trail.setAttribute('aria-hidden','true');
   [['18%','81%'],['26%','75%'],['35%','72%'],['46%','65%'],['52%','56%']].forEach(([x,y],i)=>{
     const p=make('span','journey-trail-point');p.style.setProperty('--x',x);p.style.setProperty('--y',y);p.style.setProperty('--stagger',i*45+'ms');trail.append(p);
   });picture.append(trail);
   const part=make('section','journey-reader');
   part.setAttribute('aria-label','편지나무 미리보기');foot.after(part);
   const label=make('p','journey-label','숲의 우편길 미리보기');part.append(label);
   const list=make('div','journey-tabs');list.setAttribute('role','tablist');list.setAttribute('aria-label','편지나무 이야기의 세 장면');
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
  hint.append(make('summary',null,'첫 문장이 막힐 때'));
  const examples=make('div','journey-examples');
  const status=make('p','journey-prompt-status');
  status.setAttribute('role','status');
  const buttons=['내가 기억하는 그날은…','네게 고마웠던 순간은…','우리 다음에는…'].map((text)=>{
   const b=make('button','journey-sentence',text);b.type='button';
   b.addEventListener('click',()=>{
    if(note.value.trim())return;
    note.value=text+' ';
    note.dispatchEvent(new Event('input',{bubbles:true}));
    status.textContent='첫 문장을 넣었어요. 뒤에 말을 이어 쓸 수 있어요.';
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
  hint.addEventListener('toggle',sync);
  sync();
 }
})();
