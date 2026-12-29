// Skelett mit Zielpunkten für Hände und Füße, Posen-Mischung, Zeichentrick-Material mit Tuschelinie
import * as T from 'three';
export const v3=(x=0,y=0,z=0)=>new T.Vector3(x,y,z), G=Math.PI/180;
export const kl=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)), mix=(a,b,t)=>a+(b-a)*t, sm=(a,b,x)=>{x=kl((x-a)/(b-a));return x*x*(3-2*x)};
export const hash=n=>{const s=Math.sin(n*127.1+311.7)*43758.5453;return s-Math.floor(s)};
export const rau=(x,s=0)=>{const i=Math.floor(x),f=x-i,u=f*f*(3-2*f);return mix(hash(i+s*57.3),hash(i+1+s*57.3),u)*2-1};
export const E={lin:x=>x,io:x=>x*x*(3-2*x),aus:x=>1-(1-x)**3,ein:x=>x**3,ein2:x=>x*x,expo:x=>x>=1?1:1-2**(-10*x),snap:x=>{const c=1.4,y=x-1;return 1+(c+1)*y*y*y+c*y*y},halt:x=>x>=1?1:0,peitsch:x=>x<.35?-.12*Math.sin(x/.35*Math.PI/1):1-(1-(x-.35)/.65)**4};

// ---------- Posen ----------
export const NULL={p:[0,.93,0],h:[0,0,0],s:[0,0,0],hd:[0,0,0],lh:[.35,.95,.05],rh:[-.35,.95,.05],lf:[.12,0,0,0,8],rf:[-.12,0,0,0,-8],le:[.4,-.6,-1],re:[-.4,-.6,-1],lk:[.15,0,1],rk:[-.15,0,1],lw:[0,0,0],rw:[0,0,0],r:[0,0,0],o:[0,0,0],hs:[1,1]};
export const pose=(b,d={})=>{const r={};for(const k in NULL)r[k]=(d[k]||b[k]||NULL[k]);return r};
export const misch=(a,b,t)=>{const r={};for(const k in NULL){const x=a[k],y=b[k];r[k]=x.map((q,i)=>q+(y[i]-q)*t)}return r};
// Spur: [[zeit,pose,ease],...]; ease beschreibt den Weg ZU dieser Pose
export const spur=(S,t)=>{if(t<=S[0][0])return S[0][1];for(let i=1;i<S.length;i++)if(t<S[i][0]){const a=S[i-1],b=S[i];return misch(a[1],b[1],(E[b[2]||'io'])((t-a[0])/(b[0]-a[0])))}return S[S.length-1][1]};
export const wert=(S,t)=>{if(t<=S[0][0])return S[0][1];for(let i=1;i<S.length;i++)if(t<S[i][0]){const a=S[i-1],b=S[i],u=E[b[2]||'io']((t-a[0])/(b[0]-a[0]));return Array.isArray(a[1])?a[1].map((x,j)=>mix(x,b[1][j],u)):mix(a[1],b[1],u)}return S[S.length-1][1]};
export const spiegeln=p=>{const m=a=>[-a[0],...a.slice(1)],w=a=>[-a[0],a[1],-a[2]],f=a=>[-a[0],a[1],a[2],a[3],-a[4]];return{...p,p:m(p.p),h:w(p.h),s:w(p.s),hd:w(p.hd),lh:m(p.rh),rh:m(p.lh),lf:f(p.rf),rf:f(p.lf),le:m(p.re),re:m(p.le),lk:m(p.rk),rk:m(p.lk),lw:[p.rw[0],-p.rw[1],-p.rw[2]],rw:[p.lw[0],-p.lw[1],-p.lw[2]],r:p.r,o:p.o,hs:[p.hs[1],p.hs[0]]}};

