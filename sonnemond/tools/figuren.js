// Die beiden Figuren aus den fertigen Animationen: Sonnenfresser und Mondschnitter, Teil für Teil mit denselben Maßen und Farben
import * as T from 'three';import{RoundedBoxGeometry}from'three/addons/geometries/RoundedBoxGeometry.js';
import{v3,G,GR,TEILE,U,skelett,matrix,material}from'./kern.js';import{MD,Modell}from'./welt.js';
const f=(r,g,b)=>[r,g,b],PI=Math.PI;
const SO={haut:f(.96,.75,.59),nacht:f(.115,.125,.215),gold:f(.96,.72,.25),rot:f(.72,.09,.12),haar:f(.085,.075,.115)};
const MO={haut:f(.94,.75,.61),nacht:f(.095,.095,.155),gold:f(.96,.72,.26),rot:f(.80,.07,.13),haar:f(.07,.062,.09),weiss:f(.93,.92,.96),stroh:f(.88,.69,.40)};
// [Glied, Größe, Farbe, x,y,z (Roblox: vorn = -z), Winkel, Form, Art]
const BAU={sonne(){const c=SO,t='torso',L=[[t,[2,2,1],c.nacht,0,0,0,0,'K',7],['kopf',[1.25,1.25,1.25],c.haut,0,0,0,0,'kopf',6]],a=(...q)=>L.push(q);
  a(t,[2.06,.3,1.08],c.rot,0,-.72,0,0,0,1);a(t,[.34,.42,.1],c.gold,0,-.72,-.56,0,0,2);a(t,[.16,1.7,.06],c.gold,-.32,.12,-.52,[0,0,24],0,2);a(t,[.16,1.7,.06],c.gold,.32,.12,-.52,[0,0,-24],0,2);a(t,[1.5,1.5,.06],c.rot,0,.05,.52,0,0,1);a(t,[.9,.9,.08],c.gold,0,.05,.55,[0,0,45],0,2);
  for(const q of['R','L']){const A='arm'+q,B='bein'+q;a(A,[1,2,1],c.nacht,0,0,0,0,'K',7);a(B,[1,2,1],c.nacht,0,0,0,0,'K',7);a(A,[1.08,.2,1.08],c.gold,0,-.42,0,0,0,2);a(A,[1.04,.5,1.04],c.haut,0,-.77,0,0,0,5);a(A,[1.12,.4,1.12],c.rot,0,.82,0,0,0,1);a(B,[1.08,.5,1.12],c.haar,0,-.77,-.03,0,0,7);a(B,[1.1,.12,1.14],c.gold,0,-.5,-.03,0,0,2)}
  const h='kopf';a(h,[1.36,.5,1.34],c.haar,0,.48,.05,0,0,3);a(h,[1.34,.95,.4],c.haar,0,.1,.5,0,0,3);a(h,[1.32,.17,.1],c.rot,0,.27,-.63,0,0,1);a(h,[.22,.22,.1],c.gold,0,.27,-.68,[0,0,45],0,2);
  for(const q of[[-.45,.72,-.35,-20,0,28],[0,.85,-.4,-28,0,0],[.45,.72,-.35,-20,0,-28],[-.6,.62,.1,10,0,48],[.6,.62,.1,10,0,-48],[0,.92,.1,15,0,8],[-.3,.8,.45,40,0,20],[.35,.8,.45,40,0,-20],[0,.4,.75,75,0,0]]){a(h,[.36,.85,.36],c.haar,q[0],q[1],q[2],[q[3],q[4],q[5]],0,3);a(h,[.2,.5,.2],c.haar,q[0]*1.35,q[1]+.42,q[2]*1.4,[q[3],q[4],q[5]+20],0,3)}return L},
 mond(){const c=MO,t='torso',L=[[t,[2,2,1],c.weiss,0,0,0,0,'K',1],['kopf',[1.25,1.25,1.25],c.haut,0,0,0,0,'kopf',6]],a=(...q)=>L.push(q);
  a(t,[2.08,.42,1.1],c.nacht,0,-.66,0,0,0,7);a(t,[2.1,.1,1.12],c.rot,0,-.66,0,0,0,1);a(t,[.3,1.7,.06],c.nacht,-.34,.2,-.52,[0,0,27],0,7);a(t,[.3,1.7,.06],c.nacht,.34,.2,-.52,[0,0,-27],0,7);a(t,[.5,.55,.05],c.haut,0,.78,-.5,0,0,5);a(t,[1,1,.06],c.rot,0,.1,.52,[0,0,45],0,1);a(t,[.62,.62,.08],c.gold,0,.1,.53,[0,0,45],0,2);a(t,[1.9,.5,1.5],c.rot,0,1.05,0,0,'S',1);
  for(const q of['R','L']){const A='arm'+q,B='bein'+q,s=q=='R'?1:-1;a(A,[1,2,1],c.weiss,0,0,0,0,'K',1);a(B,[1,2,1],c.nacht,0,0,0,0,'K',7);a(A,[1.22,.85,1.35],c.weiss,0,-.1,.08,0,0,1);a(A,[1.26,.14,1.39],c.nacht,0,-.52,.08,0,0,7);a(A,[1.04,.56,1.04],c.nacht,0,-.69,0,0,0,7);a(A,[1.06,.3,1.06],c.haut,0,-.885,0,0,0,5);a(B,[1.16,1.35,1.2],c.nacht,0,.25,0,0,0,7);a(B,[.05,1.2,1.22],f(.2,.19,.27),.3*s,.25,0,0,0,7);a(B,[1.04,.4,1.04],c.weiss,0,-.7,0,0,0,1);a(B,[1.12,.14,1.3],c.stroh,0,-.96,-.08,0,0,4)}
  const h='kopf';a(h,[1.36,.6,1.34],c.haar,0,.4,.05,0,0,3);a(h,[1.34,1,.4],c.haar,0,.05,.52,0,0,3);a(h,[.4,1.3,.35],c.haar,0,-.3,.85,[-18,0,0],0,3);a(h,[.22,.75,.2],c.haar,-.6,.05,-.52,[0,0,-6],0,3);a(h,[.22,.75,.2],c.haar,.6,.05,-.52,[0,0,6],0,3);
  a('hut',[3.3,1.05,3.3],c.stroh,0,.86,0,0,'kegel',4);a('hut',[3.36,.06,3.36],f(.5,.33,.16),0,.35,0,0,'scheibe',4);a('hut',[.3,.3,.3],c.rot,0,1.4,0,0,'ball',1);return L}};
