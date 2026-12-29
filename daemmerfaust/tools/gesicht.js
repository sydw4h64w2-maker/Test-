// Zeichnet Anime-Gesichter: Augen, Brauen, Mund, Schrammen. 1 Einheit = 1 mm am Kopf, Mitte x=0, y ab Kinnhöhe 1540
import * as T from 'three';
const N=2048,cache=new Map();
export function gesicht(wer,a={}){
 const k=wer+JSON.stringify(a);if(cache.has(k))return cache.get(k);
 const c=document.createElement('canvas');c.width=c.height=N;const g=c.getContext('2d');g.scale(N/200,-N/200);g.translate(100,-200);g.lineJoin='round';g.lineCap='round';
 const{auf=1,wut=1,blick=[0,0],mund='zu',iris=1,schramme=0,schweiss=0,schatten=0,zu=0,glut=0}=a,held=wer=='held';
 const TI=held?'#2a0d14':'#1d1430',pf=(p,f,s,w)=>{g.beginPath();p();if(f){g.fillStyle=f;g.fill()}if(s){g.strokeStyle=s;g.lineWidth=w;g.stroke()}};
 const Y=held?113:114;
 if(schatten){const q=g.createLinearGradient(0,150,0,104);q.addColorStop(0,'rgba(60,15,60,.75)');q.addColorStop(.8,'rgba(60,15,60,.45)');q.addColorStop(1,'rgba(60,15,60,0)');g.fillStyle=q;g.fillRect(-90,100,180,60)}
 for(const s of[1,-1]){g.save();g.scale(s,1);const X=34.5,b=held?22:22.5,h=(held?14:12.4)*auf,w=wut; // innerer Winkel bei x=X-b
  // Augenform
  const oben=()=>{g.moveTo(X-b+1,Y-3.5-.8*w);g.bezierCurveTo(X-b+5,Y+h*(.62-.20*w),X-4,Y+h*(1.02-.12*w),X+4,Y+h*1.0);g.bezierCurveTo(X+b*.62,Y+h*.98,X+b-2,Y+h*.55,X+b+1,Y+h*.10+1.5)},unten=()=>{g.bezierCurveTo(X+b-1,Y-h*.55,X+b*.45,Y-h*.86,X+1,Y-h*.86);g.bezierCurveTo(X-b*.55,Y-h*.80,X-b+4,Y-h*.55,X-b+1,Y-3.5-.8*w)};
  if(!zu){pf(()=>{oben();unten()},'#fbf7f4');g.save();g.beginPath();oben();unten();g.clip();
   g.fillStyle='rgba(120,100,160,.42)';g.beginPath();oben();g.lineTo(X+b+3,Y+h*.2-3);g.bezierCurveTo(X+b*.5,Y+h*.42,X-b*.4,Y+h*.46-2,X-b,Y-6);g.fill();
   const ix=X-1.5+blick[0]*s*6,iy=Y+.6+blick[1]*5,rx=10*iris,ry=13.2*iris,q=g.createLinearGradient(0,iy+ry,0,iy-ry);(held?['#5a1408','#d8501c','#ffb63e']:['#241055','#6d3bd0','#c79bff']).forEach((f,i)=>q.addColorStop([.12,.55,1][i],f));
   if(glut){g.shadowColor=held?'#ff9a30':'#b06bff';g.shadowBlur=90*glut}
   g.beginPath();g.ellipse(ix,iy,rx,ry,0,0,7);g.fillStyle=q;g.fill();g.shadowBlur=0;g.lineWidth=1.5;g.strokeStyle=held?'#3a0a0c':'#180a3c';g.stroke();
   g.beginPath();held?g.ellipse(ix,iy+.8,3.6*iris,5.6*iris,0,0,7):g.ellipse(ix,iy+.5,2.3*iris,7.2*iris,0,0,7);g.fillStyle='#14060f';g.fill();
   g.fillStyle=held?'rgba(255,214,120,.85)':'rgba(222,196,255,.85)';g.beginPath();g.ellipse(ix,iy-ry*.56,rx*.55,ry*.24,0,0,7);g.fill();
   for(let i=0;i<9;i++){const t=Math.PI*(1.12+i*.095);g.strokeStyle=held?'rgba(255,190,90,.5)':'rgba(200,170,255,.5)';g.lineWidth=.5;g.beginPath();g.moveTo(ix+Math.cos(t)*rx*.55,iy+Math.sin(t)*ry*.55);g.lineTo(ix+Math.cos(t)*rx*.88,iy+Math.sin(t)*ry*.88);g.stroke()}
   g.restore();g.save();g.beginPath();oben();unten();g.clip();g.scale(s,1); // Glanzpunkte immer auf derselben Seite
   const jx=ix*s;g.fillStyle='#fff';g.beginPath();g.ellipse(jx-3.6,iy+5.2,3.2,4.1,-.3,0,7);g.fill();g.beginPath();g.ellipse(jx+3.8,iy-5.4,1.5,1.9,0,0,7);g.fill();g.restore();
   // Lidstrich: dick und spitz auslaufend
   pf(()=>{g.moveTo(X-b-1,Y-5-.8*w);g.bezierCurveTo(X-b+4,Y+h*(.66-.20*w)+1,X-5,Y+h*(1.06-.12*w)+3.0,X+4,Y+h+3.4);g.bezierCurveTo(X+b*.62,Y+h+3.2,X+b,Y+h*.6+3,X+b+6,Y+h*.35+4.5);g.bezierCurveTo(X+b+2.5,Y+h*.2+1,X+b+2,Y,X+b+.5,Y-h*.25);g.bezierCurveTo(X+b-2,Y+h*.42,X+b*.6,Y+h*.90,X+4,Y+h*.88);g.bezierCurveTo(X-4,Y+h*(.90-.12*w),X-b+6,Y+h*(.50-.20*w),X-b-1,Y-5-.8*w)},TI);
   pf(()=>{g.moveTo(X-6,Y-h*.86-.4);g.bezierCurveTo(X+3,Y-h*.98,X+b*.6,Y-h*.75,X+b-1.5,Y-h*.32)},0,TI,1.15);
   pf(()=>{g.moveTo(X-b+7,Y+h*.86+3.4);g.bezierCurveTo(X-2,Y+h+7.2,X+b*.6,Y+h+7.4,X+b-1,Y+h*.7+6.4)},0,'rgba(150,60,60,.6)',.8);
   if(!held)for(const[u,v]of[[b+1,h*.35],[b-3,h*.72]])pf(()=>{g.moveTo(X+u,Y+v+1);g.lineTo(X+u+6,Y+v+3.5);g.lineTo(X+u-2,Y+v+2.6)},TI);
  }else pf(()=>{const u=zu==2?-1:1;g.moveTo(X-b+2,Y-1);g.quadraticCurveTo(X,Y-9*u,X+b,Y+1);g.quadraticCurveTo(X,Y-5.4*u,X-b+2,Y-1)},TI,TI,1.6);
  // Brauen
  const by=Y+(held?18.5:18)+h*.18-w*3.6,bw=held?4.6:3.0,k=held?'#8b1624':'#8288b4';pf(()=>{g.moveTo(X-b-1,by-6.5*w-1);g.lineTo(X-b+.5,by-6.5*w+bw);g.quadraticCurveTo(X+2,by+5.5+bw,X+b+7,by+3.0);g.quadraticCurveTo(X+3,by+4.2,X-b-1,by-6.5*w-1)},k,TI,.7);
  if(w>.8){pf(()=>{g.moveTo(X-b-4.5,by-3);g.lineTo(X-b-7,by+4)},0,'rgba(150,60,70,.75)',.9)}
  if(schramme)pf(()=>{for(let i=0;i<3;i++){const x=43+i*4.2,y=84+i*1.5;g.moveTo(x*(1),y);g.lineTo(x-6,y+8)}},0,s>0?'rgba(190,40,45,.85)':'rgba(190,40,45,0)',1.3);
  g.restore()}
 // Nase
 pf(()=>{g.moveTo(1.5,80.5);g.lineTo(5.0,79.6);g.lineTo(2.4,78.6)},'rgba(150,60,60,.75)');
 // Mund
 const my=55;const dick=1.5;
 if(mund=='zu'){pf(()=>{g.moveTo(-11,my);g.quadraticCurveTo(0,my+2.2,11,my-.4)},0,TI,dick);pf(()=>{g.moveTo(-4,my-6);g.lineTo(4,my-6)},0,'rgba(150,60,60,.5)',.9)}
 if(mund=='grinsen'){pf(()=>{g.moveTo(-13,my+1);g.quadraticCurveTo(2,my-4,17,my+6);g.quadraticCurveTo(5,my-9,-13,my+1)},'#fff',TI,1.4);pf(()=>{g.moveTo(17,my+6);g.lineTo(20,my+8.5)},0,TI,1.6)}
 if(mund=='laecheln'){pf(()=>{g.moveTo(-14,my+3);g.quadraticCurveTo(1,my-6,15,my+4)},0,TI,1.6)}
 if(mund=='lachen'){g.save();g.translate(0,my);g.scale(1.35,1.3);g.translate(0,-my-1);pf(()=>{g.moveTo(-17,my+6);g.quadraticCurveTo(0,my+1,17,my+6);g.bezierCurveTo(13,my-13,-13,my-13,-17,my+6)},'#7a1424',TI,1.5);pf(()=>{g.moveTo(-15,my+5);g.quadraticCurveTo(0,my+.6,15,my+5);g.lineTo(13,my+1);g.quadraticCurveTo(0,my-3,-13,my+1)},'#fff');pf(()=>{g.ellipse(0,my-7,7,3,0,0,7)},'#e0656a');g.restore()}
 if(mund=='zaehne'){pf(()=>{g.moveTo(-16,my+4);g.lineTo(15,my+5);g.lineTo(18,my-3);g.lineTo(12,my-8);g.lineTo(-12,my-8);g.lineTo(-18,my-2);g.closePath()},'#fff',TI,1.7);pf(()=>{g.moveTo(-17,my-1.8);g.lineTo(17,my-1.2);for(let i=-3;i<4;i++){g.moveTo(i*4.4,my+4);g.lineTo(i*4.2,my-7.6)}},0,'rgba(60,30,60,.8)',.8)}
 if(mund=='schrei'){pf(()=>{g.moveTo(-17,my+9);g.bezierCurveTo(-6,my+14,7,my+14,18,my+10);g.bezierCurveTo(20,my-3,14,my-19,0,my-20);g.bezierCurveTo(-14,my-19,-20,my-4,-17,my+9)},'#5c0c1c',TI,1.9);g.save();g.clip();pf(()=>{g.ellipse(0,my-15,12,8,0,0,7)},'#e2636a');pf(()=>{g.moveTo(-20,my+16);g.lineTo(20,my+16);g.lineTo(17,my+6.5);g.quadraticCurveTo(0,my+9.5,-16,my+6)},'#fff');pf(()=>{g.moveTo(-14,my+6);g.lineTo(-11,my+1);g.lineTo(-8.5,my+7);g.moveTo(14,my+6.5);g.lineTo(11.4,my+1.5);g.lineTo(9,my+7.5)},'#fff');g.restore();pf(()=>{g.moveTo(-17,my+9);g.bezierCurveTo(-6,my+14,7,my+14,18,my+10);g.bezierCurveTo(20,my-3,14,my-19,0,my-20);g.bezierCurveTo(-14,my-19,-20,my-4,-17,my+9)},0,TI,1.9)}
 if(mund=='treffer'){pf(()=>{g.moveTo(-12,my+3);g.bezierCurveTo(-3,my+10,10,my+9,15,my+2);g.bezierCurveTo(12,my-10,-8,my-13,-12,my+3)},'#5c0c1c',TI,1.7);pf(()=>{g.moveTo(-9,my+4.6);g.bezierCurveTo(-2,my+8,8,my+7.4,12,my+3);g.lineTo(9,my+1);g.lineTo(-7,my+1.6)},'#fff')}
 if(mund=='aah'){pf(()=>{g.moveTo(-8,my+2);g.quadraticCurveTo(0,my+5,8,my+2);g.quadraticCurveTo(5,my-7,0,my-7);g.quadraticCurveTo(-6,my-7,-8,my+2)},'#6a1020',TI,1.4)}
 if(schramme>1)pf(()=>{g.moveTo(12,my-2);g.quadraticCurveTo(14.5,my-9,13,my-15);g.quadraticCurveTo(17,my-10,16,my-1)},'#c3202c','#7a0f1c',.6);
 if(schweiss)for(const[x,y,r]of[[62,120,3.4],[-58,92,2.6]])pf(()=>{g.moveTo(x,y+r*2.4);g.quadraticCurveTo(x+r*1.4,y,x,y-r);g.quadraticCurveTo(x-r*1.4,y,x,y+r*2.4)},'rgba(235,248,255,.95)','#5f7ea8',.8);
 const t=new T.CanvasTexture(c);t.colorSpace=T.NoColorSpace;t.generateMipmaps=true;t.minFilter=T.LinearMipmapLinearFilter;t.anisotropy=8;t.premultiplyAlpha=true;cache.set(k,t);return t}