const KN='hueft wirbel brust hals kopf armL unterL handL armR unterR handR beinL schienL fussL beinR schienR fussR schL_h ellL_h schR_h ellR_h hueL_h knieL_h hueR_h knieR_h'.split(' ');
export const KI=Object.fromEntries(KN.map((n,i)=>[n,i]));
const RU={hueft:[0,.97,0],wirbel:[0,1.07,0],brust:[0,1.22,0],hals:[0,1.49,-.015],kopf:[0,1.565,0]};
for(const[s,m]of[['L',1],['R',-1]]){RU['arm'+s]=RU['sch'+s+'_h']=[.185*m,1.44,-.01];RU['unter'+s]=RU['ell'+s+'_h']=[.475*m,1.44,-.01];RU['hand'+s]=[.73*m,1.44,-.01];RU['bein'+s]=RU['hue'+s+'_h']=[.092*m,.93,0];RU['schien'+s]=RU['knie'+s+'_h']=[.10*m,.53,.004];RU['fuss'+s]=[.102*m,.10,-.016]}
export const RUHE=KN.map(n=>v3(...RU[n]));
const q0=()=>new T.Quaternion(), eul=(a,o='YXZ')=>q0().setFromEuler(new T.Euler(a[1]*G,a[0]*G,a[2]*G,o));
const halb=(a,b,t=.5)=>a.clone().slerp(b,t);
const basis=(x,y,z)=>q0().setFromRotationMatrix(new T.Matrix4().makeBasis(x,y,z));
function zwei(S,Z,l1,l2,pol){const d=Z.clone().sub(S);let l=d.length();const m=(l1+l2)*.9985;if(l>m){d.multiplyScalar(m/l);l=m}if(l<.09){d.multiplyScalar(.09/l);l=.09}const u=d.clone().normalize();const p=pol.clone().addScaledVector(u,-pol.dot(u));if(p.lengthSq()<1e-6)p.set(0,-1,.01);p.normalize();const c=kl((l1*l1+l*l-l2*l2)/(2*l1*l),-1,1),a=Math.acos(c);const K=S.clone().addScaledVector(u,l1*c).addScaledVector(p,l1*Math.sin(a));return{K,H:S.clone().add(d),p}}
// Pose + Wurzel -> 25 Knochen (Ort, Drehung) in Weltkoordinaten
export function skelett(P,W,gr=1){
 const R=Array(25),X=Array(25),setz=(n,q,x)=>{R[KI[n]]=q;X[KI[n]]=x},ru=n=>v3(...RU[n]),ab=(n,q,x,m)=>ru(m).sub(ru(n)).applyQuaternion(q).add(x);
 const Rh=eul(P.h),Xh=v3(...P.p).add(v3(0,.04,0));setz('hueft',Rh,Xh);
 const sp=eul([P.s[0]/2,P.s[1]/2,P.s[2]/2]),Rw=Rh.clone().multiply(sp),Xw=ab('hueft',Rh,Xh,'wirbel');setz('wirbel',Rw,Xw);
 const Rb=Rw.clone().multiply(sp),Xb=ab('wirbel',Rw,Xw,'brust');setz('brust',Rb,Xb);
 const Rk=eul(P.hd),Rn=halb(Rb,Rk),Xn=ab('brust',Rb,Xb,'hals');setz('hals',Rn,Xn);setz('kopf',Rk,ab('hals',Rn,Xn,'kopf'));
 for(const[s,m,h,e,w]of[['L',1,P.lh,P.le,P.lw],['R',-1,P.rh,P.re,P.rw]]){
  let S=ab('brust',Rb,Xb,'arm'+s);const Z=v3(...h),dz=Z.clone().sub(S),l=dz.length();S.addScaledVector(dz.normalize(),.055*sm(.35,.62,l));S.y+=.02*sm(0,.5,dz.y);
  const A=zwei(S,Z,.29,.255,v3(...e)),d1=A.K.clone().sub(S).normalize(),d2=A.H.clone().sub(A.K).normalize(),x1=d1.clone().multiplyScalar(m),x2=d2.clone().multiplyScalar(m);
  let z=A.p.clone().negate();z.addScaledVector(x1,-z.dot(x1)).normalize();const y=z.clone().cross(x1).normalize(),z2=x2.clone().cross(y).normalize();
  const q1=basis(x1,y,z),q2=basis(x2,y,z2),qh=q2.clone().multiply(q0().setFromEuler(new T.Euler(w[0]*G,w[1]*G,w[2]*G,'XYZ')));
  setz('arm'+s,q1,S);setz('unter'+s,halb(q2,qh,.35),A.K);setz('hand'+s,qh,A.H);setz('sch'+s+'_h',halb(Rb,q1),S);setz('ell'+s+'_h',halb(q1,q2),A.K)}
 for(const[s,m,f,k]of[['L',1,P.lf,P.lk],['R',-1,P.rf,P.rk]]){
  const S=ab('hueft',Rh,Xh,'bein'+s),qf=eul([f[4]||0,f[3]||0,0]),ball=v3(f[0],f[1],f[2]).add(v3(0,.012,.085).applyQuaternion(eul([f[4]||0,0,0]))),Z=ball.clone().add(v3(0,.088,-.101).applyQuaternion(qf));
  const A=zwei(S,Z,.402,.432,v3(...k)),y1=S.clone().sub(A.K).normalize(),y2=A.K.clone().sub(A.H).normalize();let z=A.p.clone();const x=y1.clone().cross(z).normalize();z=x.clone().cross(y1).normalize();const z2=x.clone().cross(y2).normalize();
  const q1=basis(x,y1,z),q2=basis(x,y2,z2);setz('bein'+s,q1,S);setz('schien'+s,q2,A.K);setz('fuss'+s,qf,A.H);setz('hue'+s+'_h',halb(Rh,q1),S);setz('knie'+s+'_h',halb(q1,q2),A.K)}
 // Wurzel: Überschlag um die Körpermitte, dann Blickrichtung, dann Ort
 const qr=eul(P.r),c=v3(0,1,0),qW=eul([W.yaw,0,0]),o=v3(...P.o);
 const Mw=KN.map((n,i)=>{const x=X[i].clone().sub(c).applyQuaternion(qr).add(c).add(o).applyQuaternion(qW).multiplyScalar(gr).add(W.ort),q=qW.clone().multiply(qr).multiply(R[i]);return{x,q}});
 return Mw}