function geo(form,s){if(form=='kopf')return new RoundedBoxGeometry(...s,7,.34);if(form=='kegel'){const p=[];for(let i=0;i<=14;i++){const u=i/14;p.push(new T.Vector2(.5*(1-u)*(1+.10*Math.sin(u*PI)),u-.5))}return new T.LatheGeometry(p,96).scale(...s)}if(form=='scheibe')return new T.CylinderGeometry(.5,.5,1,96).scale(...s);if(form=='ball')return new T.SphereGeometry(.5,28,18).scale(...s);const m=Math.min(...s);return new RoundedBoxGeometry(...s,4,form=='K'?.075:form=='S'?.13:Math.min(.055,m*.42))}
export function bauteile(name){ // Glied -> ein Gitter
 const je={};BAU[name]().forEach(([glied,s,c,x,y,z,w,form,art],nr)=>{const J=je[glied]??={p:[],n:[],pl:[],c:[],d:[],i:[]};const g=geo(form,s);w=w||[0,0,0];const m=new T.Matrix4().compose(v3(-x,y,-z),new T.Quaternion().setFromEuler(new T.Euler(-w[0]*G,w[1]*G,-w[2]*G,'XYZ')),v3(1,1,1)),P=g.attributes.position,N=g.attributes.normal,b=J.p.length/3,e=v3(),n=v3(),klein=Math.min(...s)<.2;
  for(let i=0;i<P.count;i++){e.fromBufferAttribute(P,i);n.fromBufferAttribute(N,i).normalize();const k=form&&form!='K'&&form!='S'?0:Math.min(1,(1-Math.max(Math.abs(n.x),Math.abs(n.y),Math.abs(n.z)))*3.2);J.pl.push(e.x,e.y,e.z);e.applyMatrix4(m);n.transformDirection(m);J.p.push(e.x,e.y,e.z);J.n.push(n.x,n.y,n.z);J.c.push(...c);J.d.push(art,k,klein?.62:1,nr)}
  if(g.index)for(const i of g.index.array)J.i.push(i+b);else for(let i=0;i<P.count;i++)J.i.push(i+b)});
 for(const k in je){const J=je[k],g=new T.BufferGeometry();for(const[n,q,s]of[['position',J.p,3],['normal',J.n,3],['pl',J.pl,3],['col',J.c,3],['dat',J.d,4]])g.setAttribute(n,new T.Float32BufferAttribute(q,s));g.setIndex(J.i);je[k]=g}return je}
const CACHE={};
export class Figur{
 constructor(name,sz,szT,{geist=0}={}){this.name=name;this.gr=GR;this.g=new T.Group();sz.add(this.g);this.gT=new T.Group();if(szT)szT.add(this.gT);const B=CACHE[name]??=bauteile(name);
  this.u={ges:{value:null},schmier:{value:0},geist:{value:geist},geistF:{value:new T.Color(1,1,1)},alpha:{value:1},gluht:{value:0},dick:{value:1},seite:{value:0}};this.M={};
  for(const k in B){const m=this.M[k]={M:{value:new T.Matrix4()},V:{value:new T.Matrix4()}};const mat=material({...U,...this.u,...m},{geist});const n=[mat.ton,...(geist?[]:[mat.lin])].map(q=>{const x=new T.Mesh(B[k],q);x.frustumCulled=false;if(geist)x.renderOrder=12;this.g.add(x);return x});if(szT){const x=new T.Mesh(B[k],mat.tief);x.frustumCulled=false;this.gT.add(x);n.push(x)}m.netz=n}
  this.stoff=[];this.hut=null;
  if(name=='mond'&&!geist){const dreh=new T.Matrix4().makeRotationY(PI);this.sitz=k=>dreh.clone().multiply(new T.Matrix4().fromArray(MD[k]));this.katana=new Modell(this.g,MD.katana,'m_',this.gT);this.scheide=new Modell(this.g,MD.scheide,'m_',this.gT)}}
 zeig(j){this.g.visible=this.gT.visible=j}
 stell(P,W,P0,W0){this.P=P;this.sk=skelett(P,W,this.gr);const v=P0?skelett(P0,W0,this.gr):this.sk;for(const k in this.M){const h=k=='hut';this.M[k].M.value.copy(h&&this.hut?this.hut:matrix(this.sk[h?'kopf':k]));this.M[k].V.value.copy(h&&this.hut?this.hut:matrix(v[h?'kopf':k]))}
  if(this.katana){const t=matrix(this.sk.torso);this.scheide.stell(t.clone().multiply(this.sitz('scheide_sitz')));this.katana.stell(this.steckt?t.clone().multiply(this.sitz('katana_sitz')).multiply(new T.Matrix4().makeTranslation(0,0,this.steckt-1)):matrix(this.sk.schwert))}}
}
