/* The keeper from the tree page, also standing on the front page.
   drawKeeper is copied from assets/solstice-atelier.html: keep the two in step. */
(() => {
 if(document.documentElement.dataset.winterUi!=='home')return;
 const clamp=x=>Math.min(1,Math.max(0,x)),hash=n=>{const v=Math.sin(n*123.47+1.73)*43254.23;return v-Math.floor(v)};
function drawKeeper(doll,fine){
 const body=doll.firstElementChild.getContext('2d'),head=doll.querySelector('.keeper-head').getContext('2d');
 const gx=fine?2.48:3.85,gy=fine?3.04:4.7;
 for(const layer of [body,head]){
  layer.setTransform(3,0,0,3,0,0);layer.clearRect(0,0,160,186);
  layer.font=(fine?'3.9':'6.2')+'px monospace';layer.textAlign='center';layer.textBaseline='middle';
 }
 const red=['#4d2834','#873c49','#ae4b57','#cf6265','#ed8276'];
 const wool=['#667d7f','#91a8a4','#c0cdc0','#e6e0ca','#fff1d6'];
 const skin=['#975a52','#b87965','#d7997e','#efb48d','#f8c9a0'];
 const leather=['#283237','#3e4a50','#5b676a','#818b83','#b4ae89'];
 const glyph=(n,g)=>g[Math.min(g.length-1,Math.floor(n*g.length))];
 for(let y=3;y<184;y+=gy)for(let x=3;x<158;x+=gx){
  const n=hash(x*17+y*31),e=(cx,cy,rx,ry)=>((x-cx)/rx)**2+((y-cy)/ry)**2;
  const light=clamp(.73-(x-64)*.008-(y-95)*.002+(n-.5)*.26);
  const ink=(ctx,pal,amount,char)=>{ctx.globalAlpha=(fine?.50:.66)+(fine?.33:.23)*clamp(amount)+.10*n;ctx.fillStyle=glyph(clamp(amount),pal);ctx.fillText(char,x,y)};
  const coat=e(78,140,47,37),left=e(54,171,23,8),right=e(104,171,22,8);
  if(coat<1){
   const lapel=Math.abs(Math.abs(x-77)-(.12*(y-110)+6))<2.8;
   ink(body,red,lapel?light+.21:light-(coat>.86?.24:0),lapel?'|':glyph(n,'.:x%#%'));
   if(y>148&&y<158&&Math.abs(x-77)<42)ink(body,leather,light-.12,y<153?'=':'-');
   if(e(79,153,7,5)<1&&e(79,153,4,2.4)>.85)ink(body,wool,light+.2,'+');
  }
  if(left<1||right<1)ink(body,leather,light+(y<170?.08:-.13),glyph(n,'_-:='));
  const mitten=Math.min(e(32,133,10,13),e(123,133,10,13));
  if(mitten<1)ink(body,skin,light+(mitten<.54?.17:-.1),glyph(n,'.o+c'));
  const level=(y-85)/79,beardWidth=39*Math.sqrt(Math.max(0,1-level))*(1-.13*level);
  const beardCenter=76-6*level;
  const beardDist=Math.abs(x-beardCenter);
  if(level>=0&&level<1&&beardDist<beardWidth+1.8*Math.cos(y*.53+x*.42)){
   const strand=clamp((Math.sin((x-beardCenter)*.72+y*.17)+1)/2);
   const char=x<beardCenter?glyph(n,'./v:'):glyph(n,String.raw`.\v:`);
   const brightness=.52+.23*light+.25*strand-(beardWidth-beardDist<4?.20:0);
   ink(head,wool,brightness,char);
  }
  const t=(y-11)/82,hatCenter=105-35*t+3*Math.sin(t*3.1);
  const hatWidth=3+38*t,hatRel=Math.abs(x-hatCenter)/hatWidth;
  const tailX=107+(y-10)*.55;
  if((t>=0&&t<=1&&hatRel<1)||(y>=10&&y<=56&&Math.abs(x-tailX)<Math.max(2.6,8.5-(y-10)*.13))){
   const seam=Math.abs(x-(hatCenter-hatWidth*.56))<(fine?1.3:1.9);
   const brim=t>.89&&hatRel<=1;
   ink(head,red,light-(hatRel>.8?.13:0)+(seam?.17:0)+(brim?.14:0),brim?'=':seam?':':glyph(n,'.:x%%#'));
   if(brim&&n>.9)ink(head,wool,light+.1,'+');
  }
  const pom=e(132,58,8,8);
  if(pom<1)ink(head,wool,.78+light*.19-pom*.21,glyph(n,'+*o:'));
  const nose=e(75,96,12,9);
  if(nose<1)ink(head,skin,clamp(.79-nose*.26+(94-y)*.025+(76-x)*.012),glyph(n,'o.:c+'));
 }
 for(const layer of [body,head])layer.globalAlpha=1;

}

 const lines=[
  '어서 와요. 눈 내리는 겨울밤, 작은 트리 하나 세워 볼까요?',
  '모이는 날만 들려주세요. 초대장은 제가 곱게 접어 둘게요.',
  '소중한 사람들이 가지마다 편지를 걸어 두면, 그날 밤 별빛처럼 불이 켜진답니다.',
 ];
 // Click the keeper for the next line.
 const aside=document.createElement('aside');aside.id='home-keeper';aside.setAttribute('aria-label','노움의 안내');
 aside.innerHTML='<button type="button" class="home-keeper-doll" aria-label="노움에게 다음 이야기 듣기"><canvas width="480" height="558" aria-hidden="true"></canvas><canvas class="keeper-head" width="480" height="558" aria-hidden="true"></canvas></button>'+
  '<div class="home-keeper-speech"><p aria-live="polite"></p></div>';
 // Stand in the story column under the buttons, so the keeper never covers the card or its controls.
 (document.querySelector('.winter-story')||document.querySelector('main')||document.body).append(aside);
 const doll=aside.querySelector('.home-keeper-doll'),say=aside.querySelector('p'),large=matchMedia('(min-width:1280px) and (min-height:720px)');
 const draw=()=>drawKeeper(doll,large.matches);draw();large.addEventListener('change',draw);
 // Same letter-by-letter reveal as the tree page's typeLine: keep the two in step.
 const bubble=aside.querySelector('.home-keeper-speech'),quiet=matchMedia('(prefers-reduced-motion: reduce)');
 let typeTimer=0,typeRest=null;
 function typeLine(text){
  clearTimeout(typeTimer);typeRest=null;bubble.classList.remove('typing');say.classList.remove('by-sentence');say.style.width='';say.replaceChildren();
  const sr=document.createElement('span');sr.className='say-sr';sr.textContent=text;
  const shown=document.createElement('span');shown.setAttribute('aria-hidden','true');
  const sentences=text.match(/[^.!?…]+(?:[.!?…]+["')\]]*|$)/g)?.map(x=>x.trim()).filter(Boolean)||[text],letters=[];
  sentences.forEach((sentence,i)=>{
   const line=document.createElement('span');line.className='say-line';
   for(const ch of sentence){if(ch===' '){line.append(' ');continue}const c=document.createElement('span');c.className='say-c';c.textContent=ch;line.append(c);letters.push(c)}
   if(i)shown.append(' ');shown.append(line);
  });
  say.append(sr,shown);
  // Balanced lines leave the bubble as wide as the unbroken line; narrow it to the widest line drawn.
  const layout=()=>{
   say.classList.remove('by-sentence');say.style.width='';
   const lh=parseFloat(getComputedStyle(say).lineHeight)||24,full=say.clientWidth,k=full?say.getBoundingClientRect().width/full:1;
   if(full&&sentences.length>1&&shown.getBoundingClientRect().height/k>lh*1.5){say.style.width=full+'px';say.classList.add('by-sentence')}
   const rows=new Map();
   for(const c of letters){const r=c.getBoundingClientRect();if(!r.width)continue;const k=Math.round(r.top),o=rows.get(k);rows.set(k,o?[Math.min(o[0],r.left),Math.max(o[1],r.right)]:[r.left,r.right])}
   if(rows.size)say.style.width=Math.ceil(Math.max(...[...rows.values()].map(([l,r])=>r-l))/k)+2+'px';
  };
  const finish=()=>{clearTimeout(typeTimer);typeRest=null;for(const c of letters)c.classList.add('on');bubble.classList.remove('typing')};
  const loading=document.fonts&&document.fonts.status!=='loaded';
  if(quiet.matches||!letters.length){finish();layout();if(loading)document.fonts.ready.then(()=>{if(shown.isConnected)layout()});return}
  bubble.classList.add('typing');typeRest=finish;let i=0;
  // Each letter has its own time from the start, so a busy frame that delays the timer catches up instead of slowing the line.
  const due=[];let t=0;for(const c of letters){due.push(t);t+=/[.!?…]/.test(c.textContent)?105:/[,~]/.test(c.textContent)?60:18}
  let t0=0;
  const step=()=>{const now=performance.now()-t0;window.winterSound?.voice();while(i<letters.length&&due[i]<=now)letters[i++].classList.add('on');if(i>=letters.length){finish();return}
   typeTimer=setTimeout(step,Math.max(0,due[i]-now))};
  // Measure in the keeper's own letters: wait for the font on the first line of a visit.
  const go=()=>{if(shown.isConnected&&typeRest===finish){layout();t0=performance.now();step()}};
  if(loading)document.fonts.ready.then(go);else go();
 }
 let at=0;const speak=()=>{aside.classList.remove('speaking');void aside.offsetWidth;aside.classList.add('speaking');typeLine(lines[at])};
 // Like a game NPC: a press while the line is still rising finishes it; the next press moves on.
 speak();doll.addEventListener('click',()=>{if(typeRest){typeRest();return}at=(at+1)%lines.length;speak()});
 bubble.addEventListener('click',()=>typeRest?.());
})();
