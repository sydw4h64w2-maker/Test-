"""Erzeugt alle Modelle und Texturen von „Vulkanhammer“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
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
def flach(name,v,t,k=16.,ky=None):                                                         # harte Kanten, Textur von der Seite aufgelegt
    ky=ky or k; p=v[t].reshape(-1,3); n=np.cross(p[1::3]-p[0::3],p[2::3]-p[0::3]); a=np.abs(n*[1,.8,1]).argmax(1).repeat(3); uv=np.where((a==0)[:,None],p[:,[2,1]],np.where((a==1)[:,None],p[:,[0,2]],p[:,[0,1]]))/[k,ky]*[1,-1]; dazu(name,p,np.arange(len(p)).reshape(-1,3),uv,1)
wuerfel=lambda c,h,b=.05,R=None: quader(h,b,c,R)
tri=lambda name,v,t,k: kiste(name,v,t,4*2*np.pi/18/k) if False else dazu_tri(name,v,t,k)
def dazu_tri(name,v,t,k):                                                                   # Textur von drei Seiten
    n=np.abs(normalen(v,t)[t].mean(1)); ax=n.argmax(1); vs,ts,uv,o=[],[],[],0
    for a in range(3):
        q=t[ax==a]
        if len(q): ix,inv=np.unique(q,return_inverse=True); p=v[ix]; vs.append(p); ts.append(inv.reshape(-1,3)+o); o+=len(ix); uv.append(p[:,[(2,1),(0,2),(0,1)][a]]/k*[1,-1])
    dazu(name,np.concatenate(vs),np.concatenate(ts),np.concatenate(uv))

# ---------- Vulkan: Höhle innen (Mitte x=0,z=-70), Kegel außen ----------
HP=np.array([(-16,196),(0,192),(26,186),(60,184),(95,176),(130,156),(160,128),(188,92),(208,66),(222,58)],float)   # Höhe, Radius
def hoehle(U,W):
    a=U*2*np.pi; y=-16+238*W; r=np.interp(y,HP[:,0],HP[:,1]); p=np.stack([np.sin(a)*3,y/52,np.cos(a)*3],-1); k=np.abs(rausch(p,3,1.7)); stufe=7*np.abs(np.sin(y*.11+1.4*rausch(p*[1,.2,1],5,1.))); r=r-9*k-stufe*.7+7*rausch(p*2.4,9,1.)*np.clip((222-y)/40,0,1); return np.stack([r*np.sin(a),y,r*np.cos(a)],-1)
v,t,uv=gitter(hoehle,120,72); t=putz(v,t)[:,::-1]; dazu("hoehle",v,t,np.stack([uv[:,0]*14,-v[:,1]/62],-1))
def berg(U,W):
    a=U*2*np.pi; r=56+560*W**1.25; y=226+7*np.sin(a*5+1)*(1-W)**8+5*np.sin(a*11)*(1-W)**8-300*(1-np.exp(-W*1.9))*1.12; k=rausch(np.stack([np.sin(a)*2.2,W*3,np.cos(a)*2.2],-1),21,1.5); rin=np.abs(np.sin(a*9+1.2*k)); return np.stack([r*np.sin(a),y-(16*W**.4)*rin*np.clip(W*6,0,1)+9*k*np.clip(W*5,0,1),r*np.cos(a)],-1)
v,t,uv=gitter(berg,150,46); v,t=richt(v,putz(v,t),1); dazu("berg",v,t,np.stack([uv[:,0]*20,uv[:,1]*9],-1))
L=[]; r=np.random.default_rng(2)                                                             # Lavabäche in den Rinnen
for i in range(9):
    a0=(i+.0)*2*np.pi/9*1.0+r.uniform(-.05,.05); W=np.linspace(.0,r.uniform(.5,1.),30); a=a0+.05*np.sin(W*14+i); q=berg(a/(2*np.pi),W)+[0,1.0,0]; L.append(schlauch(q,np.interp(W,[0,.1,1],[5.5,3.6,2.])*r.uniform(.8,1.2),6))
einfarbig("berglava",*ver(*L))
def kegelrand(U,W): a=U*2*np.pi; b=W*2*np.pi; k=rausch(np.stack([np.sin(a)*5,0*a,np.cos(a)*5],-1),8,1.5); R=57+5*np.cos(b)+2*k; return np.stack([R*np.sin(a),224+(5+2.5*k)*np.sin(b),R*np.cos(a)],-1)
v,t,uv=gitter(kegelrand,90,10); dazu_tri("kraterrand",v,putz(v,t),46)

# ---------- Lavasee: treibende Krustenplatten ----------
from scipy.spatial import Voronoi
r=np.random.default_rng(5); P=[]
while len(P)<230:
    q=r.uniform(-190,190,2)
    if 40<np.hypot(*q)<188 and all(np.hypot(*(q-w))>13 for w in P): P.append(q)
P=np.array(P); vo=Voronoi(np.r_[P,[[900,0],[-900,0],[0,900],[0,-900]]]); N=[]
for i in range(len(P)):
    ecken=vo.vertices[[e for e in vo.regions[vo.point_region[i]] if e>=0]]
    if len(ecken)<4 or np.hypot(*ecken.T).max()>215: continue
    c=ecken.mean(0); e=c+(ecken-c)*r.uniform(.60,.80); d=np.hypot(*(e-c).T); e=c+(e-c)*np.minimum(1,15/d)[:,None]; o=np.array([(x,.9,z) for x,z in c+(e-c)*.86]); u=np.array([(x,-.8,z) for x,z in e]); m=np.array([(x,.35,z) for x,z in e]); N.append(lage(huelle_(np.r_[o,u,m,[[c[0],1.25,c[1]]]]),None,(0,r.uniform(-.2,.35),0)))
flach("kruste",*ver(*N),26)

# ---------- Plattform aus Basaltsäulen ----------
N=[]; r=np.random.default_rng(6); g=6.2
for i in range(-14,15):
    for j in range(-14,15):
        x,z=g*math.sqrt(3)*(i+(j%2)*.5),g*1.5*j; q=math.hypot(x,z)+3*math.sin(math.atan2(z,x)*5)
        if 58<q<80:
            h=(-1.2-(q-58)*.42+r.uniform(-1.6,1.6)); h=h if r.uniform()>.12 or q<63 else h+r.uniform(2,6); w=np.arange(6)/6*2*np.pi+np.pi/6; k=g*.965
            N.append(huelle_(np.array([(x+k*s*math.cos(a),y,z+k*s*math.sin(a)) for a in w for s,y in((1,-17),(1,h-.5),(.90,h))])))
flach("saeulenrand",*ver(*N),24)
v,t=dreh([(63,-9),(64,-2),(63.4,-.7),(62.6,-.12),(.01,-.12)],72); dazu("platte",v,t,v[:,[0,2]]/128+.5,1)
def scheibe(U,W): a=U*2*np.pi; return np.stack([W*np.sin(a),0*a+.02*(W>.9),W*np.cos(a)],-1)
v,t,uv=gitter(scheibe,72,8); v,t=richt(v,putz(v,t),1); dazu("scheibe",v,t,v[:,[0,2]]*.499+.5,2)

# ---------- Zwergensäule mit Feuerschale, Zahnräder, Kessel, Kette ----------
def z_saeule():
    N=[wuerfel((0,3,0),(8.5,3,8.5),.5),wuerfel((0,7,0),(7.2,1.4,7.2),.3)]
    for i in range(5): y=8.4+11.2*i; N+=[wuerfel((0,y+4.6,0),(5.4,4.6,5.4),.35),wuerfel((0,y+10.2,0),(6.2,1.0,6.2),.25)]+[wuerfel((sx*5.5*(1-q)+q*0,y+4.6,sx*5.5*q),(.35 if not q else 2.2,2.9,.35 if q else 2.2),.12) for sx in(-1,1) for q in(0,1)]
    return ver(*N,wuerfel((0,65.6,0),(7.6,1.2,7.6),.3),wuerfel((0,68,0),(9,1.4,9),.35))
flach("z_saeule",*z_saeule(),13)
N=[]
for i in range(5):
    y=13.0+11.2*i
    for s,q in((1,0),(-1,0),(1,1),(-1,1)): N+=[lage(quader((.9,.9,.12),.03),ry(90*(1-q))@rz(45),((s*5.95 if not q else 0),y,(s*5.95 if q else 0))),]
einfarbig("z_licht",*ver(*N))
v,t=dreh([(.5,0),(3.2,.2),(3.6,1.0),(1.6,1.8),(1.3,3.2),(3.4,4.6),(6.2,6.4),(6.6,8.2),(5.9,8.2),(5.4,6.9),(2.4,5.6),(.01,5.4)],32); glatt("feuerschale",v,t,7)
def rad(n,ra,h,sp):
    N=[kranz(ra*.72,lambda w:ra*(1+.0*w)*.90,h,.10,n*4)]
    for i in range(n): a=(i+.5)/n*2*np.pi; N.append(lage(quader((ra*.10,ra*.10,h*.86),.05,tap=.72),rz(-math.degrees(a)),(math.sin(a)*ra*.955,math.cos(a)*ra*.955,0)))
    for i in range(sp): a=i/sp*2*np.pi; N.append(stab((math.sin(a)*ra*.18,math.cos(a)*ra*.18,0),(math.sin(a)*ra*.76,math.cos(a)*ra*.76,0),ra*.055,h*.5,.05))
    return ver(*N,lage(dreh([(ra*.10,-h*1.3),(ra*.22,-h*1.2),(ra*.24,h*1.2),(ra*.10,h*1.3)],28),rx(90)))
flach("rad",*rad(18,1.,.09,6),.8)
v,t=ver(dreh([(.01,-1),(.55,-.94),(.86,-.62),(1.0,-.1),(1.02,.62),(1.12,.70),(1.12,.86),(.96,.88),(.90,.7),(.86,0),(.01,-.2)],36),lage(kranz(1.0,1.10,.07,.02,36),rx(90),(0,.05,0)),*[lage(kranz(.10,.19,.05,.02,16),None,(s*1.2,.45,0)) for s in(-1,1)],schlauch([(-1.2,.5,0),(-1.0,1.4,0),(-.5,2.0,0),(0,2.2,0),(.5,2.0,0),(1.0,1.4,0),(1.2,.5,0)],.05,8)); glatt("kessel",v,t,1.4)
v,t,uv=gitter(scheibe,28,4); v,t=richt(v,putz(v,t),1); einfarbig("schmelze",v*[.9,1,.9]+[0,.62,0],t)
N=[]
for i in range(9): N.append(lage(kranz(.020,.046,.0125,.004,12),ry(90*(i%2)),(0,(i+.5)/9,0),(1,1.75,1)))
glatt("kette",*ver(*N),.3)
N=[]                                                                                          # Rohr mit Auslauf, aus dem die Lava fällt
N=[wuerfel((0,0,-6),(9,5,9),.6),wuerfel((0,-3.4,5),(7.4,1.0,5),.3),wuerfel((-6.6,-1.2,5),(.9,2.6,5),.3),wuerfel((6.6,-1.2,5),(.9,2.6,5),.3)]+[wuerfel((0,5.6+1.1*i,-5+1.4*i),(9.8-1.2*i,.8,8-1.5*i),.2) for i in range(3)]; flach("auslauf",*ver(*N),12)

# ---------- Amboss: Oberkante y=0, Bahn ±26 × ±12, Horn nach +X ----------
def amboss_(p):
    x,y,z=p[...,0],p[...,1],p[...,2]; k=kasten(p,(-1,-4.2,0),(25,4.2,12.5),.7)
    u=np.clip((x-23)/27,0,1); horn=np.maximum(np.hypot((y+4.4-1.6*u)/(4.6*(1-u**1.7)+.05),z/(10.5*(1-u**1.6)+.05))-1,-(x-21))*4.; k=np.minimum(k,np.maximum(horn,x-49.5))
    k=np.minimum(k,kasten(p,(-30,-2.8,0),(8,2.8,9),.7)); w=9+7*np.clip((-y-17)/8,0,1)**1.4+5*np.clip((y+11.5)/5,0,1); d=7+5*np.clip((-y-17)/8,0,1)**1.4+3*np.clip((y+11.5)/5,0,1)
    q=np.stack([np.abs(x)-w,np.abs(z)-d,np.abs(y+17.2)-9.6],-1); k=sm(k,(np.linalg.norm(np.maximum(q,0),axis=-1)+np.minimum(q.max(-1),0))*.8,1.2); return np.minimum(k,kasten(p,(0,-28,0),(19,2.6,14),.7))
v,t=netz(amboss_,(-40,-32,-17),(52,2,17),1.05,17000); dazu_tri("amboss",v,t,22)
N=[wuerfel((-1,-2.0,s*12.55),(24.6,.55,.22),.08) for s in(-1,1)]+[wuerfel((-1,-6.4,s*12.55),(24.6,.55,.22),.08) for s in(-1,1)]+[wuerfel((x,-28.2,s*14.1),(1.6,1.6,.25),.1,rz(45)) for x in(-13,-4.5,4.5,13) for s in(-1,1)]; glatt("amboss_gold",*ver(*N),6)

# ---------- eigene Schriftzeichen der Zwerge: nur Strecken ----------
RUNE=[[(-.6,-.8,.6,-.8),(-.6,-.8,-.6,-.25),(.6,-.8,.6,-.25),(-.6,-.25,.6,-.25),(0,-.25,0,.9)],                      # Hammer
 [(-.8,-.5,.8,-.5),(-.8,-.5,-.25,0),(.8,-.5,.25,0),(-.25,0,-.25,.45),(.25,0,.25,.45),(-.6,.8,.6,.8),(-.25,.45,-.6,.8),(.25,.45,.6,.8)],   # Amboss
 [(0,-.9,.62,.1),(.62,.1,.3,.8),(.3,.8,-.3,.8),(-.3,.8,-.62,.1),(-.62,.1,0,-.9),(0,-.1,0,.45)],                  # Flamme
 [(-.8,.7,-.3,-.4),(-.3,-.4,0,.15),(0,.15,.35,-.7),(.35,-.7,.8,.7),(-.8,.7,.8,.7)],                               # Berg
 [(0,-.85,.7,0),(.7,0,0,.85),(0,.85,-.7,0),(-.7,0,0,-.85),(-.32,0,.32,0)],                                           # Edelstein
 [(-.55,-.8,-.55,.8),(.55,-.8,.55,.8),(-.55,-.3,.55,-.3),(-.55,.3,.55,.3)],                                             # Leiter
 [(-.7,-.7,.7,-.7),(.7,-.7,.7,.7),(.7,.7,-.7,.7),(-.7,.7,-.7,-.7),(-.25,-.25,.25,-.25),(.25,-.25,.25,.25),(.25,.25,-.25,.25),(-.25,.25,-.25,-.25)],   # Kiste
 [(-.65,-.55,0,-.9),(0,-.9,.65,-.55),(0,-.9,0,-.2),(-.5,-.2,.5,-.2),(-.5,-.2,-.5,.85),(.5,-.2,.5,.85),(-.5,.35,.5,.35)]]         # Tor
def runen3(liste,d,h=.16):                                                                     # als erhabene Leisten: (Nr, Mitte, Größe, Drehung)
    N=[]
    for i,c,g,R in liste:
        for x0,y0,x1,y1 in RUNE[i%8]: a=np.array([x0,-y0,0])*g; b=np.array([x1,-y1,0])*g; e=(b-a)/np.linalg.norm(b-a)*h*g*.5; N.append(lage(stab(a-e,b+e,h*g*.55,d,.01),R,c))
    return ver(*N)
einfarbig("amboss_runen",*runen3([(i,(-19+7.2*i,-4.2,s*12.6),1.25,None if s>0 else ry(180)) for i in range(6) for s in(-1,1)],.35))

# ---------- Hammer: Griffmitte im Ursprung, Kopf bei y=2.9, Schlagflächen ±X ----------
v,t=ver(dreh([(.02,-1.55),(.16,-1.5),(.20,-1.36),(.12,-1.26),(.10,-1.1)],14),dreh([(.095,-1.2),(.105,0),(.115,2.3)],12)); glatt("h_stiel",v,t,.7)
N=[lage(kranz(.10,.150,.045,.015,14),rx(90),(0,-.95+.21*i,0)) for i in range(9)]+[lage(quader((.20,.10,.20),.03),None,(0,2.18,0)),lage(quader((.17,.09,.17),.03),None,(0,3.74,0)),dreh([(.02,3.78),(.12,3.82),(.09,3.98),(.005,4.16)],10)]
for s in(-1,1): N+=[lage(quader((.075,.70,.70),.05),None,(s*.78,2.95,0)),lage(quader((.10,.60,.12),.03),None,(s*.30,2.95,.60)),lage(quader((.10,.60,.12),.03),None,(s*.30,2.95,-.60))]
glatt("h_gold",*ver(*N),.8)
def kopf_(p):
    x,y,z=np.abs(p[...,0]),p[...,1]-2.95,p[...,2]; k=kasten(np.stack([x,y,z],-1),(0,0,0),(.92,.56,.56),.06); a=np.maximum(np.abs(y),np.abs(z)); b=(np.abs(y)+np.abs(z))*.7071; s=np.maximum(np.maximum(a-(.62+.14*np.clip((x-.92)/.42,0,1)),b-(.76+.12*np.clip((x-.92)/.42,0,1))),np.maximum(.88-x,x-1.40)); return np.minimum(k,np.maximum(s,x+.35*a-1.56))
v,t=netz(kopf_,(-1.6,2.0,-1.),(1.6,3.9,1.),.040,8000); dazu_tri("h_kopf",v,t,1.5)
einfarbig("h_rune",*ver(runen3([(0,(0,2.95,.575),.34,None),(2,(0,2.95,-.575),.34,ry(180))],.045,.22),*[lage(kranz(.40,.47,.03,.008,8),ry(90),(s*1.40,2.95,0)) for s in(-1,1)],*[lage(quader((.05,.10,.10),.02),rx(45),(s*1.40,2.95,0)) for s in(-1,1)]))
def duese(U,W): a=U*2*np.pi; r_=.62*(1-W)**.6*(1+.10*np.sin(a*5+W*9)); return np.stack([1.3+W*3.2,2.95+r_*np.cos(a),r_*np.sin(a)],-1)
v,t,uv=gitter(duese,16,14); einfarbig("h_feuer",v,putz(v,t)); 

# ---------- Zwergenschmied (Spieler): Helm und Bart, Kopfmitte im Ursprung ----------
v,t=ver(dreh([(.80,.16),(.84,.20),(.82,.42),(.70,.72),(.46,.96),(.16,1.08),(.01,1.10)],36)); dazu_tri("helm",v,t,1.2)
N=[dreh([(.78,.12),(.90,.12),(.92,.30),(.80,.32)],36)]+[schlauch([(math.sin(a)*q,h_,-math.cos(a)*q) for q,h_ in((.86,.30),(.80,.55),(.62,.84),(.34,1.05),(0,1.12))],.055,6) for a in np.arange(4)*np.pi/2]+[dreh([(.02,1.08),(.12,1.12),(.10,1.24),(.03,1.40),(.002,1.42)],12),lage(quader((.13,.30,.05),.02),None,(0,.02,-.86))]
N+=[lage(dreh([(.002,0),(.16,.01),(.17,.08),(.002,.12)],14),rz(-90*s),(s*.86,.28,0)) for s in(-1,1)]; glatt("helm_gold",*ver(*N),.8)
glatt("helm_horn",*ver(*[schlauch([(s*x,y,z) for x,y,z in((.86,.30,0),(1.14,.36,-.02),(1.36,.56,-.05),(1.44,.86,-.08),(1.36,1.14,-.10))],[.17,.155,.12,.075,.012],12) for s in(-1,1)]),.6)
N=[]
for x,l,b in((-.44,.62,.15),(-.24,.95,.17),(0,1.25,.20),(.24,.95,.17),(.44,.62,.15)):
    P_=[(x*(1+.2*u)+.03*math.sin(u*9),-.24-l*u,-.62-.10*math.sin(u*2.6)) for u in np.linspace(0,1,9)]; N.append(schlauch(P_,b*(np.array([.75,1.05,1.,.92,1.0,.86,.8,.55,.06])),9))
for s in(-1,1): N.append(schlauch([(s*x,y,z) for x,y,z in((.02,-.12,-.70),(.20,-.12,-.74),(.40,-.20,-.70),(.56,-.16,-.62),(.68,-.02,-.56))],[.09,.12,.105,.07,.012],9))
glatt("bart",*ver(*N),.55); glatt("bart_ring",*ver(lage(kranz(.13,.20,.05,.015,16),rx(90),(0,-1.18,-.70)),*[lage(kranz(.10,.165,.04,.012,14),rx(90),(s*.27,-.92,-.70)) for s in(-1,1)]),.5)

# ---------- Der steinerne Schmiedetitan, Blick nach +Z, in Studs ----------
def bloecke(p,seed,g,a):                                                                      # gemeißelt: jede Zelle ist ein leicht verkippter Block, dazwischen Fugen
    from scipy.spatial import cKDTree
    r=np.random.default_rng(seed); P=np.array([(i,j,k) for i in range(-7,8) for j in range(-5,14) for k in range(-6,7)],float)+0; P=(P+r.uniform(-.36,.36,P.shape))*g; n_=r.normal(size=P.shape); n_/=np.linalg.norm(n_,axis=1)[:,None]; q=p.reshape(-1,3); d,i=cKDTree(P).query(q,2)
    o=((q-P[i[:,0]])*n_[i[:,0]]).sum(1)*.34*a+np.random.default_rng(seed+1).uniform(-.8,.8,len(P))[i[:,0]]*a; f=np.clip(1-(d[:,1]-d[:,0])/(g*.11),0,1)*1.1*a; return (o+f).reshape(p.shape[:-1])
def t_kopf_(p):
    q=spiegel(p); x,y,z=q[...,0],q[...,1],q[...,2]; k=ell(q,(0,1,0),(15,16,14.5)); k=sm(k,ell(q,(7.5,-4.5,10),(5.5,4.5,4.8)),2.5); k=sm(k,ell(q,(0,-3,16),(4.6,5.2,5.4)),1.6); k=sm(k,ell(q,(3.8,-5.2,14.6),(2.6,2.2,2.8)),1.0)
    k=np.maximum(k,-(ell(q,(6.6,.8,15.2),(3.9,2.6,3.6)))); k=sm(k,kegel(q,(1.2,4.0,14.6),(12.5,6.8,9.8),2.6,3.0),.9)
    helm=np.maximum(ell(q,(0,3.5,-.5),(17.6,19,17)),5.6-y); band=np.maximum(np.maximum(ell(q,(0,3.5,-.5),(19.2,20.8,18.7)),5.4-y),y-9.8); grat=np.maximum(np.maximum(ell(q,(0,3.5,-.5),(20.5,22.6,20)),x-1.8),6-y); return np.minimum(np.minimum(k,helm),np.minimum(band,grat))+.16*rausch(p/3.,4,1.)
v,t=netz(t_kopf_,(-21,-13,-21),(21,28,24),.95,16500); dazu_tri("t_kopf",v,t,24)
einfarbig("t_auge",*ver(*[lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,16,10)),None,(s*6.7,.7,11.6),(3.2,1.9,2.2)) for s in(-1,1)]))
einfarbig("t_helmrune",*ver(*[runen3([(i,(0,0,0),1.5,None)],.5)[:1]+(runen3([(i,(0,0,0),1.5,None)],.5)[1],) if False else lage(runen3([(i,(0,0,0),1.45,None)],.55),ry(a),(math.sin(math.radians(a))*18.6,7.6,math.cos(math.radians(a))*18.0-.5)) for i,a in enumerate((-66,-44,-22,22,44,66))]))
glatt("t_horn",*ver(*[schlauch([(s*x,y,z) for x,y,z in((16,9,0),(23,10,0),(29,14,-1),(32,21,-2),(31,28.5,-2.5),(28,34,-3))],[4.6,4.2,3.5,2.6,1.5,.2],14) for s in(-1,1)]),9)
N=[]; r=np.random.default_rng(3)
for i,x in enumerate(np.linspace(-12.5,12.5,7)):                                               # Bart: geflochtene Steinsträhnen
    l=(44-abs(x)*1.9); u=np.linspace(0,1,12); P_=np.stack([x*(1+.10*u)+1.0*np.sin(u*8+i),-6-l*u,12.5-.10*x*x*.4+3.2*np.sin(u*2.7)],-1); N.append(schlauch(P_,(3.0-.06*abs(x))*np.array([.8,1.1,.86,1.12,.86,1.1,.84,1.06,.8,.95,.6,.05]),8))
for s in(-1,1): N.append(schlauch([(s*x,y,z) for x,y,z in((.5,-7.5,18.5),(5,-7.8,19),(10,-10,17),(14.5,-9.5,13.5),(18,-5.5,11),(19.5,-1.5,10))],[2.4,3.1,2.8,2.1,1.2,.15],10))
v,t=ver(*N); dazu("t_bart",v,t,plan_uv(v,11,11),0)
N=[]
for i,x in enumerate(np.linspace(-10.4,10.4,6)): l=(40-abs(x)*1.9); u=np.linspace(0,1,14); P_=np.stack([x*(1+.10*u)+1.1*np.sin(u*9+i*1.3),-6-l*u,13.2-.10*x*x*.4+3.4*np.sin(u*2.7)],-1); N.append(schlauch(P_,1.35*(1-u*.85),6))
einfarbig("t_bartglut",*ver(*N))
def t_rumpf_(p):
    q=spiegel(p); x,y,z=q[...,0],q[...,1],q[...,2]; k=ell(q,(0,38,0),(37,30,22)); k=sm(k,ell(q,(0,6,0),(30,34,22)),8); k=sm(k,ell(q,(30,54,0),(16,13,14)),6); k=sm(k,ell(q,(13,44,14),(14,10,9)),3); k=sm(k,ell(q,(0,66,0),(15,9,13)),4)
    platte=np.maximum(np.maximum(ell(q,(0,20,2),(33,33,25)),y-33),-30-y*1.); k=np.minimum(k,platte); loch=np.maximum(kasten(q,(0,13,26),(12.5,10.5,12),2),0-1e9*0+(-1e9)); k=np.maximum(k,-kasten(q,(0,13,28),(12.5,10.5,14),3)); return k+bloecke(p,60,13.,1.)
v,t=netz(t_rumpf_,(-54,-28,-30),(54,82,34),1.7,19500); dazu_tri("t_rumpf",v,t,34)
N=[lage(quader((1.1,11.5,1.1),.3),None,(x,13,25.6-abs(x)*.10)) for x in(-8,-2.7,2.7,8)]+[lage(quader((14.6,1.7,1.7),.4),None,(0,y,25.2)) for y in(1.6,24.6)]+[lage(quader((1.7,13.2,1.7),.4),None,(s*13.6,13,24.6)) for s in(-1,1)]; glatt("t_gitter",*ver(*N),9)
N=[]
for i,x in enumerate((-21,-12.6,-4.2,4.2,12.6,21)): z=2+25*math.sqrt(1-(x/33)**2-(9.5/33)**2); N.append((i+2,(x,29.4,z+1.3),2.5,ry(math.degrees(math.asin(x/33))*.9)))
einfarbig("t_brustrune",*runen3(N,.7,.2))
w=lambda a: 1/np.sqrt((np.sin(a)/1.)**2+(np.cos(a)*1.36)**2)
N=[lage(kranz(lambda a:36.2*w(a)-2.6,lambda a:36.2*w(a)+.6,3.0,.5,60),rx(90),(0,-7,0)),lage(quader((7,5.6,1.6),.6),None,(0,-7,27.6)),lage(quader((4,4,1.),.4),rz(45),(0,-7,29.0))]; glatt("t_guertel",*ver(*N),12)
v,t=quader((12.6,10.6,.5),.2,(0,13,17.5)); einfarbig("t_ofen",v,t)
def t_oberarm_(p):                                                                            # von der Schulter (0) nach +Y zum Ellbogen (36)
    k=sm(kegel(p,(0,0,0),(0,36,0),12.5,9),ell(p,(0,20,3),(11.5,15,11)),4); pad=np.maximum(ell(p,(0,-1,0),(18,16,18)),y_:=p[...,1]-9); k=np.minimum(k,pad); return k+bloecke(p,61,10.,.8)
v,t=netz(t_oberarm_,(-20,-19,-20),(20,47,20),1.2,10000); dazu_tri("t_oberarm",v,t,26)
def t_unterarm_(p): k=sm(kegel(p,(0,0,0),(0,34,0),9.5,8),ell(p,(0,14,0),(12.5,15,12.5)),4); return k+bloecke(p,62,9.,.7)
v,t=netz(t_unterarm_,(-15,-12,-15),(15,44,15),1.0,9000); dazu_tri("t_unterarm",v,t,26)
N=[dreh([(8.5,20),(12.2,20),(12.8,21.5),(12.8,24),(12,25.5),(12,30),(12.8,31.5),(12.4,34),(8.5,34)],22),lage(dreh([(.01,-4),(3.0,-3.8),(3.2,-1),(1.2,1.4),(.01,1.6)],12),rx(90),(0,27.7,12.6))]; glatt("t_reif",*ver(*N),8)
def pranke(p):                                                                               # offene Hand: Finger +Y, Handfläche +Z, Daumen +X
    k=kasten(p,(0,.10,0),(.24,.23,.10),.085); k=sm(k,kegel(p,(0,-.22,0),(0,0,0),.17,.18),.08)
    for x,l,r_ in((-.18,.34,.068),(-.06,.42,.074),(.06,.43,.074),(.18,.38,.070)): k=sm(k,sm(kegel(p,(x,.28,0),(x*1.08,.28+l*.52,.03),r_+.012,r_),kegel(p,(x*1.08,.28+l*.52,.03),(x*1.10,.28+l*.95,.10),r_,r_*.86),.025),.03)
    return sm(k,sm(kegel(p,(.19,.0,.03),(.36,.16,.07),.09,.078),kegel(p,(.36,.16,.07),(.41,.36,.12),.078,.066),.03),.04)
def faust(p):                                                                                # geballt um eine Stange entlang X
    k=kasten(p,(0,.14,-.02),(.25,.18,.14),.09); k=sm(k,kegel(p,(0,-.22,0),(0,0,0),.17,.18),.08)
    for i in range(4): x=-.186+.124*i; k=sm(k,sm(kegel(p,(x,.30,-.03),(x,.28,.17),.076,.074),kegel(p,(x,.28,.17),(x,.09,.19),.074,.070),.016),.018)
    return sm(k,sm(kegel(p,(.22,.02,.06),(.22,.12,.24),.085,.076),kegel(p,(.22,.12,.24),(.02,.16,.30),.076,.066),.02),.03)
for n_,f_ in(("t_pranke",pranke),("t_faust",faust)): v,t=netz(f_,(-.45,-.45,-.3),(.6,.95,.5),.028,6500); dazu_tri(n_,v,t,1.1)

# ---------- Gartenzwerg aus blankem Eisen, Blick nach +Z, Füße bei y=0, Höhe 4 ----------
def zw_(p):
    q=spiegel(p); k=ell(q,(0,1.05,0),(.72,.80,.62)); k=sm(k,ell(q,(0,1.75,0),(.52,.50,.46)),.14); k=np.minimum(k,ell(q,(0,2.35,.02),(.50,.50,.48))); k=np.minimum(k,ell(q,(.30,.20,.16),(.30,.24,.46))); k=sm(k,kegel(q,(.62,1.70,.05),(.80,1.20,.25),.19,.17),.06); k=sm(k,kegel(q,(.80,1.20,.25),(.30,1.05,.72),.17,.15),.05); k=np.minimum(k,ell(q,(.20,1.05,.74),(.20,.17,.15)))
    b=sm(ell(q,(0,1.95,.40),(.42,.34,.20)),ell(q,(0,1.60,.52),(.26,.46,.16)),.12); k=np.minimum(k,b); k=np.minimum(k,ell(q,(0,2.32,.54),(.13,.12,.13))); k=np.minimum(k,ell(q,(.16,2.13,.50),(.19,.075,.10))); return np.minimum(k,np.maximum(np.abs(np.hypot(p[...,0],p[...,2]*1.12)-.64)-.08,np.abs(p[...,1]-.92)-.10))
v,t=netz(zw_,(-1.2,-.1,-.9),(1.2,3.0,1.1),.052,9000); dazu_tri("zw_leib",v,t,1.3)
v,t=dreh([(.40,2.44),(.60,2.44),(.63,2.52),(.58,2.62),(.46,2.95),(.32,3.35),(.19,3.72),(.08,3.98),(.002,4.05)],28); v[:,0]+=.10*np.clip(v[:,1]-3.0,0,2)**2; v[:,1]+=.15; glatt("zw_muetze",v,t,.9)
N=[dreh([(.60,2.44),(.70,2.44),(.70,2.62),(.60,2.62)],24)]+[lage(quader((.11,.15,.04),.01,tap=.1),ry(a),(math.sin(math.radians(a))*.665,2.74,math.cos(math.radians(a))*.665)) for a in range(0,360,45)]+[lage(quader((.13,.12,.05),.02),None,(0,.92,.62))]; v,t=ver(*N); v[v[:,1]>2]+=(0,.15,0); glatt("zw_krone",v,t,.5)
einfarbig("zw_auge",*ver(*[lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,10,6)),None,(s*.20,2.42,.545),(.12,.12,.07)) for s in(-1,1)]))

# ---------- Eimer, Wasserguss, Brocken, Funken ----------
N=[lage(quader((.23,1.0,.06),.02),rz(0)@ry(a),(math.sin(math.radians(a))*.93,0,math.cos(math.radians(a))*.93)) for a in range(0,360,24)]+[dreh([(.01,-1),(.94,-.98),(.94,-.86),(.01,-.84)],24)]; v,t=ver(*N); k=1+.10*v[:,1:2]; v=v*np.c_[k,np.ones(len(v)),k]; flach("eimer",v,t,.8)
glatt("eimer_eisen",*ver(*[lage(kranz(1.0+.10*y-.02,1.07+.10*y,.09,.02,30),rx(90),(0,y,0)) for y in(-.72,.0,.72)],schlauch([(math.sin(a)*1.12,.70+math.cos(a)*1.05,0) for a in np.linspace(-1.5,1.5,14)],.05,8)),1.)
v,t,uv=gitter(lambda U,W:np.stack([(U*2-1)*(.55+.5*W+.06*np.sin(W*22+U*9)),-1.9*W**1.7+.10*np.sin(U*8+W*5),1.55*W**.75+.16*np.cos((U*2-1)*1.6)+.05*np.sin(U*21+W*8)],-1),26,30); v=np.r_[v,v-[0,.02,.09]]; t=np.r_[t,t[:,::-1]+len(v)//2]; dazu("guss",v,t,np.r_[uv,uv]*[2,1],2)
for i in range(3): huelle("brocken%d"%(i+1),31+i,16,np.array([1,.85,1.]))
v,t=lage(huelle_(np.array([(0,0,1.),(0,0,-1.),(.07,0,.25),(-.07,0,.25),(0,.07,.25),(0,-.07,.25)])),None); einfarbig("funke",v,t)
i=np.arange(130)+.5; ph=np.arccos(1-2*i/130*.86); a=np.pi*(1+5**.5)*i; r=np.random.default_rng(4); N=[]
for p_,a_ in zip(ph,a):
    e=np.array([math.sin(p_)*math.cos(a_),math.cos(p_),math.sin(p_)*math.sin(a_)]); l=r.uniform(.72,1.); f=np.cross(e,[.3,.9,.2]); f/=np.linalg.norm(f); g_=np.cross(e,f); w=.010*r.uniform(.7,1.5); N.append(huelle_(np.array([e*l*.45,e*l]+[e*l*.88+(f*c+g_*s_)*w for c,s_ in((1,0),(-.5,.87),(-.5,-.87))])))
einfarbig("funkenkranz",*ver(*N))
def flamme(U,W): a=U*2*np.pi; r_=np.interp(W,[0,.12,.35,.7,1],[.30,.52,.60,.30,.0])*(1+.22*np.sin(a*3+W*5)*W); return np.stack([r_*np.sin(a)+.16*np.sin(W*5)*W,W*1.7,r_*np.cos(a)+.10*np.cos(W*6)*W],-1)
v,t,uv=gitter(flamme,18,16); einfarbig("flamme",v,putz(v,t))
v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=2

# ---------- Texturen ----------
f=rausch2(512,512,11,34,34,6); f2=rausch2(512,512,12,7,7,4); y,x=np.mgrid[0:512,0:512]/512.; ri=np.abs(rausch2(512,512,13,40,40,4))
b=rampen(np.clip(.46+.17*f+.08*f2+.05*np.sin(y*2*np.pi*7+f*1.4),0,1),[(0,'1c1422'),(.35,'3c2c40'),(.62,'64485c'),(.85,'987084'),(1,'c8a0a4')]); tex("fels_t",mische(b,C('0e0a14'),np.clip(1-ri*13,0,1)*.9))
f=rausch2(256,256,114,18,18,5); ri=np.abs(rausch2(256,256,115,22,22,3)); tex("glut_t",rampen(np.clip(1-ri*3.4+.10*f,0,1),[(0,'2c1414'),(.45,'501c14'),(.62,'d8380c'),(.80,'ff8c1c'),(.93,'ffd860'),(1,'fff8d0')]))
f=rausch2(256,256,14,20,20,5); ri=np.abs(rausch2(256,256,15,26,26,3)); tex("basalt_t",mische(rampen(np.clip(.5+.18*f+.05*rausch2(256,256,16,2,2,2),0,1),[(0,'1a1520'),(.4,'342a3a'),(.7,'544454'),(1,'84707c')]),C('0c0810'),np.clip(1-ri*11,0,1)*.8))
f=rausch2(512,512,17,30,30,6); ri=np.abs(rausch2(512,512,18,46,46,4)); f3=rausch2(512,512,19,4,4,3); b=rampen(np.clip(.52+.16*f+.07*f3,0,1),[(0,'3c3440'),(.35,'6c6470'),(.65,'a09490'),(.88,'d0c4b4'),(1,'f0e6d4')]); b=mische(b,C('241c28'),np.clip(1-ri*16,0,1)*.95); tex("titan_t",mische(b,C('5c8c74'),np.clip(rausch2(512,512,20,24,24,4)*.8-1.0,0,1)*.7))
f=rausch2(256,256,21,60,3,4); f2=rausch2(256,256,22,18,18,4); b=rampen(np.clip(.48+.12*f+.12*f2,0,1),[(0,'20222e'),(.35,'44485c'),(.62,'7c8498'),(.86,'c0c8d4'),(1,'f4f8fc')]); r=np.random.default_rng(23); im=Image.new("L",(512,512),0); d=ImageDraw.Draw(im); [d.line([(q:=r.uniform(0,512),w:=r.uniform(0,512)),(q+r.uniform(-60,60),w+r.uniform(-22,22))],fill=int(r.uniform(90,220)),width=2) for _ in range(60)]; tex("eisen_t",mische(b,C('e8ecf4'),np.array(im.resize((256,256),Image.LANCZOS))/255.*.5))
f=rausch2(256,256,76,22,22,4); y,x=np.mgrid[0:256,0:256]/256.; tex("gold",rampen(np.clip(.50+.13*f+.10*np.sin(x*6.28*2+f*.6),0,1),[(0,'5c2c08'),(.35,'b86c18'),(.6,'f0a840'),(.85,'ffdc8c'),(1,'fff8dc')]))
f=rausch2(256,256,24,3,50,5); tex("holz_t",rampen(np.clip(.5+.20*f+.08*rausch2(256,256,25,30,30,3),0,1),[(0,'2c140c'),(.4,'643418'),(.7,'9c5c2c'),(1,'d8944c')]))
f=rausch2(256,256,26,4,26,4); y,x=np.mgrid[0:256,0:256]/256.; tex("bart_t",rampen(np.clip(.5+.16*f+.22*np.sin((y*6+np.abs((x*3)%1-.5)*1.4)*2*np.pi),0,1),[(0,'70180c'),(.4,'c43c14'),(.7,'f47424'),(1,'ffc05c')]))
f=rausch2(256,256,27,5,30,4); tex("steinbart_t",rampen(np.clip(.5+.16*f+.20*np.sin((y*5+np.abs((x*2)%1-.5)*1.5)*2*np.pi),0,1),[(0,'2c2430'),(.4,'5c505c'),(.7,'948890'),(1,'d4c8c0')]))
f=rausch2(128,128,28,14,14,4); tex("horn_t",rampen(np.clip(.5+.2*f,0,1),[(0,'a8885c'),(.5,'e4cc9c'),(1,'fff4d8')])); tex("rot_t",rampen(np.clip(.5+.2*rausch2(128,128,29,12,12,4),0,1),[(0,'8c1418'),(.5,'d42c28'),(1,'ff7454')]))
y,x=np.mgrid[0:256,0:128]/[[[256]],[[128]]]; f=rausch2(256,128,30,5,40,4); tex("wasser_t",rampen(np.clip(.5+.26*f,0,1),[(0,'1c7cb4'),(.4,'4cc0e4'),(.7,'b0f0fc'),(1,'ffffff')]))
def zellkante(n,k,seed):                                                                       # nahtlose Zellen: Abstand zur Kante
    from scipy.spatial import cKDTree
    r=np.random.default_rng(seed); g_=int(k**.5); P=np.array([((i+r.uniform(.1,.9))/g_,(j+r.uniform(.1,.9))/g_) for i in range(g_) for j in range(g_)]); Q=np.concatenate([P+[a,b] for a in(-1,0,1) for b in(-1,0,1)]); y,x=(np.mgrid[0:n,0:n]+.5)/n; w=np.stack([x,y],-1).reshape(-1,2)+.010*np.stack([rausch2(n,n,seed+1,20,20,3).ravel(),rausch2(n,n,seed+2,20,20,3).ravel()],-1); d,_=cKDTree(Q).query(w,2); return ((d[:,1]-d[:,0])*g_).reshape(n,n)
z=zellkante(512,64,31); f=rausch2(512,512,34,30,30,5); q=np.clip(1-z*1.5+.12*f,0,1); tex("lava",rampen(q,[(0,'a81c08'),(.35,'e8400c'),(.6,'ff8018'),(.82,'ffc438'),(1,'fff6b8')]))
f=rausch2(256,128,35,5,46,5); f2=rausch2(256,128,36,2.5,20,3); y,x=(np.mgrid[0:256,0:128]+.5)/[[[256]],[[128]]]; tex("lavafall",rampen(np.clip(.55+.20*f+.08*f2-.55*np.abs(x*2-1)**4,0,1),[(0,'b02408'),(.35,'f0500c'),(.6,'ff9420'),(.82,'ffd450'),(1,'fffbd0')])); T["lavafall"]=(T["lavafall"][0],np.clip((1-np.abs(x*2-1)-.05-.04*f2)*9,0,1))
def zeichne_rune(d,i,cx,cy,g,f,w,R=0.):
    c_,s_=math.cos(R),math.sin(R)
    for x0,y0,x1,y1 in RUNE[i%8]: P_=[(cx+g*(a*c_-b_*s_),cy+g*(a*s_+b_*c_)) for a,b_ in((x0,y0),(x1,y1))]; d.line(P_,fill=f,width=max(int(w),1)); [d.ellipse([a-w/2,b_-w/2,a+w/2,b_+w/2],fill=f) for a,b_ in P_]
def bodenplatte():
    n=1024; k=2; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(X,-Y); f=rausch2(n,n,40,40,40,6); f2=rausch2(n,n,41,3,3,2); ri=np.abs(rausch2(n,n,42,60,60,4))
    ringe=[.0,.155,.33,.52,.72,.90,1.02]; anz=[1,10,18,24,32,40]; fu=np.zeros((n,n)); h=np.zeros((n,n)); r=np.random.default_rng(43)
    for a,b_,m in zip(ringe,ringe[1:],anz): j=np.floor((W_/(2*np.pi)+.5)*m).astype(int)%m; q=(R_>=a)&(R_<b_); u=((W_/(2*np.pi)+.5)*m)%1; ka=np.minimum(np.minimum(R_-a,b_-R_)*n/2,np.minimum(u,1-u)/m*2*np.pi*R_*n/2 if m>1 else 99); fu=np.where(q,ka,fu); h=np.where(q,r.uniform(-.10,.10,m)[j],h)
    b=rampen(np.clip(.50+h+.11*f+.05*f2,0,1),[(0,'2c2430'),(.35,'54485a'),(.65,'84748a'),(1,'c0acb4')]); b=mische(b,C('140e18'),np.clip((4-fu)/3,0,1)*.9); b=mische(b,C('140e18'),np.clip(1-ri*22,0,1)*.7)
    im=Image.new("L",(n,n),0); d=ImageDraw.Draw(im); g_=Image.new("L",(n,n),0); e=ImageDraw.Draw(g_); c=n/2
    for q,w in((.155,5),(.52,6),(.72,6),(.90,8)): e.ellipse([c-c*q,c-c*q,c+c*q,c+c*q],outline=255,width=w)
    for i in range(24): a=(i+.5)/24*2*math.pi; zeichne_rune(d,i,c+c*.62*math.sin(a),c-c*.62*math.cos(a),c*.045,255,8,a)
    for i in range(40): a=i/40*2*math.pi; P_=[(c+c*q_*math.sin(a+s_),c-c*q_*math.cos(a+s_)) for q_,s_ in((.80,-.07),(.86,0),(.80,.07),(.76,0),(.80,-.07))]; e.line(P_,fill=255,width=4)
    for i in range(8): a=i/8*2*math.pi; e.line([(c+c*.155*math.sin(a),c-c*.155*math.cos(a)),(c+c*.52*math.sin(a),c-c*.52*math.cos(a))],fill=255,width=5)
    b=mische(b,C('100a14'),np.array(im)/255.); return mische(b,C('d89438'),np.array(g_)/255.*(.75+.2*f.clip(-1,1)))
tex("boden_t",bodenplatte())
hb,hh=1024,512; Y,X=(np.mgrid[0:hh,0:hb]+.5)/[[[hh]],[[hb]]]; ho=np.clip((1-Y*2)*1.1,0,1); f=rausch2(hh,hb,91,60,18,6); q=np.clip(.5+.28*f,0,1); r=np.random.default_rng(92)
b=rampen(ho,[(0,'e85c1c'),(.05,'a03038'),(.16,'5c2050'),(.4,'281848'),(1,'0c0c2c')]); s=np.zeros((hh,hb)); i=r.integers(0,hb,900),(hh/2*r.uniform(0,1,900)**1.0).astype(int); s[i[1],i[0]]=r.uniform(.3,1,900); s=np.clip(s+G(s,.8)*2.4,0,1)
b=mische(b,C('fff0d8'),s*np.clip(ho*5-.5,0,1)); T["himmel_t"]=(mische(b,rampen(q,[(0,'180c20'),(.5,'401c38'),(.8,'8c3434'),(1,'f07c38')]),np.clip(f*.9-.1,0,1)*np.clip(1.25-ho*1.7,0,1)*np.clip(ho*14,0,1)*.95),None)
T["himmel_t"]=(mische(T["himmel_t"][0],rampen(np.clip((Y-.5)*2,0,1),[(0,'e85c1c'),(.10,'b03c2c'),(.28,'5a1e3a'),(.6,'2a1230'),(1,'180a20')]),(Y>.5)*1.),None)   # unter dem Horizont dunkel
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(Y,X); ALT=.03
alpha("schein",np.clip(1-R_,0,1)**2.2); alpha("funkel",np.clip(np.clip(ALT/(np.abs(X)+.02)*(1-np.abs(Y))**3+ALT/(np.abs(Y)+.02)*(1-np.abs(X))**3,0,1)*np.clip(1.05-R_,0,1)*np.clip((.98-R_)*2.5,0,1)+np.clip(1-R_*3,0,1),0,1))
r=np.random.default_rng(8); s=np.zeros((n,n))
for i in range(60): a=r.uniform(-np.pi,np.pi); s+=np.exp(-(np.angle(np.exp(1j*(W_-a)))/r.uniform(.006,.03))**2)*np.clip(1-R_/r.uniform(.6,1),0,1)*r.uniform(.4,1)
alpha("strahlen",s*np.clip(R_*4,0,1)+np.clip(1-R_*3,0,1)); alpha("ring",np.clip(np.exp(-((R_-.88)/.035)**2)+.25*np.exp(-((R_-.66)/.03)**2),0,1)*(R_<.985))
f=rausch2(n,n,33,30,26,6); alpha("dunst",np.clip((.55+.28*f)*np.clip(1.05-R_*1.05,0,1)**.8,0,1)*np.clip((1-R_)*5,0,1)); f=rausch2(n,n,34,22,22,6); alpha("gischt",np.clip((.98+.24*f-R_*1.35)*2.4,0,1)*np.clip((1-R_)*6,0,1))
# Feuer: sechs Einzelbilder, wie von Hand gemalt
def feuerbild(q):
    h,w=320,256; y,x=(np.mgrid[0:h,0:w]+.5)/np.array([h,w])[:,None,None]; y=1-y; x=x*2-1; ph=q/6*2*np.pi; L_=np.zeros((h,w))
    r=np.random.default_rng(7)
    for i in range(15):                                                                              # Zungen, die nach oben wandern und sich abschnüren
        u=((i/15*3.0+q/6)%1.0); s=i%3; sx=(s-1)*.42+.10*np.sin(i*2.4); hoch=[.62,1.,.70][s]; cy=.10+u*.80*hoch; cx=sx*(1-.35*u)+.16*np.sin(u*6+i*1.7+ph); ra=(.46-.10*abs(s-1))*(1-u)**.75+.02
        L_=np.maximum(L_,1-np.hypot((x-cx)/1.05,(y-cy)*(1.15-.35*(y>cy))*1.25)/ra)
    b=np.zeros((h,w))
    for s_,(sx,ho,br) in enumerate([(-.50,.62,.26),(-.16,.84,.30),(.20,.97,.32),(.54,.70,.25)]):       # Grundzungen mit Spitze
        m=sx*.9+(.20*np.sin(y*7-ph+s_*1.9)+.06*np.sin(y*15-2*ph+s_))*y; H=ho*(1+.09*np.sin(ph+s_*2.1)); t=np.clip(y/H,0,1); b=np.maximum(b,np.where(y<H,1-np.abs(x-m)/(1.25*br*(1-t)**.62*(.62+1.0*t*(1-t)*1.6)+1e-3),0))
    from scipy.ndimage import distance_transform_edt as ab, gaussian_filter as gl
    form_=np.maximum(b,np.clip(L_-.12,0,1)); fuss=np.sqrt(np.clip(1-(np.clip(.16-y,0,1)/.16)**2,0,1))*.72; m_=(form_>0)&(np.abs(x)<fuss+.02+np.clip(y-.10,0,1)*2.6)&(y>.012); D=ab(np.pad(m_,((0,0),(2,2))))[:,2:-2]
    k=gl(np.minimum(D/92,1),1.2)*(1.42-.95*y)
    f=rampen(k,[(0,'a01c08'),(.05,'a01c08'),(.08,'f03c0a'),(.24,'fa580e'),(.27,'ff8e1e'),(.45,'ffa026'),(.48,'ffcc40'),(.72,'ffdf5c'),(.76,'fff6bc'),(1,'fffce6')]); return f,np.clip(D/1.6-.2,0,1)
for q in range(6): T["feuer%d"%(q+1)]=feuerbild(q)
f=rausch2(n,n,35,30,26,6); a=np.clip((1.0+.34*f-np.hypot(X*1.05,Y*1.25))*2.6,0,1)*np.clip((1-R_)*5,0,1); li=np.clip(.5+.30*f+.5*Y,0,1); T["asche"]=(rampen(li,[(0,'1c1424'),(.45,'44303c'),(.75,'a04c38'),(1,'ffa454')]),a)                       # Aschewolke, von unten angeglüht
f=rausch2(n,n,36,26,26,5); kr=sum(np.exp(-((np.hypot(X-a,Y-b_)-c_)/.03)**2)*.5+(np.hypot(X-a,Y-b_)<c_)*.35 for a,b_,c_ in((-.25,-.2,.17),(.28,.18,.12),(.05,.42,.09),(.35,-.35,.08),(-.4,.25,.07))); T["mond"]=(rampen(np.clip(.74+.10*f-.30*kr,0,1),[(0,'a87c6c'),(.5,'f0c49c'),(1,'fff8e0')]),np.clip((.94-R_)*50,0,1))
Y1,X1=(np.mgrid[0:128,0:64]+.5)/[[[128]],[[64]]]; u=np.abs(X1*2-1); alpha("aura",(np.clip(1-u,0,1)**2.6*.8+np.exp(-(u/.10)**2)*.7)*np.clip(np.minimum(Y1,1-Y1)*9,0,1)); alpha("lichtschacht",np.clip(1-u,0,1)**1.3*np.clip(1-Y1,0,1)**.9*np.clip(Y1*12,0,1)*(.8+.2*rausch2(128,64,48,3,60,3).clip(-1,1)))
def blitz(d,k):
    r=np.random.default_rng(23)
    def zweig(x,y,x2,y2,w,t):
        P_=[(x,y)]
        for i in range(1,12): u=i/11; P_.append((x+(x2-x)*u+r.normal()*13*(u<1),y+(y2-y)*u))
        d.line([(a*k,b*k) for a,b in P_],fill=255,width=max(int(w*k),1),joint="curve")
        if t: [zweig(*P_[j],P_[j][0]+r.uniform(-90,90),min(P_[j][1]+r.uniform(60,150),500),w*.45,t-1) for j in(3,5,7)]
    zweig(120,0,140,508,7,2)
im=Image.new("L",(512,1024),0); blitz(ImageDraw.Draw(im),2); a=np.array(im.resize((256,512),Image.LANCZOS))/255.; alpha("blitz",np.clip(a+G(a,3)*1.2+G(a,10)*.9,0,1))
for i in range(8): im=Image.new("L",(256,256),0); zeichne_rune(ImageDraw.Draw(im),i,128,128,78,255,22); a=np.array(im.resize((128,128),Image.LANCZOS))/255.; alpha("rune%d"%(i+1),np.clip(a+G(a,4)*1.0+G(a,9)*.5,0,1))
def siegel(d,k):
    c=256*k
    for r_,w in((.98,.012),(.94,.006),(.70,.012),(.40,.010)): d.ellipse([c-r_*c,c-r_*c,c+r_*c,c+r_*c],outline=255,width=int(w*c))
    for i in range(16): a=(i+.5)/16*2*math.pi; zeichne_rune(d,i,c+c*.82*math.sin(a),c-c*.82*math.cos(a),c*.075,255,.022*c,a)
    for q in(0,1): P_=[(c+c*.695*math.sin(i/4*2*math.pi+q*math.pi/4),c-c*.695*math.cos(i/4*2*math.pi+q*math.pi/4)) for i in range(5)]; d.line(P_,fill=255,width=int(.014*c))
    zeichne_rune(d,0,c,c,c*.24,255,.05*c)
im=Image.new("L",(1024,1024),0); siegel(ImageDraw.Draw(im),2); a=np.array(im.resize((512,512),Image.LANCZOS))/255.; alpha("siegel",np.maximum(a,G(a,2)*1.4))

if __name__=="__main__":
    schreiben(tuple(k for k in M if k in("himmel","scheibe","guss","berg","kruste")))
    if len(sys.argv)>1:
        B_=[]
        for k,(rgb_,al) in T.items():
            h,w=rgb_.shape[:2]; a=np.ones((h,w)) if al is None else al; im=Image.fromarray(np.clip(rgb_*a[...,None],0,255).astype('uint8')); im.thumbnail((180,240)); q=Image.new("RGB",(186,262),(40,40,48)); q.paste(im,(3,16)); ImageDraw.Draw(q).text((3,2),k,fill=(255,255,255)); B_.append(q)
        S=Image.new("RGB",(186*11,262*((len(B_)+10)//11))); [S.paste(b,(i%11*186,i//11*262)) for i,b in enumerate(B_)]; S.save(sys.argv[1])