export const matrizen=(sk,P,gr=1)=>{const a=new Float32Array(400);sk.forEach((b,i)=>{const s=(i==KI.handL?P.hs[0]:i==KI.handR?P.hs[1]:1)*gr;const m=new T.Matrix4().compose(b.x,b.q,v3(s,s,s)).multiply(new T.Matrix4().makeTranslation(-RUHE[i].x,-RUHE[i].y,-RUHE[i].z));a.set(m.elements,i*16)});return a};
export const punkt=(sk,n,p,gr=1)=>{const i=KI[n];return v3(...p).sub(RUHE[i]).multiplyScalar(gr).applyQuaternion(sk[i].q).add(sk[i].x)};

// ---------- gemeinsame Uniforms ----------
export const U={L:{value:v3(.5,.6,.5)},cam:{value:v3()},H:{value:1080},A:{value:1.777},hell:{value:new T.Color(1,1,1)},dunkel:{value:new T.Color(1,1,1)},rim:{value:new T.Color(1,.7,.4)},rimD:{value:v3(0,.3,-1)},rimS:{value:1},
 F:{value:v3()},Fc:{value:new T.Color(0,0,0)},Fr:{value:1},modus:{value:0},linie:{value:1},zeit:{value:0},nebel:{value:new T.Color(1,.7,.5)},nebelD:{value:0},th:{value:.05}};
