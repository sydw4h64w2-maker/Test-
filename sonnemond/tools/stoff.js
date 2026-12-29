// Stoff, Schärpen und lange Haare: Punktketten mit Verlet-Rechnung, vorab für die ganze Einstellung berechnet
import * as T from 'three';import{v3,GR,punkt,U,material,rau,kl,mix,sm}from'./kern.js';
const stoffmaterial=fig=>material({...U,...fig.u,schmier:{value:0},M:{value:new T.Matrix4()},V:{value:new T.Matrix4()}});
function geo(n,idx,farbe,art,nr){const g=new T.BufferGeometry();for(const[k,s]of[['position',3],['normal',3],['col',3],['pl',3],['dat',4]])g.setAttribute(k,new T.BufferAttribute(new Float32Array(n*s),s));const c=g.attributes.col.array,d=g.attributes.dat.array;for(let i=0;i<n;i++){c.set(farbe,i*3);d.set([art,0,.8,nr],i*4)}g.setIndex(idx);return g}
// Art 'locke': eine Kette mit Rautenquerschnitt; Art 'bahn': W Ketten nebeneinander als Tuch
export class Stoff{
 constructor(fig,o){Object.assign(this,{fig,steif:0,schwer:6,luft:1.6,dick:.006,...o});const W=this.W=o.wurzeln.length,H=this.H=o.n;this.abst=o.laenge/(H-1);
  const M=stoffmaterial(fig),m=[M.ton,M.lin];const mk=(n,ix)=>geo(n,ix,o.farbe,o.stoffart??1,o.saat);if(o.art=='locke'){this.M=8;this.R=(H-1)*3+1;const ix=[];for(let i=0;i<this.R-1;i++)for(let k=0;k<8;k++){const a=i*8+k,b=i*8+(k+1)%8;ix.push(a,b+8,b,a,a+8,b+8)}this.g=mk(this.R*8,ix)}
  else{const a=this.a=(W-1)*2+1,b=this.b=(H-1)*2+1,ix=[];const f=(q,w,e,r)=>ix.push(q,e,w,q,r,e);for(let j=0;j<b-1;j++)for(let i=0;i<a-1;i++){const p=j*a+i;f(p,p+a,p+a+1,p+1);const q=p+a*b;f(q,q+1,q+a+1,q+a)}
   const N=a*b;for(let i=0;i<a-1;i++){const p=(b-1)*a+i;f(p,p+N,p+N+1,p+1);f(i,i+1,i+1+N,i+N)}for(let j=0;j<b-1;j++){const p=j*a;f(p,p+N,p+a+N,p+a);const q=p+a-1;f(q,q+a,q+a+N,q+N)}this.g=mk(2*N,ix)}
  this.netz=m.map(x=>{const q=new T.Mesh(this.g,x);q.frustumCulled=false;fig.g.add(q);return q});const q=new T.Mesh(this.g,M.tief);q.frustumCulled=false;fig.gT.add(q)}
 anker(sk){return this.wurzeln.map(w=>punkt(sk,w[0],w.slice(1,4)))}
 // skelF(t): Skelett zur Zeit t; liefert Zustände je Bild
 rechne(skelF,windF,n,fps=24,tempo=()=>1,vor=22){const{W,H}=this,p=[],v=[],gr=this.fig.gr;let sk=skelF(0);const A=this.anker(sk);for(let i=0;i<W;i++){const r=this.richt?this.richt(i):[0,-1,0];const d=v3(...r).normalize().applyQuaternion(sk[this.wurzeln[i][0]].q).multiplyScalar(this.abst*gr);for(let j=0;j<H;j++){p.push(A[i].clone().addScaledVector(d,j));v.push(v3())}}
  this.bild=[];const S=6,q=v3(),d=v3();const quer=this.art=='bahn'?A.map((a,i)=>i?a.distanceTo(A[i-1]):0):[];
  let rest=0;for(let f=-vor;f<n;f++){for(let s=0;s<S;s++){const t=Math.max(0,(f+(s+1)/S-1)/fps),dt=1/fps/S;rest+=f<0?1:tempo(t);if(rest<.999)continue;rest-=1;sk=skelF(t);const B=this.anker(sk),wi=windF(t);const kap=this.koll?['beinL','beinR'].map(k=>[punkt(sk,k,[0,.9,0]),punkt(sk,k,[0,-.75,0]),.56*gr]):[];const ru=sk.torso,rq=ru.q.clone().invert();
   const alt=p.map(x=>x.clone());
   for(let i=0;i<W;i++)for(let j=0;j<H;j++){const k=i*H+j;if(!j){p[k].copy(B[i]);continue}const bo=.55+.45*rau(t*5.5+i*.35-j*.45,this.saat||1);q.copy(wi).multiplyScalar(bo);q.y+=wi.length()*.16*rau(t*7+i*.6-j*.6,7);q.x+=wi.length()*.16*rau(t*6+i*.5-j*.5,8);q.z+=wi.length()*.16*rau(t*6.4+i*.5-j*.5,9);
     q.sub(v[k]).multiplyScalar(this.luft*(.5+.5*j/H));q.y-=this.schwer;if(this.ruhig){if(p[k].y>B[i].y+.04)q.y-=38;v[k].multiplyScalar(Math.exp(-3.5*dt))}v[k].addScaledVector(q,dt).multiplyScalar(Math.exp(-.8*dt));if(v[k].length()>16)v[k].setLength(16);p[k].addScaledVector(v[k],dt)}
   const L=this.abst*gr;for(let r=0;r<9;r++){for(let i=0;i<W;i++)for(let j=1;j<H;j++){const a=p[i*H+j-1],b=p[i*H+j];d.copy(b).sub(a);const l=d.length()||1e-6,u=(l-L)/l;if(j==1)b.addScaledVector(d,-u);else{a.addScaledVector(d,u*.5);b.addScaledVector(d,-u*.5)}
       if(this.steif&&j>1){const c=p[i*H+j-2];d.copy(b).sub(c);const m=d.length(),z=2*L*this.steif;if(m<z&&m>1e-6)b.addScaledVector(d,(z-m)/m*.5)}}
     if(this.art=='bahn')for(let i=1;i<W;i++)for(let j=1;j<H;j++){const a=p[(i-1)*H+j],b=p[i*H+j];d.copy(b).sub(a);const l=d.length()||1e-6,z=quer[i]*(1+j/H*(this.weit||.5)),u=l>z?(l-z)/l*.5:l<z*.6?(l-z*.6)/l*.5:0;a.addScaledVector(d,u);b.addScaledVector(d,-u)}
     for(let k=0;k<p.length;k++)if(k%H){for(const[a,b,R]of kap){d.copy(b).sub(a);const u=kl(q.copy(p[k]).sub(a).dot(d)/d.lengthSq());q.copy(a).addScaledVector(d,u);d.copy(p[k]).sub(q);const l=d.length();if(l<R)p[k].addScaledVector(d,(R-l)/(l||1))}
       if(this.koll){d.copy(p[k]).sub(ru.x).applyQuaternion(rq).divideScalar(gr);if(Math.abs(d.x)<1.05&&Math.abs(d.y)<1.05&&Math.abs(d.z)<.62){d.z=(this.vorn?1:-1)*.62;p[k].copy(d.multiplyScalar(gr).applyQuaternion(ru.q).add(ru.x))}}if(p[k].y<.03)p[k].y=.03}}
   for(let k=0;k<p.length;k++){v[k].copy(p[k]).sub(alt[k]).divideScalar(dt)}}
   if(f>=0){const a=new Float32Array(p.length*3);p.forEach((x,i)=>x.toArray(a,i*3));this.bild.push(a)}}}
 zeig(f){const a=this.bild[kl(f,0,this.bild.length-1)],{W,H}=this,P=(i,j)=>v3().fromArray(a,(i*H+j)*3);const g=this.g.attributes,po=g.position.array,no=g.normal.array,pl=g.pl.array;const cr=(a,b,c,d,t)=>v3().addScaledVector(a,-.5*t+t*t-.5*t*t*t).addScaledVector(b,1-2.5*t*t+1.5*t*t*t).addScaledVector(c,.5*t+2*t*t-1.5*t*t*t).addScaledVector(d,-.5*t*t+.5*t*t*t);
  if(this.art=='locke'){const Q=[],q=j=>P(0,kl(j,0,H-1));for(let i=0;i<this.R;i++){const j=Math.floor(i/3),t=i/3-j;Q.push(cr(q(j-1),q(j),q(j+1),q(j+2),t))}const c=this.fig.sk[this.wurzeln[0][0]];let N0=v3(...(this.norm||[0,0,-1])).applyQuaternion(c.q);const gr=this.fig.gr;
   for(let i=0;i<this.R;i++){const T0=Q[Math.min(i+1,this.R-1)].clone().sub(Q[Math.max(i-1,0)]).normalize(),s=T0.clone().cross(N0);if(s.lengthSq()<1e-5)s.set(1,0,0);s.normalize();const o=s.clone().cross(T0).normalize();N0.lerp(o,.6).normalize();const t=i/(this.R-1),w=Math.max(.02,this.profil?this.profil(t):Math.min(1,.45+2*t)*(1-t**2.5)**.8)*gr;
    for(let k=0;k<8;k++){const ca=Math.cos(k*Math.PI/4),sa=Math.sin(k*Math.PI/4),n=(i*8+k)*3,x=Q[i].clone().addScaledVector(s,ca*this.breit*w).addScaledVector(o,sa*this.dick*w);x.toArray(po,n);const m=s.clone().multiplyScalar(ca/this.breit).addScaledVector(o,sa/this.dick).normalize();m.toArray(no,n)}}}
  else{const{a:A,b:Bz}=this,N=A*Bz,X=[];const zeile=(i,y)=>{const j=Math.floor(y/2),t=(y%2)/2,q=k=>P(i,kl(k,0,H-1));return t?cr(q(j-1),q(j),q(j+1),q(j+2),t):q(j)};
   for(let y=0;y<Bz;y++){const R=[];for(let i=0;i<W;i++)R.push(zeile(i,y));for(let x=0;x<A;x++){const j=Math.floor(x/2),t=(x%2)/2,q=k=>R[kl(k,0,W-1)];X.push(t?cr(q(j-1),q(j),q(j+1),q(j+2),t):q(j))}}
   const du=v3(),dv=v3();for(let y=0;y<Bz;y++)for(let x=0;x<A;x++){const k=y*A+x;du.copy(X[y*A+Math.min(x+1,A-1)]).sub(X[y*A+Math.max(x-1,0)]);dv.copy(X[Math.min(y+1,Bz-1)*A+x]).sub(X[Math.max(y-1,0)*A+x]);const n=du.clone().cross(dv).normalize().multiplyScalar(this.um||1);const e=v3();if(x==0)e.sub(du);if(x==A-1)e.add(du);if(y==Bz-1)e.add(dv);if(e.lengthSq())e.normalize().multiplyScalar(1.2);
     for(const[s,o]of[[1,0],[-1,N]]){const m=(k+o)*3;X[k].clone().addScaledVector(n,s*this.dick*.5).toArray(po,m);n.clone().multiplyScalar(s).add(e).normalize().toArray(no,m);pl[m]=x/(A-1);pl[m+1]=y/(Bz-1)*2}}}
  g.position.needsUpdate=g.normal.needsUpdate=g.pl.needsUpdate=true}
}
const ROT=[.72,.09,.12],ROTM=[.80,.07,.13];
export function kleide(sonne,mond){const S=(f,n,o)=>new Stoff(f,{n,...o});
 const N=9,wz=[];for(let i=0;i<N;i++)wz.push(['torso',(i/(N-1)-.5)*1.86,-.50,-.60]);
 sonne.stoff=[S(sonne,11,{art:'bahn',wurzeln:wz,laenge:2.75,dick:.016,farbe:ROT,saat:5,koll:1,weit:.35,luft:2.0,um:1,richt:i=>[(i/4-1)*.15,-1,-.25]}),
  S(sonne,8,{art:'bahn',wurzeln:[-.78,-.55,-.32].map(x=>['torso',x,-.86,.61]),laenge:1.45,dick:.012,farbe:ROT,saat:7,koll:1,vorn:1,luft:1.6,um:-1,richt:()=>[0,-1,.1]})];
 const b=(x,y,l,s)=>S(mond,14,{art:'bahn',wurzeln:[-.24,0,.24].map(q=>['torso',x+q,y,-.80]),laenge:l,dick:.018,farbe:ROTM,saat:s,koll:1,weit:.10,luft:3.0,schwer:4.5,um:1,richt:()=>[x*.4,-.6,-1]});
 mond.stoff=[b(-.42,1.05,3.3,8),b(-.85,1.0,2.7,9)]}
