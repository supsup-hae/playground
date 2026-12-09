/* Real pointer/touch and canvas regression checks. The probe is injected into a disposable copy only. */
const {chromium}=require('playwright'), fs=require('node:fs'), os=require('node:os'), path=require('node:path');
const {pathToFileURL}=require('node:url'), assert=require('node:assert/strict');
const input=process.env.ATELIER_TEST_HTML||path.join(__dirname,'..','assets','solstice-atelier.html');
const temp=fs.mkdtempSync(path.join(os.tmpdir(),'atelier-hops-'));
const html=path.join(temp,'solstice-atelier.html');
const needle=' measure();restoreSnow();for(let i=0;i<targetFlakes';
const probe=` window.snowProbe={
   read:()=>({w:width,h:height,track:track?{...track,element:undefined,depth:undefined,flow:undefined}:null,
    ledges:ledges.map(k=>k.element.className),total:floor.depth.reduce((a,b)=>a+b,0),
    trace:traces?{at:traces.at,preview:traces.preview}:null,seen:tracesSeen,
    balls:balls.map(({x,y,r,bed})=>({x,y,r,bed:!!bed})),
    sleds:sleds.map(s=>({u:s.u,v:s.v})),contour:Array.from({length:width+1},(_,x)=>surfaceY(floor,x))}),
   saved:()=>{saveSnow();return JSON.parse(localStorage.getItem(storageKey))},
   limit:()=>Array.from(floor.capacity,(_,j)=>floorLimit(floor,j)),
   pour:(x,mass)=>deposit(floor,x,mass),
  };
`;
const source=fs.readFileSync(input,'utf8');
assert.equal(source.split(needle).length,2);
fs.writeFileSync(html,source.replace(needle,probe+needle));
const testUrl=pathToFileURL(html).href;
async function collect(p,seed){
 await p.addInitScript((seed)=>{
  if(seed)localStorage.setItem('atelier:snow:v1:'+location.pathname,JSON.stringify(seed));
  const c=CanvasRenderingContext2D.prototype;
  const erase=c.clearRect;
  const d=c.drawImage;
  const el=c.ellipse;
  let active={};
  window.frames=[];
  c.clearRect=function(...args){
   if(this.canvas.id==='atelier-snowfield'){
    if(active.bird||active.tracks?.length)window.frames.push(active);
    if(window.frames.length>1000)window.frames.shift();
    active={at:performance.now(),tracks:[]};
   }
   return erase.apply(this,args);
  };
  c.drawImage=function(image,...args){
   if(this.canvas.id==='atelier-snowfield'&&image.width===306&&image.height===177&&args[0]===-64){
    const m=this.getTransform();active.bird=[m.e,m.f];active.alpha=this.globalAlpha;
   }
   return d.call(this,image,...args);
  };
  c.ellipse=function(x,y,rx,ry,...args){
   if(this.canvas.id==='atelier-snowfield'&&x===-.33&&rx===1.46&&ry===1.13&&active.tracks){
    const m=this.getTransform();active.tracks.push([m.e,m.f]);
   }
   return el.call(this,x,y,rx,ry,...args);
  };
 },seed);
}
async function makePage(browser,opts,seed){
 const p=await browser.newPage(opts);
 p.setDefaultTimeout(8000);
 const errors=[];p.on('pageerror',e=>errors.push(e.message));
 await collect(p,seed);await p.goto(testUrl);await p.waitForFunction(()=>window.snowProbe);
 return [p,errors];
}
async function openSnow(p){
 // The keeper guides snow play in its bubble; these checks drive the tool panel directly.
 await p.evaluate(()=>document.getElementById('snow-launch').click());
}
const base={v:1,accumulation:2,floor:Array(245).fill(9),dock:Array(20).fill(12),sleds:[],balls:[]};
function slopes(st){
 const mid=Math.floor(st.w*.5);let delta=0;
 for(let i=mid-180;i<mid+180;i++)delta=Math.max(delta,Math.abs(st.contour[i]-st.contour[i+1]));
 return delta;
}
(async()=>{
 const launch={args:['--no-sandbox','--disable-dev-shm-usage']};
 if(process.env.CHROMIUM_PATH)launch.executablePath=process.env.CHROMIUM_PATH;
 const browser=await chromium.launch(launch);
 try{
   const [p,errors]=await makePage(browser,{viewport:{width:1764,height:1100},reducedMotion:'reduce'},base);
   const initial=await p.evaluate(()=>snowProbe.read());
   assert.ok(!initial.ledges.some(el=>el.includes('tabs')),'hidden dock made a separate snow ledge');
   assert.ok(initial.total>9*(Math.ceil(1764/8)+1),'old dock snow was discarded');
   assert.ok(Math.abs(initial.total-(9*(Math.ceil(1764/8)+1)+240))<.015,'old dock snow mass mismatch');
   assert.ok(slopes(initial)<1.6,'center snow has a sudden edge');
   if(process.env.SNOW_TEST_SCREENSHOTS)await p.screenshot({path:path.join(process.env.SNOW_TEST_SCREENSHOTS,'center-before-sled.png'),clip:{x:540,y:970,width:685,height:130}});
   const saved=await p.evaluate(()=>snowProbe.saved());assert.equal(saved.dock,null,'migration would repeat next reload');
   assert.ok(Math.abs(saved.floor.reduce((a,b)=>a+b,0)-initial.total)<7,'persistence changed excess mass');
   // The real snow-rolling control must still make and grow a ball over the former dock.
   await openSnow(p);await p.locator('[data-snow-mode="roll"]').click();
   const y=Math.round(initial.contour[800])+2;
   await p.mouse.move(800,y);await p.mouse.down();await p.mouse.move(960,y,{steps:12});await p.mouse.up();
   const rolled=await p.evaluate(()=>snowProbe.read());
   assert.equal(rolled.balls.length,1);assert.ok(rolled.balls[0].r>8&&rolled.balls[0].x>=955);
   assert.deepEqual(errors,[]);await p.close();
   const [sled,e2]=await makePage(browser,{viewport:{width:1764,height:1100},reducedMotion:'reduce'},{...base,dock:null,sleds:[{u:.5,face:1}]});
   const ramp=await sled.evaluate(()=>snowProbe.read());
   assert.ok(ramp.track?.integrated);
   assert.ok(ramp.contour[882]<ramp.contour[500]-18,'sled ramp no longer raises the floor');
   assert.ok(slopes(ramp)<1.4,'sled ramp has a cliff');
   if(process.env.SNOW_TEST_SCREENSHOTS)await sled.screenshot({path:path.join(process.env.SNOW_TEST_SCREENSHOTS,'center-with-sled.png'),clip:{x:540,y:970,width:685,height:130}});
   await sled.mouse.move(882,ramp.contour[882]-10);
   await sled.mouse.down();await sled.mouse.move(1070,ramp.contour[882]-10,{steps:10});await sled.mouse.up();
   assert.ok((await sled.evaluate(()=>snowProbe.read())).sleds[0].u>.59,'sled cannot cross the integrated ramp');
   await openSnow(sled);
   await sled.locator('#snow-tools [data-clear]').click();await sled.locator('#snow-tools [data-clear]').click();
   const cleared=await sled.evaluate(()=>({s:snowProbe.read(),saved:snowProbe.saved(),classPresent:document.body.classList.contains('sled-found')}));
   assert.equal(cleared.s.track,null);assert.equal(cleared.classPresent,false);assert.deepEqual(cleared.saved.sleds,[]);
   assert.deepEqual(e2,[]);await sled.close();
   for(const options of [
    {viewport:{width:1440,height:900}},
    {viewport:{width:390,height:844},isMobile:true,hasTouch:true},
    {viewport:{width:390,height:844},isMobile:true,hasTouch:true,reducedMotion:'reduce'},
   ]){
    const w=options.viewport.width,reduce=options.reducedMotion==='reduce';
    const [p,errors]=await makePage(browser,options,{...base,dock:null});
    // Use controls and a real sweep, not only the rehearsal shortcut.
    await p.locator('[data-scene="after"]').click();await openSnow(p);await p.locator('[data-snow-mode="sweep"]').click();
    const s=await p.evaluate(()=>snowProbe.read()),x0=Math.round(w*.29),x1=Math.round(w*.59),y=s.h-9;
    if(!options.hasTouch){
     await p.mouse.move(x0,y);await p.mouse.down();await p.mouse.move(x1,y,{steps:6});
     await p.evaluate(()=>window.dispatchEvent(new PointerEvent('lostpointercapture',{pointerId:1,bubbles:true})));
     await p.mouse.up();
     assert.equal((await p.evaluate(()=>snowProbe.read())).trace,null,'cancelled sweep triggered the discovery');
    }
    if(options.hasTouch){
     const dev=await p.context().newCDPSession(p);
     await dev.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x:x0,y}]});
     for(let i=1;i<=12;i++)await dev.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[{x:Math.round(x0+(x1-x0)*i/12),y}]});
     await dev.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
    }else{await p.mouse.move(x0,y);await p.mouse.down();await p.mouse.move(x1,y,{steps:16});await p.mouse.up();}
    await p.waitForFunction(()=>window.frames.some(f=>f.tracks?.length===10),null,{timeout:10000});
    const frames=await p.evaluate(()=>window.frames);
    const firstBird=frames.find(f=>f.bird&&f.alpha>.07),firstPrint=frames.find(f=>f.tracks.length);
    assert.ok(firstBird&&firstPrint&&firstPrint.at-firstBird.at>(reduce?350:550),'prints appear before landing');
    assert.ok(firstBird.bird[0]<w*.50);
    if(!reduce){
     for(const n of [2,4,6,8,10])assert.ok(frames.some(f=>f.tracks.length===n),'hops must leave one pair at a time');
     const last=frames.find(f=>f.tracks.length===10);
     assert.ok(last.bird[0]-firstBird.bird[0]>=w*.10,'bird did not hop along the path');
     assert.ok(Math.abs(last.bird[0]-(last.tracks[8][0]+last.tracks[9][0])/2)<4,'last pair does not land under the bird');
    }
    assert.deepEqual(errors,[]);
    const stem=w+'-'+(reduce?'reduced':'motion');
    if(process.env.SNOW_TEST_SCREENSHOTS)await p.screenshot({path:path.join(process.env.SNOW_TEST_SCREENSHOTS,stem+'.png'),clip:{x:0,y:s.h-190,width:Math.min(w,660),height:190}});
    await p.close();
    console.log('PASS first bird, then '+(reduce?'static':'paired hop')+' footprints:',stem);
   }
   // A tall saved hill is cut down on load, shed snow cannot climb past the ceiling, and the thaw button melts it all.
   for(const reducedMotion of ['reduce','no-preference']){
    const [hill,he]=await makePage(browser,{viewport:{width:390,height:844},isMobile:true,hasTouch:true,reducedMotion},{...base,dock:null,floor:Array(50).fill(260),balls:[{x:.3,r:14,u:.3}]});
    const loaded=await hill.evaluate(()=>({s:snowProbe.read(),limit:snowProbe.limit()}));
    assert.ok(loaded.s.contour.every(y=>loaded.s.h-y<=Math.max(...loaded.limit)+.5),'saved hill was not cut down');
    await hill.evaluate(()=>{for(let i=0;i<40;i++)snowProbe.pour(195,400)});
    const poured=await hill.evaluate(()=>({s:snowProbe.read(),limit:snowProbe.limit()}));
    assert.ok(poured.s.h-Math.min(...poured.s.contour)<=Math.max(...poured.limit)+.5,'shed snow piled past the ceiling');
    const melt=hill.locator('#snow-melt');
    assert.equal(await melt.isVisible(),true);
    const box=await melt.boundingBox();assert.ok(box.x+box.width>=375&&box.y<=20,'thaw button is not in the top-right corner');
    await melt.tap();
    await hill.waitForFunction(()=>snowProbe.read().total<.01,null,{timeout:5000});
    assert.equal((await hill.evaluate(()=>snowProbe.read())).balls.length,1,'the thaw removed a snowball');
    // Falling snow lays the usual thin layer back down right after the thaw, without a reload, and no more than that.
    await hill.waitForFunction(()=>snowProbe.read().total>40,null,{timeout:15000});
    await hill.waitForTimeout(20000);
    const settled=await hill.evaluate(()=>snowProbe.saved().floor);
    assert.ok(Math.max(...settled)<=12,'the thin layer grew back into a hill');
    assert.deepEqual(he,[]);await hill.close();
   }
   console.log('PASS floor ceiling, saved hill cut, thaw button');
   const [replay,re]=await makePage(browser,{viewport:{width:390,height:844},isMobile:true,hasTouch:true,reducedMotion:'reduce'},{...base,dock:null});
   await replay.locator('[data-scene="after"]').click();
   for(let i=0;i<2;i++){
    await openSnow(replay);
    await replay.getByRole('button',{name:'뱁새 장면 미리보기'}).click();
    await replay.waitForFunction(()=>snowProbe.read().trace?.preview===true);
    assert.equal((await replay.evaluate(()=>snowProbe.read())).seen,false,'rehearsal used up the real discovery');
   }
   assert.deepEqual(re,[]);await replay.close();
   console.log('PASS continuous center, legacy snow migration, rolling, sled crossing and reset, replay isolation');
 }finally{await browser.close();fs.rmSync(temp,{recursive:true,force:true});}
})().catch(e=>{console.error(e);process.exitCode=1});