const SKIN=`attribute vec4 ki,kw;attribute vec3 sn;attribute float lb,oc,st;uniform mat4 K[25],V[25];uniform float schmier;uniform vec3 wind;varying vec3 vN,vP,vR;varying float vO,vS,vL;
mat4 sk(mat4 M[25]){return M[int(ki.x)]*kw.x+M[int(ki.y)]*kw.y+M[int(ki.z)]*kw.z+M[int(ki.w)]*kw.w;}
float hs(float n){return fract(sin(n)*43758.5453);}
void haut(out vec3 p,out vec3 n,out vec3 g){mat4 m=sk(K);p=(m*vec4(position,1.)).xyz;g=normalize(mat3(m)*normal);n=normalize(mat3(m)*sn);
 if(st>0.){p+=wind*st*st*(.95+.12*sin(position.x*17.+position.z*13.));}
 if(schmier>0.){vec3 q=(sk(V)*vec4(position,1.)).xyz-p;float l=length(q);if(l>.06){q*=min(1.,.38/l);float a=max(0.,dot(g,q/l));float s=hs(floor(dot(position,vec3(130.,170.,90.)))*7.13);p+=q*schmier*a*(.25+.75*s*s)*smoothstep(.06,.25,l);}}}`;
export const TON_V=SKIN+`void main(){vec3 p,g;haut(p,vN,g);vP=p;vR=position;vO=oc;vS=st;vL=lb;gl_Position=projectionMatrix*viewMatrix*vec4(p,1.);}`;
export const LIN_V=SKIN+`uniform vec3 cam;uniform float H,A,linie,dick;void main(){vec3 p,n,g;haut(p,n,g);vP=p;vN=n;vR=position;vO=oc;vS=st;vL=lb;vec4 c=projectionMatrix*viewMatrix*vec4(p,1.);vec4 d=projectionMatrix*viewMatrix*vec4(p+g*.01,1.);
 vec2 e=(d.xy/d.w-c.xy/c.w)*vec2(A,1.);float l=length(e);e=l>1e-6?e/l:vec2(0.);float z=max(c.w,.05);float sc=projectionMatrix[1][1];float w=lb*dick*linie*clamp(.0052*sc/z,.0011,.0105);c.xy+=e/vec2(A,1.)*w*2.*.62*c.w;c.z+=.0004*c.w;gl_Position=c;}`;
