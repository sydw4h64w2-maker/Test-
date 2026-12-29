// R6-Figuren (Kopf, Rumpf, zwei Arme, zwei Beine, alles starr): Posen, Gelenke, Zeichentrick-Material. Maße in Studs, z+ = vorn, x+ = links
import * as T from 'three';
export const v3=(x=0,y=0,z=0)=>new T.Vector3(x,y,z), G=Math.PI/180, GR=.36; // 1 Stud = 0,36 m
export const kl=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)), mix=(a,b,t)=>a+(b-a)*t, sm=(a,b,x)=>{x=kl((x-a)/(b-a));return x*x*(3-2*x)};
export const hash=n=>{const s=Math.sin(n*127.1+311.7)*43758.5453;return s-Math.floor(s)};
export const rau=(x,s=0)=>{const i=Math.floor(x),f=x-i,u=f*f*(3-2*f);return mix(hash(i+s*57.3),hash(i+1+s*57.3),u)*2-1};
export const E={lin:x=>x,io:x=>x*x*(3-2*x),aus:x=>1-(1-x)**3,ein:x=>x**3,ein2:x=>x*x,expo:x=>x>=1?1:1-2**(-10*x),snap:x=>{const c=1.7,y=x-1;return 1+(c+1)*y*y*y+c*y*y},halt:x=>x>=1?1:0,hieb:x=>x<.25?-.10*Math.sin(x/.25*Math.PI):1-(1-(x-.25)/.75)**4};
// ---------- Posen ----------
export const NULL={p:[0,3,0],t:[0,0,0],k:[0,0,0],lh:[1.7,1.5,.25],rh:[-1.7,1.5,.25],lf:[.5,0,0,0],rf:[-.5,0,0,0],a:[1,1],r:[0,0,0],o:[0,0,0],sw:[-.3,-.35,1],m:[0,1]};
export const pose=(b,d={})=>{const r={};for(const k in NULL)r[k]=(d[k]||b[k]||NULL[k]);return r};
export const misch=(a,b,t)=>{const r={};for(const k in NULL){const x=a[k],y=b[k];r[k]=x.map((q,i)=>q+((y[i]??0)-q)*t)}return r};
export const spur=(S,t)=>{if(t<=S[0][0])return S[0][1];for(let i=1;i<S.length;i++)if(t<S[i][0]){const a=S[i-1],b=S[i];return misch(a[1],b[1],(E[b[2]||'io'])((t-a[0])/(b[0]-a[0])))}return S[S.length-1][1]};
export const wert=(S,t)=>{if(t<=S[0][0])return S[0][1];for(let i=1;i<S.length;i++)if(t<S[i][0]){const a=S[i-1],b=S[i],u=E[b[2]||'io']((t-a[0])/(b[0]-a[0]));return Array.isArray(a[1])?a[1].map((x,j)=>mix(x,b[1][j],u)):mix(a[1],b[1],u)}return S[S.length-1][1]};
const q0=()=>new T.Quaternion(), eul=(a,o='YXZ')=>q0().setFromEuler(new T.Euler(a[1]*G,a[0]*G,a[2]*G,o)), basis=(x,y,z)=>q0().setFromRotationMatrix(new T.Matrix4().makeBasis(x,y,z));
export const TEILE=['torso','kopf','armL','armR','beinL','beinR','schwert'];
// Drehung, die ein hängendes Glied in Richtung d (im Rumpfraum) schwenkt
const schwenk=d=>{const b=Math.asin(kl(d.x,-1,1)),a=Math.atan2(d.z,-d.y)*(1-sm(.93,.999,Math.abs(d.x)));return q0().setFromAxisAngle(v3(1,0,0),-a).multiply(q0().setFromAxisAngle(v3(0,0,1),b))};
export function skelett(P,W,gr=GR){
 const B={},Rt=eul(P.t),Xt=v3(...P.p),Ri=Rt.clone().invert(),Rk=eul(P.k),l=(q,x,y,z)=>v3(x,y,z).applyQuaternion(q);B.torso={x:Xt,q:Rt,s:v3(1,1,1)};
 B.kopf={x:Xt.clone().add(l(Rt,0,1,0)).add(l(Rt.clone().slerp(Rk,.6),0,.57,0)),q:Rk,s:v3(1,1,1)};
 const arm=(m,z,s)=>{const S=Xt.clone().add(l(Rt,1.5*m,.5,0));let d=v3(...z).sub(S);if(d.lengthSq()<.01)d.set(0,-1,0);let ld=d.clone().normalize().applyQuaternion(Ri);const rein=sm(.05,.75,-m*ld.x);S.add(l(Rt,-m*.22*rein,.10*sm(.3,1,ld.y),.55*rein));d=v3(...z).sub(S).normalize();ld=d.clone().applyQuaternion(Ri);const q=Rt.clone().multiply(schwenk(ld)),dd=l(q,0,-1,0);return{x:S.clone().addScaledVector(dd,.5*s),q,s:v3(1+(s-1)*.75,s,1+(s-1)*.75),h:S.addScaledVector(dd,1.5*s)}};
 B.armR=arm(-1,P.rh,P.a[1]);const sd=v3(...P.sw).normalize();const griff=B.armR.x.clone().add(l(B.armR.q,0,-.80*P.a[1],.05));
 let lh=P.lh;const zh=P.m[0];if(zh>0){const g=griff.clone().addScaledVector(sd,-.62);lh=lh.map((x,i)=>mix(x,[g.x,g.y,g.z][i],zh))}B.armL=arm(1,lh,P.a[0]);
 const bein=(m,f)=>{const S=Xt.clone().add(l(Rt,.5*m,-1,0));let d,s=1;if(f[1]>0){d=v3(f[0],f[1],f[2]).sub(S).normalize()}else{const hx=f[0]-S.x,hz=f[2]-S.z,h=Math.hypot(hx,hz),Y=Math.max(.35,S.y);let th=Math.asin(Math.min(.985,h/2));s=(Y-.5*Math.sin(th))/(2*Math.cos(th));if(s>1.10||s<.93){s=kl(s,.93,1.10);let a=Math.atan(.25/s),b=1.5;if(Y>=2*s*Math.cos(a)+.5*Math.sin(a))th=a;else{for(let i=0;i<30;i++){const c=(a+b)/2;2*s*Math.cos(c)+.5*Math.sin(c)>Y?a=c:b=c}th=a}}const n=h<.02?0:1/h;d=v3(hx*n*Math.sin(th),-Math.cos(th),hz*n*Math.sin(th));if(h<.02)d.set(0,-1,0)}
  const Ry=eul([P.t[0]*.5+(f[3]||0),0,0]),q=Ry.clone().multiply(schwenk(d.clone().applyQuaternion(Ry.clone().invert())));return{x:S.clone().addScaledVector(d,s),q,s:v3(1,s,1)}};
 B.beinL=bein(1,P.lf);B.beinR=bein(-1,P.rf);
 {const ad=l(B.armR.q,0,-1,0),vo=l(B.armR.q,0,0,1);let e=ad.clone().addScaledVector(sd,-ad.dot(sd));if(e.lengthSq()<.04)e=vo.clone().addScaledVector(sd,-vo.dot(sd));e.normalize();const z=sd.clone().negate(),y=e.clone().negate(),x=y.clone().cross(z);B.schwert={x:griff.clone().addScaledVector(sd,.34),q:basis(x,y,z),s:v3(1,1,1)}}
 // Wurzel: Stauchen, Überschlag um die Körpermitte, Blickrichtung, Ort
 const sq=P.m[1]||1,sb=1/Math.sqrt(sq),qr=eul(P.r),c=v3(0,3,0),qW=eul([W.yaw,0,0]),o=v3(...P.o);
 for(const n of TEILE){const b=B[n];b.x=b.x.clone();if(sq!=1){b.x.y=b.x.y*sq;b.x.x*=sb;b.x.z*=sb;b.s.x*=sb;b.s.z*=sb;b.s.y*=sq}b.x.sub(c).applyQuaternion(qr).add(c).add(o).applyQuaternion(qW).multiplyScalar(gr).add(W.ort);b.q=qW.clone().multiply(qr).multiply(b.q);b.s.multiplyScalar(gr)}
 return B}
