/* Local snowfield. Coordinates and snow volumes use CSS pixels, independent of device scale. */
window.AtelierSnow = function AtelierSnow({surfaces=()=>[], outdoor=()=>true, weather=()=>.6, quiet=()=>false, paused=()=>false, storageKey=null, onStatus=()=>{}}={}) {
 const canvas=document.createElement('canvas');
 canvas.id='atelier-snowfield';
 canvas.setAttribute('aria-hidden','true');
 canvas.style.cssText='position:fixed;inset:0;width:100%;height:100%;pointer-events:none;z-index:80';
 document.body.append(canvas);
 const ctx=canvas.getContext('2d');
 const cell=8, flakes=[], powder=[], balls=[], levelByElement=new Map();
 const clamp=(v,min,max)=>Math.max(min,Math.min(max,v));
 const noise=i=>{const n=Math.sin(i*127.1+311.7)*43758.5453;return n-Math.floor(n)};
 let width=0,height=0,dpr=1,floor=null,ledges=[],mode='auto',drag=null;
 let frame=0,last=0,layoutAt=0,clock=0,spawnCredit=0,serial=0,disposed=false;
 let bankSeed=0,track=null;
 const sleds=[];
 // Both snow physics and the runner follow the same screen-space bank, independent of the tree camera.
 function rampBase(x){
  const left=x<=track.left,edge=left?track.left:track.left+track.span;
  const run=Math.max(1,Math.min(148,(left?edge:width-edge)*.71));
  const t=clamp(Math.abs(x-edge)/run,0,1);
  return track.top+(height-4-track.top)*t;
 }
 function runnerY(x){
  if(!track)return height;
  return surfaceY(covers(track,x)?track:floor,x);
 }
 function runnerSlope(x){
  // The two runners span a small patch of snow, smoothing individual flakes.
  return (runnerY(x+11)-runnerY(x-11))/22;
 }
 function drawRamps(){
  if(!track)return;
  for(const [a,b] of [[0,track.left],[track.left+track.span,width]]){
   if(b<=a)continue;
   ctx.beginPath();ctx.moveTo(a,height);ctx.lineTo(a,rampBase(a));
   for(let x=a+4;x<b;x+=4)ctx.lineTo(x,rampBase(x));
   ctx.lineTo(b,rampBase(b));ctx.lineTo(b,height);ctx.closePath();
   const tone=ctx.createLinearGradient(0,track.top-34,0,height);
   tone.addColorStop(0,'#b3c8c9');tone.addColorStop(.42,'#526d76');tone.addColorStop(1,'#182d36');
   ctx.fillStyle=tone;ctx.fill();ctx.save();ctx.clip();
   ctx.font='8px monospace';ctx.fillStyle='#79949a';
   for(let x=a+3;x<b;x+=11){const y=rampBase(x)+6+15*noise(Math.floor(x/11));ctx.fillText(':',x,y)}
   ctx.restore();
  }
 }
 function sledX(s){return clamp(s.u*width,23,width-23)}
 // Rudolph pulls up to five sleds as a train; the page knows a sled only while one waits on the ground.
 const trainMax=5,trainInks=['#c15153','#4f8f6a','#5d7fc0','#c98a3d','#9a64b4'];
 const flownCount=()=>sleds.reduce((n,s)=>n+(s.santa?1:0),0);
 function syncSleds(){
  const flown=sleds.filter(s=>s.santa);
  for(const s of flown.slice(0,-trainMax))sleds.splice(sleds.indexOf(s),1);
  track=sleds.some(s=>!s.santa)?dockBank()||null:null;
  document.body.classList.toggle('sled-found',sleds.some(s=>!s.santa));
 }
 function drawSled(s){
  const x=sledX(s),y=s.y??runnerY(x);
  ctx.save();ctx.translate(x,y-1);ctx.rotate(s.y==null?Math.atan(runnerSlope(x)):s.spin||0);ctx.scale(s.face,1);
  ctx.textAlign='center';ctx.textBaseline='bottom';ctx.font='bold 11px monospace';
  ctx.fillStyle='#ffe1a1';ctx.fillText(' //',-7,-12);
  ctx.fillStyle='#a84f53';ctx.fillText('[####]',-1,-6);
  ctx.fillStyle='#ffe0a2';ctx.fillText('|| ||',-1,-1);
  ctx.fillStyle='#d89e53';ctx.fillText('=====/)',0,3);ctx.restore();
 }
 const deerScale=()=>width>=1280?1.72:width>=761?1.48:1.32,loopTime=1.3;
 const nextPass=(kind)=>kind==='first'?42+Math.random()*14:kind==='team'?68+Math.random()*24:91+Math.random()*30;
 let skyClock=0,passStart=nextPass('first'),deer=null,skyOpen=false;
 const deerSprites=new Map();
 function deerSprite(frame){
  if(deerSprites.has(frame))return deerSprites.get(frame);
  const tile=document.createElement('canvas');tile.width=204;tile.height=122;
  const c=tile.getContext('2d');c.setTransform(2,0,0,2,100,72);
  c.textAlign='center';c.textBaseline='middle';c.font='5px monospace';
  const E=(x,y,cx,cy,rx,ry)=>((x-cx)/rx)**2+((y-cy)/ry)**2;
  const line=(x,y,a,b)=>{const dx=b[0]-a[0],dy=b[1]-a[1],p=clamp(((x-a[0])*dx+(y-a[1])*dy)/(dx*dx+dy*dy),0,1);return Math.hypot(x-a[0]-p*dx,y-a[1]-p*dy)};
  const stride=[0,1,.35,-.8][frame];
  const antlers=[[[16,-16],[11,-29]],[[11,-29],[6,-33]],[[11,-26],[17,-33]],[[19,-18],[24,-31]],[[24,-31],[29,-34]],[[24,-27],[33,-29]]];
  const fur=['#865445','#ad734f','#c38c5d','#dea775','#f1cc98'];
  for(let y=-34;y<=20;y+=2.7)for(let x=-47;x<=46;x+=2.7){
   const n=noise(x*19+y*37),body=E(x,y,-15,-2,25,9),neck=E(x,y,8,-8,10,12),head=E(x,y,20,-16,9,6),nose=E(x,y,29,-13,8,3.6);
   const ear=E(x,y,11,-19,5,2.6),tail=E(x,y,-42,-8,5,2.3);
   let char='',ink='',alpha=.86+n*.12;
   for(const [i,root] of [-31,-24,1,8].entries()){
    const kick=(i%2?1:-1)*stride,knee=[root+kick*5,8+(i%2)*2],hoof=[root+kick*10-2,17+(i%2)*3];
    if(Math.min(line(x,y,[root,-3],knee),line(x,y,knee,hoof))<1.65){char=n>.5?'/':':';ink=i%2?'#b77c56':'#8f6651'}
    if(E(x,y,...hoof,2.5,1.3)<1){char='=';ink='#8b8075'}
   }
   if(Math.min(body,neck,head,nose,ear,tail)<1){
    const i=Math.floor(clamp(.42+.30*n-.019*y,0,.96)*fur.length);
    char=[':', 'v', '%', 'x'][Math.floor(n*4)];ink=fur[i];
    if(y>=2&&body<1||neck<1&&x>9&&y>-9||tail<1){char=n>.5?'+':'.';ink='#ebd1ab'}
    if(body<1&&y<-5&&n>.73){char='.';ink='#f6d4a1'}
    if(ear<.63){char='v';ink='#e4a389'}
   }
   if(antlers.some(([a,b])=>line(x,y,a,b)<1.2)){char=(n>.45?'Y':'/');ink='#edcf9c'}
   if(char){c.globalAlpha=alpha;c.fillStyle=ink;c.fillText(char,x,y)}
  }
  c.globalAlpha=1;c.font='6px monospace';c.fillStyle='#241e22';c.fillText('o',23,-17);
  c.fillStyle='#fff0ca';c.fillText('.',22.3,-18.6);
  c.save();c.shadowColor='#ff6d62';c.shadowBlur=7;c.fillStyle='#ff7165';c.font='bold 8px monospace';c.fillText('*',36,-13);c.restore();
  deerSprites.set(frame,tile);return tile;
 }
 function flyby(ctx,stage){
  if(!deer||!outdoor())return;
  const scale=deerScale(),frame=quiet()?0:Math.floor(skyClock*8)%4;
  ctx.save();ctx.translate(deer.x-stage.left,deer.y-stage.top);
  ctx.scale(deer.dir*scale,scale);
  // A poked Rudolph turns one loop in the air around a point above his back; the train follows.
  const loop=deer.poked==null||quiet()?1:(skyClock-deer.poked)/loopTime;
  if(loop<1){const turn=loop<.5?2*loop*loop:1-2*(1-loop)**2;ctx.translate(0,-30);ctx.rotate(-turn*Math.PI*2);ctx.translate(0,30)}
  if(deer.team){
   ctx.font='bold 10px monospace';ctx.textAlign='center';ctx.textBaseline='middle';
   for(let i=0;i<deer.team;i++){
    const ox=-i*80;
    ctx.fillStyle='#d4a462';ctx.fillText('~~~~~~',-58+ox,-2);
    if(i===0){ctx.fillStyle='#e87d72';ctx.fillText('/^',-85,-18);ctx.fillStyle='#f1dec0';ctx.fillText('o',-83,-13)}
    ctx.fillStyle=trainInks[i%trainInks.length];ctx.fillText(i===0?'(O)[###]':'{%}[###]',-93+ox,-4);
    ctx.fillStyle='#f3cd88';ctx.fillText('====/)',-93+ox,4);
   }
  }
  ctx.drawImage(deerSprite(frame),-50,-36,102,61);
  const flash=deer.poked==null?0:1-(skyClock-deer.poked)/1.4;
  if(flash>0){
   const glow=ctx.createRadialGradient(36,-13,0,36,-13,13);
   glow.addColorStop(0,'rgba(255,214,204,'+flash+')');glow.addColorStop(.45,'rgba(255,109,98,'+(flash*.7)+')');glow.addColorStop(1,'rgba(255,109,98,0)');
   ctx.fillStyle=glow;ctx.fillRect(23,-26,26,26);
  }
  ctx.restore();
 }
 function advanceSky(dt){
  if(!outdoor()){deer=null;skyOpen=false;return}
  if(!skyOpen){skyOpen=true;passStart=skyClock+nextPass('first')}
  if(paused()&&!quiet())return;
  skyClock+=dt;
  if(!deer&&skyClock>=passStart){
   const team=flownCount(),waiting=sleds.some(s=>!s.santa)&&team<trainMax,room=Math.min(trainMax,team+(waiting?1:0));
   // The margin leaves room for one more sled, so a sled joining mid-flight never makes the train jump.
   deer={start:skyClock,dir:Math.random()<.5?-1:1,team,duration:team?24+2*(team-1):16,margin:room?126+80*(room-1):55,poked:null};
  }
  if(!deer)return;
  const t=(skyClock-deer.start)/deer.duration;
  if(t>=1){passStart=skyClock+nextPass(deer.team?'team':'solo');deer=null;return}
  const u=quiet()?.65:t;
  const margin=deerScale()*deer.margin;
  deer.x=deer.dir===1?-margin+u*(width+2*margin):width+margin-u*(width+2*margin);
  deer.y=height*((width<600?.32:.20)+.042*Math.sin(u*5+.6));
 }
 function launch(s,up){
  s.y=s.y??runnerY(sledX(s));s.vy=-Math.min(Math.sqrt(height*830),Math.max(190,up));
  s.spin=0;s.spinRate=Math.sign(s.v||s.face)*Math.PI*2*485/Math.abs(s.vy);
 }
 function advanceSleds(dt){
  advanceSky(dt);
  for(const s of sleds){
   if(s.santa||s===drag?.sled)continue;
   if(!track||quiet()||paused()){s.v=0;s.y=null;s.spin=0;continue}
   const x=sledX(s),slope=runnerSlope(x);
   if(s.y!=null){
    s.vy+=970*dt;s.y=Math.max(12,s.y+s.vy*dt);s.spin+=s.spinRate*dt;
   }else{
    const next=(s.v+670*slope/(1+slope*slope)*dt)*Math.exp(-.66*dt);
    s.v=Math.sign(next)*Math.max(0,Math.abs(next)-25*dt);
   }
   const nx=x+s.v*dt,pos=clamp(nx,23,width-23);
   if(pos!==nx)s.v*=-.36;
   const crest=(x<track.left&&pos>=track.left)||(x>track.left+track.span&&pos<=track.left+track.span);
   s.u=pos/width;if(Math.abs(s.v)>8)s.face=Math.sign(s.v);
   if(s.y==null&&crest&&Math.abs(s.v)>160)launch(s,Math.abs(s.v)*.72);
   else if(s.y!=null&&s.y>=runnerY(pos)&&s.vy>=0){s.y=null;s.spin=0;s.v*=.78;spawnPowder(pos,runnerY(pos),4)}
  }
 }
 function tapSnowman(base){
  base.scarf=((base.scarf||0)+1)%4;
  if(!track||layers(base)!==3){onStatus('눈사람의 목도리를 새 빛깔로 갈아 매 주었어요.');return}
  base.taps=(base.taps||0)+1;
  if(base.taps<10){onStatus(base.taps===9?'딸랑! 눈사람 속에서 작은 방울 소리가 울렸어요.':'눈사람의 목도리를 새 빛깔로 갈아 매 주었어요.');return}
  const x=clamp(base.x,23,width-23),members=balls.filter(p=>rootBall(p)===base);
  for(const part of members)balls.splice(balls.indexOf(part),1);
  if(sleds.length>=30)sleds.shift();
  sleds.push({u:x/width,v:0,face:1});syncSleds();
  spawnPowder(x,runnerY(x)-10,10);onStatus('눈 속에 숨어 있던 썰매를 찾았어요! 좌우로 쭉 밀어 보세요.');paint();
 }
 function makeBank(left,top,span,isFloor,previous){
  const length=Math.max(2,Math.ceil(span/cell)+1),depth=new Float32Array(length);
  for(let i=0;i<length;i++){
   const pos=i/(length-1);
   if(previous){const j=pos*(previous.depth.length-1),k=Math.floor(j);depth[i]=previous.depth[k]+(previous.depth[Math.ceil(j)]-previous.depth[k])*(j-k)}
   else if(isFloor)depth[i]=5.2+2.1*Math.sin(pos*12+.4)**2+1.0*Math.sin(pos*33+.65)**2;
  }
  // Broad wind pockets, smaller knuckles and thin lips at both ends.
  const seed=previous?.seed??(++bankSeed*61+Math.random()*29);
  const capacity=Float32Array.from(depth,(_,i)=>{
   const x=i*cell,dist=Math.min(x,Math.max(0,span-x));
   const field=(period,phase)=>{
    const u=x/period+phase,k=Math.floor(u),t=u-k,w=t*t*(3-2*t);
    return noise(k+seed+phase)*(1-w)+noise(k+1+seed+phase)*w;
   };
   // Snow settles in broad wind drifts on the ground. Small edge lips belong to shelves only.
   if(isFloor)return 14+6*field(290,.8)+3*field(135,4.4);
   return (4+12*field(95,.8)+4*field(49,4.4))*(.36+.64*Math.min(1,dist/22));
  });
  if(previous&&!isFloor){
   const old=previous.depth.reduce((a,b)=>a+b,0),now=depth.reduce((a,b)=>a+b,0);
   if(now>0)for(let j=0;j<depth.length;j++)depth[j]*=old/now;
  }
  return {left,top,span,depth,capacity,seed,isFloor,driftCredit:previous?.driftCredit||0,flow:new Float32Array(length-1)};
 }
 function indexAt(bank,x){return clamp(Math.round((x-bank.left)/cell),0,bank.depth.length-1)}
 function cornerInset(offset,radius){
  if(!radius||offset>=radius)return 0;
  const dx=radius-Math.max(0,offset);
  return radius-Math.sqrt(Math.max(0,radius*radius-dx*dx));
 }
 function rimY(bank,x){
  if(bank.isFloor&&track&&!covers(track,x))return rampBase(x);
  if(!bank.radii)return bank.top;
  return bank.top+Math.max(cornerInset(x-bank.left,bank.radii[0]),cornerInset(bank.left+bank.span-x,bank.radii[1]));
 }
 function insideBody(bank,x,y){
  if(!covers(bank,x)||y<rimY(bank,x))return false;
  const r=bank.radii||[0,0,0,0];
  return y<=bank.bottom-Math.max(cornerInset(x-bank.left,r[3]),cornerInset(bank.left+bank.span-x,r[2]));
 }
 // The snow's stored volume stays in the original units. Scale the visible and interactive surface together.
 function bankScale(){return width>=1280&&height>=720?5.2:1}
 function visibleDepth(depth){
  const scale=bankScale(),value=depth*scale;
  // A soft ceiling prevents old drifts from swallowing the gifts or trapping the sled.
  return scale>1&&value>58?58+36*(1-Math.exp(-(value-58)/36)):value;
 }
 function surfaceY(bank,x){
  const last=bank.depth.length-1,j=clamp((x-bank.left)/cell,0,last),k=Math.min(last-1,Math.floor(j));
  const span=Math.max(1,Math.min(cell,bank.span-k*cell));
  const t=clamp((x-bank.left-k*cell)/span,0,1);
  let depth=0;
  for(let offset=-2;offset<=2;offset++){
   const i=clamp(k+offset,0,last),next=clamp(i+1,0,last);
   const weight=offset===0?5:Math.abs(offset)===1?3:1;
   depth+=(bank.depth[i]*(1-t)+bank.depth[next]*t)*weight/13;
  }
  if(track&&(bank===track||bank.isFloor&&!covers(track,x))){
   const edge=Math.min(Math.abs(x-track.left),Math.abs(x-track.left-track.span));
   // Keep the small play strip legible through hours of snowfall.
   if(depth>6)depth=6+9*(1-Math.exp(-(depth-6)/18));
   depth=3+(depth-3)*Math.min(1,edge/16);
  }
  return rimY(bank,x)-visibleDepth(depth);
 }
 function spawnPowder(x,y,count,vx=0,falling=false){
  if(quiet())return;
  for(let i=0;i<count&&powder.length<120;i++)powder.push({x,y,vx:vx*.22+(Math.random()-.5)*45,vy:-12-Math.random()*37,age:0,life:falling?Math.sqrt(2*height/138)+1:.55+Math.random()*.5});
 }
 // Released branch snow lands on the first exposed ledge or the floor, even in clear weather.
 let shakes=0;
 function landing(x,fromY,toY){
  for(const bank of ledges){
   if(!covers(bank,x))continue;
   const surface=surfaceY(bank,x);
   if(fromY<=surface+1&&toY>=surface)return bank;
  }
  if(toY>=surfaceY(floor,x))return floor;
 }
 function shed(points){
  const visible=points.filter(p=>p.mass>0&&p.x>=0&&p.x<width&&p.y>=0&&p.y<height);
  if(!visible.length)return;
  const stride=Math.max(1,Math.ceil(visible.length/70));
  const gold=++shakes%3===0;
  for(let i=0;i<visible.length;i+=stride){
   const group=visible.slice(i,i+stride),p=group[0],mass=group.reduce((n,q)=>n+q.mass,0);
   if(quiet()||paused()||powder.length>=220){
    const bank=landing(p.x,p.y,height)||floor;deposit(bank,p.x,mass);continue;
   }
   powder.push({x:p.x,y:p.y,vx:(noise(i+shakes)-.5)*52,vy:6+noise(i+3)*35,age:0,
    life:Infinity,mass,gold:gold&&i===stride*Math.floor(visible.length/stride/2)});
  }
  paint();
 }
 function measure(){
  const w=Math.max(1,document.documentElement.clientWidth),h=Math.max(1,window.innerHeight),scale=Math.min(2,devicePixelRatio||1);
  if(width!==w||height!==h||scale!==dpr){
   const oldW=width,oldH=height;
   width=w;height=h;dpr=scale;canvas.width=Math.round(w*dpr);canvas.height=Math.round(h*dpr);ctx.setTransform(dpr,0,0,dpr,0,0);
   floor=makeBank(0,height,width,true,floor);
   for(const b of balls){b.x=clamp(b.x*w/(oldW||w),b.r+1,w-b.r-1);b.y=clamp(b.y*h/(oldH||h),b.r,h-b.r)}
  }
  const seen=new Set(),visible=[];
  for(const el of surfaces()||[]){
   if(!el||seen.has(el)||!el.getClientRects().length)continue;
   const rect=el.getBoundingClientRect(),style=getComputedStyle(el);
   if(rect.width<16||rect.top<2||rect.top>height||rect.right<=0||rect.left>=width||style.visibility==='hidden'||Number(style.opacity)<.05)continue;
   seen.add(el);
   let bank=levelByElement.get(el);
   if(!bank||Math.abs(bank.span-rect.width)>2){bank=makeBank(rect.left,rect.top,rect.width,false,bank);levelByElement.set(el,bank)}
   const dx=rect.left-bank.left,dy=rect.top-bank.top;
   if(Math.abs(dx)+Math.abs(dy)>6){
    // Inertia sheds the trailing lip before the rest of the cap follows the window.
    const n=bank.depth.length,strip=Math.min(n,Math.max(2,Math.ceil(Math.abs(dx)*.04+Math.abs(dy)*.025)));
    for(let k=0;k<strip;k++){
     const j=dx>=0?k:n-1-k;
     const shed=bank.depth[j]*clamp((Math.abs(dx)+Math.abs(dy))*.012,.08,.72);
     if(shed>.25){bank.depth[j]-=shed;releaseSnow(bank.left+j*cell,surfaceY(bank,bank.left+j*cell),shed,-dx*3,true)}
    }
   }
   bank.radii=[style.borderTopLeftRadius,style.borderTopRightRadius,style.borderBottomRightRadius,style.borderBottomLeftRadius]
    .map(radius=>clamp(parseFloat(radius)||0,0,Math.min(rect.width,rect.height)/2));
   if(bank.isDock===undefined&&el.classList?.contains('tabs')&&!bank.depth.some(v=>v>0)){
    for(let i=0;i<bank.depth.length;i++)bank.depth[i]=Math.min(bank.capacity[i],3+2*Math.sin(i*.29)**2+noise(i));
   }
   bank.isDock=el.classList?.contains('tabs');bank.element=el;bank.left=rect.left;bank.top=rect.top;bank.bottom=rect.bottom;visible.push(bank);
  }
  for(const [el,b] of levelByElement)if(!seen.has(el)){
   for(let j=0;j<b.depth.length;j+=3){
    const x=b.left+j*cell;
    const amount=b.depth[j]+(b.depth[j+1]||0)+(b.depth[j+2]||0);
    releaseSnow(x,surfaceY(b,x),amount,0,true);
   }
   levelByElement.delete(el);
  }
  ledges=visible.sort((a,b)=>a.top-b.top);track=sleds.some(s=>!s.santa)?dockBank()||null:null;
  alignResting();
 }
 // Deposit stored snow units with a normalized bell-shaped footprint.
 // Snowfall can stop at the weather cap; released snow uses the same units at either height.
 function deposit(bank,x,amount,weatherCap=null,apron=null){
  if(!(amount>0)||!bank)return 0;
  const radius=apron??(bank.isFloor?(width>760?10:6):3);
  const raw=indexAt(bank,x),margin=Math.min(radius,Math.floor((bank.depth.length-1)/2));
  // A swept drift must keep its full spread; do not compress it into the last few cells.
  const center=apron===null?raw:clamp(raw,margin,bank.depth.length-1-margin);
  const low=Math.max(0,center-radius),high=Math.min(bank.depth.length-1,center+radius);
  let total=0,stored=0;
  const weight=j=>(1-(Math.abs(j-center)/(radius+1))**2)**2;
  for(let j=low;j<=high;j++)total+=weight(j);
  for(let j=low;j<=high;j++){
   const take=amount*weight(j)/total;
   const cap=weatherCap===null?(bank.isFloor?Infinity:bank.capacity[j]):bank.capacity[j]*weatherCap;
   const accepted=Math.min(take,Math.max(0,cap-bank.depth[j]));
   bank.depth[j]+=accepted;stored+=accepted;
  }
  if(weatherCap===null&&!bank.isFloor&&floor&&amount-stored>1e-5)stored+=deposit(floor,x,amount-stored);
  return stored;
 }
 function spreadSweptSnow(stroke,endX){
  const start=clamp(stroke.startX,0,width-1),end=clamp(endX,0,width-1);
  const distance=Math.abs(end-start),dir=Math.sign(end-start)||1;
  // Place the swept snow downwind, over a broad apron of its own, conserving it once.
  // Long swipes get a wider footprint even when the pointer stops at a window edge.
  const radius=Math.max(1,Math.min(Math.floor((floor.depth.length-1)/2),Math.ceil(Math.max(width*.12,distance*.43)/cell)));
  const target=end+dir*Math.min(42,distance*.12);
  deposit(floor,target,stroke.sweepMass,null,radius);
 }
 function releaseSnow(x,y,mass,vx=0,ground=false){
  if(!(mass>0)||!floor)return;
  x=clamp(x,0,width-1);
  if(quiet()||paused()||powder.length>=180){
   deposit(ground?floor:landing(x,y,height)||floor,x,mass);return;
  }
  powder.push({x,y:clamp(y,0,height),vx:clamp(vx,-60,60),vy:14,age:0,life:Infinity,mass,ground});
 }
 // Approximate an angle of repose with equal-and-opposite neighbor flows.
 // This updates the same snow the pointer and sled use, rather than hiding peaks in the drawing.
 function settleBank(bank){
  const {depth,flow}=bank,limit=bank.isFloor?(bankScale()>1?.46:1.35):.84;
  for(let i=0;i<flow.length;i++){
   const delta=depth[i]-depth[i+1],amount=Math.min(Math.abs(delta)*.035+Math.max(0,Math.abs(delta)-limit)*.18,Math.abs(delta)*.24);
   flow[i]=Math.sign(delta)*amount;
  }
  for(let i=0;i<flow.length;i++){depth[i]-=flow[i];depth[i+1]+=flow[i]}
 }
 let settleClock=0;
 function settleSnow(dt){
  settleClock+=dt;if(settleClock<.09)return;settleClock=0;
  settleBank(floor);for(const b of ledges)settleBank(b);
 }
 // Give each cell one gentle pass per gesture. A fast event and many short events wear the same lane.
 function strokeSnow(bank,from,to,reach,seen,fraction,limit){
  const lo=Math.min(from,to),hi=Math.max(from,to);
  let volume=0;
  for(let j=Math.max(0,Math.floor((lo-bank.left-reach)/cell));j<bank.depth.length;j++){
   const x=bank.left+j*cell;
   if(x>hi+reach||x>bank.left+bank.span)break;
   if(seen.has(j))continue;
   const dist=Math.max(lo-x,0,x-hi);
   if(dist>=reach)continue;
   // Defer the forward fringe so the next pointer event won't double-scrape it.
   if(to!==from&&((to>from&&x>to)||(to<from&&x<to)))continue;
   const cut=Math.min(limit,bank.depth[j]*fraction)*(1-dist/reach);
   if(cut<.01)continue;
   bank.depth[j]-=cut;seen.add(j);volume+=cut*cell;
  }
  return volume;
 }
 function targetFlakes(intensity){
  const capacity=Math.min(320,Math.max(80,width*height/3800));
  return Math.round(capacity*intensity**1.3);
 }
 function newFlake(anywhere=false){
  const seed=Math.random(),x=Math.random()*width;
  const y=anywhere?Math.random()*height:-8;
  if(anywhere&&ledges.some(b=>insideBody(b,x,y)))return;
  flakes.push({x,y,seed,phase:Math.random()*6.28,vy:25+70*seed,mark:seed>.94?'*':seed>.78?'+':seed>.49?':':'.'});
 }
 function simulate(dt){
  const intensity=clamp(Number(weather())||0,0,1),still=quiet();
  const cap=targetFlakes(intensity),fall=.42+1.72*intensity;
  spawnCredit+=dt*(cap*80*fall/Math.max(1,height)+Math.max(0,cap-flakes.length)*.85)*(still?.18:1);
  while(spawnCredit>=1){if(flakes.length<cap)newFlake(flakes.length<cap*.85);spawnCredit--}
  // Fine eddies near an exposed rim land early, while distant flakes take the full fall.
  for(const b of ledges){
   b.driftCredit+=dt*intensity*b.span/85;
   while(b.driftCredit>=1){
    b.driftCredit--;
    const x=b.left+4+Math.random()*Math.max(2,b.span-8),y=Math.max(-5,surfaceY(b,x)-17-Math.random()*32);
    if(flakes.length<cap&&!ledges.some(other=>other!==b&&insideBody(other,x,y))){
     flakes.push({x,y,seed:.33+Math.random()*.52,phase:Math.random()*6.28,vy:27+Math.random()*27,mark:'.',alpha:0,drift:true})
    }
   }
  }
  for(let n=flakes.length-1;n>=0;n--){
   const f=flakes[n],lastY=f.y;
   const gust=Math.sin(clock*.16+f.y*.0018)*Math.sin(clock*.071)*intensity;
   f.x+=dt*(intensity**2*(62+gust*52)+Math.sin(clock*.67+f.phase)*(5+11*f.seed));

   f.x=(f.x+width)%width;f.y+=f.vy*dt*fall;
   if(n>=cap){
    f.alpha=Math.max(0,(f.alpha??1)-dt*1.1);if(f.alpha===0){flakes.splice(n,1);continue}
   }else f.alpha=Math.min(1,(f.alpha??1)+dt*2);
   let bed;
   for(const b of ledges)if(f.x>=b.left+2&&f.x<b.left+b.span-2){
    const y=surfaceY(b,f.x);if(lastY<=y+1&&f.y>=y){bed=b;break}
   }
   if(!bed&&f.y>=surfaceY(floor,f.x))bed=floor;
   if(bed){
    // Weather limits new snowfall. Snow already piled by hand keeps its height.
    if(intensity>0)deposit(bed,f.x,((f.drift?1.6:1.15)+f.seed*.65)*(.60+intensity),.24+.76*intensity);
    flakes.splice(n,1);
   }
  }
  for(let i=powder.length-1;i>=0;i--){const p=powder[i];p.age+=dt;
   if(p.age>=p.life){powder.splice(i,1);continue}
   const oldY=p.y;p.vy+=dt*(p.mass?210:138);
   const limit=Math.max(1,width-1),next=p.x+dt*p.vx;
   if(next<0||next>limit){p.x=clamp(next<0?-next:2*limit-next,0,limit);p.vx*=-.32}
   else p.x=next;
   p.y+=dt*p.vy;
   const bank=p.ground?(p.y>=surfaceY(floor,p.x)?floor:null):landing(p.x,oldY,p.y);
   if(bank){if(p.mass)deposit(bank,p.x,p.mass);powder.splice(i,1)}

  }
  settleSnow(dt);
  for(const b of balls.slice()){
   if(b.base||b===drag?.ball||b.bed)continue;
   const foot=b.y+b.r*.98;
   b.vy+=dt*530;b.y+=b.vy*dt;
   const target=firstSupport(b,foot);
   if(b.y+b.r*.98>=target.y)landBall(b,target);
  }
  alignResting();
 }
 function covers(bank,x){return x>=bank.left&&x<=bank.left+bank.span}
 function rest(b,bank){
  constrainBall(b,bank);
  b.bed=bank.element||'floor';b.u=clamp((b.x-bank.left)/bank.span,0,1);
  b.y=ballSurface(bank,b.x)-b.r*.98;b.vy=0;
 }
 function alignResting(){
  for(const b of balls){
   if(b.base){b.x=b.base.x;b.y=b.base.y-(b.r+b.base.r)*.84;continue}
   if(!b.bed||b===drag?.ball)continue;
   const bank=b.bed==='floor'?floor:levelByElement.get(b.bed);
   if(!bank){b.bed=null;b.vy=0;if(paused())rest(b,floor);continue}
   b.x=bank.left+bank.span*b.u;constrainBall(b,bank);
   b.y=ballSurface(bank,b.x)-b.r*.98;
  }
 }
 function firstSupport(b,foot){
  let bank=ledges.find(k=>covers(k,b.x)&&surfaceY(k,b.x)>=foot-1)||floor;
  let y=surfaceY(bank,b.x),topBall=null;
  if(!children(b))for(const q of balls){
   if(q===b||!rootBall(q).bed||children(q)||Math.abs(b.x-q.x)>q.r*.9)continue;
   const cap=q.y-q.r*.84+b.r*.04;
   if(cap>=foot-1&&cap<y){topBall=q;y=cap}
  }
  return {bank,topBall,y};
 }
 function breakBall(b,target){
  balls.splice(balls.indexOf(b),1);
  const count=Math.max(8,Math.round(b.r*.8)),mass=Math.PI*b.r*b.r/(cell*count);
  for(let i=0;i<count;i++){
   const spread=(i+.5)/count*2-1,x=clamp(b.x+spread*b.r*.65,1,width-1);
   if(paused()||quiet()||powder.length>=220){
    const stopX=clamp(x+spread*b.r*1.6,0,width-1);
    deposit(landing(stopX,target.y-3,height)||floor,stopX,mass);
   }else{
    powder.push({x,y:target.y-3,vx:spread*(55+b.r*2),vy:-28-62*noise(b.id+i),
     age:0,life:Infinity,mass});
   }
  }
  onStatus('눈덩이가 포슬포슬 흩어져 다시 눈밭이 되었어요.');
 }
 function landBall(b,target){
  const distance=target.y-(b.releaseFoot??target.y);
  const hard=distance>Math.max(75,Math.min(160,height*.21),b.r*4);
  b.releaseFoot=null;
  if(hard&&!children(b)){breakBall(b,target);return}
  if(target.topBall){
   const top=target.topBall;
   if(!children(b)&&stack(b,top))return;
   // A full snowman accepts a small extra handful in its head.
   if(!children(b)&&b.r<=top.r*1.22){
    top.r=Math.min(maxBallRadius(),Math.sqrt(top.r*top.r+b.r*b.r*.30));
    top.packed=clock;balls.splice(balls.indexOf(b),1);spawnPowder(top.x,top.y,6);return;
   }
   b.x=clamp(top.x+(b.x<top.x?-1:1)*(b.r+top.r+2),b.r,width-b.r);
   if(!paused()&&!quiet())return;
  }
  rest(b,target.bank);
 }
 function nearbyBank(x,foot,tolerance){
  let best=null,distance=tolerance;
  for(const bank of [...ledges,floor]){
   if(!covers(bank,x))continue;
   const gap=Math.abs(foot-surfaceY(bank,x));
   if(gap<=distance){best=bank;distance=gap}
  }
  return best;
 }
 function bankPath(b,start,end){
  const step=b.isFloor?3:2;
  ctx.moveTo(start,surfaceY(b,start));
  for(let x=start+step;x<end;x+=step)ctx.lineTo(x,surfaceY(b,x));
  ctx.lineTo(end,surfaceY(b,end));ctx.lineTo(end,rimY(b,end)+.65);
  for(let x=end-step;x>start;x-=step)ctx.lineTo(x,rimY(b,x)+.65);
  ctx.lineTo(start,rimY(b,start)+.65);ctx.closePath();
 }
 // Rasterize a small type plate once. The live shape still follows snow volume and gestures.
 const bankTypeplates=new Map();
 function bankTypeplate(crest){
  const full=bankScale()>1,key=Number(full)*2+Number(crest);
  if(bankTypeplates.has(key))return bankTypeplates.get(key);
  const tile=document.createElement('canvas');tile.width=192;tile.height=72;
  const tc=tile.getContext('2d'),dx=full?8:6,dy=full?9:6;
  tc.textAlign='center';tc.textBaseline='middle';tc.font=(full?'10':'8')+'px monospace';
  const glyphs=crest?'^^:;*+':'..::;;;~+=';
  const tones=crest?['#6d939c','#7f9fa8','#90a7ac','#718b9b']:['#557d86','#6e899a','#7f9fab','#93a4b4'];
  for(let row=-1;row<=Math.ceil(tile.height/dy);row++)for(let col=-1;col<=Math.ceil(tile.width/dx);col++){
   const n=noise(col*73+row*141+1642);
   if(n<(crest?.68:.79))continue;
   tc.fillStyle=tones[Math.floor(noise(col*19+row*91+42)*tones.length)];
   tc.fillText(glyphs[Math.floor(n*glyphs.length)],col*dx+(row%2)*dx*.45,row*dy+3*noise(row*19+col));
  }
  const pattern=ctx.createPattern(tile,'repeat');bankTypeplates.set(key,pattern);return pattern;
 }
 function drawBank(b){
  if(!b.depth.some(v=>v>.35))return;
  const spans=b.isFloor&&track?[[0,track.left-.01],[track.left+track.span+.01,width]]:[[b.left,b.left+b.span]];
  ctx.save();ctx.beginPath();
  for(const [left,right] of spans)if(right-left>.02)bankPath(b,left,right);
  const scale=bankScale(),tone=ctx.createLinearGradient(0,Math.max(0,b.top-(scale>1?67:21)),0,b.top+2);
  tone.addColorStop(0,'#fffdf5');tone.addColorStop(.52,'#f0f5f3');tone.addColorStop(1,'#cddde4');
  ctx.fillStyle=tone;ctx.fill();ctx.clip();
  ctx.globalAlpha=.18;ctx.fillStyle=bankTypeplate(false);ctx.fillRect(0,0,width,height);
  ctx.beginPath();
  for(const [left,right] of spans){
   if(right-left<=.02)continue;
   ctx.moveTo(left,surfaceY(b,left));
   for(let x=left+5;x<right;x+=5)ctx.lineTo(x,surfaceY(b,x));
   ctx.lineTo(right,surfaceY(b,right));ctx.lineTo(right,surfaceY(b,right)+(scale>1?9:5));
   for(let x=right-5;x>left;x-=5)ctx.lineTo(x,surfaceY(b,x)+(scale>1?9:5));
   ctx.lineTo(left,surfaceY(b,left)+(scale>1?9:5));ctx.closePath();
  }
  ctx.globalAlpha=.20;ctx.fillStyle=bankTypeplate(true);ctx.fill();ctx.restore();
 }
 function packable(bank,x){return bank.depth[indexAt(bank,x)]>=1.5}
 let pointer=null;
 function drawRollGuide(bank){
  if(mode!=='roll')return;
  ctx.save();ctx.fillStyle='#eee8d7';ctx.font='9px Potato,monospace';
  // Snow grains cluster along reachable drifts. The contour keeps its original colour.
  for(let i=2;i<bank.depth.length-1;i+=11){
   const x=bank.left+i*cell;
   if(!packable(bank,x))continue;
   const y=surfaceY(bank,x);
   ctx.fillText('..',x,y+1);ctx.fillText('.',x+1,y-1.5);
  }
  if(pointer&&covers(bank,pointer.x)&&packable(bank,pointer.x)&&Math.abs(pointer.y-surfaceY(bank,pointer.x))<14&&!drag){
   const y=surfaceY(bank,pointer.x)-4;
   ctx.strokeStyle='#efe7d4';ctx.lineWidth=1.2;ctx.beginPath();ctx.arc(pointer.x,y,4,0,Math.PI*2);ctx.stroke();
  }
  ctx.restore();
 }
 function children(b){return balls.find(q=>q.base===b)}
 function rootBall(b){while(b.base)b=b.base;return b}
 function layers(b){let n=1;while((b=children(b)))n++;return n}
 function drawBall(b){
  const {x,y,r}=b,assembled=b.base&&!children(b),bottom=rootBall(b);
  ctx.save();ctx.translate(x,y);
  if(b.join&&!quiet()&&!paused()){
   const t=clamp((clock-b.join.at)/.3,0,1),remaining=(1-t)**3;
   ctx.translate(b.join.dx*remaining,b.join.dy*remaining);
   const press=Math.sin(t*Math.PI)*.095;
   ctx.scale(1+press,1-press);
  }
  if(b.packed!==undefined&&!quiet()&&!paused()){
   const t=clamp((clock-b.packed)/.25,0,1),press=.075*Math.sin(Math.PI*t);
   ctx.scale(1+press,1-press);
  }
  if(b===bottom){ctx.fillStyle='rgba(47,76,82,.38)';ctx.beginPath();ctx.ellipse(2,r*.83,r*1.07,r*.16,0,0,Math.PI*2);ctx.fill()}
  const tone=ctx.createRadialGradient(-r*.36,-r*.38,0,r*.09,r*.18,r*1.19);
  tone.addColorStop(0,'#fffff9');tone.addColorStop(.67,'#f3f6f0');tone.addColorStop(1,'#b8cfd7');
  ctx.fillStyle=tone;ctx.beginPath();
  for(let j=0;j<=40;j++){const a=j*Math.PI/20,rad=r*(1+.006*Math.sin(a*4+b.id)+.007*Math.cos(a*3));const xx=Math.cos(a)*rad,yy=Math.sin(a)*rad*.97;j?ctx.lineTo(xx,yy):ctx.moveTo(xx,yy)}
  ctx.closePath();ctx.fill();
  ctx.save();ctx.rotate(b.spin);ctx.globalAlpha=.22;ctx.fillStyle='#688497';ctx.font=Math.max(5,r*.28)+'px Potato, monospace';
  for(let j=0;j<5;j++){const a=noise(j+b.id)*6.28,rr=r*.26+r*.56*noise(j+17);ctx.fillText(j%2?':':'.',Math.cos(a)*rr,Math.sin(a)*rr)}
  ctx.restore();
  if(assembled&&b.base.base){
   ctx.fillStyle='#382b39';ctx.fillRect(-r*.74,-r*1.02,r*1.48,r*.17);
   ctx.fillRect(-r*.49,-r*1.49,r*.98,r*.55);ctx.fillStyle='#c28b60';ctx.fillRect(-r*.49,-r*1.13,r*.98,r*.12);
  }
  if(assembled){
   ctx.fillStyle='#303d40';for(const xx of [-.26,.2]){ctx.beginPath();ctx.arc(xx*r,-.13*r,Math.max(1.1,.085*r),0,Math.PI*2);ctx.fill()}
   ctx.fillStyle='#ce8050';ctx.beginPath();ctx.moveTo(0,0);ctx.lineTo(.62*r,.07*r);ctx.lineTo(0,.17*r);ctx.fill();
   ctx.fillStyle=['#9d514b','#418185','#755783','#98763c'][bottom.scarf||0];ctx.beginPath();ctx.ellipse(0,r*.7,r*.67,r*.16,.06,0,Math.PI*2);ctx.fill();ctx.fillRect(r*.23,r*.72,r*.22,r*.55);
  }else if(children(b)){
   ctx.fillStyle='#475451';for(const yy of [-.12,.27]){ctx.beginPath();ctx.arc(0,yy*r,Math.max(1,r*.075),0,Math.PI*2);ctx.fill()}
  }
  if(!b.base&&!children(b)&&r>=30){
   ctx.fillStyle='#466463';ctx.font=Math.max(9,r*.48)+'px Potato, monospace';
   ctx.fillText('✧',0,0);
  }
  ctx.restore();
 }
 function clipWindows(){
  for(const b of ledges){ctx.beginPath();ctx.rect(0,0,width,height);ctx.roundRect(b.left,b.top,b.span,b.bottom-b.top,b.radii);ctx.clip('evenodd')}
 }
 function paint(){
  ctx.clearRect(0,0,width,height);
  ctx.textAlign='center';ctx.textBaseline='middle';
  if(!quiet()){
   ctx.save();
   // Intersect individual clips so overlapping windows never reveal hidden flakes.
   clipWindows();let size=0;const strength=clamp(Number(weather())||0,0,1);
   for(const f of flakes){const px=Math.round(6+f.seed*(3+8*strength));
    if(px!==size){size=px;ctx.font=px+'px Potato, monospace'}
    ctx.fillStyle='rgba(219,235,232,'+((.24+.59*f.seed)*(f.alpha??1))+')';ctx.fillText(strength<.28?(f.seed>.8?':':'.'):strength>.78&&f.seed>.55?'*':f.mark,f.x,f.y)
   }
   ctx.restore();
  }
  for(const b of ledges){drawBank(b);drawRollGuide(b)}
  ctx.save();clipWindows();drawRamps();drawBank(floor);drawRollGuide(floor);
  for(const b of balls)drawBall(b);
  if(track)for(const s of sleds)if(!s.santa)drawSled(s);
  for(const p of powder){
   if(p.mass){ctx.fillStyle=p.gold?'#ffd584':'#e1ede9';ctx.font=(p.gold?17:Math.min(14,7+p.mass))+'px Potato,monospace';ctx.fillText(p.gold?'*':p.mass>3?'~':'.',p.x,p.y)}
   else{ctx.fillStyle='rgba(221,238,235,'+(1-p.age/p.life)+')';ctx.font='9px Potato,monospace';ctx.fillText('.',p.x,p.y)}
  }
  ctx.restore();
 }
 function tick(now){
  if(disposed)return;
  if(storageKey&&now-savedAt>5000&&!drag&&!document.hidden){saveSnow();savedAt=now}
  if(now-layoutAt>=100||!floor){measure();layoutAt=now}
  const dt=Math.min(.05,(now-(last||now))/1000);
  if(!document.hidden&&(!quiet()||dt>=.045||drag)){if(!paused()){clock+=dt;simulate(dt)}advanceSleds(dt);paint();last=now}
  else if(!last)last=now;
  frame=requestAnimationFrame(tick);
 }
 function maxBallRadius(){return clamp(width*.142,44,61)}
 function createBall(x,r,bank=floor){
  if(balls.length>=30){onStatus('눈밭이 눈덩이로 가득 찼어요. 눈밭을 비우면 새로 빚을 수 있어요.');return null}
  const b={id:++serial,x:clamp(x,r,width-r),y:0,r,vy:0,spin:0,base:null};
  rest(b,bank);balls.push(b);return b;
 }
 function constrainBall(b,bank){
  const margin=Math.min(b.r,bank.span*.49);
  b.x=clamp(b.x,bank.left+margin,bank.left+bank.span-margin);
 }
 function ballSurface(bank,x){return Math.min(surfaceY(bank,x),surfaceY(floor,x))}
 function moveBall(b,x,y){
  b.x=clamp(x,b.r,width-b.r);
  b.y=Math.min(clamp(y,b.r,height),surfaceY(floor,b.x)-b.r*.98);b.vy=0;
  alignResting();
 }
 function rollAlong(b,bank,x,seen){
  const from=b.x;
  b.x=x;constrainBall(b,bank);
  const distance=Math.abs(b.x-from);
  if(distance>.6&&!children(b)){
   const mass=strokeSnow(bank,from,b.x,Math.min(21,b.r+4),seen,.48,3);
   b.r=Math.min(maxBallRadius(),Math.sqrt(b.r*b.r+mass*.26));b.spin+=(b.x-from)/b.r;
   constrainBall(b,bank);
  }
  b.y=ballSurface(bank,b.x)-b.r*.98;b.vy=0;
  alignResting();
 }
 function stack(b,base,animate=true){
  if(!base||base===b||children(base)||layers(rootBall(base))>=3||b.r>base.r*1.22)return false;
  const fromX=b.x,fromY=b.y;
  b.r=Math.min(b.r,base.r*.83);b.base=base;b.bed=null;b.x=base.x;b.y=base.y-(b.r+base.r)*.84;b.vy=0;
  if(animate){b.join={at:clock,dx:fromX-b.x,dy:fromY-b.y};base.packed=clock}
  // Keep the support before its head in both drawing and settling order.
  balls.splice(balls.indexOf(b),1);balls.push(b);
  spawnPowder(b.x,b.y+b.r,7);onStatus('동글동글, 눈사람이 태어났어요!');return true;
 }
 function dropped(b){
  const others=balls.filter(q=>q!==b&&!children(q)&&b.y<q.y&&Math.abs(b.x-q.x)<q.r*.95&&Math.abs((q.y-b.y)-(q.r+b.r)*.84)<Math.max(16,q.r));
  others.sort((a,c)=>Math.hypot(a.x-b.x,a.y-b.y)-Math.hypot(c.x-b.x,c.y-b.y));
  if(!children(b)&&stack(b,others[0]))return;
  const bed=nearbyBank(b.x,b.y+b.r*.98,Math.max(20,b.r*.85));
  if(bed){rest(b,bed);if(!bed.isFloor&&children(b))onStatus('눈사람을 사뿐히 올려 두었어요.')}
  else {
   b.releaseFoot=b.y+b.r*.98;
   if(paused()||quiet())landBall(b,firstSupport(b,b.releaseFoot));
  }
  alignResting();
 }
 function hitBank(x,y,touch=false){
  for(const b of [...ledges,floor]){
   if(b.isFloor&&ledges.some(o=>insideBody(o,x,y)))continue;
   if(x<b.left||x>b.left+b.span)continue;
   const surface=surfaceY(b,x);
   const rim=rimY(b,x),reach=touch?25:(b.isFloor&&mode==='roll'?26:8);
   if(y<=rim+1&&y>=surface-reach&&(b.isFloor||rim-surface>.5))return b;
  }
 }
 function brush(bank,from,to,seen){
  const removed=strokeSnow(bank,from,to,25,seen,.32,1.45);
  if(removed>1&&drag&&!drag.swept){drag.swept=true;onStatus('소복한 눈 사이로 작은 길을 냈어요.',bank.isFloor?'sweep':'sill')}
  const speed=clamp((to-from)*2,-28,28);
  if(removed>0){
   if(bank.isFloor){
    if(drag?.bank===bank)drag.sweepMass=(drag.sweepMass||0)+removed/cell;
    else releaseSnow(to,surfaceY(bank,to)-3,removed/cell,speed,true);
   }else releaseSnow(to,surfaceY(bank,to)+2,removed/cell,speed,true);
  }
  if(removed>1)spawnPowder(to,surfaceY(bank,to)-2,Math.min(3,Math.ceil(removed/36)),speed,false);
 }
 let keeperClick=null;
 function filterKeeperClick(e){
  if(!keeperClick||!e.target.closest?.('#gnome')||e.detail===0)return;
  const c=keeperClick;keeperClick=null;
  if(performance.now()<=c.until&&Math.hypot(e.clientX-c.x,e.clientY-c.y)<30){
   e.preventDefault();e.stopImmediatePropagation();
  }
 }
 function pointerDown(e){
  if(drag){e.stopImmediatePropagation();return}
  if(e.button!==0||!e.isPrimary)return;
  keeperClick=null;
  const overKeeper=!!e.target.closest?.('#gnome');
  if(!overKeeper&&e.target.closest?.('button,input,textarea,select,a,label,[contenteditable=true],[data-no-snow-drag]'))return;
  if(e.pointerType==='touch')measure();
  const x=e.clientX,y=e.clientY,touch=e.pointerType==='touch';
  const obscured=ledges.some(b=>insideBody(b,x,y));
  const hit=!obscured&&[...balls].reverse().find(b=>Math.hypot(x-b.x,y-b.y)<b.r+(touch?12:4));
  if(overKeeper&&!hit)return;
  if(!overKeeper&&!hit&&deer&&outdoor()&&Math.hypot(x-deer.x,y-deer.y)<deerScale()*(touch?40:32)){
   if(deer.poked==null||skyClock-deer.poked>loopTime+.4){deer.poked=skyClock;onStatus('루돌프가 코를 반짝이며 한 바퀴 돌았어요.')}
   e.preventDefault();e.stopImmediatePropagation();return;
  }
  const sled=!overKeeper&&track&&!obscured&&!(hit&&Math.hypot(x-hit.x,y-hit.y)<hit.r)&&[...sleds].reverse().find(s=>!s.santa&&Math.abs(x-sledX(s))<25&&Math.abs(y-(s.y??runnerY(sledX(s)))+10)<(touch?20:13));
  if(sled){
   sled.v=0;drag={id:e.pointerId,sled,element:e.target,lastX:x,lastY:y,startY:y,lifted:sled.y!=null,offsetY:(sled.y??runnerY(sledX(sled)))-y,offsetX:sledX(sled)-x,at:e.timeStamp};
   try{e.target.setPointerCapture(e.pointerId)}catch{}
   e.preventDefault();e.stopImmediatePropagation();return;
  }
  const bank=hit?null:hitBank(x,y,touch);
  if(!bank&&!hit)return;
  e.preventDefault();e.stopImmediatePropagation();
  if(!hit&&mode==='roll'&&!packable(bank,x)){onStatus('여기는 눈이 아직 얇아요. 조금 더 소복이 쌓이면 굴릴 수 있어요.');return}
  const ball=hit?rootBall(hit):mode==='roll'?createBall(x,8,bank):null;
  const ballBank=ball?(ball.bed==='floor'?floor:levelByElement.get(ball.bed))||bank:null;
  if(!hit&&mode==='roll'&&!ball)return;
  drag={id:e.pointerId,bank,ball,hit,startX:x,startY:y,moved:false,lastX:x,ballBank,seen:new Set(),lifted:false,overKeeper,offsetX:ball?ball.x-x:0,offsetY:ball?ball.y-y:0,element:e.target};
  if(!ball)brush(bank,x,x,drag.seen);
  try{e.target.setPointerCapture(e.pointerId)}catch{}
  e.preventDefault();e.stopImmediatePropagation();
 }
 function pointerMove(e){
  pointer=e.pointerType==='touch'?null:{x:e.clientX,y:e.clientY};
  if(!drag||drag.id!==e.pointerId)return;
  const x=e.clientX,dx=x-drag.lastX;
  if(drag.sled){
   const s=drag.sled,pos=clamp(x+drag.offsetX,23,width-23);
   s.v=clamp((pos-sledX(s))*1000/Math.max(12,e.timeStamp-drag.at),-1100,1100);
   if(drag.startY-e.clientY>17)drag.lifted=true;
   if(drag.lifted){s.y=clamp(e.clientY+drag.offsetY,14,runnerY(pos));s.vy=clamp((e.clientY-drag.lastY)*1000/Math.max(12,e.timeStamp-drag.at),-800,800);s.spin=0;s.spinRate=0}
   const crossed=(drag.lastX<track.left&&pos>=track.left)||(drag.lastX>track.left+track.span&&pos<=track.left+track.span);
   if(crossed&&!drag.lifted){drag.kick=Math.abs(s.v);drag.crestAt=e.timeStamp}
   drag.lastY=e.clientY;
   s.u=pos/width;if(dx)s.face=Math.sign(dx);drag.at=e.timeStamp;drag.lastX=x;
   paint();e.preventDefault();e.stopImmediatePropagation();return;
  }
  if(Math.hypot(x-drag.startX,e.clientY-drag.startY)>3)drag.moved=true;
  if(drag.ball&&drag.moved){
   const b=drag.ball;
   if(!drag.rollSpoken&&!children(b)&&Math.abs(x-drag.startX)>16){drag.rollSpoken=true;onStatus('눈덩이를 데굴데굴 굴렸어요.','rollBall')}
   // Horizontal motion follows the bank even as the snow is collected under the ball.
   if(e.clientY<drag.startY-Math.max(23,b.r*.80))drag.lifted=true;
   b.bed=null;
   if(!drag.lifted&&drag.ballBank)rollAlong(b,drag.ballBank,x+drag.offsetX,drag.seen);
   else moveBall(b,x+drag.offsetX,e.clientY+drag.offsetY);
  }else if(drag.ball)return;
  else{
   const b=drag.bank,to=clamp(x,b.left,b.left+b.span),from=clamp(drag.lastX,b.left,b.left+b.span);
   if(e.clientY>=Math.min(drag.startY-20,surfaceY(b,to)-20)&&e.clientY<=rimY(b,to)+10)brush(b,from,to,drag.seen);
  }
  drag.lastX=x;e.preventDefault();e.stopImmediatePropagation();
 }
 function pointerEnd(e){
  if(!drag||e.pointerId!==drag.id)return;
  if(drag.sled&&(quiet()||paused()||e.type==='pointercancel'||e.timeStamp-drag.at>120))drag.sled.v=0;
  if(drag.sled){
   const s=drag.sled,canMerge=deer&&outdoor()&&drag.lifted&&e.type!=='pointercancel',near=canMerge&&Math.hypot(e.clientX-deer.x,e.clientY-deer.y)<44*deerScale();
   if(near&&flownCount()>=trainMax){
    s.y=null;s.spin=0;onStatus('행렬이 벌써 꽉 찼어요. 썰매는 다섯 대까지예요.');
   }else if(near){
    sleds.splice(sleds.indexOf(s),1);sleds.push(s);
    s.santa=true;s.y=null;syncSleds();deer.team=flownCount();
    onStatus(deer.team===1?'루돌프가 썰매를 끌고 밤하늘로 날아올랐어요!':deer.team<trainMax?'썰매가 한 대 더 붙었어요!':'썰매 다섯 대 행렬 완성!');saveSnow();
   }else if(quiet()||paused()||e.type==='pointercancel'){s.y=null;s.spin=0}
   else if(drag.lifted){const vy=e.timeStamp-drag.at>120?0:s.vy||0;s.spinRate=Math.sign(s.v||1)*Math.min(9,Math.abs(s.v)/55);s.vy=vy}
   else if(drag.kick>160&&s.v&&e.timeStamp-drag.crestAt<180)launch(s,drag.kick*.72);
  }
  if(drag.ball){
   if(!drag.moved&&drag.hit&&children(drag.ball)&&e.type!=='pointercancel'){
    tapSnowman(drag.ball);
   }else if(drag.moved){if(!drag.lifted&&drag.ballBank){rest(drag.ball,drag.ballBank);alignResting()}else dropped(drag.ball)}
  }
  if(drag.sweepMass)spreadSweptSnow(drag,drag.lastX);
  if(drag.overKeeper&&e.type==='pointerup')keeperClick={x:e.clientX,y:e.clientY,until:performance.now()+500};
  try{drag.element.releasePointerCapture(e.pointerId)}catch{}
  drag=null;e.preventDefault();e.stopImmediatePropagation();
 }
 function touchMove(e){if(drag&&e.cancelable)e.preventDefault()}
 function sweepSurface(){
  const bank=[...ledges].reverse().find(b=>b.depth.some(d=>d>1))||floor;
  const deepest=bank.depth.indexOf(Math.max(...bank.depth)),center=bank.left+deepest*cell;
  if(bank.depth[deepest]<.5){onStatus('아직 쓸어 낼 눈이 쌓이지 않았어요.');return false}
  brush(bank,clamp(center-44,bank.left,bank.left+bank.span),clamp(center+44,bank.left,bank.left+bank.span),new Set());
  onStatus(bank.isFloor?'눈밭의 눈을 살살 쓸어 냈어요.':'카드 위의 눈을 사르르 털어 냈어요.');paint();return true;
 }
 function makeSnowman(){
  if(balls.length>28){onStatus('눈밭에 친구들이 가득해요. 눈밭을 비우면 새 눈사람을 빚을 수 있어요.');return false}
  const volume=floor.depth.reduce((sum,d)=>sum+d*cell,0);
  if(volume<280){onStatus('눈밭에 눈이 조금 더 소복이 쌓이면 눈사람을 빚을 수 있어요.');return false}
  const r=clamp(Math.sqrt(volume)*.32,12,clamp(width*.031,18,29));
  const spots=Array.from({length:18},(_,i)=>width*(.12+.76*i/17));
  const score=x=>{
   const behind=ledges.some(b=>b.bottom>height-r*3.5&&x+r>b.left&&x-r<b.left+b.span);
   return (behind?-width:0)+(balls.length?Math.min(...balls.map(b=>Math.abs(b.x-x))):-Math.abs(x-width*.28));
  };
  const x=spots.sort((a,b)=>score(b)-score(a))[0];
  const bottom=createBall(x,r),head=createBall(x,r*.72);
  stack(head,bottom,false);
  const kept=Math.max(0,1-r*r/volume);for(let i=0;i<floor.depth.length;i++)floor.depth[i]*=kept;
  paint();return true;
 }
 function perchSnowman(el){
  measure();const bank=levelByElement.get(el);
  if(!bank)return false;
  const b=[...balls].reverse().find(part=>!part.base&&children(part)&&part.bed!==el);
  if(!b){onStatus('먼저 눈사람을 빚거나 눈덩이 둘을 쌓아 올려 주세요.');return false}
  const spots=Array.from({length:9},(_,i)=>bank.left+bank.span*(.12+.095*i));
  const placed=balls.filter(part=>part.bed===el);
  b.x=placed.length?spots.sort((a,c)=>Math.min(...placed.map(p=>Math.abs(c-p.x)))-Math.min(...placed.map(p=>Math.abs(a-p.x))))[0]:spots[4];
  rest(b,bank);alignResting();paint();onStatus('눈사람을 아래 선반 위에 사뿐히 올렸어요. 톡 건드리면 목도리 색이 바뀌어요.');return true;
 }
 function reset(){
  flakes.length=balls.length=powder.length=sleds.length=0;drag=null;deer=null;track=null;document.body.classList.remove('sled-found');passStart=skyClock+nextPass('first');floor.depth.fill(0);for(const b of ledges)b.depth.fill(0);
  onStatus('눈사람들과 작별하고 새하얀 눈밭을 펴 두었어요.');paint();
 }
 function dockBank(){
  return ledges.find(bank=>bank.element?.classList?.contains('tabs'));
 }
 function saveSnow(){
  if(!storageKey||!floor)return;
  const dock=dockBank(),depth=bank=>Array.from(bank.depth,v=>Math.round(v*4)/4);
  const snapshot={v:1,accumulation:2,floor:depth(floor),dock:dock?depth(dock):null,
   sleds:sleds.map(({u,face,santa})=>({u,face,santa:!!santa})),
   balls:balls.map(b=>({x:b.x/width,r:b.r,taps:b.taps||0,scarf:b.scarf||0,base:balls.indexOf(b.base),
    dock:!!dock&&b.bed===dock.element,u:b.u??.5}))};
  try{localStorage.setItem(storageKey,JSON.stringify(snapshot))}catch{}
 }
 function restoreSnow(){
  if(!storageKey)return;
  try{
   const s=JSON.parse(localStorage.getItem(storageKey));
   if(s?.v!==1||!Array.isArray(s.balls)||s.balls.length>30)return;
   function restoreBank(bank,data){
    if(!bank||!Array.isArray(data)||data.length<2||!data.every(Number.isFinite))return;
    for(let j=0;j<bank.depth.length;j++){
     const idx=Math.round((data.length-1)*j/(bank.depth.length-1));
     bank.depth[j]=clamp(data[idx],0,bank.isFloor?300:Math.max(24,bank.capacity[j]*2));
    }
   }
   const dock=dockBank();restoreBank(floor,s.floor);restoreBank(dock,s.dock);
   if(s.accumulation!==2&&Array.isArray(s.floor)){
    // Old saves contain single-cell peaks. Soften them once without reducing the stored total.
    const old=floor.depth.slice(),length=old.length;
    let sum=0;
    for(let j=0;j<length;j++){
     let amount=0;
     for(let k=-8;k<=8;k++)amount+=old[clamp(j+k,0,length-1)]*(9-Math.abs(k));
     floor.depth[j]=amount/81;sum+=floor.depth[j];
    }
    const was=old.reduce((a,b)=>a+b,0);
    if(sum>0)for(let j=0;j<length;j++)floor.depth[j]*=was/sum;
   }
   for(const saved of (Array.isArray(s.sleds)?s.sleds:[]).slice(0,30))if(Number.isFinite(saved?.u))sleds.push({u:clamp(saved.u,0,1),v:0,santa:saved.santa===true,face:saved.face===-1?-1:1});
   syncSleds();
   const restored=[];
   for(const part of s.balls){
    if(!part||![part.x,part.r,part.u].every(Number.isFinite)){restored.push(null);continue}
    const bank=part.dock&&dock?dock:floor;
    const b=createBall(bank===dock?bank.left+bank.span*clamp(part.u,0,1):width*clamp(part.x,0,1),clamp(part.r,4,maxBallRadius()),bank);
    b.taps=clamp(Math.trunc(Number(part.taps)||0),0,9);
    b.scarf=clamp(Number(part.scarf)||0,0,3);
    const base=restored[part.base];if(base&&!children(base)&&layers(rootBall(base))<3){b.base=base;b.bed=null}
    restored.push(b);
   }
   alignResting();
  }catch{}
 }
 const saveOnHide=()=>{if(document.hidden)saveSnow()};
 if(storageKey){window.addEventListener('pagehide',saveSnow);document.addEventListener('visibilitychange',saveOnHide)}
 let savedAt=0;
 const handlers={pointerdown:pointerDown,pointermove:pointerMove,pointerup:pointerEnd,pointercancel:pointerEnd,click:filterKeeperClick};
 for(const [type,handler] of Object.entries(handlers))window.addEventListener(type,handler,{capture:true,passive:false});
 window.addEventListener('touchstart',touchMove,{capture:true,passive:false});
 window.addEventListener('touchmove',touchMove,{capture:true,passive:false});
 measure();restoreSnow();for(let i=0;i<targetFlakes(clamp(Number(weather())||0,0,1));i++)newFlake(true);
 paint();frame=requestAnimationFrame(tick);
 return {flyby,setMode(value){mode=['auto','sweep','roll'].includes(value)?value:'auto'},shed,makeSnowman,perchSnowman,sweepSurface,reset,refresh:measure,destroy(){
  saveSnow();window.removeEventListener('pagehide',saveSnow);if(storageKey)document.removeEventListener('visibilitychange',saveOnHide);disposed=true;cancelAnimationFrame(frame);canvas.remove();for(const [type,handler] of Object.entries(handlers))window.removeEventListener(type,handler,true);
  window.removeEventListener('touchstart',touchMove,true);window.removeEventListener('touchmove',touchMove,true);
 }};
};
