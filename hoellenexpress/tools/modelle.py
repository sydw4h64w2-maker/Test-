"""Erzeugt alle Modelle und Texturen von „Höllenexpress“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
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

# ---------- Die Lokomotive: vorn = -Z, Schienenoberkante y=0, 34 Studs lang ----------
N=[rolle((0,9.4,-10.4),(0,9.4,7),4.0,4.0,32),rolle((0,9.4,-11.4),(0,9.4,-10.2),4.35,4.35,32),Q_((0,4.4,1.5),(3.0,.8,13.4)),Q_((0,3.4,-10.6),(4.6,.9,.7)),Q_((0,5.2,9.6),(4.4,1.0,5.0))]
N+=[rolle((0,12.8,-7.6),(0,17.2,-7.6),1.25,1.35,20),rolle((0,17.2,-7.6),(0,20.2,-7.6),1.4,2.9,20),rolle((0,20.2,-7.6),(0,21.8,-7.6),2.9,2.1,20)]
for s in(-1,1):
    N+=[rolle((s*4.6,4.0,-9.6),(s*4.6,4.0,-5.6),1.35,1.35,18),Q_((s*4.3,6.6,-1.6),(.9,.18,8.4)),rolle((s*2.4,4.6,-10),(s*3.0,8,-10.4),.4,.4,8)]
    for i in range(7): x=s*(.45+i*.78); N.append(schlauch([(x*.55,4.6,-11.0),(x*.8,2.6,-13.6),(x*.42 if False else x*(.95-.06*i),.7,-17.2+abs(x)*.98)],.30,7))
    N.append(schlauch([(0,.7,-17.3),(s*5.3,.7,-11.9)],.42,8))
kiste("lok_eisen",*ver(*N),.10)
N=[Q_((0,12.0,8.0),(5.0,4.6,.35)),Q_((0,8.0,15.2),(5.0,3.0,.35)),Q_((0,17.7,11.6),(5.9,.42,5.0),.3),Q_((0,18.4,11.6),(3.6,.35,4.4),.3)]
for s in(-1,1): N+=[Q_((s*4.9,8.0,11.6),(.32,3.2,3.9)),Q_((s*4.9,16.4,11.6),(.32,1.0,3.9)),Q_((s*4.9,13.3,8.6),(.32,2.6,.7)),Q_((s*4.9,13.3,14.7),(.32,2.6,.7)),Q_((s*4.75,7.2,1.2),(.5,.55,6.6)),Q_((s*3.2,3.4,-11.5),(1.3,.7,.35))]
kiste("lok_rot",*ver(*N),.12)
N=[reif((0,9.4,z),4.08,.20) for z in(-9.6,-6,-2.2,1.6,5.2)]+[reif((0,9.4,-11.3),4.35,.26),rolle((0,13.0,-3.4),(0,14.5,-3.4),1.35,1.1),rolle((0,13.0,2.4),(0,15.2,2.4),1.6,1.3),reif((0,20.2,-7.6),2.95,.22,'y'),reif((0,17.2,-7.6),1.45,.2,'y')]
N+=[lage(kugeln([((0,0,0),(1.12,.75,1.12))],16,10),None,(0,14.5,-3.4)),lage(kugeln([((0,0,0),(1.35,.95,1.35))],16,10),None,(0,15.2,2.4)),rolle((0,13.2,-11.2),(0,14.6,-11.2),.5),rolle((0,16.0,-9.6),(0,16.0,-12.0),1.7,1.9,20),reif((0,16,-12.0),1.85,.22)]
N+=[schlauch([(s*4.2,11.2,-10.2),(s*4.2,11.2,7.8)],.20,8) for s in(-1,1)]+[schlauch([(-1.1,13.2,-.6),(-1.1,16.2,-.6),(1.1,16.2,-.6),(1.1,13.2,-.6)],.16,6),lage(dreh([(.01,1.2),(.35,1.15),(.55,.5),(.95,0),(.01,0)],16),None,(0,14.7,-.6))]+[lage(kugeln([((0,0,0),(.42,.42,.42))],8,6),None,(s*5.0,10.9,z)) for s in(-1,1) for z in(8.6,14.6)]
N+=[Q_((s*5.25,8.2,11.6),(.1,.16,3.4),.05) for s in(-1,1)]+[Q_((s*5.25,6.2,11.6),(.1,.16,3.4),.05) for s in(-1,1)]; glatt("lok_gold",*ver(*N),5)
def sch(p):                                                                                   # Longhorn-Schädel
    q=spiegel(p); k=ell(q,(0,1.2,.4),(2.5,2.2,1.7)); k=sm(k,KG(q,(0,.4,-.4),(0,-3.2,-1.3),1.75,1.05),.8); k=sm(k,ell(q,(1.75,.9,-.3),(1.1,.8,1.2)),.5); k=sm(k,KG(q,(1.4,2.6,.4),(2.6,2.9,.4),.9,.7),.5)
    k=np.maximum(k,-ell(q,(1.25,.75,-1.55),(.72,.62,1.1))); k=np.maximum(k,-ell(q,(.42,-2.7,-2.2),(.30,.62,.8))); return np.maximum(k,-(np.abs(q[...,0])+.0*k-.05+np.maximum(0,(p[...,1]-1.8)*2)+np.maximum(0,(-p[...,1]-.6)*2)+np.maximum(0,p[...,2]+1.2))*1.)
v,t=netz(sch,(-4,-4.8,-3.4),(4,4,2.6),.15,13000); S1=(v,t)
P=[(2.4,2.8,.4),(5.0,3.0,.2),(7.6,3.6,-.4),(9.6,5.2,-1.2),(10.4,7.4,-1.8)]; HO=[schlauch([(s*a,b,c) for a,b,c in P],[.85,.78,.62,.40,.06],10) for s in(-1,1)]; glatt("lok_schaedel",*lage(ver(S1,*HO),None,(0,9.6,-12.4)),4)
N=[lage(kugeln([((s*1.22,.72,-1.15),(.42,.38,.38))],10,8),None,(0,9.6,-12.4)) for s in(-1,1)]+[rolle((0,16,-12.05),(0,16,-11.6),1.6)]+[Q_((s*4.95,13.2,11.6),(.10,1.9,2.2),.05) for s in(-1,1)]+[Q_((s*2.6,13.4,7.7),(1.2,1.4,.1),.05) for s in(-1,1)]+[Q_((s*4.05,8.0,z),(.12,.22,1.1),.05) for s in(-1,1) for z in(-7.8,-4.1,-.3,3.4)]; einfarbig("lok_glut",*ver(*N))
N=[lage(kranz(2.75,3.25,.75,.10,36),None,(0,0,0)),lage(kranz(.01,.75,1.0,.10,16),None,(0,0,0))]+[lage(quader((.17,1.2,.20),.05,(0,1.75,0)),rz(30*i)) for i in range(12)]+[lage(quader((1.25,.55,.26),.1,(0,-2.1,0)))]; glatt("rad",*lage(ver(*N),ry(90)),3)
N=[Q_((0,0,0),(.24,.36,5.6),.1),*[lage(rolle((-.45,0,0),(.45,0,0),.62,.62,14),None,(0,0,z)) for z in(-5.4,0,5.4)]]; glatt("kuppelstange",*ver(*N),3)
# ---------- Tender und Wagen: Mitte im Ursprung, 26 lang ----------
N=[Q_((0,6.6,0),(4.8,3.0,9.0)),Q_((0,10.0,0),(5.2,.5,9.4)),Q_((0,3.0,0),(3.8,.6,9.8))]; kiste("tender",*ver(*N),.12)
D=[]
r=np.random.default_rng(3)
for i in range(3):
    for j in range(7): D.append(rolle((-3.0+i*3.0+r.uniform(-.2,.2),11.3+(j%2)*1.5,-7+j*2.2),(-1.0+i*3.0,11.3+(j%2)*1.5,-7+j*2.2+r.uniform(-.3,.3)),.85,.85,10))
for i in range(5): D.append(lage(rolle((0,-2.2,0),(0,2.2,0),.8,.8,10),rz(20-10*i)@rx(8*i-16),(-3+1.5*i,14.6,-4+2*i)))
glatt("dynamit",*ver(*D),3)
N=[Q_((0,2.9,0),(4.2,.7,12.6)),Q_((0,5.4,0),(4.9,1.9,12.4)),Q_((0,13.9,0),(4.9,.8,12.4))]+[Q_((s*4.85,10.2,z),(.22,3.4,.85)) for s in(-1,1) for z in np.linspace(-11.6,11.6,7)]+[Q_((0,10.2,s*12.2),(4.9,3.6,.25)) for s in(-1,1)]; kiste("wagen",*ver(*N),.12)
N=[lage(dreh([(.01,0),(5.9,0),(5.9,.4),(.01,1.9)],4),ry(45),(0,0,0),(1.0,1.,2.95))]; v,t=rolle((0,0,-13.4),(0,0,13.4),5.9,5.9,28); v=v*np.array([1,.38,1])+np.array([0,14.6,0]); v[:,1]=np.maximum(v[:,1],14.5); kiste("wagendach",*ver((v,t),Q_((0,17.1,0),(1.5,.5,11.0),.2)),.10)
N=[Q_((s*4.75,10.2,(z+z2)/2),(.10,2.9,1.0),.04) for s in(-1,1) for z,z2 in zip(np.linspace(-11.6,11.6,7)[:-1],np.linspace(-11.6,11.6,7)[1:])]; einfarbig("wagenlicht",*ver(*N))
N=[]
for z in(-9.4,-5.8,5.8,9.4):
    for s in(-1,1): N+=[rolle((s*3.5,1.7,z),(s*4.3,1.7,z),1.7,1.7,20),reif((s*4.3,1.7,z),1.45,.16,'x',20)]
N+=[Q_((s*4.35,1.9,z),(.2,.35,3.0)) for s in(-1,1) for z in(-7.6,7.6)]+[Q_((0,2.4,s*13.4),(.6,.4,1.0)) for s in(-1,1)]; glatt("laufwerk",*ver(*N),3)
# ---------- Schienenstück 12 lang ----------
N=[lage(quader((5.6,.38,.85),.12,(0,-.75,0)),ry(a),(d,0,z)) for z,a,d in((-4.5,2,.2),(-1.5,-3,-.2),(1.5,2,.1),(4.5,-2,-.1))]; kiste("schwellen",*ver(*N),.16)
einfarbig("schienen",*ver(*[Q_((s*3.6,-.18,0),(.28,.22,6.15),.08) for s in(-1,1)]))

# Weichensignal: Pfosten, Scheibe (Vorderseite +Z), Patrone
kiste("signal",*ver(Q_((0,3.4,0),(.32,5.2,.32),.08),Q_((0,-1.6,0),(2.6,.3,.5),.08)),.3); glatt("signal_scheibe",*ver(lage(dreh([(.01,-.14),(2.0,-.14),(2.0,.14),(.01,.14)],28),rx(90)),reif((0,0,0),2.05,.18)),3)
v,t=dreh([(.01,-1.1),(.34,-1.1),(.36,-.95),(.36,.2),(.28,.7),(.12,1.0),(.01,1.08)],16); glatt("patrone",*lage((v,t),rx(-90)),1)
# ---------- Lasso, Revolver, Hut ----------
v,t=schlauch([(math.cos(a),math.sin(a*6)*.012,math.sin(a)) for a in np.linspace(0,2*np.pi,49)],.035,7); einfarbig("seilring",v,t)
einfarbig("seil",*rolle((0,0,-.5),(0,0,.5),1.,1.,8))
P=[((.62+.05*math.sin(a*1.7))*math.cos(a),.05*math.sin(a*2.3)+a*.006,(.62+.05*math.sin(a*1.7))*math.sin(a)) for a in np.linspace(0,2*np.pi*4,97)]; glatt("lassorolle",*lage(schlauch(P,.055,6),rx(90)),1)
N=[rolle((0,.42,0),(0,2.2,0),.155,.145,16),Q_((0,1.3,.17),(.05,.9,.045),.02),rolle((0,-.10,-.02),(0,.42,-.02),.31,.31,18),Q_((0,.10,.27),(.13,.52,.06),.04),Q_((0,-.32,-.04),(.13,.24,.24),.05),lage(quader((.06,.05,.17),.03),rx(-30),(0,-.55,.32)),rolle((0,.55,-.17),(0,1.55,-.17),.07,.07,8)]; kiste("revolver",*ver(*N),1.2)
N=[reif((0,2.18,0),.155,.04,'y',16),reif((0,-.10,-.02),.31,.03,'y',18),reif((0,.42,-.02),.31,.03,'y',18),reif((0,-.05,-.48),.22,.04,'x',14),Q_((0,2.12,.24),(.03,.05,.07),.02)]; glatt("revolver_gold",*ver(*N),1)
glatt("revolver_griff",*netz(lambda p: KG(p*np.array([1.35,1,1]),(0,-.42,-.20),(0,-.78,-1.02),.24,.30),(-.5,-1.3,-1.6),(.5,.1,.3),.045,2500),1)
def hut(p):                                                                                   # Cowboyhut, Kopfmitte im Ursprung
    r=np.hypot(p[...,0]*1.,p[...,2]*.86); h=.50+.42*np.clip(np.abs(p[...,0])/1.6,0,1)**2.2-.18*np.clip(np.abs(p[...,2])/1.6,0,1)**2; k=np.maximum(np.abs(p[...,1]-h)-.055,r-1.62); c=ell(p,(0,.86,0),(.86,.98,.94)); c=np.maximum(c,.42-p[...,1]); c=np.maximum(c,-KG(p,(0,1.92,-1.0),(0,1.86,1.0),.30,.26)); c=sm(c,-ell(p,(0,99,0),(1,1,1))*0+9,.01); q=spiegel(p); c=np.maximum(c,-ell(q,(.62,1.62,-.72),(.26,.42,.36))); c=np.maximum(c,-ell(p,(0,.2,0),(.70,.70,.70))); return sm(k,c,.10)
glatt("hut",*netz(hut,(-1.9,.1,-2.0),(1.9,2.1,2.0),.055,9000),2)
glatt("hutband",*ver(lage(kranz(.84,.93,.20,.04,40),rx(90),(0,.66,0),(1,1,1.08)),lage(kranz(.12,.24,.07,.03,5),None,(0,.72,-1.02))),2)
# Halstuch
glatt("halstuch",*ver(lage(kranz(.50,.92,.18,.08,34),rx(90),(0,-.74,0),(1,1,.76)),lage(dreh([(.01,-.72),(.10,-.60),(.86,.06),(.80,.12),(.01,.10)],3),rx(10),(0,-.78,-.46),(1.,1.,.32))),1.6)

# ---------- Westernstadt: jedes Haus schaut nach +X (Straße), 20 breit ----------
def haus(name,W,H,Tf,seed,falsch=5.,vordach=True):
    N=[Q_((-Tf/2,H/2,0),(Tf/2,H/2,W/2),.2),Q_((.1,H+falsch/2-.4,0),(.45,falsch/2+.4,W/2+.4),.15)]
    if vordach: N+=[lage(quader((3.6,.22,W/2+.4),.1,(3.4,0,0)),rz(-9),(0,H*.52,0)),Q_((3.4,.35,0),(3.4,.35,W/2+.2),.1)]+[Q_((6.3,H*.24,z),(.24,H*.25,.24),.06) for z in np.linspace(-W/2+.4,W/2-.4,4)]+[Q_((6.3,2.3,z),(.12,.12,W/8),.04) for z in(-W*.34,W*.34)]
    kiste(name,*ver(*N),.09)
    L=[]; F_=[Q_((.52,H+falsch-.05,0),(.35,.35,W/2+.9),.1),Q_((.55,H-.2,0),(.25,.25,W/2+.5),.1)]
    for z in(-W*.33,W*.33):
        for y in((H*.27,H*.76) if vordach else (H*.45,)): L.append(Q_((.10,y,z),(.08,1.7,1.5),.03)); F_+=[Q_((.2,y+1.85,z),(.2,.25,1.9),.06),Q_((.2,y-1.85,z),(.25,.2,1.9),.06),Q_((.2,y,z-1.7),(.15,1.8,.2),.05),Q_((.2,y,z+1.7),(.15,1.8,.2),.05),Q_((.2,y,z),(.12,1.7,.09),.03),Q_((.2,y,z),(.12,.09,1.5),.03)]
    kiste(name+"_rahmen",*ver(*F_),.12); einfarbig(name+"_licht",*ver(*L))
haus("saloon",22,17,18,1); haus("bank",18,14,16,2,6.); haus("laden",16,12,15,3,4.)
for name in("saloon","bank","sheriff"): v,t=quader((.14,1.7,7.2),.05); dazu("schild_"+name,v,t,np.stack([.5-v[:,2]/14.6,.5-v[:,1]/3.5],-1),2)
# Türflügel des Saloons, Fass, Kiste, Tränke
N=[lage(quader((.12,1.9,1.1),.08,(0,0,1.15)),ry(-22*s),(.4,3.2,-1.2*s),(1,1,s*1.)) for s in(1,)]+[lage(quader((.12,1.9,1.1),.08,(0,0,-1.15)),ry(22),(.4,3.2,1.2))]; kiste("saloontuer",*ver(*N),.3)
v,t=dreh([(.01,0),(1.25,0),(1.5,.9),(1.58,1.9),(1.5,2.9),(1.25,3.8),(.01,3.8)],20); kiste("fass",v,t,.25); glatt("fassreif",*ver(*[reif((0,y,0),q,.09,'y',20) for y,q in((.5,1.42),(1.3,1.56),(2.5,1.56),(3.3,1.42))]),3)
# Wasserturm und Kirche
v,t=rolle((0,24,0),(0,38,0),7.2,7.2,24); N=[(v,t)]+[schlauch([(5.4*math.cos(a)*1.25,0,5.4*math.sin(a)*1.25),(5.4*math.cos(a),24,5.4*math.sin(a))],.5,6) for a in(.785,2.356,3.927,5.498)]+[schlauch([(6.2*math.cos(a),8,6.2*math.sin(a)),(5.6*math.cos(a+1.571),18,5.6*math.sin(a+1.571))],.28,6) for a in(.785,2.356,3.927,5.498)]+[rolle((0,23.2,0),(0,24.2,0),7.9,7.9,24)]; kiste("wasserturm",*ver(*N),.10)
glatt("wasserturm_dach",*ver(dreh([(.01,38),(8.2,38),(8.0,38.5),(.4,44),(.01,44.6)],24),*[reif((0,y,0),7.28,.16,'y',28) for y in(26,30,34)]),3)
N=[Q_((0,8,0),(6,8,10),.2),Q_((0,14,11),(3.6,14,3.6),.2),huelle_(np.array([(x,16,z) for x in(-6.4,6.4) for z in(-10.4,10.4)]+[(0,23,z) for z in(-10.4,10.4)])),huelle_(np.array([(x,28,z) for x in(-4.2,4.2) for z in(6.8,15.2)]+[(0,43,11)])),Q_((0,46,11),(.25,3,.25),.05),Q_((0,47,11),(1.4,.25,.25),.05)]; kiste("kirche",*ver(*N),.09)
# Tafelberge, Kaktus, Steppenläufer
def berg(name,seed,R,H,n=17000):
    def f(p):
        r=np.hypot(p[...,0],p[...,2]*1.25); y=p[...,1]/H; s=np.where(y<.34,1.75-2.0*y,1.07-.10*(y-.34)); s=s-.05*np.sin(y*40)*(y>.34)-.035*np.sin(y*17+1); a=.16*rausch(p*np.array([1,.25,1])/R,seed,1.6,14)+.07*rausch(p*np.array([1,.14,1])/R,seed+1,5.,24); return np.maximum((r/R-s*.62-a)*R*.75,(y-1-.02*rausch(p/R,seed+2,3,10))*H)
    v,t=netz(f,(-R*1.7,-1,-R*1.5),(R*1.7,H*1.1,R*1.5),max(R/26,H/50),n); a=np.arctan2(v[:,0],v[:,2]); dazu(name,v,t,np.stack([a/6.283*4,1-v[:,1]/H],-1))
berg("berg1",31,60,110); berg("berg2",37,34,130,14000); berg("berg3",43,95,80)
N=[KG]
def kak(p): a=np.arctan2(p[...,0],p[...,2]); k=KG(p,(0,0,0),(0,9,0),1.15,1.0); k=sm(k,np.minimum(KG(p,(0,3.4,0),(2.8,3.7,0),.62,.66),KG(p,(2.8,3.7,0),(2.9,7.0,0),.70,.60)),.25); k=sm(k,np.minimum(KG(p,(0,4.8,0),(-2.5,5.0,0),.55,.60),KG(p,(-2.5,5.0,0),(-2.6,7.6,0),.62,.52)),.25); return k+.07*np.cos(a*12)*np.exp(-((np.hypot(p[...,0],p[...,2])-1.0)/.5)**2)
glatt("kaktus",*netz(kak,(-4,-.6,-1.6),(4.2,10.4,1.6),.13,7000),3)
r=np.random.default_rng(8); N=[]
for i in range(34):
    n=r.normal(size=3); n/=np.linalg.norm(n); h=np.cross(n,r.normal(size=3)); h/=np.linalg.norm(h); w=np.cross(n,h); R0=r.uniform(.62,1.); o=n*r.uniform(-.35,.35); N.append(schlauch([o+R0*(math.cos(a)*h+math.sin(a)*w)*(1+.10*math.sin(a*3+i)) for a in np.linspace(0,r.uniform(3.5,6.),15)],.035,4))
glatt("busch",*ver(*N),1)
einfarbig("busch_weiss",*kugeln([((s*.36,.16,-.88),(.27,.32,.18)) for s in(-1,1)],14,10)); einfarbig("busch_auge",*ver(kugeln([((s*.33,.12,-1.04),(.12,.17,.08)) for s in(-1,1)],10,8),*[lage(quader((.30,.065,.08),.03),rz(-16*s),(s*.37,.50,-1.02)) for s in(-1,1)]))
# Plakatwand, Plakat, Fahne, Geldschein, Brett, Dynamitstange
N=[Q_((0,9.5+i*2.35-4.7,0),(23.5,1.1,.35),.1) for i in range(5)]+[Q_((x,7.6,-.7),(.55,7.8,.45),.1) for x in(-21,-7,7,21)]; kiste("plakatwand",*ver(*N),.10)
def blatt_(U,W): x=(U-.5); y=(.5-W); return np.stack([x*6.6,y*9.2,.10+.10*np.sin(x*5+y*3)+.22*np.clip(np.abs(x)*2+np.abs(y)*2-1.55,0,1)],-1)
v,t,uv=gitter(blatt_,12,14); v,t=richt(v,t,2); v2=v.copy(); v2[:,2]-=.05; dazu("plakat",np.concatenate([v,v2]),np.concatenate([t,t[:,::-1]+len(v)]),np.concatenate([uv,uv]),2)
def fah(U,W): return np.stack([(U)*2.6,(.5-W)*1.5-.12*U,.10*np.sin(U*7)*U],-1)
v,t,uv=gitter(fah,16,8); v,t=richt(v,t,2); v2=v.copy(); v2[:,2]-=.02; dazu("fahne",np.concatenate([v,v2]),np.concatenate([t,t[:,::-1]+len(v)]),np.concatenate([uv,uv*[-1,1]+[1,0]]),2)
def sche(U,W): x=(U-.5)*2.4; y=(W-.5)*1.1; return np.stack([x,.16*np.sin(x*2.6),y],-1)
v,t,uv=gitter(sche,10,3); v,t=richt(v,t,1); v2=v.copy(); v2[:,1]-=.03; dazu("schein_geld",np.concatenate([v,v2]),np.concatenate([t,t[:,::-1]+len(v)]),np.concatenate([uv,uv]),2)
kiste("brett",*quader((.7,.16,2.6),.06,(0,0,0),rx(4)),.3); glatt("tnt",*rolle((0,-1.6,0),(0,1.6,0),.42,.42,12),1.5)

# ---------- Landschaft ----------
def duene(x,z,r): d=np.clip((r-190)/160,0,1); d=d*d*(3-2*d); return d*(8*np.sin(x*.011+1)*np.cos(z*.009)+5*np.sin(x*.021-z*.017)+7)+.05*np.sin(x*.3)*np.sin(z*.27)-.05
v,t=ringnetz(.5,1150,60,150,duene,1.7); dazu("land",v,t,np.stack([v[:,0]/104,v[:,2]/104],-1),2)
v,t=dreh([(.01,-.02),(1,-.02),(1,.02),(.01,.02)],64); dazu("sonne",*lage((v,t),rx(90)),np.stack([v[:,0]/2+.5,v[:,2]/2+.5],-1),2)

for i in range(3): huelle(f"splitter{i+1}",81+i,12,np.array([(.5,1.2,.4),(.8,.8,.5),(.4,.7,.9)][i]))
v,t=viele([(np.array([0,0,-.5]),np.array([0,0,.5]),.10,5)]); einfarbig("funke",v,t)
r=np.random.default_rng(11); N=[]
for i in range(54): a=r.uniform(0,6.283); e=r.uniform(-.15,.75); d=np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)]); r0=r.uniform(.45,.75); N.append((d*r0,d*r.uniform(.85,1.05),r.uniform(.006,.016),4))
einfarbig("funkenkranz",*viele(N))
v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=2

# ---------- Texturen ----------
from PIL import Image, ImageDraw, ImageFont
FONT='/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf'
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n
def bretter(farben,seed,zahl=6,nagel=True):
    f=rausch2(n,n,seed,3,40,5); g=np.random.default_rng(seed).uniform(-.10,.10,zahl); i=(Y*zahl).astype(int)%zahl; z=Y*zahl%1; b=rampen(np.clip(.52+.15*f+g[i],0,1),farben); b=mische(b,C(farben[0][1])*.45,np.clip((.07-np.minimum(z,1-z))*26,0,1)); return b
tex("holz_t",bretter([(0,'4c2818'),(.4,'8c5028'),(.7,'b87840'),(1,'dca468')],3)); tex("holz2_t",bretter([(0,'1c3c44'),(.4,'2c6870'),(.7,'48929a'),(1,'88c4c4')],5)); tex("holz3_t",bretter([(0,'581c14'),(.4,'a03824'),(.7,'cc5834'),(1,'f09060')],7)); tex("holz4_t",bretter([(0,'5c4c30'),(.4,'a89060'),(.7,'d4c08c'),(1,'f4e8c0')],9)); tex("schwelle_t",bretter([(0,'1c1014'),(.4,'40282c'),(.7,'60403c'),(1,'8c6050')],11,3)); tex("rahmen_t",bretter([(0,'8c7c60'),(.4,'d8c8a0'),(.7,'f0e4c4'),(1,'fffaf0')],13,8))
f=rausch2(n,n,21,12,12,5); g=rausch2(n,n,22,3,3,3); b=rampen(np.clip(.42+.12*f+.10*g,0,1),[(0,'14141c'),(.45,'2c2c3c'),(.75,'4c4c64'),(1,'9090ac')])
for y in(.0,.5):
    for x in np.arange(0,1,.125): d=np.hypot((X-x+.5)%1-.5,(Y-y+.5)%1-.5); b=mische(b,C('6c6c88'),np.clip((.018-d)*160,0,1)); b=mische(b,C('0c0c14'),np.clip(1-np.abs(d-.022)*160,0,1)*.7)
tex("eisen_t",b)
b=rampen(np.clip(.5+.12*f+.08*g,0,1),[(0,'5c0c10'),(.45,'a81c1c'),(.75,'d83828'),(1,'ff7048')]); z=np.minimum(np.abs(X-.06),np.abs(X-.94)); z=np.minimum(z,np.minimum(np.abs(Y-.06),np.abs(Y-.94))); b=mische(b,C('f8c450'),np.clip((.012-z)*200,0,1)*.9); tex("lokrot_t",b); tex("gold_t",rampen(np.clip(.5+.18*f+.10*g,0,1),[(0,'a05c10'),(.5,'f0a830'),(1,'fff0a0')])); tex("knochen_t",rampen(np.clip(.62+.14*f+.10*g,0,1),[(0,'8c6c50'),(.5,'e0ccA4'),(1,'fff8e4')]))
tex("signal_t",rampen(np.clip(.5+.12*f,0,1),[(0,'208c30'),(.5,'40d850'),(1,'c0ff90')])); tex("rad_t",rampen(np.clip(.5+.14*f,0,1),[(0,'701014'),(.5,'c42c24'),(1,'ff7850')])); tex("seil_t",rampen(np.clip(.5+.35*np.sin((X+Y)*2*np.pi*12),0,1),[(0,'a06828'),(.5,'e0a850'),(1,'fff0b0')])); tex("leder_t",rampen(np.clip(.45+.12*f+.06*g,0,1),[(0,'2c1810'),(.5,'60361c'),(1,'a86c3c')])); tex("tuch_t",mische(rampen(np.clip(.5+.1*f,0,1),[(0,'9c1418'),(.5,'dc2c28'),(1,'ff6448')]),C('fff4e0'),np.clip((.13-np.hypot(X*7%1-.5,Y*7%1-.5))*30,0,1))); tex("busch_t",rampen(np.clip(.5+.2*f,0,1),[(0,'6c4820'),(.5,'b8883c'),(1,'f0d080')])); tex("kaktus_t",rampen(np.clip(.5+.12*f+.24*np.cos(X*2*np.pi*4),0,1),[(0,'14402c'),(.5,'2c8048'),(1,'94d068')])); tex("tnt_t",mische(rampen(np.clip(.5+.1*f,0,1),[(0,'9c1010'),(.5,'e02c1c'),(1,'ff7c50')]),C('ffe8c0'),np.clip(.07-np.abs(Y%.5-.25),0,.02)*50))
m=512; Ym,Xm=(np.mgrid[0:m,0:m]+.5)/m; f=kachel(m,m,51,3,3); g=kachel(m,m,52,16,16); b=rampen(np.clip(.52+.13*f+.07*g+.05*np.sin((Ym*22+f*1.2)*2*np.pi),0,1),[(0,'8c3020'),(.35,'c45030'),(.6,'e07840'),(.85,'f4a45c'),(1,'ffd08c')]); r=np.random.default_rng(4)
for _ in range(120): x,y,q=r.uniform(0,1),r.uniform(0,1),r.uniform(.002,.005); d=np.hypot((Xm-x+.5)%1-.5,(Ym-y+.5)%1-.5); b=mische(b,C('7c2c24'),np.clip((q-d)*400,0,1)*.7)
tex("sand_t",b)
f=rausch2(m,m,61,6,26,5); z=Ym+.012*f; b=rampen(np.clip(.5+.16*np.sin(z*2*np.pi*9)+.10*np.sin(z*2*np.pi*23+1)+.12*rausch2(m,m,62,40,5,4),0,1),[(0,'5c1c2c'),(.3,'98343c'),(.55,'d05840'),(.8,'f08c50'),(1,'ffc47c')]); b=mische(b,C('e87848'),np.clip((Ym-.66)*4,0,1)*.6); tex("fels_t",b)
hb,hh=1024,512; Yh,Xh=(np.mgrid[0:hh,0:hb]+.5)/[[[hh]],[[hb]]]; ho=np.clip(1-Yh*2,0,1); b=rampen(ho,[(0,'ffd070'),(.03,'ffa850'),(.08,'ff6c4c'),(.15,'d83c78'),(.24,'84308c'),(.40,'302c84'),(.70,'141c58'),(1,'080c30')]); b=mische(b,C('c05030'),(Yh>.5)*1.); f=rausch2(hh,hb,71,130,9,5); b=mische(b,C('ffb468'),np.clip((f-.35)*1.3,0,1)*np.clip((ho-.02)*12,0,1)*np.clip((.42-ho)*5,0,1)*.75); b=mische(b,C('6c1c58'),np.clip((-f-.55)*1.3,0,1)*np.clip((ho-.05)*8,0,1)*np.clip((.5-ho)*4,0,1)*.6); r=np.random.default_rng(5)
for _ in range(700):
    x,y=r.integers(2,hb-2),int(r.uniform(.02,.36)*hh)+2; k=np.clip((.40-y/hh)*5,0,1)*r.uniform(.4,1.); b[y,x]=b[y,x]*(1-k)+C('ffffff')*k
T["himmel_t"]=(b,None)
R_=np.hypot(X-.5,Y-.5)*2; b=rampen(np.clip(Y+.03*rausch2(n,n,81,20,4,4),0,1),[(0,'fffff0'),(.4,'fff0a0'),(.75,'ffc058'),(1,'ff8840')]); T["sonne_t"]=(b,None)
def text(w,h,zeilen,grund,rand=None):                                                         # Schilder: Text auf Holz oder Papier
    im=Image.fromarray(np.clip(grund,0,255).astype(np.uint8)); d=ImageDraw.Draw(im)
    for s,y,q,farbe in zeilen:
        fo=ImageFont.truetype(FONT,q); l=d.textbbox((0,0),s,font=fo); w_=l[2]-l[0]
        while w_>w*.90: q-=2; fo=ImageFont.truetype(FONT,q); l=d.textbbox((0,0),s,font=fo); w_=l[2]-l[0]
        d.text(((w-w_)/2-l[0],y-(l[3]+l[1])/2),s,font=fo,fill=farbe,stroke_width=0)
    return np.asarray(im).astype(float)
for name,s,a in(("saloon","SALOON",'9c2c20'),("bank","BANK",'20585c'),("sheriff","SHERIFF",'7c5820')):
    b=np.full((96,400,3),1.)*C(a)*(.92+.08*rausch2(96,400,len(s),60,3,4))[...,None]; b[:7]=b[-7:]=C('f8d080'); b[:,:7]=b[:,-7:]=C('f8d080'); T["schild_"+name+"_t"]=(text(400,96,[(s,50,70,'#fff0c0')],b),None)
for i,(pr,mund) in enumerate((("5 $",0),("3 $",1),("1 $",2),("50 CENT",1),("GESCHENKT",3))):
    w,h=230,320; y,x=(np.mgrid[0:h,0:w]+.5)/[[[h]],[[w]]]; f=rausch2(h,w,90+i,30,30,5); e=np.minimum(np.minimum(x,1-x),np.minimum(y,1-y)); b=rampen(np.clip(.62+.12*f-.8*np.clip(.05-e,0,1)*8,0,1),[(0,'6c4420'),(.45,'d0a468'),(.7,'f0d49c'),(1,'fff0c8')]); im=Image.fromarray(np.clip(text(w,h,[("GESUCHT",38,50,'#3c1c10'),(pr,286,42,'#3c1c10')],b),0,255).astype(np.uint8)); d=ImageDraw.Draw(im); q='#3c1c10'
    d.rectangle((36,70,194,250),outline=q,width=4); d.rectangle((44,78,186,242),fill='#c89858'); d.rectangle((70,206,160,242),fill='#54382c'); d.rounded_rectangle((76,108,154,196),14,fill='#e8c890',outline=q,width=4)
    for s in(-1,1): d.ellipse((115+s*19-7,138,115+s*19+7,154),fill=q); d.line((115+s*29,(120,128,126,118)[mund],115+s*9,(130,126,118,130)[mund]),fill=q,width=5)
    if mund==0: d.arc((95,166,135,192),180,360,fill=q,width=5)
    elif mund==1: d.line((96,176,106,170,116,178,126,170,136,176),fill=q,width=5)
    elif mund==2: d.ellipse((105,164,125,186),fill=q)
    else: d.arc((92,166,138,196),185,355,fill=q,width=6); d.ellipse((140,158,150,174),fill='#60b8e0')
    d.polygon([(52,112),(178,112),(150,102),(146,84),(84,84),(80,102)],fill='#40241c'); T[f"plakat{i+1}_t"]=(np.asarray(im).astype(float),None)
b=np.full((150,260,3),1.)*C('fff8e4'); b[:8]=b[-8:]=C('d82c20'); b[:,:8]=b[:,-8:]=C('d82c20'); T["fahne_t"]=(text(260,150,[("PENG!",78,86,'#d82c20')],b),None)
b=rampen(np.clip(.6+.1*rausch2(90,200,99,12,12,4),0,1),[(0,'3c7c48'),(.6,'8ccc88'),(1,'d0f0c0')]); b[4:8,4:-4]=b[-8:-4,4:-4]=C('2c5c38'); b[4:-4,4:8]=b[4:-4,-8:-4]=C('2c5c38'); T["geld_t"]=(text(200,90,[("$ 100 $",46,44,'#205030')],b),None)
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(X,-Y)
im=Image.new('L',(512,512),0); d=ImageDraw.Draw(im); fo=ImageFont.truetype(FONT,92); l=d.textbbox((0,0),"GEFASST",font=fo); q=Image.new('L',(512,200),0); dd=ImageDraw.Draw(q); fo=ImageFont.truetype(FONT,88); l=dd.textbbox((0,0),"GEFASST",font=fo); dd.text(((512-l[2]+l[0])/2-l[0],100-(l[3]+l[1])/2),"GEFASST",font=fo,fill=255); dd.rectangle((6,16,505,184),outline=255,width=13); im.paste(q,(0,156)); a=np.asarray(im)/255.*np.clip(1.15+.5*rausch2(512,512,55,14,14,4),0,1); alpha("stempel",a)
alpha("schein",np.clip(np.exp(-R_**2*4.2)-.015,0,1)**1.1); alpha("ring",np.exp(-((R_-.86)/.035)**2)+.35*np.exp(-((R_-.70)/.05)**2))
r=np.random.default_rng(9); s=np.zeros((n,n))
for _ in range(64): a=r.uniform(-np.pi,np.pi); l=r.uniform(.5,1); d_=np.abs((W_-a+np.pi)%(2*np.pi)-np.pi)*R_; s=np.maximum(s,np.exp(-(d_/(.006+.012*R_*(1-R_)))**2)*np.clip(1-R_/l,0,1)**.8)
alpha("strahlen",s+np.exp(-R_**2*40)); alpha("funkel",np.clip(np.exp(-np.abs(X)*26-np.abs(Y)*3.2)+np.exp(-np.abs(Y)*26-np.abs(X)*3.2)+np.exp(-R_**2*60),0,1)*np.clip((1-R_)*4,0,1))
f=rausch2(n,n,33,30,26,6); alpha("dunst",np.clip((.55+.28*f)*np.clip(1.05-R_*1.05,0,1)**.8,0,1)*np.clip((1-R_)*5,0,1))
def puff(seed,rampe_):                                                                        # Qualm- und Feuerballen
    r=np.random.default_rng(seed); a=np.zeros((n,n)); li=np.zeros((n,n))
    for _ in range(26): w=r.uniform(0,6.283); d0=r.uniform(0,.52); x,y,q=d0*np.cos(w),d0*np.sin(w)*.9,r.uniform(.20,.36); d=np.hypot(X-x,Y-y)/q; m_=np.clip((1-d)*7,0,1); l_=np.clip(.58-.42*(Y-y)/q-.24*(X-x)/q+.05*np.cos(d*9),0,1); li=li*(1-m_)+l_*m_; a=np.maximum(a,m_)
    return rampen(np.clip(G(li,1.6)+.07*rausch2(n,n,seed+9,12,12,4),0,1),rampe_),np.clip(a*np.clip((.97-R_)*8,0,1),0,1)
for i in range(2): T[f"qualm{i+1}"]=puff(80+i,[(0,'2c1c30'),(.35,'5c4050'),(.65,'a87c74'),(1,'ffd8b0')]); T[f"feuer{i+1}"]=puff(84+i,[(0,'9c1808'),(.35,'f04c10'),(.62,'ffa428'),(1,'fff8c0')])
if __name__=="__main__":
    schreiben(tuple(k for k in M if k in("himmel","land","strasse","sonne")))
    if len(sys.argv)>1:
        z=[]; 
        for k,(rgb,al) in T.items():
            h,w=rgb.shape[:2]; g=180/max(h,w); im=np.clip(rgb if al is None else rgb*al[...,None]+np.array([20,24,40])*(1-al[...,None]),0,255).astype('uint8'); z.append((k,Image.fromarray(im).resize((max(int(w*g),1),max(int(h*g),1)))))
        B=Image.new("RGB",(11*186,((len(z)+10)//11)*200),(30,30,36)); d=ImageDraw.Draw(B)
        for i,(k,im) in enumerate(z): B.paste(im,(i%11*186+3,i//11*200+16)); d.text((i%11*186+3,i//11*200+2),k,fill=(255,255,255))
        B.save(sys.argv[1])