export const RAUSCH=`float h2(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}float n2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y);}float fb(vec2 p){float a=.5,s=0.;for(int i=0;i<5;i++){s+=a*n2(p);p=p*2.03+17.3;a*=.5;}return s;}`;
const FRA=`precision highp float;varying vec3 vN,vP,vR;varying float vO,vS,vL;uniform vec3 L,cam,hell,dunkel,rim,rimD,F,Fc,c1,s1,c2,s2,nebel;uniform float rimS,Fr,modus,th,nebelD,art,zeit;uniform sampler2D ges;uniform vec2 zs;`+RAUSCH;
export const TON_F=FRA+`
float kante(float a,float x){float w=fwidth(x)*.75+1e-4;return smoothstep(a-w,a+w,x);}
void main(){if((vR.x>0.?zs.x:zs.y)<.5)discard;vec3 N=normalize(vN),Vw=normalize(cam-vP);if(!gl_FrontFacing)N=-N;float d=dot(N,normalize(L))+vO;vec3 A=c1,B=s1;float ax=abs(vR.x);
 // Faltenschatten im Stoff, wie von Hand gesetzt
 if(art==2.||art==3.){float f=art==2.?n2(vec2(vR.y*9.+vR.x*14.,vR.x*22.+vR.z*16.)+3.):n2(vec2(vR.y*13.-ax*8.,atan(vR.z,vR.x-sign(vR.x)*.1)*2.2+ax*20.));d+=(f-.5)*.95;}
 if(art==1.){d+=(n2(vR.xy*26.+vR.z*18.)-.5)*.18;}
 // Borten und Muster
 if(art==2.){float o=.030+.060*smoothstep(1.05,1.44,vR.y)+.05*smoothstep(1.05,.9,vR.y);if((vR.z>.02&&ax<o+.020&&vR.y<1.452)||vR.y<.925||(vR.y>1.553&&ax<.13)||vR.y>1.555-.35*(vR.z+.02)||(ax>.226&&vR.y>1.36)){A=c2;B=s2;}}
 if(art==4.){float o=.012+.050*smoothstep(1.16,1.46,vR.y);if((vR.z>.02&&ax<o+.012&&vR.y<1.46)||(ax>.645&&ax<.672)||vR.y>1.612-.55*(vR.z+.02)){A=c2;B=s2;}d+=(n2(vec2(vR.y*10.+ax*18.,ax*16.+vR.z*14.))-.5)*.85;}
 if(art==6.){float q=abs(vR.y-.03);if(vR.y<.030){A=c2;B=s2;}}
 float li=kante(th,d),ti=kante(-.62,d);vec3 k=mix(B*mix(vec3(.72,.70,.80),vec3(1.),ti)*dunkel,A*hell,li);
 // Haarglanz als gezackter Ring
 if(art==5.){float r=dot(N,normalize(Vw+vec3(0.,1.05,0.)));float z=.016*sin(vR.x*230.+vR.z*170.)+.010*sin(vR.x*530.);float g=kante(.925+z,r)*(1.-kante(.965+z*.5,r))*(1.-smoothstep(.42,.46,vS));k=mix(k,c2*mix(dunkel,hell,li),g*.9);k=mix(k,k*vec3(.80,.74,.86),smoothstep(.35,1.,vS)*.35);}
 // Gesicht: gezeichnete Ebene von vorn
 if(art==7.&&vR.z>.012){vec4 g=texture2D(ges,vec2((vR.x+.1)/.2,(vR.y-1.54)/.2));k=mix(k,g.rgb/max(g.a,.001)*mix(dunkel*.86,hell,li*.8+.2),g.a);}
 float fr=1.-max(dot(N,Vw),0.);float rl=kante(.80,fr+.30*dot(N,normalize(rimD)))*step(.0,dot(N,normalize(rimD))+.25);k=mix(k,rim*(.55+.45*A),rl*rimS*(art==7.?.75:1.));
 vec3 q=F-vP;float fl=dot(N,normalize(q))*Fr/(Fr+dot(q,q));k+=Fc*(.10*step(.02,fl)+.24*kante(.30,fl)+.16*kante(.55,fl))*(.3+.7*A)*(1.05-k*.55)*(art==7.?.75:1.);
 k=mix(k,nebel,nebelD*(1.-exp(-length(cam-vP)*.012)));
 if(modus>0.){float w=kante(.18,d*.8+fr*.3);k=modus<1.5?vec3(w):modus<2.5?vec3(1.-w):mix(vec3(.02,0.,.02),vec3(1.,.08,.05),w);}
 gl_FragColor=vec4(k,1.);}`;
export const LIN_F=FRA+`void main(){if((vR.x>0.?zs.x:zs.y)<.5)discard;vec3 k=mix(s1*.20,vec3(.035,.018,.045),.55)*mix(vec3(1.),dunkel,.5);k=mix(k,nebel,nebelD*.8*(1.-exp(-length(cam-vP)*.012)));if(modus>0.)k=modus<1.5?vec3(0.):modus<2.5?vec3(1.):vec3(0.);gl_FragColor=vec4(k,1.);}`;

