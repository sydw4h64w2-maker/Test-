"""Erzeugt alle Modelle und Texturen von „Schachmatt“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
from grund import *
import math
def alpha(name,a): T[name]=(np.ones(a.shape+(3,))*255,np.clip(a,0,1))
def rausch2(h,w,seed,sx,sy,okt=5):
    r=np.random.default_rng(seed); o=0; g=1
    for k in range(okt): a=G(r.normal(size=(h,w)),(sy/2**k,sx/2**k),mode='wrap'); o=o+g*a/a.std(); g*=.55
    return o/o.std()
def glatt(name,v,t,k=4.): dazu(name,v,t,plan_uv(v,k,k))
def einfarbig(name,v,t): dazu(name,v,t,plan_uv(v,9,9),3)
def richt(v,t,ax,s=1):
    f=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,ax].sum(); return v,(t if f*s>0 else t[:,::-1])
KG=lambda q,a,b,ra,rb: kegel(q,a,b,ra,rb)
def kugeln(L,nu=16,nv=10): return ver(*[lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,nu,nv)),None if len(e)<3 else e[2],e[0],e[1]) for e in L])

def oben(v,t,k): dazu_=np.stack([v[:,0]/k,v[:,2]/k],-1); return dazu_
def ringnetz(r0,r1,nr,nw,hoehe,exp_=1.6):
    def f(U,W): a=U*2*np.pi; r=r0+(r1-r0)*W**exp_; x,z=np.sin(a)*r,np.cos(a)*r; return np.stack([x,hoehe(x,z,r),z],-1)
    v,t,_=gitter(f,nw,nr); return richt(v,t,1)
def saug(f,P,N,weit=1.):                                                                      # Punkte entlang N auf die Fläche schieben
    s=np.linspace(-weit,weit,160); q=P[:,None]+N[:,None]*s[None,::-1,None]; w=f(q); i=(w<0).argmax(1); return q[np.arange(len(P)),np.maximum(i-1,0)]
KL=(lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,6,4))

Q_=lambda c,h,r=.12: quader(h,r,c)
def rolle(a,b,ra,rb=None,n=20):                                                               # Zylinder von a nach b
    a,b=np.array(a,float),np.array(b,float); rb=ra if rb is None else rb; d=b-a; l=np.linalg.norm(d); d/=l; h=np.array([1.,0,0]) if abs(d[0])<.8 else np.array([0,0,1.]); u=np.cross(h,d); u/=np.linalg.norm(u); w=np.cross(d,u); k=min(.12*ra,.3)
    v,t=dreh([(.01,0),(max(ra-k,.01),0),(ra,k),(rb,l-k),(max(rb-k,.01),l),(.01,l)],n); return v@np.stack([u,d,w]) + a,t
def reif(c,R,r,ax='z',n=28):                                                                  # Ring um eine Achse
    v,t=schlauch([(R*math.cos(a),R*math.sin(a),0) for a in np.linspace(0,2*np.pi,n+1)],r,8); return lage((v,t),{'z':None,'y':rx(90),'x':ry(90)}[ax],c)


# ---------- Schachfiguren: Drehteile, Boden y=0, Blick nach -Z ----------
def fein(P,k=4):                                                                              # Profil glätten, Kanten bleiben
    P=np.array(P,float); return [tuple(p) for p in P]
def figur(name,P,n=40,extra=(),k=8.): v,t=dreh(fein(P),n); kiste(name,*ver((v,t),*extra),1/k)
FUSS=lambda r: [(.01,0),(r,0),(r,1.6),(r*.96,2.1),(r*.86,2.5),(r*.90,3.2),(r*.90,3.9),(r*.80,4.5)]
P=FUSS(9)+[(6.4,5.6),(5.6,8),(5.3,13),(5.5,17.5),(6.4,18.6),(6.4,19.6),(7.6,20.6),(7.8,21.4),(7.8,23.2),(6.2,23.2),(6.2,22.2),(.01,22.2)]
figur("turm",P,40,[lage(quader((1.35,1.5,.85),.18,(0,24.2,-6.95)),ry(45*i)) for i in range(8)])
glatt("turm_gold",*ver(reif((0,3.0,0),8.2,.34,'y',36),reif((0,19.1,0),6.5,.30,'y',36),reif((0,8.4,0),5.75,.22,'y',36),*[lage(Q_((0,12.6,-5.35),(.95,1.9,.18),.08),ry(90*i)) for i in range(4)],*[lage(rolle((0,14.3,-5.0),(0,14.3,-5.55),.95,.95,14),ry(90*i)) for i in range(4)]),4)
N=[]
for i in range(4): N+=[lage(Q_((0,12.4,-5.62),(.55,1.6,.10),.05),ry(90*i))]
einfarbig("turm_licht",*ver(*N))
def prof_sdf(P):
    P=np.array(P,float); y,r=P[:,1],P[:,0]; o=np.argsort(y,kind='stable'); y=y[o]+np.arange(len(y))*1e-6; r=r[o]; return lambda p: (np.hypot(p[...,0],p[...,2])-np.interp(p[...,1],y,r,left=-1,right=-1))*.75
LP=FUSS(8.4)+[(5.6,5.6),(4.0,9),(3.4,14),(3.6,17.6),(5.6,18.4),(5.8,19.2),(4.0,20.2),(3.6,21),(4.8,23.4),(5.0,25.4),(4.4,28),(2.8,30.6),(1.2,31.9),(1.5,32.6),(1.3,33.6),(.01,34.2)]
def lae(p): k=np.maximum(prof_sdf(LP)(p),-p[...,1]); n=(p[...,1]-26.2)*.80-(p[...,0])*.60; return np.maximum(k,-np.maximum(np.abs(n)-.55,-(p[...,0]+.6)*1.))
v,t=netz(lae,(-9,-.3,-9),(9,34.8,9),.36,17000); kiste("laeufer",v,t,1/8)
glatt("laeufer_gold",*ver(reif((0,3.0,0),7.6,.32,'y',36),reif((0,18.8,0),5.8,.32,'y',36),reif((0,21.0,0),3.75,.24,'y',30),lage(kugeln([((0,0,0),(1.45,1.45,1.45))],16,10),None,(0,33.2,0))),4)
v,t=quader((2.6,.34,4.2),.1); einfarbig("laeufer_licht",*lage((v,t),rz(36.9),(1.9,27.6,0)))
def ross(p):                                                                                  # Pferdekopf aus weichen Grundkörpern
    q=spiegel(p); k=KG(q*np.array([1.15,1,1]),(0,6,1.4),(0,15,2.6),5.6,4.4); k=sm(k,KG(q*np.array([1.2,1,1]),(0,15,2.6),(0,22.4,-1.2),4.3,3.5),1.4); k=sm(k,KG(q,(0,22.6,-2.2),(0,17.4,-9.2),3.3,1.95),1.2); k=sm(k,ell(q,(1.5,20.0,-3.2),(1.7,2.9,2.8)),.7); k=sm(k,ell(q,(0,16.6,-10.0),(2.0,1.8,1.9)),.7)
    k=np.maximum(k,-ell(q,(1.35,16.9,-11.6),(.42,.55,.7))); k=np.maximum(k,-ell(q,(1.5,15.4,-10.6),(1.6,.24,1.8))); k=np.minimum(k,np.maximum(ell(q,(1.8,26.2,-.6),(.9,2.5,.8)),-ell(q,(1.9,26.3,-1.5),(.5,1.7,.6)))); k=sm(k,ell(q,(2.6,21.9,-3.8),(.9,.45,1.3)),.35)
    return sm(k,np.maximum(np.hypot(p[...,0],p[...,2])-np.interp(p[...,1],[4,5.5,7],[6.9,6.2,5.0]),np.abs(p[...,1]-5.2)-1.6),.8)
v,t=netz(ross,(-7.6,3.2,-13),(7.6,29.4,8.6),.34,14500); v2,t2=dreh(FUSS(9)+[(.01,4.5)],40); kiste("springer",*ver((v,t),(v2,t2)),1/8)
N=[]
for i in range(11): u=i/10; y=26.4-19.4*u; z=np.interp(y,[6,11,15,20,24,27],[7.2,7.5,7.6,5.2,2.4,-.6]); N.append(lage(huelle_(np.array([(-.75,-1.7,-1.),(.75,-1.7,-1.),(.75,1.2,-1.6),(-.75,1.2,-1.6),(-.35,.2,2.4),(.35,.2,2.4),(0,1.6,2.1)])),rx(-46+52*u),(0,y,z)))
N+=[lage(quader((.42,1.9,.62),.15),rz(16),(0,25.6,-3.9)),reif((0,3.0,0),8.2,.34,'y',36),schlauch([(s*x,y,z) for s in(-1,) for x,y,z in((2.4,17.0,-9.2),(3.2,18.6,-6.6),(3.75,20.6,-3.4),(3.6,23.6,-.8))],.24,6),schlauch([(x,y,z) for x,y,z in((2.4,17.0,-9.2),(3.2,18.6,-6.6),(3.75,20.6,-3.4),(3.6,23.6,-.8))],.24,6),schlauch([(2.35*math.sin(a),17.9+.3*math.cos(a)*0,-8.2-2.7*math.cos(a)*.0+2.3*0-2.35*math.cos(a)*.0) for a in(-1.57,0,1.57)],.2,6)]
glatt("springer_gold",*ver(*N),4); einfarbig("springer_auge",*kugeln([((s*2.75,21.3,-4.4),(.55,.62,.85)) for s in(-1,1)],12,8))
DP=FUSS(9)+[(6.2,5.8),(4.4,9.6),(3.7,16),(3.7,21.4),(6.0,22.6),(6.2,23.6),(4.4,24.8),(4.1,26),(5.6,31.4),(6.4,34.4),(5.4,34.8),(3.2,36.4),(.01,37)]
figur("dame",DP,40,[lage(huelle_(np.array([(-1.1,33.6,-6.0),(1.1,33.6,-6.0),(-1.1,33.6,-5.0),(1.1,33.6,-5.0),(0,37.6,-7.4)])),ry(45*i)) for i in range(8)])
glatt("dame_gold",*ver(reif((0,3.0,0),8.2,.34,'y',36),reif((0,23.1,0),6.2,.32,'y',36),reif((0,26,0),4.3,.24,'y',30),lage(kugeln([((0,0,0),(1.5,1.5,1.5))],16,10),None,(0,38.0,0)),*[lage(kugeln([((0,37.8,-7.5),(.62,.62,.62))],8,6),ry(45*i)) for i in range(8)]),4)
KW=FUSS(9)+[(6.4,5.8),(4.6,9.6),(4.0,16),(4.0,22.4),(6.2,23.6),(6.4,24.6),(4.8,25.8),(4.6,27),(6.6,33.6),(6.4,34.6),(3.6,36.4),(1.0,37.4),(.01,37.6)]
figur("koenig_w",KW,40,[Q_((0,40.2,0),(.75,3.1,.6)),Q_((0,40.8,0),(2.3,.75,.6))]); glatt("koenig_w_gold",*ver(reif((0,3.0,0),8.2,.34,'y',36),reif((0,24.1,0),6.4,.32,'y',36),reif((0,33.9,0),6.6,.34,'y',36)),4)
BP=[(.01,0),(1.55,0),(1.55,.35),(1.42,.5),(1.46,.72),(1.2,.95),(.78,1.5),(.66,2.3),(.72,2.6),(1.12,2.75),(1.12,2.95),(.74,3.1)]+[(1.12*math.sin(a),4.05-1.12*math.cos(a)) for a in np.linspace(.75,3.1,12)]+[(.01,5.18)]
figur("bauer",BP,30,(),2.4)
einfarbig("bauer_auge",*kugeln([((s*.40,4.18,-.98),(.30,.36,.14),ry(-20*s)) for s in(-1,1)],14,10)); einfarbig("bauer_pupille",*ver(kugeln([((s*.36,4.12,-1.12),(.13,.18,.07)) for s in(-1,1)],10,8),*[lage(quader((.30,.055,.05),.02),ry(-20*s)@rz(-18*s),(s*.42,4.58,-1.02)) for s in(-1,1)],schlauch([(-.26,3.52,-1.02),(-.13,3.62,-1.08),(0,3.55,-1.10),(.13,3.62,-1.08),(.26,3.52,-1.02)],.045,6)))
einfarbig("bauer_kreuz",*ver(*[lage(quader((.34,.06,.06),.02),ry(-20*s)@rz(45*k),(s*.40,4.18,-1.12)) for s in(-1,1) for k in(-1,1)]))

# ---------- Der schwarze König, 72 Studs hoch, längs in zwei Hälften ----------
XP=np.array([(.01,0),(16,0),(16,2.6),(15.2,3.6),(13.6,4.2),(14.2,5.6),(14.2,7.0),(12.6,8.2),(10,10.2),(8.0,14),(6.8,20),(6.6,27),(7.6,33),(12.4,36),(12.8,37.2),(12.4,38.2),(8.4,39.6),(8.0,41),(9.4,46),(11.6,52),(12.6,55),(12.2,56),(8.8,57.4),(5.0,59.8),(1.8,61),(.01,61.2)])
ku=np.r_[0,np.cumsum(np.linalg.norm(np.diff(XP,axis=0),axis=1))]; ru=lambda W: (np.interp(W*ku[-1],ku,XP[:,0]),np.interp(W*ku[-1],ku,XP[:,1])); ry_=lambda y: np.interp(y,XP[:,1]+np.arange(len(XP))*1e-6,XP[:,0])
def halb(U,W): r,y=ru(W); a=U*np.pi; rr=r*(1+.018*np.cos(a*16)*((y>10)&(y<34))); return np.stack([rr*np.sin(a),y,-rr*np.cos(a)],-1)
v,t,_=gitter(halb,56,120); t=putz(v,t); v,t=richt(v,t,0); HK=ver((v,t),Q_((1.0,66.4,0),(1.0,5.4,1.1),.3),Q_((2.6,67.4,0),(2.6,1.2,1.1),.3))
GO=[schlauch([(r*math.sin(a),y,-r*math.cos(a)) for a in np.linspace(.02,3.12,22)],d,8) for y,r,d in((6.3,14.3,.55),(37.2,12.9,.6),(41,8.2,.42),(54.4,12.6,.6))]
for i in range(6): a=(i+.5)/6*math.pi; GO.append(lage(huelle_(np.array([(-2.0,54.6,-13.0),(2.0,54.6,-13.0),(-2.0,54.6,-11.8),(2.0,54.6,-11.8),(0,62.4,-15.6)])),ry(180-math.degrees(a)+180)))
GO+=[Q_((1.55,34.0,-7.9),(.9,.9,.5),.2)]
AG=[lage(huelle_(np.array([(1.2,-.9,0),(5.6,1.9,1.9),(5.0,.2,1.4),(2.4,-1.5,.2),(1.2,-.9,.8),(5.6,1.9,2.7),(5.0,.2,2.2),(2.4,-1.5,1.0)])),None,(0,49.0,-10.9))]
MU=[lage(huelle_(np.array([(x0,y0,0),(x1,y1,.35*k),(x0,y0-1.0,0),(x1,y1-1.0,.35*k),(x0,y0,1.),(x1,y1,1.+.35*k),(x0,y0-1.0,1.),(x1,y1-1.0,1.+.35*k)])),None,(0,43.4,-9.25+.32*k)) for k,(x0,y0,x1,y1) in enumerate(((0,0,1.2,.9),(1.2,.9,2.4,-.2),(2.4,-.2,3.6,1.1),(3.6,1.1,4.6,.6)))]
for s,nm in((1,"r"),(-1,"l")):
    g=lambda n: lage(n,None,(0,0,0),(s,1,1)); kiste("koenig_"+nm,*g(HK),1/14); glatt("koenig_gold_"+nm,*g(ver(*GO)),6); einfarbig("koenig_auge_"+nm,*g(ver(*AG,*MU)))
def schn(U,W): r,y=ru(W); return np.stack([0*r+.35,y,(U*2-1)*r*.97],-1)
v,t,_=gitter(schn,10,90); t=putz(v,t); v2=v.copy(); v2[:,0]=-.35; v,t=richt(v,t,0); einfarbig("koenig_schnitt",np.concatenate([v,v2]),np.concatenate([t,t[:,::-1]+len(v)]))
def faust(p):                                                                                 # schwebender Panzerhandschuh, Knöchel nach unten
    k=np.minimum.reduce([99+0*p[...,0]]); k=sm(ell(p,(0,1.2,.2),(4.4,3.6,3.2)),KG(p,(0,3.0,.4),(0,7.0,.6),2.6,3.4),.8)
    for i in range(4): x=-3.1+2.07*i; k=np.minimum(k,sm(KG(p,(x,-.4,-2.0),(x,-2.6,-1.5),1.12,1.10),KG(p,(x,-2.6,-1.5),(x,-2.4,1.2),1.10,.95),.2))
    return sm(k,KG(p,(4.2,1.0,-.6),(2.2,-1.6,-3.0),1.25,1.05),.3)
v,t=netz(faust,(-5.6,-4.4,-4.6),(6.0,10.8,4.6),.32,9000); kiste("faust",v,t,1/7); glatt("faust_gold",*ver(reif((0,6.6,.6),3.5,.5,'y',28),reif((0,9.2,.6),3.7,.5,'y',28),*[lage(huelle_(np.array([(-.7,0,-.7),(.7,0,-.7),(-.7,0,.7),(.7,0,.7),(0,-2.2,0)])),rx(18),(-3.1+2.07*i,-3.4,-1.0)) for i in range(4)]),4)

# ---------- Das Brett ----------
v,t=quader((7.92,1.6,7.92),.22,(0,-1.6,0)); dazu("feld",v,t,np.stack([v[:,0]/16+.5+v[:,1]/16,v[:,2]/16+.5+v[:,1]/16],-1))
N=[]
for a in(0,90,180,270): N+=[lage(Q_((0,-2.4,-68.6),(73,3.2,4.4),.5),ry(a)),lage(Q_((0,-6.4,-66),(68,1.4,3.6),.4),ry(a))]
N+=[lage(rolle((0,-6,0),(0,3.4,0),6.4,5.6,8),ry(22.5),(x,0,z)) for x in(-70,70) for z in(-70,70)]; kiste("brettrand",*ver(*N),1/18)
N=[]
for a in(0,90,180,270): N+=[lage(Q_((0,.86,-65.2),(65.6,.22,.5),.1),ry(a)),lage(Q_((0,.86,-72),(72,.22,.4),.1),ry(a)),*[lage(quader((1.3,.2,1.3),.1),ry(a)@ry(45),tuple(ry(a)@np.array([x,.86,-68.6]))) for x in np.arange(-56,57,16)],*[lage(Q_((x,-3.2,-73.0),(5.2,1.3,.2),.1),ry(a)) for x in np.arange(-56,57,16)]]
N+=[reif((x,3.5,z),5.4,.4,'y',24) for x in(-70,70) for z in(-70,70)]; glatt("brettgold",*ver(*N),6)
def unten(p): r=np.maximum(np.abs(p[...,0]),np.abs(p[...,2]))*.72+np.hypot(p[...,0],p[...,2])*.28; h=-p[...,1]; return (r-np.interp(h,[0,6,8,20,46,74,96],[63,60,54,46,30,14,1])-3.5*rausch(p/40,17,2.2,18)*np.clip(h/14,0,1))*.6
v,t=netz(unten,(-68,-100,-68),(68,-4,68),2.7,15000); kiste("sockel",v,t,1/34)
# ---------- Heldenzeug: Schwert, Krone, Umhang, Flügel ----------
V_=np.array([(0,.45,0)]); 
def klg(l,b,d): return huelle_(np.array([(s*b,.4,0) for s in(-1,1)]+[(s*b*.82,l*.84,0) for s in(-1,1)]+[(0,.4,s*d) for s in(-1,1)]+[(0,l*.84,s*d*.8) for s in(-1,1)]+[(0,l,0)]))
glatt("klinge",*klg(4.6,.27,.07),1.5); glatt("schwert_gold",*ver(lage(quader((.95,.10,.13),.05),None,(0,.36,0)),*[lage(kugeln([((0,0,0),(.17,.15,.15))],10,8),None,(s*.98,.42,0)) for s in(-1,1)],huelle_(np.array([(-.40,.42,-.10),(.40,.42,-.10),(-.40,.42,.10),(.40,.42,.10),(0,1.15,-.06),(0,1.15,.06)])),reif((0,-.62,0),.17,.05,'y',14),lage(kranz(.02,.26,.12,.04,18),None,(0,-.92,0)),*[lage(quader((.08,.20,.05),.02),rz(a),(-.26*math.sin(math.radians(a)),-.92+.26*math.cos(math.radians(a)),0)) for a in(90,180,270)]),1.2)
glatt("schwert_griff",*rolle((0,-.72,0),(0,.36,0),.115,.115,12),.8); einfarbig("schwert_stein",*kugeln([((0,.40,s*.13),(.15,.17,.08)) for s in(-1,1)]+[((0,-.92,s*.08),(.12,.12,.06)) for s in(-1,1)],12,8))
einfarbig("lichtklinge",*ver(klg(1.,.052,.016))); einfarbig("lichtkern",*ver(klg(1.02,.026,.024)))
N=[lage(kranz(.70,.80,.17,.03,40),rx(90),(0,.62,0),(1,1,1))]+[lage(huelle_(np.array([(-.19,.70,-.79),(.19,.70,-.79),(-.19,.70,-.71),(.19,.70,-.71),(0,1.26,-.90),(0,1.26,-.84)])),ry(45*i)) for i in range(8)]+[lage(kugeln([((0,1.30,-.88),(.075,.075,.075))],8,6),ry(45*i)) for i in range(8)]; glatt("krone",*ver(*N),1.4)
einfarbig("krone_stein",*ver(*[lage(kugeln([((0,.64,-.80),(.09,.10,.05))],10,8),ry(45*i)) for i in range(8)]))
def um(U,W): x=(U-.5)*2; b=.95+.85*W; return np.stack([x*b,-W*3.9,.12+.95*W**1.4+.13*np.sin(U*17)*W+.10*np.cos(x*3)],-1)
v,t,uv=gitter(um,40,22); v,t=richt(v,t,2); v2=v.copy(); v2[:,2]-=.06; dazu("umhang",np.concatenate([v,v2]),np.concatenate([t,t[:,::-1]+len(v)]),np.concatenate([uv,uv]),0)
glatt("umhang_gold",*ver(*[lage(kugeln([((0,0,0),(.24,.24,.14))],12,8),None,(s*.72,.0,-1.05)) for s in(-1,1)],schlauch([(-.72,0,-1.08),(-.36,-.20,-1.12),(0,-.26,-1.14),(.36,-.20,-1.12),(.72,0,-1.08)],.05,6)),1)
def fluegel(s):
    N=[]
    for i in range(11): u=i/10; a=math.radians(12+92*u); l=4.6+4.4*math.sin(u*2.2+.4); o=np.array([.5+2.9*u*(1-.35*u),1.9*math.sin(u*2.6),.15]); d=np.array([math.sin(a),math.cos(a),.10]); q=np.array([d[1],-d[0],0]); P=[o,o+d*l*.35+q*.42,o+d*l*.8+q*.34,o+d*l,o+d*l*.8-q*.30,o+d*l*.35-q*.36]; N.append(huelle_(np.array([p+np.array([0,0,z]) for p in P for z in(-.05-.02*i,.05-.02*i)]))) 
    return lage(ver(*N),None,(0,0,0),(s,1,1))
einfarbig("fluegel_r",*fluegel(1)); einfarbig("fluegel_l",*fluegel(-1))
# ---------- Die Taube: Mitte des Bauchs im Ursprung, Blick nach -Z, etwa 2 breit ----------
def tb(p): q=spiegel(p); k=ell(q,(0,0,.1),(.86,.84,1.18)); k=sm(k,ell(q,(0,.12,-.55),(.70,.76,.72)),.25); k=sm(k,ell(q,(0,.10,1.35),(.46,.16,.85)),.25); return k
def tk(p): q=spiegel(p); k=KG(q,(0,-.10,.10),(0,.95,-.12),.56,.40); return sm(k,ell(q,(0,1.18,-.24),(.44,.42,.48)),.15)
glatt("taube",*netz(tb,(-1.1,-1.1,-1.5),(1.1,1.1,2.4),.06,8000),2); v,t=netz(tk,(-.8,-.9,-.9),(.8,1.8,.8),.05,6000); dazu("taube_kopf",v,t,np.stack([v[:,0]*.3+.5,1-(v[:,1]+.8)/2.6],-1))
einfarbig("taube_weiss",*ver(kugeln([((s*.34,1.28,-.44),(.17,.19,.12),ry(-40*s)) for s in(-1,1)],12,8),kugeln([((0,1.22,-.76),(.17,.10,.10))],10,8)))
einfarbig("taube_auge",*ver(kugeln([((s*.41,1.28,-.53),(.085,.10,.05),ry(-40*s)) for s in(-1,1)],10,8),*[lage(quader((.17,.035,.04),.015),ry(-40*s)@rz(-14*s),(s*.38,1.50,-.52)) for s in(-1,1)]))
glatt("taube_schnabel",*huelle_(np.array([(-.13,1.18,-.66),(.13,1.18,-.66),(0,1.30,-.66),(0,1.02,-.64),(0,1.06,-1.10),(.03,1.08,-1.08)])),1)
def tf(s): return lage(netz(lambda p: ell(p,(0,-.05,.45),(.12,.50,1.05)),(-.25,-.7,-.8),(.25,.6,1.7),.05,2500),None,(0,0,0),(s,1,1))
glatt("taube_fluegel",*tf(1),1.5)
N=[]
for s in(-1,1): N+=[schlauch([(s*.32,-.7,.1),(s*.34,-1.22,.0)],.055,6)]+[schlauch([(s*.34,-1.24,.0),(s*(.34+.20*k),-1.27,-.34 if k<2 else .22)],.05,6) for k in(-1,0,1)]
glatt("taube_fuss",*ver(*N),1)
# ---------- Kasten für geschlagene Figuren, Deckel mit Scharnier in der Kante ----------
N=[Q_((0,.4,0),(12,.4,5)),Q_((0,2.2,4.7),(12,1.8,.35)),Q_((0,2.2,-4.7),(12,1.8,.35)),Q_((-11.7,2.2,0),(.35,1.8,4.8)),Q_((11.7,2.2,0),(.35,1.8,4.8))]; kiste("kasten",*ver(*N),1/6)
N=[Q_((0,1.55,-4.85),(12.1,.35,4.9)),Q_((0,.8,-9.55),(12.1,.8,.3)),Q_((0,.8,-.2),(12.1,.8,.3)),Q_((-11.8,.8,-4.9),(.3,.8,4.8)),Q_((11.8,.8,-4.9),(.3,.8,4.8))]; kiste("kasten_deckel",*ver(*N),1/6); glatt("kasten_gold",*ver(Q_((0,.4,-9.95),(1.2,.9,.18)),*[Q_((s*11.6,1.6,-9.3),(.7,.45,.7)) for s in(-1,1)],lage(quader((1.4,.16,1.4),.06),ry(45),(0,1.95,-4.85))),3); glatt("filz",*Q_((0,.95,0),(11.4,.2,4.4)),4)
# Schachuhr am Himmel
v,t=dreh([(.01,-.04),(1,-.04),(1,.04),(.01,.04)],56); dazu("zifferblatt",*lage((v,t),rx(90)),np.stack([v[:,0]/2+.5,v[:,2]/2+.5],-1),2)
glatt("uhr",*ver(*[lage(kranz(1.0,1.13,.22,.05,56),None,(s*1.32,0,0)) for s in(-1,1)],Q_((0,-1.24,0),(2.7,.12,.24),.04),*[Q_((s*1.32,1.24,0),(.13,.13,.10),.03) for s in(-1,1)],Q_((0,1.10,0),(.28,.05,.08),.02),Q_((0,0,0),(.24,.09,.10),.03)),1); glatt("zeiger",*huelle_(np.array([(-.035,-.12,0),(.035,-.12,0),(0,.80,0),(0,.02,.03),(0,.02,-.03),(-.055,.5,0),(.055,.5,0)])),1)
def meer(x,z,r): return -2+26*rausch(np.stack([x/300,0*x,z/300],-1),23,2.2,20)+9*np.abs(rausch(np.stack([x/90,0*x,z/90],-1),24,2.0,20))
v,t=ringnetz(.5,1300,60,150,meer,1.6); glatt("wolkenmeer",v,t,300)
for i in range(3): huelle(f"splitter{i+1}",81+i,12,np.array([(.5,1.2,.4),(.8,.8,.5),(.4,.7,.9)][i]))
v,t=viele([(np.array([0,0,-.5]),np.array([0,0,.5]),.10,5)]); einfarbig("funke",v,t)
r=np.random.default_rng(11); N=[]
for i in range(54): a=r.uniform(0,6.283); e=r.uniform(-.15,.75); d=np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)]); r0=r.uniform(.45,.75); N.append((d*r0,d*r.uniform(.85,1.05),r.uniform(.006,.016),4))
einfarbig("funkenkranz",*viele(N)); einfarbig("strahl",*rolle((0,0,-.5),(0,0,.5),1.,1.,14))
v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=2

# ---------- Texturen ----------
from PIL import Image, ImageDraw, ImageFont
FONT='/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf'
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n; m=512; Ym,Xm=(np.mgrid[0:m,0:m]+.5)/m
def adern(seed,st,ader,k=1.,N_=512):
    f=kachel(N_,N_,seed,3,3); g=kachel(N_,N_,seed+1,7,7); h=kachel(N_,N_,seed+2,2,2); b=rampen(np.clip(.58+.13*f+.06*g,0,1),st); z=np.abs(np.sin(h*2.1+.55*g)); z2=np.abs(np.sin(f*1.7+.4*g+2)); b=mische(b,C(ader),np.clip(1-z*14,0,1)*.85*k); return mische(b,C(ader),np.clip(1-z2*22,0,1)*.5*k)
def rahm(b,farbe,w=.012,p=.045): q=np.minimum(np.minimum(Xm,1-Xm),np.minimum(Ym,1-Ym)); return mische(b,C(farbe),np.clip((w-np.abs(q-p))*260,0,1)*.95)
tex("weiss_t",adern(31,[(0,'a8bcb0'),(.4,'e4ecdc'),(.7,'fbfbec'),(1,'ffffff')],'9cb4a4')); tex("schwarz_t",adern(41,[(0,'06100f'),(.4,'122624'),(.7,'1e3a36'),(1,'3c6058')],'c8a448',.9))
tex("feldw_t",rahm(adern(51,[(0,'b8c8b8'),(.4,'d4dccc'),(.7,'e4e6d6'),(1,'f0f0e4')],'98ac9c'),'d8a840')); tex("felds_t",rahm(adern(61,[(0,'081816'),(.4,'14342f'),(.7,'1f4a42'),(1,'3c7468')],'58988a',.6),'e8c060'))
f=rausch2(n,n,21,12,12,5); g=rausch2(n,n,22,3,3,3)
tex("onyx_t",rampen(np.clip(.42+.16*f+.12*np.sin(Y*2*np.pi*3+f),0,1),[(0,'08060e'),(.45,'1c1628'),(.75,'3a2c50'),(1,'8468a8')])); tex("gold_t",rampen(np.clip(.5+.18*f+.10*g,0,1),[(0,'9c6414'),(.5,'ecb040'),(1,'fff4b4')])); tex("stahl_t",rampen(np.clip(.6+.12*rausch2(n,n,23,2,30,4)+.1*f,0,1),[(0,'7c98a4'),(.5,'d4e8ec'),(1,'ffffff')])); tex("leder_t",rampen(np.clip(.45+.2*np.sin(Y*2*np.pi*14),0,1),[(0,'401020'),(.5,'8c2038'),(1,'d05068')]))
b=rampen(np.clip(.5+.10*f+.10*np.sin(X*17+3),0,1),[(0,'7c0c24'),(.5,'c41c38'),(1,'f85860')]); e=np.minimum(np.minimum(X,1-X)*1.6,1-Y); b=mische(b,C('fff4dc'),np.clip((.085-e)*60,0,1)); 
for x0 in np.arange(.06,1,.11): b=mische(b,C('20202c'),np.clip((.014-np.hypot(X-x0,(Y-.955)*.6))*200,0,1))
b=mische(b,C('f0c050'),np.clip((.012-np.abs(e-.10))*200,0,1)); kx=np.abs(X-.5); ky=Y-.55; b=mische(b,C('f0c050'),np.clip((.02-np.maximum(np.minimum(np.maximum(kx-.0,np.abs(ky)-.15),np.maximum(np.abs(ky+.05),kx-.10)),0))*120,0,1)); tex("umhang_t",b)
tex("taube_t",rampen(np.clip(.5+.14*f+.25*np.sin(X*2*np.pi*2),0,1),[(0,'5c6878'),(.5,'98a8b8'),(1,'dce8f0')])); b=rampen(np.clip(Y+.05*f,0,1),[(0,'8090a8'),(.38,'8c9cb4'),(.52,'3cb890'),(.68,'8c50b8'),(.85,'98a8b8'),(1,'a8b8c4')]); tex("tkopf_t",b); tex("orange_t",rampen(np.clip(.5+.15*f,0,1),[(0,'c85c28'),(.5,'f48c48'),(1,'ffc890')])); tex("filz_t",rampen(np.clip(.5+.10*rausch2(n,n,25,1,1,3),0,1),[(0,'0c4c38'),(.5,'188060'),(1,'40b888')]))
def bretter(farben,seed,zahl=6):
    f=rausch2(n,n,seed,3,40,5); g=np.random.default_rng(seed).uniform(-.10,.10,zahl); i=(Y*zahl).astype(int)%zahl; z=Y*zahl%1; b=rampen(np.clip(.52+.15*f+g[i],0,1),farben); return mische(b,C(farben[0][1])*.45,np.clip((.07-np.minimum(z,1-z))*26,0,1))
tex("holz_t",bretter([(0,'4c1c14'),(.4,'883c24'),(.7,'b86038'),(1,'ec9c64')],3,3)); tex("fels_t",adern(71,[(0,'2c5450'),(.35,'5c8c80'),(.65,'a4c8b4'),(1,'f0f8e0')],'2c4c4c',.5)); tex("wolken_t",rampen(np.clip(.5+.2*kachel(n,n,81,3,3)+.1*kachel(n,n,82,9,9),0,1),[(0,'94c4b4'),(.35,'cce0c8'),(.6,'f0e8d0'),(1,'fff4e0')]))
hb,hh=1024,512; Yh,Xh=(np.mgrid[0:hh,0:hb]+.5)/[[[hh]],[[hb]]]; ho=np.clip(1-Yh*2,0,1); f=rausch2(hh,hb,71,110,9,5); b=rampen(np.clip(ho,0,1),[(0,'fff0cc'),(.04,'ffe0ac'),(.10,'fcd4a8'),(.18,'b8d4b4'),(.30,'48a898'),(.48,'14606c'),(.75,'0c3048'),(1,'081c34')]); b=mische(b,C('f4e2c0'),(Yh>.5)*1.); b=mische(b,C('fffff0'),np.clip((f-.4)*1.2,0,1)*np.clip((ho-.01)*12,0,1)*np.clip((.42-ho)*5,0,1)*.8); r=np.random.default_rng(5)
for _ in range(700):
    x,y=r.integers(2,hb-2),int(r.uniform(.02,.34)*hh)+2; k=np.clip((.38-y/hh)*5,0,1)*r.uniform(.4,1.); b[y,x]=b[y,x]*(1-k)+C('ffffff')*k
T["himmel_t"]=(b,None)
im=Image.new('RGB',(m,m),'#d4c8a4'); d=ImageDraw.Draw(im); d.ellipse((10,10,m-10,m-10),outline='#c89838',width=10); fo=ImageFont.truetype(FONT,54)
for i,s in enumerate(("XII","I","II","III","IV","V","VI","VII","VIII","IX","X","XI")): a=i*math.pi/6; l=d.textbbox((0,0),s,font=fo); d.text((m/2+190*math.sin(a)-(l[2]+l[0])/2,m/2-190*math.cos(a)-(l[3]+l[1])/2),s,font=fo,fill='#14342f')
for i in range(60): a=i*math.pi/30; q=232 if i%5 else 224; d.line((m/2+q*math.sin(a),m/2-q*math.cos(a),m/2+242*math.sin(a),m/2-242*math.cos(a)),fill='#14342f',width=3 if i%5 else 7)
T["zifferblatt_t"]=(np.asarray(im).astype(float),None)
def wort(name,s,farbe,rand,w=640,h=200):                                                      # Schlagwort wie im Manga: schräg, dicker Rand
    q=170; fo=ImageFont.truetype(FONT,q); dd=ImageDraw.Draw(Image.new('L',(9,9)))
    while (lambda l:l[2]-l[0])(dd.textbbox((0,0),s,font=fo,stroke_width=14))>w*.84: q-=3; fo=ImageFont.truetype(FONT,q)
    def lagen(st,dx,dy):
        im=Image.new('L',(w,h),0); d=ImageDraw.Draw(im); l=d.textbbox((0,0),s,font=fo); d.text(((w-l[2]+l[0])/2-l[0]+dx,(h-l[3]-l[1])/2+dy),s,font=fo,fill=255,stroke_width=st); return np.asarray(im.transform((w,h),Image.AFFINE,(1,.16,-.16*h/2,0,1,0),Image.BICUBIC))/255.
    a,b,c=lagen(0,0,0),lagen(9,0,0),lagen(9,7,8); y=np.mgrid[0:h,0:w][0]/h; f=rampen(np.clip(y*1.5-.25,0,1),farbe); rgb=mische(np.ones((h,w,3))*C(rand),C('08100f'),b); rgb=mische(rgb,f,a); T[name]=(rgb,np.clip(np.maximum(b,c),0,1))
for i,s in enumerate(("TURM","LÄUFER","SPRINGER","DAME")): wort(f"wort{i+1}",s,[(0,'ffffff'),(.5,'fff4cc'),(1,'f0b840')],'c88c20')
wort("wort5","SCHACH!",[(0,'ff9080'),(.5,'f02838'),(1,'8c0c28')],'fff0e0'); wort("wort6","MATT!",[(0,'ffffff'),(.45,'fff0a0'),(1,'f0a020')],'a01830')
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(X,-Y)
alpha("schein",np.clip(np.exp(-R_**2*4.2)-.015,0,1)**1.1); alpha("ring",np.exp(-((R_-.86)/.035)**2)+.35*np.exp(-((R_-.70)/.05)**2))
r=np.random.default_rng(9); s=np.zeros((n,n))
for _ in range(64): a=r.uniform(-np.pi,np.pi); l=r.uniform(.5,1); d_=np.abs((W_-a+np.pi)%(2*np.pi)-np.pi)*R_; s=np.maximum(s,np.exp(-(d_/(.006+.012*R_*(1-R_)))**2)*np.clip(1-R_/l,0,1)**.8)
alpha("strahlen",s+np.exp(-R_**2*40)); alpha("funkel",np.clip(np.exp(-np.abs(X)*26-np.abs(Y)*3.2)+np.exp(-np.abs(Y)*26-np.abs(X)*3.2)+np.exp(-R_**2*60),0,1)*np.clip((1-R_)*4,0,1))
f=rausch2(n,n,33,30,26,6); alpha("dunst",np.clip((.55+.28*f)*np.clip(1.05-R_*1.05,0,1)**.8,0,1)*np.clip((1-R_)*5,0,1))
def puff(seed,rampe_):                                                                        # Qualm- und Feuerballen
    r=np.random.default_rng(seed); a=np.zeros((n,n)); li=np.zeros((n,n))
    for _ in range(26): w=r.uniform(0,6.283); d0=r.uniform(0,.52); x,y,q=d0*np.cos(w),d0*np.sin(w)*.9,r.uniform(.20,.36); d=np.hypot(X-x,Y-y)/q; m_=np.clip((1-d)*7,0,1); l_=np.clip(.58-.42*(Y-y)/q-.24*(X-x)/q+.05*np.cos(d*9),0,1); li=li*(1-m_)+l_*m_; a=np.maximum(a,m_)
    return rampen(np.clip(G(li,1.6)+.07*rausch2(n,n,seed+9,12,12,4),0,1),rampe_),np.clip(a*np.clip((.97-R_)*8,0,1),0,1)
for i in range(2): T[f"qualm{i+1}"]=puff(80+i,[(0,'20283c'),(.35,'4c6478'),(.65,'a8c8bc'),(1,'fffbe8')]); T[f"wolke{i+1}"]=puff(84+i,[(0,'7cb4b0'),(.35,'c4dcd0'),(.62,'fcead0'),(1,'fff8ec')])
if __name__=="__main__":
    schreiben(tuple(k for k in M if k in("himmel","wolkenmeer")))
    if len(sys.argv)>1:
        z=[]; 
        for k,(rgb,al) in T.items():
            h,w=rgb.shape[:2]; g=180/max(h,w); im=np.clip(rgb if al is None else rgb*al[...,None]+np.array([20,24,40])*(1-al[...,None]),0,255).astype('uint8'); z.append((k,Image.fromarray(im).resize((max(int(w*g),1),max(int(h*g),1)))))
        B=Image.new("RGB",(11*186,((len(z)+10)//11)*200),(30,30,36)); d=ImageDraw.Draw(B)
        for i,(k,im) in enumerate(z): B.paste(im,(i%11*186+3,i//11*200+16)); d.text((i%11*186+3,i//11*200+2),k,fill=(255,255,255))
        B.save(sys.argv[1])
