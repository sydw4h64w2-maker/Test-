// Block-Gesichter der beiden Figuren: gleiche Rechteck-Augen wie in den Vorlagen, dazu Mimik. Einheit = Stud, Mitte = Kopfmitte
import * as T from 'three';
const N=1536,cache=new Map();
export function gesicht(wer,a={}){
 const key=wer+JSON.stringify(a);if(cache.has(key))return cache.get(key);
 const c=document.createElement('canvas');c.width=c.height=N;const g=c.getContext('2d');g.scale(N/1.25,-N/1.25);g.translate(.625,-.625);g.lineJoin='round';g.lineCap='round';
 const{auf=1,wut=1,blick=[0,0],mund='zu',iris=1,zu=0,glut=0,schramme=0,schweiss=0}=a,S=wer=='sonne',Y=S?-.02:-.05,TI=S?'#0b0a14':'#0a0810';
 const R=(x,y,b,h,f,r=.018,w=0)=>{g.save();g.translate(x,y);g.rotate(w*Math.PI/180);g.beginPath();g.roundRect(-b/2,-h/2,b,h,r);g.fillStyle=f;g.fill();g.restore()};
 for(const s of[1,-1]){const X=.27*s,b=.27,h=.255*auf,inn=-s;
  if(!zu){
   if(glut){const q=g.createRadialGradient(X,Y,.02,X,Y,.30);q.addColorStop(0,S?`rgba(255,170,40,${.85*glut})`:`rgba(255,60,120,${.8*glut})`);q.addColorStop(1,'rgba(255,60,60,0)');g.fillStyle=q;g.fillRect(X-.3,Y-.3,.6,.6)}
   g.save();g.beginPath(); // Augenform: Rechteck, oben nach innen abgeschrägt
   const o=Y+h/2,u=Y-h/2,ci=.085*Math.max(0,wut)*auf,ca=-.05*Math.min(0,wut);g.moveTo(X+inn*b/2,o-ci);g.lineTo(X-inn*b/2,o-ca);g.lineTo(X-inn*b/2,u+.012);g.quadraticCurveTo(X-inn*b/2,u,X-inn*(b/2-.012),u);g.lineTo(X+inn*(b/2-.012),u);g.quadraticCurveTo(X+inn*b/2,u,X+inn*b/2,u+.012);g.closePath();
   g.fillStyle='#fffdfb';g.fill();g.clip();
   const ix=X+inn*.022+blick[0]*.05,iy=Y-.004+blick[1]*.035,rb=.155*iris,rh=.235*iris;const q=g.createLinearGradient(0,iy+rh/2,0,iy-rh/2);(glut>.5?(S?['#c9340c','#ff9a1e','#fff2b0']:['#a30a3c','#ff3f6e','#ffd3e0']):(S?['#3d0408','#a5121c','#ff5a3c']:['#4a0410','#c00f22','#ff5d6a'])).forEach((f,i)=>q.addColorStop([0,.55,1][i],f));
   g.beginPath();g.roundRect(ix-rb/2,iy-rh/2,rb,rh,.02);g.fillStyle=q;g.fill();g.beginPath();g.roundRect(ix-rb*.21,iy-rh*.30,rb*.42,rh*.62,.014);g.fillStyle='#14040a';g.fill();
   g.fillStyle='#fff';g.beginPath();g.roundRect(ix-rb*.42,iy+rh*.10,rb*.36,rh*.26,.01);g.fill();g.beginPath();g.roundRect(ix+rb*.16,iy-rh*.40,rb*.18,rh*.14,.006);g.fill();
   g.fillStyle='rgba(60,30,90,.34)';g.beginPath();g.moveTo(X+inn*b/2,o-ci);g.lineTo(X-inn*b/2,o-ca);g.lineTo(X-inn*b/2,o-ca-.045);g.lineTo(X+inn*b/2,o-ci-.045);g.fill();g.restore();
   g.strokeStyle=TI;g.lineWidth=.036;g.beginPath();g.moveTo(X+inn*(b/2+.012),o-ci-.004);g.lineTo(X-inn*(b/2+.02),o-ca+.004);g.lineTo(X-inn*(b/2+.022),Y);g.stroke();
   const wy=o+.075+.02*(1-auf)-.02*Math.max(0,wut-1);R(X-inn*.005,wy+(wut<0?.03:0),.36,.082,TI,.012,inn*-14*wut)}
  else{g.strokeStyle=TI;g.lineWidth=.042;g.beginPath();if(zu==2){g.moveTo(X-.13,Y-.05);g.quadraticCurveTo(X,Y+.13,X+.13,Y-.05)}else if(zu==3){g.moveTo(X-inn*.12,Y+.10);g.lineTo(X+inn*.10,Y);g.lineTo(X-inn*.12,Y-.10)}else{g.moveTo(X-.14,Y+.0);g.quadraticCurveTo(X,Y-.06,X+.14,Y+.0)}g.stroke();R(X,Y+.19,.34,.075,TI,.012,inn*-12*wut)}
 }
 const M=-.34,rot='#5a1712',maul=(b,h,z)=>{const x=0;g.save();g.beginPath();g.roundRect(x-b/2,M-h/2,b,h,.035);g.fillStyle='#3a060c';g.fill();g.clip();g.fillStyle='#d8434a';g.beginPath();g.ellipse(0,M-h*.52,b*.36,h*.36,0,0,7);g.fill();g.fillStyle='#fff';if(z){g.fillRect(-b/2,M+h/2-.055,b,.055);if(h>.15)g.fillRect(-b/2,M-h/2,b,.04)}g.restore();g.strokeStyle=TI;g.lineWidth=.022;g.beginPath();g.roundRect(x-b/2,M-h/2,b,h,.035);g.stroke()};
 if(mund=='zu')R(0,M,.24,.045,rot,.01);else if(mund=='schrei')maul(.42,.26,1);else if(mund=='aah')maul(.22,.18,1);else if(mund=='zaehne'){g.beginPath();g.roundRect(-.20,M-.065,.40,.13,.03);g.fillStyle='#fff';g.fill();g.strokeStyle='#8a7f96';g.lineWidth=.010;for(let i=-2;i<3;i++){g.beginPath();g.moveTo(i*.075,M-.06);g.lineTo(i*.075,M+.06);g.stroke()}g.beginPath();g.moveTo(-.2,M);g.lineTo(.2,M);g.stroke();g.strokeStyle=TI;g.lineWidth=.024;g.beginPath();g.roundRect(-.20,M-.065,.40,.13,.03);g.stroke()}
 else if(mund=='grinsen'){g.beginPath();g.moveTo(-.17,M+.0);g.quadraticCurveTo(.02,M-.07,.20,M+.085);g.quadraticCurveTo(.09,M-.115,-.17,M+.0);g.closePath();g.fillStyle='#fff';g.fill();g.strokeStyle=TI;g.lineWidth=.024;g.stroke()}
 else if(mund=='laecheln'){g.strokeStyle=rot;g.lineWidth=.040;g.beginPath();g.moveTo(-.13,M+.03);g.quadraticCurveTo(0,M-.065,.13,M+.03);g.stroke()}
 else if(mund=='lachen'){g.beginPath();g.moveTo(-.19,M+.06);g.lineTo(.19,M+.06);g.quadraticCurveTo(.16,M-.14,0,M-.14);g.quadraticCurveTo(-.16,M-.14,-.19,M+.06);g.closePath();g.fillStyle='#4a0a10';g.fill();g.save();g.clip();g.fillStyle='#fff';g.fillRect(-.2,M+.015,.4,.05);g.fillStyle='#e05058';g.beginPath();g.ellipse(0,M-.13,.11,.07,0,0,7);g.fill();g.restore();g.strokeStyle=TI;g.lineWidth=.024;g.stroke()}
 if(!S)R(-.30,-.13,.045,.42,'#9a4a40',.01,-12); // Narbe wie in der Vorlage
 if(schramme){g.strokeStyle='#a8232c';g.lineWidth=.022;for(const[x,y,l,w]of(S?[[.44,-.22,.12,.7],[.40,-.29,.12,.7],[-.42,-.30,.10,-.5]]:[[.42,-.22,.12,.6],[.46,.16,.10,-.6]])){g.beginPath();g.moveTo(x-l/2*Math.cos(w),y-l/2*Math.sin(w));g.lineTo(x+l/2*Math.cos(w),y+l/2*Math.sin(w));g.stroke()}}
 if(schweiss){g.fillStyle='rgba(225,240,255,.95)';g.strokeStyle='#5c6a92';g.lineWidth=.010;for(const[x,y]of[[-.46,.12],[.47,-.02]]){g.beginPath();g.moveTo(x,y+.07);g.quadraticCurveTo(x+.045,y-.02,x,y-.035);g.quadraticCurveTo(x-.045,y-.02,x,y+.07);g.fill();g.stroke()}}
 const t=new T.CanvasTexture(c);t.colorSpace=T.NoColorSpace;t.generateMipmaps=true;t.minFilter=T.LinearMipmapLinearFilter;t.anisotropy=8;t.premultiplyAlpha=true;cache.set(key,t);if(cache.size>40){const k=cache.keys().next().value;cache.get(k).dispose();cache.delete(k)}return t}
