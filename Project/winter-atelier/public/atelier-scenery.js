/* A fixed camera in the room or clearing. All architecture and landscape textures use glyphs. */
window.WinterScenery = (() => {
 const tau=Math.PI*2;
 const noise=n=>{const v=Math.sin(n*73.91+19.4)*43758.5;return v-Math.floor(v)};
 function mist(c,x,y,r,color){const g=c.createRadialGradient(x,y,0,x,y,r);g.addColorStop(0,color);g.addColorStop(1,'transparent');c.fillStyle=g;c.fillRect(x-r,y-r,2*r,2*r)}
 function build(c,w,h,theme,options){
  const indoor=theme==='hearth',step=Math.max(4,Math.min(9,w/175)),row=step*1.47;
  const horizon=indoor?.69:.61,forest=theme==='forest',seed=theme==='night'?37:2;
  const g=c.createLinearGradient(0,0,0,h);
  (indoor?['#151219','#38272b','#261c24']:['#071322','#182f43','#233949']).forEach((color,i)=>g.addColorStop(i/2,color));
  c.fillStyle=g;c.fillRect(0,0,w,h);c.font=row+'px monospace';c.textBaseline='middle';c.textAlign='center';
  const put=(x,y,ch,color)=>{c.fillStyle=color;c.fillText(ch,x,y)};
  const hearth={x:.82*w,y:h*.59,rx:Math.min(w*.113,h*.14),ry:h*.095};
  const panelLeft=.18,panelRight=.83;
  if(indoor){
   const fx=hearth.x/w,fy=hearth.y/h,rx=hearth.rx/w,ry=hearth.ry/h;
   c.fillStyle='#172a38';c.fillRect(w*.197,h*.255,w*.225,h*.28);
   mist(c,w*.30,h*.37,Math.min(w*.095,h*.115),'rgba(140,179,193,.16)');
   c.fillStyle='#211a20';c.fillRect(hearth.x-hearth.rx*.76,hearth.y-hearth.ry*.47,hearth.rx*1.52,hearth.ry*1.42);
   for(let j=0;j<h/row;j++)for(let i=0;i<w/step;i++){
    const x=(i+.5)*step/w,y=(j+.5)*row/h,n=noise(i+j*581),side=x<panelLeft?(panelLeft-x)/panelLeft:x>panelRight?(x-panelRight)/(1-panelRight):0;
    const ceiling=.16-.135*side,floor=horizon+.15*side;
    let ch,col;
    if(y<ceiling){const beam=(x-.49)/Math.max(.08,.43-y);ch=Math.abs(beam*4-Math.round(beam*4))<.1?'#':'/';col=ch==='#'?'#6f5146':'#40323a'}
    else if(y>floor){
     const d=(y-horizon)/(.99-horizon),boards=(x-.49)/Math.max(.08,d)*9;
     const seam=Math.abs(boards-Math.round(boards))<.055;
     ch=seam?'|':n>.73?'~':'-';col=seam?'#85654e':n>.63?'#624b43':'#47383a';
     if(Math.abs(x-.50)<.33*d&&y<.94&&y>.74){ch=(i+j)%6<2?'x':':';col=(i+j)%6<2?'#835a47':'#583b40'}
    }else{
     const log=(y-ceiling)/(floor-ceiling)*14,grain=Math.sin(i*.17+j*.9)+Math.sin(i*.052+j);
     ch=log%1<.17?'=':n>.85?'o':grain>.5?'~':'-';col=log%1<.17?'#815b48':n>.55?'#5e4440':'#48363a';
     if(Math.abs(x-panelLeft)<.009||Math.abs(x-panelRight)<.009){ch='H';col='#82654e'}
     // Snowy sash window set into the rear wall.
     if(x>.197&&x<.422&&y>.255&&y<.535){
      const wx=(x-.197)/.225,wy=(y-.255)/.28;
      const frame=wx<.045||wx>.955||wy<.047||wy>.95||Math.abs(wx-.5)<.027||Math.abs(wy-.53)<.023;
      ch=frame?(Math.abs(wx-.5)<.03?'|':'='):wy>.67+.10*Math.cos(wx*24)?'^':n>.94?'*':'.';
      col=frame?'#987452':ch==='*'?'#bdc6bd':ch==='^'?'#536f7a':'#294452';
     }
    }
    const bx=(x-fx)/rx,by=(y-fy)/ry;
    if(Math.abs(bx)<1.20&&by> -3.6&&by<1.18){
     const wide=by>-1.48?1.2:Math.max(.53,.97+(by+1.48)*.18);
     if(Math.abs(bx)<wide){
      const course=Math.floor(by*8);ch=(by*8-Math.floor(by*8)<.22||((bx+2)*5+(course&1)*.5)%1<.14)?'=':n>.6?'#':'%';
      col=ch==='='?'#7b6c63':n>.6?'#5c5557':'#443d43';
      if(by>-.67&&by<.95&&Math.abs(bx)<.77&&by>-.69+.39*bx*bx){ch='.';col='#251d22'}
      if(Math.abs(by+1.38)<.1||Math.abs(by-1.10)<.08){ch='=';col='#af8563'}
     }
    }
    // Leave breathing room behind the crown while retaining the window and masonry.
    const central=Math.max(0,1-Math.abs(x-.5)/.37);
    if('~o-:x/'.includes(ch)&&n<.28+.52*central)continue;
    put((i+.5)*step,(j+.5)*row,ch,col);
   }
  }else{
   // Distant rock faces, wind-carved snow and a trail narrowing at the horizon.
   for(let j=0;j<h/row;j++)for(let i=0;i<w/step;i++){
    const x=(i+.5)*step/w,y=(j+.5)*row/h,n=noise(i+j*539+seed);
    const ridge=.49+.035*Math.sin(x*13+.4)+.039*Math.sin(x*21)-.045*Math.abs(Math.sin(x*29));
    let ch,color;
    if(y<ridge){if(n<.985)continue;ch=n>.998?'+':'.';color=n>.998?'#aebfbc':'#5b7383'}
    else if(y<horizon){ch=y-ridge<.017?'/':Math.sin(x*34+y*13)>.3?'%':':';color=y-ridge<.017?'#8b9eaf':ch==='%'?'#41596c':'#34495f'}
    else{const d=(y-horizon)/(1-horizon),trail=Math.abs(x-.50-.12*Math.sin(d*4))<.012+.19*d*d;
     if(n<(trail?.39:.57))continue;ch=n>.94?'~':trail?'-':'.';color=trail?'#78898d':n>.9?'#627780':'#415866'}
    put((i+.5)*step,(j+.5)*row,ch,color);
   }
   if(options.moon){
    const mx=w*.77,my=h*.171,r=Math.min(w*.052,h*.071);
    mist(c,mx,my,r*2.45,'rgba(190,214,211,.13)');
    for(let yy=-r;yy<=r;yy+=row*.70)for(let xx=-r;xx<=r;xx+=step*.72){
     const d=Math.hypot(xx,yy)/r;if(d>1)continue;
     const crater=Math.cos(xx/r*9+yy/r*4)+Math.sin(yy/r*13);
     put(mx+xx,my+yy,crater>1?'o':d>.92?'+':':',crater>1?'#899b9e':d>.92?'#e6e7ca':'#becdcb');
    }
   }
   function pine(cx,foot,high,span,k,layer){
    const size=Math.max(4,Math.min(14,high/19)),dx=size*.61,dy=size*.91;
    c.font=size+'px monospace';
    const tone=[['#344e60','#405f6a','#718792'],['#223e49','#36575a','#829491'],['#152f38','#2e4a4b','#92a6a0'],['#10282f','#234046','#80978f']][layer];
    for(let y=0;y<=high;y+=dy){
     const t=y/high,skew=Math.sin(t*3+k)*span*.07;
     const radius=span*(.025+.93*t)*(.69+.31*((t*7+k*.13)%1));
     for(let x=-radius;x<=radius;x+=dx){
      const n=noise(Math.round(x/dx)+Math.round(y/dy)*73+k*289);
      if(n<.1&&Math.abs(x)>radius*.58)continue;
      const frost=n>.76&&x<radius*.55&&((t*7+k*.13)%1)>.57;
      put(cx+skew+x,foot-high+y,frost?'*':x<0?'/':x>dx?'\\':'Y',tone[frost?2:n>.48?1:0]);
     }
    }
    put(cx,foot+dy,'H',tone[0]);
   }
   const layers=forest?4:2;
   for(let l=0;l<layers;l++){
    const count=forest?[30,18,9,4][l]:[26,8][l];
    for(let i=0;i<count;i++){
     const k=i+61*l+seed,x=(i+noise(k)*.86)/count;
     if(forest&&l===1&&x>.38&&x<.62)continue;
     if(l>=2&&x>.28&&x<.72)continue;
     const size=h*(.048+.075*l+(l===3?.12:0))*(.70+.59*noise(k+21));
     pine(x*w,h*(horizon+.026*l*l+.035*noise(k+16)),size,size*(.22+.11*noise(k+9)),k,l);
    }
   }
  }
  if(indoor||forest){
   const shade=c.createLinearGradient(0,0,w,0);
   for(const [at,alpha] of [[0,.20],[.23,.32],[.42,.62],[.58,.62],[.77,.32],[1,.20]])
    shade.addColorStop(at,'rgba(7,15,22,'+alpha+')');
   c.fillStyle=shade;c.fillRect(0,0,w,h);
  }
  c.textAlign='start';
  return {hearth,indoor,fire:options.fire,curtain:!indoor&&options.aurora?curtain(w,h):null};
 }
 function curtain(w,h){
  const tile=document.createElement('canvas');tile.width=Math.min(1100,w);tile.height=Math.max(24,Math.ceil(tile.width*h/w*.36));
  const c=tile.getContext('2d'),a=tile.width,b=tile.height,step=Math.max(4,a/140);
  c.font=step*1.65+'px monospace';
  for(let x=0;x<a;x+=step){
   const t=x/a,z=.57+.21*Math.sin(t*8)+.097*Math.sin(t*19),tall=.16+.18*(1+Math.cos(t*17));
   for(let j=0;j<13;j++){
    const f=j/13;c.fillStyle=j<3?'#8be7bd':j>8?'#9b8fbc':'#72c4c0';c.globalAlpha=(1-f*.85)**1.45*(.34+.52*(.5+.5*Math.sin(t*83)));
    c.fillText(j<2?'~':j<6?'|':':',x+f*step*1.4,(z-f*tall)*b);
   }
  }
  return tile;
 }
 function light(c,scene,w,h,time){
  if(!scene)return;
  if(scene.curtain){
   const a=scene.curtain;
   for(let x=0;x<a.width;x+=12){
    const sw=Math.min(12,a.width-x),dy=h*.014*Math.sin(x/a.width*9+time*.21);
    c.drawImage(a,x,0,sw,a.height,x/a.width*w,h*.055+dy,sw/a.width*w+.2,h*.36);
   }
  }
  if(!scene.indoor||!scene.fire)return;
  const {x,y,rx,ry}=scene.hearth,pulse=.62+.13*Math.sin(time*2.6)+.07*Math.sin(time*5.1+.7);
  c.save();mist(c,x,y,Math.max(w*.38,rx*4),'rgba(239,123,48,'+(.09*pulse)+')');
  c.save();c.translate(x-rx*.29,y+ry*1.62);c.scale(1,.20);
  mist(c,0,0,rx*2.45,'rgba(236,149,78,'+(.20*pulse)+')');c.restore();
  c.translate(x,y+ry*.81);c.scale(rx,ry);const g=c.createRadialGradient(0,0,0,0,0,1.35);
  g.addColorStop(0,'rgba(255,142,53,.29)');g.addColorStop(1,'transparent');c.fillStyle=g;c.fillRect(-1.35,-1.35,2.7,2.7);c.restore();
  c.save();c.globalAlpha*=.78;c.textAlign='center';const font=Math.max(5,rx*.12);c.font='bold '+font+'px monospace';
  for(let i=-7;i<=7;i++){
   const u=i/8,flame=(1-Math.abs(u))*(.65+.26*Math.sin(time*3.8+i*.83)+.17*Math.sin(time*6+i));
   for(let j=0;j<=flame*10;j++){c.fillStyle=j<2?'#fff1aa':j<5?'#e8a25c':'#bf653d';c.fillText(j<2?'#':j<5?'v':'^',x+u*rx*.78+Math.sin(time*3+j)*j*.37,y+ry*(.79-j*.13))}
  }
  c.restore();
 }
 return {build,light};
})();