export const FARBEN={ // [Material-Art, Licht, Schatten, zweite Farbe, deren Schatten]
 held:{haut:[1,0xffd3ae,0xd98a72],gesicht:[7,0xffd6b4,0xdc9079],hemd:[1,0x2c3350,0x191a35],jacke:[2,0xfdf6ea,0xa99cc4,0xe2602a,0x9c2f3a],hose:[3,0x34364f,0x1d1b35],schuhe:[6,0x55302a,0x2c1524,0xf0e2cc,0x9a86a8],guertel:[1,0xf2a92c,0xb85a2a],binden:[1,0xf6ead2,0xab95ae],faust:[1,0xf6ead2,0xab95ae],hand:[1,0xffd3ae,0xd98a72],kappe:[1,0x9e1f22,0x5a0f28],haar:[5,0xe0382a,0x8b1631,0xffa05a,0x8b1631]},
 rivale:{haut:[1,0xf6ddd2,0xb58aa6],gesicht:[7,0xf9e2d8,0xbb90aa],hemd:[1,0xd9d6ea,0x8480ad],jacke:[4,0x2d2a49,0x17142c,0x8f5bd8,0x4b2a86],hose:[3,0x24233c,0x131126],schuhe:[6,0x1c1a30,0x0d0b1c,0x8f5bd8,0x4b2a86],guertel:[1,0xc9ccdf,0x74749c],faust:[1,0x3a3260,0x1f1839],hand:[1,0x3a3260,0x1f1839],kappe:[1,0xa9aecb,0x6a6c9a],haar:[5,0xdfe3f3,0x9094c2,0xffffff,0xa8acd4]}};
export async function ladeFiguren(){const kopf=await(await fetch('figuren.json')).json(),bin=await(await fetch('figuren.bin')).arrayBuffer();return{kopf,bin}}
export class Figur{
 constructor(name,{kopf,bin},szene,gr=1){this.name=name;this.gr=gr;this.g=new T.Group();szene.add(this.g);this.u={K:{value:Array.from({length:25},()=>new T.Matrix4())},V:{value:Array.from({length:25},()=>new T.Matrix4())},schmier:{value:0},wind:{value:v3()},ges:{value:null},rimS:{value:1},L:{value:v3(.5,.6,.5)}};this.teil={};this.zf=new T.Vector2(1,1);this.zh=new T.Vector2(0,0);
  for(const t of kopf.teile.filter(t=>t.figur==name)){const a=new Float32Array(bin,t.a,t.nv*20),ib=new T.InterleavedBuffer(a,20),g=new T.BufferGeometry(),s=(n,k,o)=>g.setAttribute(n,new T.InterleavedBufferAttribute(ib,k,o));s('position',3,0);s('normal',3,3);s('sn',3,6);s('ki',4,9);s('kw',4,13);s('lb',1,17);s('oc',1,18);s('st',1,19);g.setIndex(new T.BufferAttribute(new Uint32Array(bin,t.f,t.nf*3),1));
   const f=FARBEN[name][t.name],zs=t.name=='faust'?this.zf:t.name=='hand'?this.zh:null,m=this.mat(f,1,zs),tm=new T.Mesh(g,m.ton),lm=new T.Mesh(g,m.lin);tm.frustumCulled=lm.frustumCulled=false;this.g.add(tm,lm);this.teil[t.name]=[tm,lm]}
  this.offen=[false,false]}
 mat(f,dick=1,zs){const c=i=>({value:new T.Color(f[i]??f[i-2]).convertLinearToSRGB().convertSRGBToLinear()}),farb=i=>{const k=new T.Color();k.setHex(f[i]??f[i>2?i-2:i],T.LinearSRGBColorSpace);return{value:k}};const u={...U,...this.u,c1:farb(1),s1:farb(2),c2:farb(3),s2:farb(4),art:{value:f[0]},dick:{value:dick},zs:{value:zs||new T.Vector2(1,1)}};
  return{ton:new T.ShaderMaterial({uniforms:u,vertexShader:TON_V,fragmentShader:TON_F,side:f[0]==8?T.DoubleSide:T.FrontSide}),lin:new T.ShaderMaterial({uniforms:u,vertexShader:LIN_V,fragmentShader:LIN_F,side:T.BackSide})}}
 stell(P,W,P0,W0){this.P=P;this.sk=skelett(P,W,this.gr);const a=matrizen(this.sk,P,this.gr);const sv=P0?skelett(P0,W0,this.gr):this.sk,b=P0?matrizen(sv,P0,this.gr):a;for(let i=0;i<25;i++){this.u.K.value[i].fromArray(a,i*16);this.u.V.value[i].fromArray(b,i*16)}}
 haende(l,r){ // true = offene Hand
  this._h=[l,r]}
}