export const matrix=b=>new T.Matrix4().compose(b.x,b.q,b.s);
export const ANKER={handL:['armL',0,-.86,0],handR:['armR',0,-.86,0],fussL:['beinL',0,-1,0],fussR:['beinR',0,-1,0],brust:['torso',0,.2,0],spitze:['schwert',0,.05,-3.55],klinge:['schwert',0,0,-1.9],kopf:['kopf',0,0,0],stich:['schwert',0,0,-.1]};
export const punkt=(sk,n,p)=>{const a=ANKER[n];if(a&&!p){n=a[0];p=a.slice(1)}const b=sk[n];return v3(...p).multiply(b.s).applyQuaternion(b.q).add(b.x)};
// ---------- gemeinsame Uniforms ----------
export const U={L:{value:v3(-.4,.7,.6)},cam:{value:v3()},H:{value:1080},A:{value:1.777},hell:{value:new T.Color(1,1,1)},rimS:{value:1},F:{value:v3()},Fc:{value:new T.Color(0,0,0)},Fr:{value:1},modus:{value:0},linie:{value:1},zeit:{value:0},seite:{value:0},
 schat:{value:null},SM:{value:new T.Matrix4()},dunst:{value:0}};
export const RAUSCH=`float h2(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}float n2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y);}float fb(vec2 p){float a=.5,s=0.;for(int i=0;i<5;i++){s+=a*n2(p);p=p*2.03+17.3;a*=.5;}return s;}`;
export const LICHT=`uniform vec3 L,cam,hell,F,Fc;uniform float Fr,modus,rimS,seite,zeit;uniform sampler2D schat;uniform mat4 SM;
 float schatten(vec3 p,vec3 N){float nl=max(0.,dot(N,normalize(L)));vec4 q=SM*vec4(p+N*(.012+.035*(1.-nl)),1.);vec3 c=q.xyz*.5+.5;if(c.x<.002||c.y<.002||c.x>.998||c.y>.998)return 1.;float s=0.;vec2 g=c.xy*3072.-.5,r=fract(g),o=(floor(g)+.5)/3072.;float z=c.z-(.0009+.0016*(1.-nl));for(int i=-1;i<=2;i++)for(int j=-1;j<=2;j++){vec2 w=vec2(i==-1?1.-r.x:i==2?r.x:1.,j==-1?1.-r.y:j==2?r.y:1.);s+=w.x*w.y*step(z,texture2D(schat,o+vec2(float(i),float(j))/3072.).r);}return smoothstep(.22,.78,s/9.);}
 // Sonnenseite links warm, Mondseite rechts violett
 vec3 schattenfarbe(vec3 A,vec3 N,float o){float m=clamp(.5+.5*o+N.x*.45,0.,1.);vec3 k=mix(vec3(.66,.42,.44),vec3(.44,.37,.78),m);k*=.86+.30*N.y;return A*k+vec3(.030,.016,.055)*(1.-A);}
 vec3 rand(vec3 k,vec3 A,vec3 N,vec3 V,float s){float f=1.-max(dot(N,V),0.);f=smoothstep(.52,.80,f);float a=max(0.,dot(N,normalize(vec3(-.85,.42,-.42)))),b=max(0.,dot(N,normalize(vec3(.85,.42,-.42))));return k+(vec3(1.,.66,.26)*smoothstep(.12,.40,a)+vec3(.74,.36,1.)*smoothstep(.12,.40,b))*f*(.30+.75*A)*rimS*s;}
 vec3 nah(vec3 k,vec3 A,vec3 N,vec3 P,float s){vec3 q=F-P;float d2=dot(q,q),w=max(0.,dot(N,normalize(q)))*Fr/(Fr+d2);return k+Fc*(.55*w+.35*smoothstep(.28,.36,w))*(.22+.9*A)*s;}`;
