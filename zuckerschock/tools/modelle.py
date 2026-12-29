"""Erzeugt alle Modelle und Texturen von „Zuckerschock“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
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
def streusel(name,P,N,l,d,seed):                                                              # bunte Zuckerstreusel, jeder in einer Farbe aus bunt_t
    r=np.random.default_rng(seed); vs,ts,us,o=[],[],[],0
    for p,n in zip(P,N):
        h=r.normal(size=3); a=np.cross(n,h); a/=np.linalg.norm(a); b=np.cross(n,a); R=np.stack([a,b,n],1); v=KL[0]*np.array([l,d,d])@R.T+p; vs.append(v); ts.append(KL[1]+o); o+=len(v); us.append(np.full((len(v),2),((r.integers(0,8)+.5)/8,.5)))
    dazu(name,np.concatenate(vs),np.concatenate(ts),np.concatenate(us))

# ---------- Der Gummibär: Füße auf y=0, Blick nach -Z, 25 Studs hoch ----------
def rumpf(p):
    q=spiegel(p); k=ell(q,(0,8.4,0),(7.0,7.6,6.0)); k=sm(k,ell(q,(0,7.6,-2.2),(5.4,5.8,5.0)),1.6); k=sm(k,KG(q,(4.0,3.4,-1.6),(4.6,2.5,-6.2),3.1,2.5),1.3); k=sm(k,ell(q,(4.7,2.9,-7.4),(2.5,2.9,1.5)),.5)
    k=sm(k,ell(q,(0,3.6,5.6),(1.7,1.6,1.5)),.7); k=k+.22*np.exp(-((q[...,0])/.35)**2)*(p[...,2]<0)*np.exp(-((p[...,1]-10.5)/2.6)**2); return sm(k,KG(q,(0,12,0),(0,15,-.2),5.2,4.2),1.6)
v,t=netz(rumpf,(-8.5,-.5,-10),(8.5,20.5,8),.42,17000); dazu("gb_rumpf",v,t,np.stack([(v[:,0]+v[:,2]*.7)/26,1-v[:,1]/26],-1))
def kopf(p):                                                                                  # Ursprung: Hals; liegt im Bären bei y=14.4
    q=spiegel(p); k=ell(q,(0,4.6,-.4),(6.2,5.3,5.3)); k=sm(k,ell(q,(3.0,2.6,-1.8),(2.8,2.4,2.8)),1.2); o=ell(q,(4.7,9.0,.2),(2.35,2.35,1.5)); o=np.maximum(o,-ell(q,(4.7,9.1,-1.8),(1.35,1.35,1.0))); k=sm(k,o,.8)
    k=sm(k,ell(q,(0,3.0,-5.0),(2.9,2.2,2.1)),.7); k=k+.20*np.exp(-(((p[...,1]-2.5)+.10*q[...,0]**2*-1)/.20)**2)*(q[...,0]<1.7)*(p[...,2]<-5.4); return k
v,t=netz(kopf,(-8,-2,-8),(8,12.5,6),.36,17000); dazu("gb_kopf",v,t,np.stack([(v[:,0]+v[:,2]*.7)/26,1-(v[:,1]+14.4)/26],-1))
def arm(p): k=KG(p,(0,0,0),(0,6.2,0),2.5,2.1); return sm(k,ell(p,(0,6.9,-.2),(2.5,2.2,2.4)),.6)
v,t=netz(arm,(-3.2,-3,-3.2),(3.2,9.6,3.2),.34,6000); dazu("gb_arm",v,t,np.stack([(v[:,0]+v[:,2]*.7)/26,.45+v[:,1]/40],-1))
AU=saug(kopf,np.array([[s*2.35,5.2,-4.6] for s in(-1,1)]),np.array([[-s*-.32,.1,-.94] for s in(-1,1)]),3.)
einfarbig("gb_auge",*kugeln([(a,(.86,1.12,.42),ry(-18*s)) for a,s in zip(AU,(-1,1))],18,12))
einfarbig("gb_glanz",*kugeln([(a+np.array([-.24,.38,-.34]),(.30,.36,.14)) for a in AU]+[(a+np.array([.28,-.34,-.34]),(.14,.17,.10)) for a in AU],10,8))
NA=saug(kopf,np.array([[0,4.3,-6.2]]),np.array([[0,.25,-.97]]),2.)[0]; einfarbig("gb_nase",*kugeln([(NA,(.80,.56,.42))]))
WG=saug(kopf,np.array([[s*4.0,2.9,-3.8] for s in(-1,1)]),np.array([[s*.45,0,-.89] for s in(-1,1)]),3.); einfarbig("gb_wange",*kugeln([(a,(.95,.62,.22),ry(-28*s)) for a,s in zip(WG,(-1,1))],14,10))
v,t=netz(lambda p: ell(p,(0,1.35,-5.9),(1.7,1.15,1.5)),(-2,0,-7.8),(2,2.8,-4),.22,2500); einfarbig("gb_mund",v,t)

# ---------- Der Lolli: Stiel entlang +Y, Scheibe in XY, Vorderseite -Z und +Z ----------
def scheibe(p): r=np.hypot(p[...,0],p[...,1]); return np.sqrt(np.maximum(r-1.12,0)**2+(p[...,2]*1.0)**2)-.30+.02*np.cos(np.arctan2(p[...,1],p[...,0])*2-r*22)*np.clip(1.3-r,0,1)
v,t=netz(scheibe,(-1.6,-1.6,-.5),(1.6,1.6,.5),.05,9000); dazu("lo_scheibe",v,t,np.stack([v[:,0]/3.0+.5,.5-v[:,1]/3.0],-1))
v,t=dreh([(.01,-3.2),(.10,-3.2),(.13,-3.1),(.13,1.1),(.01,1.1)],14); dazu("lo_stiel",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/6.283*2+v[:,1]*.9,v[:,1]*0+.5],-1))
S_=[]
for s in(-1,1): S_+=[lage(kugeln([((.42,0,0),(.42,.26,.13))]),rz(18),(0,0,0),(s,1,1)),lage(quader((.13,.42,.05),.03,(0,-.42,0)),rz(24*s))]
glatt("lo_schleife",*lage(ver(*S_,kugeln([((0,0,0),(.17,.17,.17))])),None,(0,-1.52,-.16)),2)

# ---------- Konditormütze und Halstuch, Kopfmitte im Ursprung ----------
def haube(p):
    a=np.arctan2(p[...,0],p[...,2]); r=np.hypot(p[...,0],p[...,2]); f=.045*np.cos(a*13)*np.clip((p[...,1]-.95)*3,0,1); k=ell(p,(0,1.62,.10),(1.12,.62,1.08))-f; k=sm(k,ell(p,(.42,1.98,.12),(.66,.42,.62))-f,.22); return sm(k,np.maximum(np.abs(r-.80)-.05*0-.0,np.abs(p[...,1]-1.05)-.42)-.06,.12)
glatt("haube",*netz(haube,(-1.4,.4,-1.3),(1.5,2.7,1.5),.06,9000),2)
glatt("haube_band",*lage(kranz(.80,.92,.13,.04,40),rx(90),(0,.70,0)),2)
glatt("halstuch",*ver(lage(kranz(.52,.94,.13,.07,34),rx(90),(0,-.76,0),(1,1,.74)),lage(kugeln([((0,0,0),(.20,.17,.14))]),None,(0,-.86,-.66)),*[lage(quader((.17,.34,.05),.03,(0,-.34,0),None,.6),rz(26*s)@rx(8),(0,-.88,-.66)) for s in(-1,1)]),1.6)

# ---------- Süßes ----------
def torus(p,R=.70,r=.30): return np.hypot(np.hypot(p[...,0],p[...,2])-R,p[...,1])-r
v,t=netz(torus,(-1.1,-.4,-1.1),(1.1,.4,1.1),.045,8000); dazu("donut",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/6.283*6,.5-v[:,1]*1.5],-1))
def dguss(p): a=np.arctan2(p[...,0],p[...,2]); return np.maximum(torus(p,.70,.335),-(p[...,1]-.03-.075*np.sin(a*9)-.05*np.sin(a*5+1)))
glatt("donut_guss",*netz(dguss,(-1.1,-.2,-1.1),(1.1,.45,1.1),.042,8000),1.2)
r=np.random.default_rng(3); a=r.uniform(0,6.283,90); b=r.uniform(.55,2.6,90); N_=np.stack([np.sin(a)*np.cos(b),np.sin(b),np.cos(a)*np.cos(b)],-1); streusel("donut_streusel",np.stack([np.sin(a)*.70,0*a,np.cos(a)*.70],-1)+N_*.345,N_,.062,.022,4)
def sahne(wind=4.,h=1.,kipp=.16):                                                             # Softeis-Spirale, Radius 1 unten
    def f(U,W):
        a=U*2*np.pi; k=(W*wind-U)%1.; g=np.clip(1-W,0,1)**.72; b=np.sqrt(np.clip(1-(2*k-1)**2,0,1)); R=g*(.70+.32*b)+.02*(1-W); return np.stack([np.sin(a)*R,W*h,np.cos(a)*R],-1)
    v,t,uv=gitter(f,48,84); t=putz(v,t); v,t=richt(v,t,1); return v,t
v,t=sahne(3.6,1.55); glatt("sahne",v,t,1.6)
v,t=dreh([(.01,-.95),(.62,-.95),(.70,-.90),(.98,0),(.94,.02),(.01,.02)],96,tiefe=lambda a:1+.045*np.sign(np.sin(a*24))*np.abs(np.sin(a*24))**.6); dazu("becher",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/6.283*24,-v[:,1]],-1))
glatt("kirsche",*netz(lambda p: ell(p,(0,0,0),(1,.92,1))+.28*np.exp(-(np.hypot(p[...,0],p[...,2])/.30)**2)*(p[...,1]>0),(-1.1,-1.1,-1.1),(1.1,1.1,1.1),.10,3500),4)
glatt("kirschstiel",*schlauch([(0,.55,0),(.10,1.2,0),(.38,1.9,0),(.80,2.35,0)],[.07,.06,.06,.10],8),4)
P=[(0,0,0),(0,5,0),(0,10,0),(0,14,0)]+[(2.6-2.6*math.cos(a),14+2.9*math.sin(a),0) for a in np.linspace(.3,np.pi,9)]+[(5.2,12.6,0)]; P=np.array(P,float); L_=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; u=np.linspace(0,L_[-1],46); P=np.stack([np.interp(u,L_,P[:,i]) for i in range(3)],-1); P=np.stack([G(P[:,i],1.,mode='nearest') for i in range(3)],-1)
v,t=schlauch(P,np.r_[.5,np.full(44,.95),.5],14); d=np.linalg.norm(v[:,None]-P[None],axis=-1).argmin(1); w=np.arctan2(v[:,2]-P[d,2],v[:,0]-P[d,0]*1.); wi=np.tile(np.arange(14)/14,46); wi=np.r_[wi,0,0]; dazu("stange",v,t,np.stack([wi*2+np.r_[u.repeat(14),0,u[-1]]*.42,np.full(len(v),.5)],-1))
glatt("marsh",*dreh([(.01,-.62),(.80,-.62),(.94,-.56),(1,-.42),(1,.42),(.94,.56),(.80,.62),(.01,.62)],48),4)
def watte(p): k=ell(p,(0,0,0),(1.,.92,1.)); return k-.16*np.abs(rausch(p,17,3.2,18))-.05*rausch(p,18,8,18)
glatt("watte",*netz(watte,(-1.5,-1.4,-1.5),(1.5,1.5,1.5),.075,9000),1.4)
glatt("bonbon",*ver(kugeln([((0,0,0),(.62,.46,.46))],18,12),*[lage(dreh([(.01,0),(.10,.02),(.34,.42),(.40,.52),(.01,.40)],18,tiefe=lambda a:1+.18*np.cos(a*6)),rz(-90*s),(s*.52,0,0)) for s in(-1,1)]),1.4)
def zapf(name,R,H,seed,lang,dick=.05,n=120):                                                  # Zuckerguss: Deckel mit laufenden Nasen, Tortenrand R=1, Höhe H
    f=lambda a: .30+.5*np.abs(rausch(np.stack([np.sin(a)*2.2,np.cos(a)*2.2,0*a],-1),seed,2.0,14))
    def g(U,W):
        a=U*2*np.pi; L=lang*np.clip(f(a)*(.55+.45*np.cos(a*11+2*np.sin(a*3))),.12,1.); k=np.clip(W/.45,0,1); s=np.clip((W-.45)/.55,0,1); rr=R*(1+dick)*np.sin(k*np.pi/2)**.8 ; rr=np.where(s>0,R*(1+dick*(1+.9*np.sin(np.clip(s*1.02,0,1)*np.pi)*.8)*np.clip((1-s)*7,0,1)**.5)-.01*s,rr); y=H+dick*.9*(np.cos(k*np.pi/2)*.4+.6)*(1-s)**2-s*L; return np.stack([np.sin(a)*rr,y,np.cos(a)*rr],-1)
    v,t,uv=gitter(g,n,30); t=putz(v,t); v,t=richt(v,t,1); glatt(name,v,t,2)
v,t=dreh([(.01,0),(.96,0),(1.,.03),(1.,.52),(.97,.56),(.01,.56)],64); dazu("tortenstock",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/6.283*8,1-v[:,1]/.56],-1))
zapf("tortenguss",1.,.56,5,.42)
N=[]
for i in range(14): a=i/14*6.283; N.append(lage((KT:=sahne(2.5,1.1)) if i==0 else KT,None,(.86*math.sin(a),.58,.86*math.cos(a)),(.105,.13,.105)))
N=[(v[:, :],t) for v,t in N]; vt=ver(*[lage(gitter(lambda U,W: np.stack([np.sin(U*6.283)*(1-W)**.7*(1-.2*np.cos(((W*2.5-U)%1)*6.283)),W*1.2,np.cos(U*6.283)*(1-W)**.7*(1-.2*np.cos(((W*2.5-U)%1)*6.283))],-1),12,12)[:2],None,(.86*math.sin(i/14*6.283),.57,.86*math.cos(i/14*6.283)),(.10,.12,.10)) for i in range(14)]); v,t=vt; t=putz(v,t); glatt("tupfen",*richt(v,t,1),1.)
v,t=dreh([(.01,0),(.16,0),(.16,2.2),(.12,2.3),(.01,2.3)],12); dazu("kerze",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/6.283*2+v[:,1]*1.1,0*v[:,1]+.5],-1))
einfarbig("flamme",*dreh([(.01,0),(.16,.10),(.21,.28),(.13,.58),(.01,.95)],12))
# Pudding, aus dem der Schokofall kommt
v,t=dreh([(.01,0),(1.,0),(1.03,.05),(.86,.62),(.78,.80),(.66,.86),(.01,.86)],64); dazu("pudding",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/6.283*4,1-v[:,1]],-1))
zapf("puddingsosse",.74,.86,9,.50,.06)
def fall(U,W): x=(U*2-1)*(1+.25*W)*.5; s=W; z=.15+.72*np.sin(np.clip(s*1.5,0,1)*np.pi/2)*.45+.10*s; y=1-np.clip(s*1.02-.02,0,1)**1.7; return np.stack([x,y,z],-1)
v,t,uv=gitter(fall,12,30); v,t=richt(v,t,2); dazu("schokofall",v,t,uv*[1.,1.],2)
# Lebkuchenhaus 14 x 12
W0=[quader((6.4,4.2,5.4),.25,(0,4.2,0)),huelle_(np.array([(x,8.2,z) for x in(-6.4,6.4) for z in(-5.4,5.4)]+[(x,13.4,0) for x in(-6.4,6.4)])),quader((1.2,2.4,1.2),.15,(3.6,13.0,-2.2))]; v,t=ver(*W0); kiste("haus",v,t,.08)
v,t=ver(*[lage(quader((7.8,.5,5.0),.35),rx(44*s),(0,11.0,s*3.2)) for s in(-1,1)]); kiste("hausdach",v,t,.10)
N=[]
for s in(-1,1):
    for x in np.linspace(-7.2,7.2,9): N.append(lage(kugeln([((0,0,0),(1.05,.62+.25*(int(x*3)%2),.5))]),None,(x,7.5,s*6.9)))
    N.append(schlauch([(s*7.6,7.4,-6.9),(s*7.6,14.4,0),(s*7.6,7.4,6.9)],.42,8))
N+=[lage(kugeln([((0,0,0),(7.9,.55,.8))]),None,(0,14.5,0)),lage(kranz(1.35,1.75,.22,.08,24),None,(-3.6,4.8,5.5)),lage(kranz(1.35,1.75,.22,.08,24),None,(3.6,4.8,5.5)),lage(kugeln([((0,0,0),(1.5,.6,1.5))]),None,(3.6,15.5,-2.2)),schlauch([(-1.5,.2,5.6),(-1.5,3.6,5.6),(0,5.2,5.6),(1.5,3.6,5.6),(1.5,.2,5.6)],.26,8)]; glatt("hausguss",*ver(*N),3)
einfarbig("hauslicht",*ver(lage(dreh([(.01,-.1),(1.36,-.1),(1.36,.1),(.01,.1)],20),rx(90),(-3.6,4.8,5.45)),lage(dreh([(.01,-.1),(1.36,-.1),(1.36,.1),(.01,.1)],20),rx(90),(3.6,4.8,5.45))))
r=np.random.default_rng(6); P=[];N_=[]
for s in(-1,1):
    for i in range(6):
        for j in range(3): P.append((-6.2+i*2.5,8.9+j*1.75+.9,s*(5.35-j*1.8))); N_.append((0,.69,.72*s))
def knoepfe(name,P,N,q,seed):
    vs,ts,us,o=[],[],[],0; r=np.random.default_rng(seed)
    for p,n in zip(np.array(P,float),np.array(N_,float)): v=KL2[0]*q+p; vs.append(v); ts.append(KL2[1]+o); o+=len(v); us.append(np.full((len(v),2),((r.integers(0,8)+.5)/8,.5)))
    dazu(name,np.concatenate(vs),np.concatenate(ts),np.concatenate(us))
KL2=(lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,12,8)); knoepfe("hausbonbons",P,N_,.62,7)
# Lebkuchenmann, 4.4 hoch, Blick +Z
def mann(p): q=spiegel(p); z=np.abs(p[...,2]); f=lambda a,b,ra,rb: KG(q*np.array([1,1,0]),a,b,ra,rb); k=f((0,3.45,0),(0,3.45,0.0001),1.08,1.08); k=sm(k,f((0,2.2,0),(0,1.3,0),.86,.92),.3); k=sm(k,f((.5,2.35,0),(1.75,2.05,0),.50,.52),.25); k=sm(k,f((.40,1.1,0),(.92,.42,0),.60,.56),.25); w=np.stack([k+.14,z-.30+.14],-1); return np.linalg.norm(np.maximum(w,0),axis=-1)+np.minimum(w.max(-1),0)-.14
glatt("lm_mann",*netz(mann,(-2.6,-.4,-.5),(2.6,4.8,.5),.085,6000),3.2)
zz=.33; W_=lambda x0,y0,x1,y1,n=9,am=.10: schlauch([(x0+(x1-x0)*u-(y1-y0)*am*math.sin(u*n*1.57),y0+(y1-y0)*u+(x1-x0)*am*math.sin(u*n*1.57),zz) for u in np.linspace(0,1,17)],.065,6)
N=[schlauch([(.62*math.sin(a),3.35-.52*math.cos(a),zz) for a in np.linspace(-1.05,1.05,12)],.07,6)]+[W_(s*1.72,1.62,s*1.86,2.50) for s in(-1,1)]+[W_(s*.52,.42,s*1.30,.72) for s in(-1,1)]+[schlauch([(.92*math.sin(a)*1.0,3.45+.92*math.cos(a),zz-.03) for a in np.linspace(-1.1,1.1,14)],.075,6)]; glatt("lm_guss",*ver(*N),2)
P=[(0,2.30,zz),(0,1.72,zz),(0,1.14,zz)]; N_=[(0,0,1)]*3; knoepfe("lm_knoepfe",P,N_,.17,3); einfarbig("lm_auge",*kugeln([((s*.36,3.62,zz),(.14,.19,.08)) for s in(-1,1)]))
v,t=ver(lage(kranz(.62,.76,.16,.03,20),rx(90),(0,4.48,0)),*[lage(quader((.13,.24,.05),.02,(0,.24,0),None,.2),ry(60*i),(.68*math.sin(math.radians(60*i)),4.56,.68*math.cos(math.radians(60*i)))) for i in range(6)]); glatt("lm_krone",v,t,1)
v,t,uv=gitter(kugel,36,22); dazu("blase",v,putz(v,t),uv,2)
r=np.random.default_rng(12); n=11; w=np.arange(48)/48*2*np.pi
def fleck(U,W): a=U*2*np.pi; R=(.72+.13*np.sin(a*3+1)+.10*np.sin(a*5+2)+.05*np.sin(a*9))*np.sin(np.clip(W,0,1)*np.pi/2); return np.stack([np.sin(a)*R,.10*np.cos(np.clip(W,0,1)*np.pi/2)**.7,np.cos(a)*R],-1)
v,t,uv=gitter(fleck,48,8); t=putz(v,t); glatt("fleck",*richt(v,t,1),1)

# ---------- Landschaft; Ursprung = Mitte des Platzes ----------
RL=66.
kante_=lambda a: 1+.018*np.sin(a*9)+.013*np.sin(a*17+1)+.008*np.sin(a*31)
def keks(U,W): a=U*2*np.pi; k=np.clip(W/.8,0,1); s=np.clip((W-.8)/.2,0,1); R=RL*kante_(a)*(k-.03*(s>0)*0+.02*np.sin(s*np.pi)); return np.stack([np.sin(a)*R,-.0-5.5*s+.0*k-1.2*np.clip((k-.965)/.035,0,1)**2,np.cos(a)*R],-1)
v,t,uv=gitter(keks,120,26); t=putz(v,t); v,t=richt(v,t,1); dazu("keks",v,t,np.stack([v[:,0]/(2.1*RL)+.5,v[:,2]/(2.1*RL)+.5+v[:,1]*.004],-1),2)
r=np.random.default_rng(21); N=[]
for i in range(46):
    a=r.uniform(0,6.283); d=RL*np.sqrt(r.uniform(.12,.90)); x,z=d*np.sin(a),d*np.cos(a)
    if abs(x)<24 and z>-30: continue
    q=r.uniform(1.6,3.4); N.append((( x,.1,z),(q,q*.42,q*r.uniform(.8,1.1))))
glatt("schokostuecke",*kugeln(N,12,8),6)
v,t=ringnetz(RL*.9,240,10,96,lambda x,z,r: -3.2+.5*np.sin(x*.07+1)*np.cos(z*.06),1.3); dazu("see",v,t,np.stack([v[:,0]/90,v[:,2]/90],-1),2)
def huegel(x,z,r): d=np.clip((r-168)/70,0,1); return d*d*(3-2*d)*(12+9*np.sin(x*.012+1)*np.cos(z*.013)+5*np.sin(x*.027+z*.02)+.05*np.maximum(r-250,0))-5.0*(1-d)
v,t=ringnetz(150,1000,46,150,huegel,1.5); dazu("land",v,t,np.stack([v[:,0]/120,v[:,2]/120],-1),2)
def bogen(U,W): a=(W)*np.pi; R=1+.17*(U-.5)*1.; return np.stack([np.cos(a)*R,np.sin(a)*R,0*R+.05*np.sin(U*np.pi)],-1)
v,t,uv=gitter(bogen,10,64); v,t=richt(v,t,2); dazu("regenbogen",v,t,np.stack([uv[:,1]*3,uv[:,0]*.98+.01],-1),2)

for i in range(3): huelle(f"splitter{i+1}",81+i,12,np.array([(.5,1.2,.4),(.8,.8,.5),(.4,.7,.9)][i]))
einfarbig("streusel",*lage(KL,None,(0,0,0),(.13,.13,.5)))
v,t=netz(lambda p: np.maximum(np.maximum(sm(KG(spiegel(p)*np.array([1,1,0]),(.42,.30,0),(0,-.72,0),.52,.05),99*0+KG(spiegel(p)*np.array([1,1,0]),(.42,.30,0),(.42,.30001,0),.55,.55),.05),np.abs(p[...,2])-.26),-9),(-1.1,-1,-.4),(1.1,1.1,.4),.07,3000); einfarbig("herz",v,t)
r=np.random.default_rng(11); N=[]
for i in range(54): a=r.uniform(0,6.283); e=r.uniform(-.15,.75); d=np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)]); r0=r.uniform(.45,.75); N.append((d*r0,d*r.uniform(.85,1.05),r.uniform(.006,.016),4))
einfarbig("funkenkranz",*viele(N))
v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=2

# ---------- Texturen ----------
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n
f=kachel(n,n,1,3,2); b=rampen(np.clip(Y*.9+.06*f,0,1),[(0,'ffffff'),(.35,'f4ecec'),(.7,'d8c4c8'),(1,'a88c98')]); r=np.random.default_rng(2)
for _ in range(34): x,y,q=r.uniform(0,1),r.uniform(0,1),r.uniform(.006,.022); d=np.hypot((X-x+.5)%1-.5,(Y-y+.5)%1-.5); b=mische(b,C('ffffff'),np.clip(1-np.abs(d-q)/.004,0,1)*.55)
tex("gummi_t",b)
m=512; Ym,Xm=(np.mgrid[0:m,0:m]+.5)/m*2-1; Rm=np.hypot(Xm,Ym); Wm=np.arctan2(Xm,-Ym); z=(Wm/(2*np.pi)*2+Rm*3.1)%1; b=np.full((m,m,3),255.); F_=['ff3c78','fff4f0','ff9c30','fff4f0','40c8e8','fff4f0']
z6=(Wm/(2*np.pi)*1+Rm*2.2)%1*6; i=np.floor(z6).astype(int)%6; b=np.stack([C(h) for h in F_])[i]; e=np.minimum(z6%1,1-z6%1); b=b*(.86+.14*np.clip(e*8,0,1))[...,None]; b=mische(b,C('ffffff'),np.clip(1-np.abs((z6%1)-.3)*9,0,1)*.35); tex("spirale_t",b)
def ringel(a,b_,n_=1): z=X*n_%1; k=np.clip((np.abs(z-.5)-.25)*40+.5,0,1); q=mische(np.full((n,n,3),1.)*C(a),C(b_),k); return q*(.93+.07*np.cos((z*2%1-.5)*6.283))[...,None]
tex("ringel_t",ringel('f02c50','fff8f4')[:32,:]); tex("ringel2_t",ringel('30b8a0','fff8f4')[:32,:]); tex("ringel3_t",ringel('ff8cc0','fffaf0')[:32,:])
BU=['ff3c6c','ff9428','ffe040','58d060','38c0f0','8c68f0','ff80c8','ffffff']; tex("bunt_t",np.repeat(np.stack([C(h) for h in BU])[None],8,0).repeat(8,1).repeat(2,0)[:16])
f=rausch2(n,n,5,18,18,5); g=kachel(n,n,6,34,34,90); tex("teig_t",rampen(np.clip(.5+.13*f+.07*g+.18*np.cos((Y-.5)*6),0,1),[(0,'a85c20'),(.45,'d89040'),(.75,'f0b868'),(1,'ffdc98')]))
g=kachel(n,n,8,30,30,80); f=kachel(n,n,7,4,4)
def guss(a,b_,c): return rampen(np.clip(.6+.12*f+.03*g,0,1),[(0,a),(.55,b_),(1,c)])
tex("rosa_t",guss('f0609c','ff9cc4','ffd0e4')); tex("mint_t",guss('48c4a8','8ce8cc','d0fff0')); tex("vanille_t",guss('f0c070','ffe8b0','fffbe8')); tex("sahne_t",guss('f0c0d0','ffeee6','fffaf4')); tex("flieder_t",guss('9c70e0','c4a4f8','e8d8ff')); tex("watte_t",guss('ff80b8','ffb4dc','ffe8f8')); tex("weiss_t",guss('ccd0e8','f4f4ff','ffffff')); tex("rot_t",guss('b01030','e82c4c','ff7080'))
tex("schoko_t",rampen(np.clip(.45+.15*f+.04*g,0,1),[(0,'3c180c'),(.5,'6c3418'),(1,'b07040')]))
q=rausch2(m,m,31,60,60,4); f5=np.sin(q*5+3*np.sin(Xm*6.283)*0); tex("schokosee_t",mische(rampen(np.clip(.5+.22*kachel(m,m,32,3,3)+.10*np.sin(kachel(m,m,33,4,4)*5),0,1),[(0,'4c2010'),(.5,'7c3c1c'),(.85,'a85c30'),(1,'e8b080')]),C('ffe0c0'),np.clip((np.sin(kachel(m,m,33,4,4)*5)-.93)*12,0,1)*.6))
z=kachel(n,n,35,26,1,40); tex("schokofall_t",rampen(np.clip(.5+.22*z+.08*kachel(n,n,36,10,3),0,1),[(0,'4c200c'),(.45,'804020'),(.8,'b87040'),(1,'ffd8a8')]))
Yk,Xk=Ym,Xm; ff=rausch2(m,m,41,30,30,5); gg=rausch2(m,m,42,3,3,3); rk=Rm*1.05; b=rampen(np.clip(.60+.10*ff+.05*gg-.22*np.clip((rk-.82)*4,0,1),0,1),[(0,'9c5420'),(.4,'cc8438'),(.7,'eab464'),(1,'ffdc9c')])
sp=(Wm/(2*np.pi)*3+rk*2.6)%1; k=np.clip((.16+.03*ff-np.abs(sp-.5))*22,0,1)*np.clip((rk-.13)*30,0,1)*np.clip((.86-rk)*30,0,1); k=np.maximum(k,np.clip((.030-np.abs(rk-.89-.012*np.sin(Wm*24)))*80,0,1)); b=mische(b,C('c87838'),np.clip(G(k,3)*1.2,0,1)*.5); b=mische(b,C('fff0f4'),k); b=mische(b,C('ffb0d0'),np.clip((np.abs(sp-.5)-.10)*30,0,1)*k*.7)
r=np.random.default_rng(9)
for _ in range(420):
    x,y,a_,h=r.uniform(-.85,.85),r.uniform(-.85,.85),r.uniform(0,3.14),BU[r.integers(0,8)]; ix=int((x+1)/2*m); iy=int((y+1)/2*m)
    if k[iy,ix]<.5: continue
    s_=slice(max(iy-7,0),iy+7),slice(max(ix-7,0),ix+7); dx,dy=(Xm[s_]-x)*m/2,(Ym[s_]-y)*m/2; u=dx*np.cos(a_)+dy*np.sin(a_); w=-dx*np.sin(a_)+dy*np.cos(a_); b[s_]=mische(b[s_],C(h),np.clip((1.5-np.hypot(np.maximum(np.abs(u)-3.2,0),w))*1.5,0,1))
tex("keks_t",b)
f=kachel(m,m,51,3,3); b=rampen(np.clip(.55+.16*f,0,1),[(0,'ff5c9c'),(.35,'ff8cbc'),(.6,'ffb0d0'),(1,'ffd8e8')]); z=np.sin(f*5); b=mische(b,C('6ce0c0'),np.clip((z-.35)*4,0,1)*.75); b=mische(b,C('ffe08c'),np.clip((-z-.55)*4,0,1)*.7)
for _ in range(1500):
    x,y,a_,h=r.uniform(0,m),r.uniform(0,m),r.uniform(0,3.14),BU[r.integers(0,8)]; ix,iy=int(x),int(y); s_=slice(max(iy-5,0),min(iy+5,m)),slice(max(ix-5,0),min(ix+5,m)); dx,dy=np.mgrid[s_][1]-x,np.mgrid[s_][0]-y; u=dx*np.cos(a_)+dy*np.sin(a_); w=-dx*np.sin(a_)+dy*np.cos(a_); b[s_]=mische(b[s_],C(h),np.clip((.9-np.hypot(np.maximum(np.abs(u)-1.7,0),w))*1.5,0,1)*.9)
tex("land_t",b)
f=rausch2(n,n,61,12,12,5); g=rausch2(n,n,62,2,2,2); tex("leb_t",rampen(np.clip(.5+.14*f+.07*g,0,1),[(0,'6c300c'),(.5,'a85820'),(1,'dc9048')])); f=rausch2(n,n,63,30,30,4); tex("karamell_t",rampen(np.clip(.5+.2*f,0,1),[(0,'a84c08'),(.5,'e88c20'),(.85,'ffc050'),(1,'fff0b0')])); b=rampen(np.clip(Y+.03*f,0,1),[(0,'ffe4a0'),(.6,'ffd070'),(1,'f0a840')]); tex("pudding_t",b)
b=np.full((n,n,3),1.)*C('ff9cc4'); z=(Y+.012*np.sin(X*6.283*3))*1; 
for a0,a1,h in((0,.10,'fff4ee'),(.36,.46,'fff4ee'),(.46,.50,'e8305c'),(.50,.60,'fff4ee'),(.90,1.,'fff4ee')): b=mische(b,C(h),np.clip((z-a0)*90,0,1)*np.clip((a1-z)*90,0,1))
def stock(a,b_): 
    q=np.full((n,n,3),1.)*C(a); d=np.hypot((X*4%1-.5)/1,(Y*3.2%1-.5)/1.); q=mische(q,C(b_),np.clip((.16-d)*30,0,1)); q=mische(q,C('fff8f0'),np.clip((Y-.90)*60,0,1)); return q*(1-.10*np.clip((.2-Y)*4,0,1))[...,None]
tex("stock1_t",stock('ff8cbc','ffd4e8')); tex("stock2_t",stock('80e0c8','e0fff4')); tex("stock3_t",stock('ffd878','fff8dc')); tex("stock4_t",stock('b490f0','e8dcff')); tex("stock5_t",stock('78c8f4','e0f4ff'))
tex("becher_t",mische(np.full((32,64,3),1.)*C('ff70a8'),C('ffd0e4'),np.broadcast_to((np.arange(64)<32)*1.,(32,64)))); RB=['ff4c64','ff9838','ffe050','60d868','40bcf4','9470f0']; z=(1-Y)*6; b=np.stack([C(h) for h in RB])[np.clip(z.astype(int),0,5)]; b=mische(b,C('ffffff'),np.clip(1-np.abs(z%1-.35)*6,0,1)*.45); tex("regen_t",b[:, :64]); f=rausch2(128,128,65,9,9,4); tex("gold_t",rampen(np.clip(.5+.2*f,0,1),[(0,'c07818'),(.5,'f8c040'),(1,'fff4b0')])); b=np.ones((64,64,3))*255.; tex("blase_t",mische(b,C('ffb0dc'),np.full((64,64),.5)))
hb,hh=1024,512; Y,X=(np.mgrid[0:hh,0:hb]+.5)/[[[hh]],[[hb]]]; ho=np.clip(1-Y*2,0,1); b=rampen(ho,[(0,'fff0d4'),(.05,'ffd4dc'),(.13,'ff9ccc'),(.26,'d494f0'),(.42,'8ca4fc'),(1,'4080f0')]); b=mische(b,C('ffc8dc'),(Y>.5)*1.); f=rausch2(hh,hb,71,90,14,5); b=mische(b,C('fff8fc'),np.clip((f-.75)*1.2,0,1)*np.clip((ho-.05)*8,0,1)*np.clip((.7-ho)*4,0,1)*.55); r=np.random.default_rng(5)
for _ in range(260): x,y=r.integers(2,hb-2),int(r.uniform(.02,.34)*hh)+2; b[y,x]=C('ffffff'); b[y,x-1:x+2]=b[y,x-1:x+2]*.4+C('ffffff')*.6; b[y-1:y+2,x]=b[y-1:y+2,x]*.4+C('ffffff')*.6
T["himmel_t"]=(b,None)
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(X,-Y)
z=(Wm/(2*np.pi)*2-Rm*2.6)%1; alpha("spirale",np.clip((.26-np.abs(z-.5))*16,0,1)*np.clip((1-Rm)*30,0,1)); 
alpha("schein",np.clip(np.exp(-R_**2*4.2)-.015,0,1)**1.1); alpha("ring",np.exp(-((R_-.86)/.035)**2)+.35*np.exp(-((R_-.70)/.05)**2))
r=np.random.default_rng(9); s=np.zeros((n,n))
for _ in range(64): a=r.uniform(-np.pi,np.pi); l=r.uniform(.5,1); d_=np.abs((W_-a+np.pi)%(2*np.pi)-np.pi)*R_; s=np.maximum(s,np.exp(-(d_/(.006+.012*R_*(1-R_)))**2)*np.clip(1-R_/l,0,1)**.8)
alpha("strahlen",s+np.exp(-R_**2*40)); alpha("funkel",np.clip(np.exp(-np.abs(X)*26-np.abs(Y)*3.2)+np.exp(-np.abs(Y)*26-np.abs(X)*3.2)+np.exp(-R_**2*60),0,1)*np.clip((1-R_)*4,0,1))
f=rausch2(n,n,33,30,26,6); alpha("dunst",np.clip((.55+.28*f)*np.clip(1.05-R_*1.05,0,1)**.8,0,1)*np.clip((1-R_)*5,0,1)); f=rausch2(n,n,34,22,22,6); alpha("gischt",np.clip((.98+.24*f-R_*1.35)*2.4,0,1)*np.clip((1-R_)*6,0,1))
def puff(seed):                                                                               # Zuckerwattewolke aus Kugeln
    r=np.random.default_rng(seed); a=np.zeros((n,n)); li=np.zeros((n,n)); K=[(r.uniform(-.55,.55),r.uniform(-.05,.25),r.uniform(.20,.34)) for _ in range(9)]+[(r.uniform(-.25,.25),r.uniform(-.40,-.15),r.uniform(.24,.36)) for _ in range(4)]
    for x,y,q in K: d=np.hypot(X-x,Y-y)/q; m_=np.clip((1-d)*9,0,1); l_=np.clip(.62-.50*(Y-y)/q-.22*(X-x)/q,0,1); li=li*(1-m_)+l_*m_; a=np.maximum(a,m_)
    return G(li,2.2),a*np.clip((.52-Y)*9,0,1)
yb=(np.arange(96)+.5)/96; T['regenband']=(np.repeat(np.stack([C(h) for h in RB])[np.clip((yb*6).astype(int),0,5)][:,None],32,1),np.repeat((np.clip(yb*16,0,1)*np.clip((1-yb)*16,0,1)*.92)[:,None],32,1))
for i in range(2): li,a=puff(80+i); T[f"wolke{i+1}"]=(rampen(np.clip(li+.05*rausch2(n,n,90+i,10,10,3),0,1),[(0,'e07cb4'),(.35,'ff9ccc'),(.65,'ffd0e8'),(1,'fffafc')]),a)
a=np.clip((.9-(np.abs(X)**.66+np.abs(Y)**.66))*6,0,1); alpha("stern",a); d=np.hypot(X,(Y*1.05-.05)+.0-.62*np.sqrt(np.abs(X)+1e-6)*-1*-1); hx=np.abs(X)*1.15; hy=-Y*1.15+.12; alpha("herzbild",np.clip((1-(hx**2+(hy-np.sqrt(hx)*.75)**2)/.62)*8,0,1))
if __name__=="__main__":
    schreiben(tuple(k for k in M if k in("himmel","see","land","regenbogen","schokofall","blase","keks")))
    if len(sys.argv)>1:
        z=[]; 
        for k,(rgb,al) in T.items():
            h,w=rgb.shape[:2]; g=180/max(h,w); im=np.clip(rgb if al is None else rgb*al[...,None]+np.array([20,24,40])*(1-al[...,None]),0,255).astype('uint8'); z.append((k,Image.fromarray(im).resize((max(int(w*g),1),max(int(h*g),1)))))
        B=Image.new("RGB",(11*186,((len(z)+10)//11)*200),(30,30,36)); d=ImageDraw.Draw(B)
        for i,(k,im) in enumerate(z): B.paste(im,(i%11*186+3,i//11*200+16)); d.text((i%11*186+3,i//11*200+2),k,fill=(255,255,255))
        B.save(sys.argv[1])