const SKIN=`attribute vec3 col,pl;attribute vec4 dat;uniform mat4 M,V;uniform float schmier;varying vec3 vN,vP,vK,vR;varying vec4 vD;
 float hs(float n){return fract(sin(n)*43758.5453);}
 void haut(out vec3 p,out vec3 n){p=(M*vec4(position,1.)).xyz;n=normalize(mat3(M)*(normal));vK=col;vD=dat;vR=pl;
 if(schmier>0.){vec3 q=(V*vec4(position,1.)).xyz-p;float l=length(q);if(l>.07){q*=min(1.,.62/l);float a=max(0.,dot(n,q/l));float s=hs(floor(dot(position,vec3(9.,13.,7.)))*7.13);p+=q*schmier*a*(.30+.70*s*s)*smoothstep(.07,.30,l);}}}`;
export const TON_V=SKIN+`void main(){vec3 p;haut(p,vN);vP=p;gl_Position=projectionMatrix*viewMatrix*vec4(p,1.);}`;
export const LIN_V=SKIN+`uniform float H,A,linie,dick;void main(){vec3 p,n;haut(p,n);vP=p;vN=n;vec4 c=projectionMatrix*viewMatrix*vec4(p,1.),d=projectionMatrix*viewMatrix*vec4(p+n*.01,1.);vec2 e=(d.xy/d.w-c.xy/c.w)*vec2(A,1.);float l=length(e);e=l>1e-6?e/l:vec2(0.);float z=max(c.w,.05),sc=projectionMatrix[1][1];float w=dat.z*dick*linie*clamp(.0052*sc/z,.0011,.0068);c.xy+=e/vec2(A,1.)*w*1.24*c.w;c.z+=.0004*c.w;gl_Position=c;}`;
// dat: Art, Kantenglanz, Strichstärke, Nummer. Arten: 0 Kunststoff, 1 Stoff, 2 Gold, 3 Haar, 4 Stroh, 5 Haut, 6 Gesicht, 7 dunkler Stoff
export const TON_F=`precision highp float;varying vec3 vN,vP,vK,vR;varying vec4 vD;uniform sampler2D ges;uniform float geist,alpha,gluht;uniform vec3 geistF;`+RAUSCH+LICHT+`
 void main(){vec3 N=normalize(vN),Vw=normalize(cam-vP);if(!gl_FrontFacing)N=-N;vec3 A=vK;vec4 gs=texture2D(ges,vec2(vR.x/1.25+.5,vR.y/1.25+.5));float art=floor(vD.x+.5),d=dot(N,normalize(L)),fr=1.-max(dot(N,Vw),0.);
  if(geist>0.){float g=.30+.70*pow(fr,1.5);gl_FragColor=vec4(mix(geistF,vec3(1.),smoothstep(.72,1.,fr)*.6),alpha*g);return;}
  float glanz=0.;vec3 b=abs(vR);vec2 w=b.x>b.y&&b.x>b.z?vR.zy:vR.xy;
  if(art==1.||art==7.){float fa=n2(vec2(vR.x*3.1+vR.z*2.7,vR.y*1.25)+vD.w*3.7);d+=(fa-.5)*.34;float g=sin(vR.y*150.)*.5+sin((vR.x+vR.z)*150.)*.5;A*=1.+.030*g;}
  if(art==2.){float g=dot(N,normalize(Vw+vec3(-.25,.85,.2)));float x=g+.10*(n2(vR.xy*7.+vD.w)-.5);A=mix(vec3(.62,.33,.08),A*1.12,smoothstep(.30,.62,x));A=mix(A,vec3(1.,.96,.72),smoothstep(.90,.93,x));}
  if(art==3.){float x=dot(N,normalize(Vw+vec3(-.2,1.1,.0)));x+=.004*sin(vR.x*9.+vD.w);glanz=smoothstep(.86,.89,x)*(1.-smoothstep(.95,.98,x))*.55;}
  if(art==4.){float r=length(vR.xz),a=atan(vR.x,vR.z);float g=sin(r*62.)*.5+.5,h=n2(vec2(a*34.,r*7.));A*=.80+.17*g+.16*h;A=mix(A,A*vec3(.70,.55,.45),smoothstep(.90,1.,sin(a*16.))*.55);}
  if(art==5.||art==6.)d=mix(d,.5,.06);
  float s=schatten(vP,N);float li=smoothstep(.015,.085,d)*s;vec3 S=schattenfarbe(A,N,seite);if(art>4.5&&art<6.5)S=mix(S,A*vec3(.86,.72,.78),.55);vec3 K=A*hell*(.86+.22*smoothstep(.1,.95,d));
  vec3 k=mix(S,K,li);k=mix(k,k*vec3(1.05,.88,.86),smoothstep(.0,.45,li)*smoothstep(1.,.55,li)*.8); // warmer Saum an der Schattenkante
  k+=glanz*mix(vec3(.45,.40,.62),vec3(.62,.60,.70),li);
  k+=vD.y*(.05+.55*A)*(.25+.75*li)*.75; // helle Kante an den gerundeten Ecken
  float sp=pow(max(0.,dot(reflect(-Vw,N),normalize(L))),42.);k+=sp*li*(art==0.||art==6.||art==5.?.16:.05);
  if(art==6.&&N.z*0.+vR.z>.30){vec4 g=gs;k=mix(k,g.rgb/max(g.a,.001)*mix(mix(vec3(.62,.50,.62),vec3(.60,.54,.86),clamp(.5+.5*seite,0.,1.)),vec3(1.),li*.7+.3),g.a);}
  k=rand(k,A,N,Vw,1.);k=nah(k,A,N,vP,1.);k+=A*gluht;
  if(modus>0.){float w2=smoothstep(.10,.13,d*.8*s+fr*.35-.02);k=modus<1.5?vec3(w2):modus<2.5?vec3(1.-w2):mix(vec3(.03,0.,.03),vec3(1.,.09,.05),w2);if(art==6.&&vR.z>.30){float a=gs.a;k=mix(k,modus<1.5?vec3(0.):modus<2.5?vec3(1.):vec3(0.),step(.5,a));}}
  gl_FragColor=vec4(k,1.);}`;
export const LIN_F=`precision highp float;varying vec3 vN,vP,vK,vR;varying vec4 vD;uniform float modus;void main(){vec3 k=vK*.10+vec3(.030,.016,.045);if(modus>0.)k=modus<1.5?vec3(0.):modus<2.5?vec3(1.):vec3(0.);gl_FragColor=vec4(k,1.);}`;
export const TIEFE_F=`precision highp float;void main(){gl_FragColor=vec4(gl_FragCoord.z,0.,0.,1.);}`;
export const material=(u,o={})=>{const s=o.seite||T.FrontSide;return{ton:new T.ShaderMaterial({uniforms:u,vertexShader:TON_V,fragmentShader:TON_F,side:s,...(o.geist?{transparent:true,depthWrite:true}:{})}),lin:new T.ShaderMaterial({uniforms:u,vertexShader:LIN_V,fragmentShader:LIN_F,side:T.BackSide}),tief:new T.ShaderMaterial({uniforms:u,vertexShader:TON_V,fragmentShader:TIEFE_F,side:T.DoubleSide})}};
