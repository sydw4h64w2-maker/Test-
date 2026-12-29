"""Erzeugt alle Modelle und Texturen von „Jokerspiel“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
from grund import *
import math
def alpha(name,a): T[name]=(np.ones(a.shape+(3,))*255,np.clip(a,0,1))
def rausch2(h,w,seed,sx,sy,okt=5):
    r=np.random.default_rng(seed); o=0; g=1
    for k in range(okt): a=G(r.normal(size=(h,w)),(sy/2**k,sx/2**k),mode='wrap'); o=o+g*a/a.std(); g*=.55
    return o/o.std()
def flach(name,v,t,k=16.):                                                                 # harte Kanten, Textur von der Seite aufgelegt
    p=v[t].reshape(-1,3); n=np.cross(p[1::3]-p[0::3],p[2::3]-p[0::3]); a=np.abs(n).argmax(1).repeat(3); uv=np.where((a==0)[:,None],p[:,[2,1]],np.where((a==1)[:,None],p[:,[0,2]],p[:,[0,1]]))/k*[1,-1]; dazu(name,p,np.arange(len(p)).reshape(-1,3),uv,1)
def glatt(name,v,t,k=4.): dazu(name,v,t,plan_uv(v,k,k))
def einfarbig(name,v,t): dazu(name,v,t,plan_uv(v,9,9),3)

# ---------- Kartensymbole als Abstandsfunktion (innen negativ), Höhe etwa -1..1 ----------
def herz(x,y): a=np.abs(x); c=np.hypot(a-.45,y-.36)-.47; d=np.maximum((a*1.13-(y+.95)*.83)/1.40,y-.42); return np.minimum(c,np.maximum(d,a-.92))
def stiel(x,y): return np.maximum(np.maximum(np.abs(x)-(.07+.75*np.clip(-.30-y,0,1)**2),y+.25),-.95-y)
def pik(x,y): return np.minimum(herz(x*1.02,-(y-.12)*1.06),stiel(x,y))
def kreuz(x,y): a=np.abs(x); return np.minimum.reduce([np.hypot(x,y-.45)-.42,np.hypot(a-.45,y+.12)-.42,np.hypot(x,y-.05)-.25,stiel(x,y)])
def karo(x,y): return (np.abs(x)/.70+np.abs(y)/.98-1)*.56
SYM={"pik":pik,"herz":herz,"karo":karo,"kreuz":kreuz}
def guss(f,h,r):
    def F(p): d=f(p[...,0],p[...,1])+r; w=np.abs(p[...,2])-h+r; return np.minimum(np.maximum(d,w),0)+np.hypot(np.maximum(d,0),np.maximum(w,0))-r
    return F
for k_,f_ in SYM.items():
    if k_!="karo": v,t=netz(guss(f_,.22,.10),(-1.05,-1.1,-.3),(1.05,1.1,.3),.040,5200); dazu("s_"+k_,v,t,np.stack([v[:,0]*.4+.5,.5-v[:,1]*.42],-1))
def edelstein(n,oben,unten,r):                                                                 # geschliffener Karostein, Spitze unten und oben
    N=[]; w=np.arange(n)/n*2*np.pi; p=np.r_[np.c_[r*np.sin(w),0*w+.10,r*np.cos(w)],np.c_[r*np.sin(w+np.pi/n),0*w-.10,r*np.cos(w+np.pi/n)],np.c_[r*.55*np.sin(w+np.pi/n),0*w+oben*.55,r*.55*np.cos(w+np.pi/n)],[[0,oben,0],[0,-unten,0]]]; return huelle_(p)
v,t=edelstein(7,1.,1.,.62); hart("s_karo",v,t)
g=np.random.default_rng(4); N=[]                                                                # Kristallgruppe, die aus dem Boden schießt
for i in range(7): a=i/6*6.283; k=1. if i==0 else g.uniform(.45,.72); w=0 if i==0 else g.uniform(18,34); q=edelstein(6,1.6,.3,.30); N.append(lage(q,ry(np.degrees(a))@rx(w),(0,.25*k,0),k))
v,t=ver(*N); q=v[t].reshape(-1,3); r_=np.random.default_rng(5).uniform(.08,.92,len(t)).repeat(3); dazu("kristall",q,np.arange(len(q)).reshape(-1,3),np.stack([r_,np.clip(1-(q[:,1]+.3)/2.2,.02,.98)],-1),1)
# Pikschwert: Klinge nach unten, ein goldgefasstes Pik als Griffstück
p=[]
for x_,y_ in((.30,1.30),(.40,.70),(.33,-.9),(0,-2.2)): p+=[(x_,y_,0),(-x_,y_,0)]
p+=[(0,1.30,.12),(0,1.30,-.12),(0,.5,.15),(0,.5,-.15),(0,-1.2,.10),(0,-1.2,-.10)]; v,t=huelle_(np.array(p,float)); q=v[t].reshape(-1,3); r_=np.random.default_rng(6).uniform(.15,.85,len(t)).repeat(3); dazu("pikklinge",q,np.arange(len(q)).reshape(-1,3),np.stack([r_+q[:,0]*.3,.5-q[:,1]*.2],-1),1)
v,t=netz(guss(pik,.13,.06),(-1.05,-1.1,-.25),(1.05,1.1,.25),.05,3200); dazu("pikgriff",*[v*[.62,.62,1]+[0,2.55,0],t],np.stack([v[:,0]*.4+.5,.5-v[:,1]*.42],-1))
N=[quader((.62,.09,.12),.04,(0,1.34,0)),lage(dreh([(.02,3.45),(.10,3.38),(.12,3.28),(.06,3.18)],12)),stab((0,1.3,0),(0,2.2,0),.07,.07,.02)]+[lage(dreh([(.01,-.12),(.12,0),(.01,.12)],8),None,(s_*.66,1.34,0)) for s_ in(-1,1)]+[stab((0,1.1,z),(0,-.6,z),.03,.02,.005,.3) for z in(-.14,.14)]; glatt("pikgold",*ver(*N),1.)

# ---------- Spielkarte: Breite 1, Höhe 1.4, Bild bei -Z ----------
def kartenform(uvart,dick=.010,n=6,seiten=(-1,1),kante=True):
    r=.075; P=[]
    for cx,cy,a0 in((.5-r,.7-r,0),(-.5+r,.7-r,90),(-.5+r,-.7+r,180),(.5-r,-.7+r,270)):
        for i in range(n+1): a=math.radians(a0+90*i/n); P.append((cx+r*math.cos(a),cy+r*math.sin(a)))
    P=np.array(P); k=len(P); V_=[];T_=[];U_=[];o=0
    for z in seiten:
        v=np.c_[np.r_[P,[[0,0]]],np.full(k+1,z*dick/2)]; i=np.arange(k); j=(i+1)%k; t=np.c_[i,j,np.full(k,k)]; f=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,2]*z; t=np.where((f>0)[:,None],t,t[:,::-1])
        u=np.clip((.5-v[:,0]*1) if z<0 else (.5+v[:,0]),0,1); w=np.clip(.5-v[:,1]/1.4,0,1); uv=np.c_[u,w]
        if uvart=="doppel": uv[:,0]=uv[:,0]*.496+(.001 if z<0 else .503)
        V_.append(v);T_.append(t+o);U_.append(uv); o+=k+1
    if not kante: return np.concatenate(V_),np.concatenate(T_),np.concatenate(U_)
    i=np.arange(k); j=(i+1)%k; v=np.r_[np.c_[P,np.full(k,-dick/2)],np.c_[P,np.full(k,dick/2)]]; t=np.r_[np.c_[i,j,j+k],np.c_[i,j+k,i+k]]; c=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]); m=v[t].mean(1)*[1,1,0]; t=np.where(((c*m).sum(1)>0)[:,None],t,t[:,::-1]); V_.append(v); T_.append(t+o); U_.append(np.full((2*k,2),.004))
    return np.concatenate(V_),np.concatenate(T_),np.concatenate(U_)
v,t,uv=kartenform('doppel'); dazu("spielkarte",v,t,uv,1)
v,t,uv=kartenform('voll',.014,8,(-1,)); dazu("grosskarte",v,t,uv,1); v,t,uv=kartenform('voll',.014,8,(1,),False); dazu("grossrueck",np.r_[v,[[0,0,-.005],[.1,0,-.005],[0,.1,-.005]]],np.r_[t,[[len(v),len(v)+1,len(v)+2]]],np.r_[uv,np.zeros((3,2))+.5],1)

# ---------- Zauberstab (Länge 3.4, Spitze +Y) und Zylinder ----------
v,t=dreh([(.055,-.95),(.075,-.90),(.075,1.95),(.055,2.0)],16); glatt("stab",v,t,1.)
N=[dreh([(.02,-1.12),(.10,-1.08),(.115,-.98),(.09,-.90),(.09,-.55),(.105,-.50),(.09,-.45)],16),dreh([(.09,1.70),(.105,1.75),(.09,1.80),(.09,2.02),(.13,2.06),(.12,2.12),(.05,2.14)],16)]
for i in range(4): a=i*90; N.append(lage(schlauch([(.10,2.08,0),(.20,2.20,0),(.19,2.36,0),(.08,2.46,0)],[.03,.03,.025,.012],6),ry(a)))
glatt("stabgold",*ver(*N),1.); v,t=edelstein(8,1.,1.,.75); v=v*[.13,.17,.13]+[0,2.30,0]; einfarbig("stabjuwel",v,t)
def oval(w): return 1+.06*np.cos(2*w)
prof=[(.60,.02),(1.02,.07),(1.08,.13),(1.05,.17),(.98,.13),(.66,.10),(.62,.20),(.60,.60),(.64,1.05),(.70,1.36),(.69,1.42),(.63,1.44),(.02,1.43)]; v,t=dreh(prof,40,tiefe=oval); glatt("zylinder",v,t,1.2)
v,t=dreh([(.625,.20),(.65,.22),(.635,.46),(.61,.48)],40,tiefe=oval); glatt("hutband",v,t,1.)
v,t=dreh([(.02,.12),(.585,.12),(.60,.03)],32,tiefe=oval); einfarbig("hutloch",v,t)

# ---------- Der Joker: Kopf Blick nach +Z, etwa 2 hoch ----------
def mundlinie(x): return -.47+.62*x*x
def kopf(p):
    q=spiegel(p); k=sm(ell(q,(0,.25,-.05),(.74,.86,.70)),kegel(q,(0,-.35,.18),(0,-.98,.50),.36,.10),.22)
    k=sm(k,ell(q,(.40,-.06,.42),(.24,.20,.22)),.14); k=sm(k,sm(kegel(q,(0,.28,.60),(0,.10,.88),.085,.085),kegel(q,(0,.10,.88),(0,-.08,.95),.085,.04),.05),.10); k=sm(k,ell(q,(.09,.03,.72),(.07,.06,.09)),.08)
    k=sm(k,kegel(q,(.13,.52,.62),(.56,.70,.34),.085,.05),.08); k=np.maximum(k,-ell(q,(.31,.33,.72),(.20,.115,.30)))
    y=p[...,1]-mundlinie(p[...,0]); b=.17*np.sqrt(np.clip(1-(p[...,0]/.56)**2,0,1)); mund=np.maximum(np.maximum(np.abs(y)-b,.18-p[...,2]),np.abs(p[...,0])-.55); return np.maximum(k,-mund)
fuv=lambda v:np.clip(np.stack([v[:,0]/2+.5,.5-v[:,1]/2.4],-1),0,1)
v,t=netz(lambda p:np.maximum(kopf(p),-(p[...,1]-mundlinie(p[...,0]))),(-.95,-1.2,-.85),(.95,1.25,1.25),.040,12000); dazu("j_gesicht",v,t,fuv(v))
v,t=netz(lambda p:np.maximum(kopf(p),(p[...,1]-mundlinie(p[...,0]))),(-.95,-1.2,-.85),(.95,1.25,1.25),.040,6000); dazu("j_kiefer",v,t,fuv(v))
def zaehne(s):
    N=[]
    for i in range(10):
        x=(-.43+.86*i/9)*(1 if s>0 else .56); b=.17*math.sqrt(max(1-(x/.56)**2,0)); y=mundlinie(x)+s*(b+.035); zz=np.linspace(.1,1.2,400); d=kopf(np.stack([0*zz+x,0*zz+y,zz],-1)); z=(zz[d<0].max() if (d<0).any() else .5)-.085; l=.072+.03*(i in(2,7)); N.append(quader((.041,l,.035),.018,(x,y-s*l*.75,z),ry(math.degrees(math.atan(x*1.3)))@rz(math.degrees(math.atan(1.24*x))*.7),1. if s<0 else 1.))
    return ver(*N)
glatt("j_zahn_o",*zaehne(1),1.); glatt("j_zahn_u",*zaehne(-1),1.)
v,t,_=gitter(kugel,18,12); einfarbig("j_schlund",v*[.50,.36,.30]+[0,-.40,.18],putz(v,t))
N=[lage((v,putz(v,t)),rz(s*12),(s*.31,.33,.50),(.17,.095,.12)) for s in(-1,1)]; einfarbig("j_augen",*ver(*N)); N=[lage((v,putz(v,t)),None,(s*.29,.33,.60),(.030,.085,.05)) for s in(-1,1)]; einfarbig("j_pupille",*ver(*N))
from scipy.interpolate import CubicSpline as CS
def horn(P,r0,n=26,seg=18):
    P=np.array(P,float); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; w=np.linspace(0,1,n); K=CS(d/d[-1],P)(w); return schlauch(K,r0*(1-w)**.72*(1+.05*np.sin(w*40))+.035,seg)
kap=lambda s: netz(lambda p:np.maximum(np.maximum(ell(p,(0,.62,-.10),(.86,.62,.80)),-(p[...,1]-.60-.10*np.cos(p[...,0]*9))),(-1 if s>0 else 1)*p[...,0]-.004),(-1,.4,-1),(1,1.4,.9),.05,3000)
glatt("j_hut_r",*ver(kap(1),horn([(.35,.90,-.05),(1.05,1.35,.0),(1.62,.95,.10),(1.70,.25,.18)],.50)),1.5); glatt("j_hut_s",*ver(kap(-1),horn([(-.35,.90,-.05),(-1.05,1.35,.0),(-1.62,.95,.10),(-1.70,.25,.18)],.50)),1.5)
glatt("j_hut_m",*horn([(0,.95,-.10),(.05,1.75,-.25),(.35,2.25,-.10),(.72,2.05,.22)],.52),1.5)
def schelle(c,r): 
    v,t,_=gitter(kugel,20,14); return ver((v*r+np.array(c),putz(v,t)),lage(kranz(.96*r,1.10*r,.05*r,.02*r,24),rx(90),c))
N=[schelle((1.70,.12,.19),.17),schelle((-1.70,.12,.19),.17),schelle((.80,1.95,.30),.17)]+[schelle((.88*math.sin(a),.60+.10*math.cos(.88*math.sin(a)*9)-.02,-.10+.80*math.cos(a)),.055) for a in np.linspace(-1.5,1.5,13)]; glatt("j_schellen",*ver(*N),1.)
def blatt(a,l,b,hoch):
    n=8; w=np.linspace(0,1,n); br=b*np.sin(np.pi*np.clip(w*.72+.28,0,1))**.8; r=.30+l*w; y=-1.02-hoch*w+.16*np.sin(w*np.pi); c=np.c_[r*math.sin(a),y,r*math.cos(a)]; s=np.array([math.cos(a),0,-math.sin(a)]); o=np.array([0,.035,0]); v=np.concatenate([c-s*br[:,None],c+o+[0,.03,0],c+s*br[:,None],c-o]); ix=np.arange(4*n).reshape(4,n); q=np.stack([ix[:,:-1],np.roll(ix,-1,0)[:,:-1],np.roll(ix,-1,0)[:,1:],ix[:,1:]],-1).reshape(-1,4); t=np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]; return v,aussen(v,t)
for k_,o_ in(("r",0),("s",1)): glatt("j_kragen_"+k_,*ver(*[blatt((i*2+o_)/14*2*math.pi,1.0,.26,.30) for i in range(7)]),1.5)
glatt("j_kragen_g",*ver(*[schelle((1.32*math.sin(i/14*2*math.pi),-1.36,1.32*math.cos(i/14*2*math.pi)),.075) for i in range(14)]),1.)

# ---------- Handschuhe: Handfläche nach +X (rechts gespiegelt), Finger +Y, Daumen +Z ----------
def hand(p):
    k=kasten(p,(0,0,0),(.17,.46,.44),.16); L=[(-.33,.58,.105),(-.11,.76,.115),(.11,.80,.115),(.33,.66,.110)]
    for z,l,r in L: k=sm(k,sm(kegel(p,(0,.36,z),(.02,.40+l*.55,z*1.12),r+.012,r),kegel(p,(.02,.40+l*.55,z*1.12),(.09,.40+l,z*1.20),r,r*.92),.03),.05)
    k=sm(k,sm(kegel(p,(.02,-.22,.34),(.08,.08,.62),.15,.125),kegel(p,(.08,.08,.62),(.13,.34,.74),.125,.105),.04),.07); k=sm(k,ell(p,(.10,-.12,.22),(.14,.28,.20)),.08)
    for z in(-.22,0,.22): k=np.maximum(k,-(kegel(p,(-.185,-.18,z*.8),(-.185,.26,z),.018,.018)))
    return sm(k,kegel(p,(0,-.40,0),(0,-.72,0),.30,.27),.10)
v,t=netz(hand,(-.45,-.95,-.75),(.5,1.45,1.05),.040,9000)
glatt("hand_l",v,t,2.); glatt("hand_r",v*[-1,1,1],t[:,::-1],2.)
N=[dreh([(.30,-.62),(.40,-.66),(.46,-.80),(.44,-1.10),(.50,-1.45),(.60,-1.85),(.58,-1.90),(.02,-1.90)],28)]; glatt("aermel",*ver(*N),1.5); N=[dreh([(.42,-.62),(.47,-.66),(.49,-.74),(.45,-.80)],28)]+[schelle((-.47,-.95-.28*i,0),.06) for i in range(3)]; glatt("aermelgold",*ver(*N),1.)

# ---------- Saal: ein Zwölftel der Logen, gebogen um die Mitte (Radius 124, Öffnung zur Mitte) ----------
R0=124.; HB=R0*math.pi/12
def bieg(n): v,t=n; v=v.copy(); a=v[:,0]/R0; r=R0-v[:,2]; return np.stack([r*np.sin(a),v[:,1],-r*np.cos(a)],-1),t
GO,RO,DU,LI=[],[],[],[]
def kugelchen(c,r): return lage(huelle_(np.array([(1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1)],float)*r),None,c)
def ringstueck(cx,cy,ri,ro,z0,z1,a0,a1,n):                                                       # Bogenleiste
    w=np.linspace(a0,a1,n+1); N=[]
    for i in range(n):
        p=np.array([(cx+r*math.cos(w[j]),cy+r*math.sin(w[j]),z) for r in(ri,ro) for j in(i,i+1) for z in(z0,z1)]); N.append(huelle_(p))
    return ver(*N)
def tuch(F,nu,nv,dick=.5):                                                                      # Stoff mit Falten, von vorne sichtbar
    v,t,uv=gitter(F,nu,nv); n=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,2].sum(); return v,(t if n>0 else t[:,::-1])
ST=[(0,26),(26,49),(49,70)]
for s_ in(0,1):
    cx=-HB/2+s_*HB
    x0=cx-HB/2
    GO.append(lage(dreh([(2.6,0),(2.6,2),(1.9,3),(1.6,4),(1.5,20),(2.0,21),(2.4,22.5),(1.7,24),(1.5,27),(1.4,43),(1.9,44.5),(2.3,46),(1.6,48),(1.4,51),(1.3,64),(2.2,67),(2.8,69.5),(2.8,71)],14),None,(x0,0,1.5)))
    for k,(y0,y1) in enumerate(ST):
        br=HB/2-2.0; yk=y1-3.5-br*.42                                                          # Bogen
        w=np.linspace(0,math.pi,13)
        for i in range(12):
            p=[(cx+r*math.cos(w[j]),yk+r*.42*math.sin(w[j]),z) for r in(br-.7,br+.35) for j in(i,i+1) for z in(-.6,1.0)]; GO.append(huelle_(np.array(p)))
            LI.append(kugelchen((cx+(br-1.15)*math.cos((w[i]+w[i+1])/2),yk+(br-1.15)*.42*math.sin((w[i]+w[i+1])/2),.9),.34))
        GO.append(quader((HB/2,.55,1.5),.2,(cx,y1-.4,1.0))); GO.append(quader((HB/2,.30,2.0),.1,(cx,y1+.4,1.2)))
        if k<2:                                                                                # Brüstung des nächsten Rangs
            GO.append(quader((HB/2,.35,1.2),.12,(cx,y1+6.2,3.6))); GO.append(quader((HB/2,.35,1.2),.12,(cx,y1+1.2,3.4)))
            RO.append(quader((HB/2,2.3,.5),.1,(cx,y1+3.7,3.2)))
            for i in range(5): xx=cx-HB/2+(i+.5)*HB/5; GO.append(lage(kranz(1.15,1.55,.25,.08,18),None,(xx,y1+3.7,3.9))); GO.append(lage(edelstein(6,1.2,1.2,.6),None,(xx,y1+3.7,3.8))); GO.append(quader((.22,2.2,.35),.08,(xx+HB/10,y1+3.7,3.8)))
            for i in range(9): LI.append(kugelchen((cx-HB/2+(i+.5)*HB/9,y1+.4,4.3),.36))
        ho=y1-3.4-(y0+(7 if k else 0))
        for s in(-1,1):                                                                        # gerafftes Seitentuch
            def F(U,W,s=s,y1=y1,ho=ho,br=br,cx=cx): b=(.42-.30*np.exp(-((W-.58)/.22)**2)-.05*W)*br; x=cx+s*(br-U*b*1.25); return np.stack([x,y1-3.4-W*ho,-.9+.55*np.sin(U*19+W*2)+.2*W],-1)
            RO.append(tuch(F,14,8))
        for i in range(3):                                                                     # Querbehang
            xm=cx+(i-1)*br*.62
            def F(U,W,xm=xm,y1=y1,br=br): x=xm+(U-.5)*br*.72; d=1-(2*U-1)**2; return np.stack([x,y1-1.6-W*(1.6+3.8*d),-.2+.9*np.sin(W*np.pi)*d+.25*np.sin(W*16)*d],-1)
            RO.append(tuch(F,8,8))
    DU.append(quader((HB/2+.4,36,.5),.1,(cx,35,-7))); DU.append(quader((HB/2+.4,.4,4),.1,(cx,26,-3.5))); DU.append(quader((HB/2+.4,.4,4),.1,(cx,49,-3.5)))
GO.append(quader((HB,1.2,2.6),.3,(0,72,1.6))); GO.append(quader((HB,.6,3.4),.2,(0,74,2.0)))
flach("rang_gold",*bieg(ver(*GO)),9.); v,t=bieg(ver(*RO)); dazu("rang_rot",v,t,np.stack([np.arctan2(v[:,0],-v[:,2])*R0/6,-v[:,1]/14],-1)); flach("rang_dunkel",*bieg(ver(*DU)),18.); einfarbig("rang_licht",*bieg(ver(*LI)))
def kup(U,W): a=U*2*np.pi; r=126*np.cos(W*np.pi/2*.985); return np.stack([r*np.cos(a),74+46*np.sin(W*np.pi/2),r*np.sin(a)],-1)
v,t,uv=gitter(kup,72,14); t=putz(v,t); a=np.arctan2(v[:,2],v[:,0]); r=np.hypot(v[:,0],v[:,2])/126; dazu("kuppel",v,t[:,::-1] if (np.cross(v[t[0,1]]-v[t[0,0]],v[t[0,2]]-v[t[0,0]])@(v[t[0]].mean(0)*[1,0,1]+[0,20,0]))>0 else t,np.stack([.5+.495*r*np.cos(a),.5+.495*r*np.sin(a)],-1),2)
def disc(R,n=64,m=10):
    def F(U,W): a=U*2*np.pi; r=R*W+1e-3; return np.stack([r*np.cos(a),0*r,r*np.sin(a)],-1)
    v,t,_=gitter(F,n,m); t=putz(v,t); f=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,1].sum(); return v,(t if f>0 else t[:,::-1])
def dicke(v,t,uv,p): return np.r_[v,np.array(p,float)],np.r_[t,[[len(v),len(v)+1,len(v)+2]]],np.r_[uv,np.zeros((3,2))+.01]            # winziges Dreieck unter der Fläche: ohne Dicke hätte das Modell Höhe 0
v,t=disc(130,72,14); dazu("parkett",*dicke(v,t,v[:,[0,2]]/24,[(0,-.5,0),(1,-.5,0),(0,-.5,1)]),1)
# Kronleuchter
N=[dreh([(.02,3.2),(.25,3.0),(.18,2.2),(.55,1.7),(.30,1.2),(.75,.5),(.95,.1),(.60,-.4),(.25,-.8),(.35,-1.1),(.02,-1.4)],20)]; K=[]; L=[]
for k,(n,r,y) in enumerate(((12,4.4,0),(8,2.7,1.5))):
    N.append(lage(kranz(r-.10,r+.10,.10,.04,48),rx(90),(0,y,0)))
    for i in range(n):
        R=ry(360*i/n); N.append(lage(schlauch([(.5,y+.2,0),(r*.45,y-.55,0),(r*.85,y-.35,0),(r,y+.15,0),(r,y+.5,0)],.07,6),R)); N.append(lage(dreh([(.26,.48),(.30,.55),(.12,.60),(.10,.95)],8),R,R@np.array([r,y,0]))); L.append(lage(edelstein(6,1.4,.6,.6),None,R@np.array([r,y+1.25,0]),.24))
        for j in range(4): K.append(lage(edelstein(5,.8,1.5,.55),None,R@np.array([r*(1-.0*j),y-.55-.42*j,0]),.17-.02*j))
        for j in range(5): q=(j+1)/6; K.append(lage(edelstein(5,.9,1.1,.6),None,ry(360*(i+q)/n)@np.array([r,y-.1-.75*math.sin(q*math.pi),0]),.11))
glatt("luester",*ver(*N),2.); hart("luesterglas",*ver(*K)); einfarbig("luesterlicht",*ver(*L))
# Vorhang: Breite 1 (x 0..1), Höhe 1 (y 0..1), Falten in Z
def vor(U,W): f=np.sin(U*2*np.pi*11)+.35*np.sin(U*2*np.pi*23+1+W*2); return np.stack([U+.004*np.sin(W*7)*np.sin(U*40),W+.012*np.abs(np.sin(U*np.pi*11))*(W<.02),.030*f*(1-.35*W)],-1)
v,t,uv=gitter(vor,220,7); t=t[:,::-1] if np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,2].sum()<0 else t; n=len(v); v2=v-[0,0,.004]; f_=np.clip(.52+.42*(v[:,2]/.036),.02,.98); uv=np.stack([f_,1-uv[:,1]*.98-.01],-1); dazu("vorhang",np.r_[v,v2],np.r_[t,t[:,::-1]+n],np.r_[uv,uv],2)
N=[]                                                                                            # goldene Borte und dichte Fransen am Saum
fz=lambda u:.030*(math.sin(u*2*np.pi*11)+.35*math.sin(u*2*np.pi*23+1))
for i in range(300): u=(i+.5)/300; z=fz(u); N.append(lage(quader((.0019,.020+.002*math.sin(i*2.1),.0026),.0006),None,(u,.006,z+.003)))
v,t=ver(*N); w=np.linspace(0,1,221); z=np.array([fz(u) for u in w]); V_=np.concatenate([np.c_[w,0*w+h,z*(1-.35*h)+.012] for h in(.026,.052)]); i=np.arange(220); q=np.r_[np.c_[i,i+1,i+222],np.c_[i,i+222,i+221]]; v,t=ver((v,t),(V_,q),(V_-[0,0,.024],q[:,::-1])); flach("fransen",v,t,.2)
# Rouletterad
N=[lage(kranz(25.6,29.0,.9,.35,96),rx(90),(0,.45,0)),lage(kranz(18.4,18.9,.35,.12,96),rx(90),(0,.35,0)),lage(kranz(24.4,24.8,.35,.12,96),rx(90),(0,.35,0))]
for i in range(37): a=(i+.5)/37*2*np.pi; N.append(lage(quader((.10,.34,2.95),.05),ry(math.degrees(a)),(21.6*math.sin(a),.35,21.6*math.cos(a))))
for i in range(8): a=i/8*2*np.pi; N.append(lage(dreh([(.02,-.75),(.40,-.64),(.64,-.40),(.75,0),(.64,.40),(.40,.64),(.02,.75)],20),None,(27.3*math.sin(a),1.3,27.3*math.cos(a))))
glatt("radgold",*ver(*N),16.); v,t=disc(25.8,74,5); v[:,1]+=.12; dazu("rad",*dicke(v,t,np.stack([.5+v[:,0]/52.4,.5+v[:,2]/52.4],-1),[(0,-.1,0),(1,-.1,0),(0,-.1,1)]),1)
# Requisiten: Würfel und Jetons
def rk(p): return kasten(p,(0,0,0),(1,1,1),.22)
def wuerfelnetz():
    v,t=netz(rk,(-1.1,)*3,(1.1,)*3,.075,5000); p=v[t]; n=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]); a=np.abs(n).argmax(1); s=np.sign(n[np.arange(len(n)),a]); q=p.reshape(-1,3); A=a.repeat(3); S=s.repeat(3); u=np.where(A==0,q[:,2],q[:,0]); w=np.where(A==1,q[:,2],q[:,1]); fl=(A*2+(S>0)).astype(int); uv=np.stack([(fl%3+np.clip(u/2*.96+.5,.01,.99))/3,(fl//3+np.clip(.5-w/2*.96,.01,.99))/2],-1); return q,np.arange(len(q)).reshape(-1,3),uv
v,t,uv=wuerfelnetz(); dazu("spielwuerfel",v,t,uv,1)
N=[]; U_=[]; r=np.random.default_rng(3)
for i in range(9):
    v,t=dreh([(.02,0),(.93,0),(1,.05),(1,.23),(.93,.28),(.02,.28)],40); a=np.arctan2(v[:,0],v[:,2]); rr=np.hypot(v[:,0],v[:,2]); U_.append(np.stack([a/(2*np.pi)*8+.0,np.where(rr>.9,.75,.25*rr)],-1)); o=r.uniform(-.07,.07,2); N.append((v@ry(r.uniform(0,360)).T+[o[0],i*.285,o[1]],t))
v,t=ver(*N); dazu("jetons",v,t,np.concatenate(U_),1)
v,t=dreh([(.02,-.06),(.44,-.06),(.50,-.03),(.50,.03),(.44,.06),(.02,.06)],20); v=v@rx(90).T; glatt("muenze",v,t,1.)
v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=3

# ---------- Texturen ----------
y,x=(np.mgrid[0:64,0:64]+.5)/64; f=rausch2(64,64,11,9,9,4)
tex("gold",rampen(np.clip(.50+.13*f+.12*np.sin(x*6.28*2+f*.6),0,1),[(0,'5c3408'),(.35,'b8781c'),(.6,'f0bc48'),(.85,'ffe89c'),(1,'fffbe0')])); tex("lack",rampen(np.clip(.36+.12*f,0,1),[(0,'08060c'),(.5,'1c1424'),(1,'544468')])); tex("silber",rampen(np.clip(.5+.16*f+.2*(x-.5),0,1),[(0,'30303c'),(.4,'7c8094'),(.7,'c8d0e0'),(1,'ffffff')]))
f2=rausch2(64,64,12,2,2,3); fa_=.5+.5*np.sin(x*39)*np.cos(x*17+1); tex("rubin",rampen(np.clip((1-y)*.75+.42*(fa_-.5)+.12,0,1),[(0,'4c0018'),(.3,'b00828'),(.6,'ff2c50'),(.85,'ff94a0'),(1,'fff0f0')])); tex("topas",rampen(np.clip((1-y)*.75+.42*(fa_-.5)+.12,0,1),[(0,'5c1400'),(.3,'c84808'),(.6,'ff9020'),(.85,'ffd878'),(1,'fffce8')])); tex("klinge_t",rampen(np.clip(.15+.75*x+.06*f+.1*(y>.6),0,1),[(0,'1c1840'),(.35,'5c5ca4'),(.7,'c0c8f8'),(1,'ffffff')]))
tex("herz_t",rampen(np.clip(.5+.4*(.6-y)+.05*f,0,1),[(0,'70001c'),(.4,'d80c34'),(.7,'ff3c5c'),(1,'ffb4b8')])); tex("kreuz_t",rampen(np.clip(.5+.4*(.6-y)+.08*f,0,1),[(0,'04281c'),(.4,'0c7850'),(.7,'20b880'),(1,'c0ffe0')])); tex("samt",rampen(np.clip(.5+.30*np.sin(x*6.28*2)+.07*f2,0,1),[(0,'32020c'),(.4,'80081c'),(.75,'c41830'),(1,'f04858')])); tex("vorhang_t",rampen(np.clip(x+.05*f2-.10*np.clip(1-y*5,0,1),0,1),[(0,'4a0512'),(.35,'840a1c'),(.7,'c0142c'),(1,'ff5464')]))
ra=np.maximum(np.abs(((x*2+y*2)%1)-.5),np.abs(((x*2-y*2)%1)-.5)); gl=np.clip((ra-.455)*30,0,1); pu=np.clip(1.6-np.hypot(((x*2+y*2)%1)-.5,((x*2-y*2)%1)-.5)*14,0,1)
for k_,a_,b_ in(("samt_r",'8c0820','e02c44'),("samt_s",'140c1e','3c2c54'),("samt_l",'5c1484','a83ce0')): b=rampen(np.clip(.5+.16*f+.05*f2,0,1),[(0,a_),(1,b_)]); tex(k_,mische(b,C('ffd268'),np.maximum(gl,pu)))
tex("handschuh",rampen(np.clip(.72+.08*f+.02*f2,0,1),[(0,'a090b0'),(.5,'e4dcec'),(1,'ffffff')]))
n=128; y,x=(np.mgrid[0:n,0:n]+.5)/n; f=rausch2(n,n,21,8,8,4)
u,w=(x*2)%1-.5,(y*2)%1-.5; da=np.abs(np.sin(np.arctan2(w,u)*3))*.30+.08-np.hypot(u,w); da=np.maximum(da,.03-np.abs(np.hypot(u,w)-.42)); tex("tapete",mische(rampen(np.clip(.5+.1*f,0,1),[(0,'16040c'),(1,'3c0c1c')]),C('8c4c24'),np.clip(da*22,0,1)*.6))
n=256; y,x=(np.mgrid[0:n,0:n]+.5)/n; f=rausch2(n,n,22,24,24,6); ad=np.clip(1-np.abs(rausch2(n,n,23,26,18,5))*16,0,1)          # Marmorboden in Rauten mit Goldfugen
p_,q_=(x+y)%1,(x-y)%1; schw=((np.floor((x+y)*2)+np.floor((x-y)*2))%2)>0; h=rampen(np.clip(.6+.12*f,0,1),[(0,'c8a888'),(.5,'ecd8bc'),(1,'fff8ec')]); h=mische(h,C('b08058'),ad*.5); d=rampen(np.clip(.4+.12*f,0,1),[(0,'0c0408'),(.5,'240c16'),(1,'4c1c30')]); d=mische(d,C('9c5c50'),ad*.6); b=np.where(schw[...,None],d,h)
fu=np.minimum(np.abs(((x+y)*2+.5)%1-.5),np.abs(((x-y)*2+.5)%1-.5)); b=mische(b,C('e0a83c'),np.clip((.030-fu)*70,0,1)); st_=np.hypot((x*2+.5)%1-.5,(y*2+.5)%1-.5)*0+1; tex("parkett_t",b)
n=512; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(Y,X); f=rausch2(n,n,24,30,30,6)
b=rampen(np.clip(.25+.55*(1-R_)+.07*f,0,1),[(0,'20040c'),(.4,'5c0c1c'),(.7,'a42428'),(1,'ffb860')]); s24=np.abs(np.sin(W_*12)); b=mische(b,C('f4bc50'),np.clip((s24-.97+.02*R_)*60,0,1)*(R_>.16)*.9); b=mische(b,C('3c0a34'),(np.sin(W_*12)>0)*(R_>.30)*(R_<.93)*.35)
for r_,w_ in((.16,.012),(.30,.008),(.62,.006),(.66,.012),(.93,.016)): b=mische(b,C('ffd470'),np.clip((w_-np.abs(R_-r_))*200,0,1))
for i in range(48): a=(i+.5)/24*np.pi*.5*2; r_=.45 if i%2 else .80; a=(i+.5)/48*2*np.pi; b=mische(b,C('fff0b4'),np.clip(1.4-np.hypot(X-r_*np.cos(a),Y-r_*np.sin(a))*(70 if i%2 else 55),0,1))
tex("kuppel_t",b)
SCHRIFT=FONT+"dejavu/DejaVuSerif-Bold.ttf"
def schrift(im,text,cx,cy,g,farbe,dreh_=0):
    fo=ImageFont.truetype(SCHRIFT if text!="★" else FONT+"dejavu/DejaVuSans-Bold.ttf",g); q=Image.new("L",(g*len(text)+20,g*2),0); ImageDraw.Draw(q).text((q.width/2,q.height/2),text,font=fo,fill=255,anchor="mm"); q=q.rotate(dreh_,expand=True,resample=Image.BICUBIC); im.paste(Image.new("RGB",q.size,farbe),(int(cx-q.width/2),int(cy-q.height/2)),q)
def rgb(h): return tuple(int(h[i:i+2],16) for i in(0,2,4))
# Roulettescheibe
k=2; n=512*k; im=Image.new("RGB",(n,n),rgb('5c2810')); d=ImageDraw.Draw(im); m=n/2; S_=m/26.2
kr=lambda r,**a: d.ellipse([m-r*S_,m-r*S_,m+r*S_,m+r*S_],**a)
kr(25.8,fill=rgb('6c3014')); 
for i in range(24): a=i*15; d.pieslice([m-25.4*S_,m-25.4*S_,m+25.4*S_,m+25.4*S_],a,a+7.5,fill=rgb('7c3c18'))
ZAHL=[0,32,15,19,4,21,2,25,17,34,6,27,13,36,11,30,8,23,10,5,24,16,33,1,20,14,31,9,22,18,29,7,28,12,35,3,26]
for i in range(37): a=i/37*360-90; far='f0b430' if i==0 else('b81428' if i%2 else '14101c'); d.pieslice([m-24.6*S_,m-24.6*S_,m+24.6*S_,m+24.6*S_],a-360/74,a+360/74,fill=rgb(far),outline=rgb('ffd870'),width=k)
kr(18.6,fill=rgb('2c0c14'),outline=rgb('ffd870'),width=3*k)
for i in range(16): a=i*22.5; d.pieslice([m-18*S_,m-18*S_,m+18*S_,m+18*S_],a,a+11.25,fill=rgb('4c1420'))
kr(12.5,outline=rgb('ffd870'),width=3*k); kr(11.8,fill=rgb('8c1424'))
P=[]
for i in range(32): r_=(11.4 if i%4==0 else 7.2 if i%4==2 else 4.4); a=i/32*2*np.pi; P.append((m+r_*S_*np.sin(a),m-r_*S_*np.cos(a)))
d.polygon(P,fill=rgb('f0b840'),outline=rgb('fff0b0')); kr(3.6,fill=rgb('1c0c18'),outline=rgb('ffe8a0'),width=3*k)
for i,z in enumerate(ZAHL): a=i/37*2*np.pi; schrift(im,"★" if i==0 else str(z),m+21.7*S_*math.sin(a),m-21.7*S_*math.cos(a),(34 if i==0 else 27)*k//1,rgb('8c0818') if i==0 else (255,248,230),-math.degrees(a))
tex("rad_t",np.array(im.resize((512,512),Image.LANCZOS)).astype(float))
im=Image.new("RGB",(384,256),(250,246,238)); d=ImageDraw.Draw(im); AUG={1:[(0,0)],2:[(-1,-1),(1,1)],3:[(-1,-1),(0,0),(1,1)],4:[(-1,-1),(1,1),(-1,1),(1,-1)],5:[(-1,-1),(1,1),(-1,1),(1,-1),(0,0)],6:[(-1,-1),(-1,0),(-1,1),(1,-1),(1,0),(1,1)]}
for i in range(6):
    cx,cy=i%3*128+64,i//3*128+64
    for a_,b_ in AUG[i+1]: r_=19 if i==0 else 13; d.ellipse([cx+a_*34-r_,cy+b_*34-r_,cx+a_*34+r_,cy+b_*34+r_],fill=(200,16,40) if i==0 else (24,12,28))
tex("wuerfel_t",np.array(im).astype(float))
y,x=(np.mgrid[0:64,0:64]+.5)/64; b=np.where(((x<.36)&(y>.5))[...,None],C('fff4e0'),C('c81c34')); b=np.where(((y<.24)&(y>.20))[...,None],C('ffd870'),b); tex("jeton_t",b)
# Karten: Bild 512x716, Rückseite, kleine Fassungen als Doppelbild
KB,KH=512,716
def feld(cx,cy,s,f,nach_unten=False):                                                            # Symbol als weiche Maske
    y,x=np.mgrid[0:KH,0:KB]; q=f((x-cx)/s,(-(y-cy) if not nach_unten else (y-cy))/s); return np.clip(.5-q*s*.7,0,1)
def grundkarte(tief):
    y,x=np.mgrid[0:KH,0:KB]; b=rampen(np.clip(.62+.05*rausch2(KH,KB,31,30,30,5)-.35*np.clip(np.hypot((x-KB/2)/KB,(y-KH/2)/KH)-.36,0,1),0,1),[(0,'c89c6c'),(.5,'f4e4c4'),(1,'fffaf0')])
    rand_=np.minimum.reduce([x,KB-1-x,y,KH-1-y]).astype(float)
    for r_,w_,c_ in((20,5,'c8902c'),(31,2,'c8902c')): b=mische(b,C(c_),np.clip(w_/2+.7-np.abs(rand_-r_),0,1))
    a=np.arctan2(y-KH/2,x-KB/2); r=np.hypot(x-KB/2,(y-KH/2)*.86); s=(np.sin(a*24)>0)*np.clip((r-40)/60,0,1)*np.clip((250-r)/40,0,1); b=mische(b,C(tief),s*.16); b=mische(b,C('c8902c'),np.clip(2.6-np.abs(r-232),0,1)); b=mische(b,C('c8902c'),np.clip(1.6-np.abs(r-222),0,1)); return b
def ecke(b,zeichen,f,farbe):
    im=Image.fromarray(np.clip(b,0,255).astype('uint8')); L=Image.new("RGB",(KB,KH)); 
    schrift(im,zeichen,74,84,64,rgb(farbe)); b=np.array(im).astype(float); b=mische(b,C(farbe),feld(74,146,25,f)); b2=b[::-1,::-1]; h=np.zeros((KH,KB)); h[KH//2:]=1; k=np.zeros((KH,KB)); k[KH-190:,KB-130:]=1; return np.where(k[...,None]>0,b2,b)
KARTEN={}
for nm,z,f,ho,ti in(("pik","A",pik,'1c1430','2c2050'),("herz","Q",herz,'c81030','e0304c'),("karo","K",karo,'c81030','f06030'),("kreuz","J",kreuz,'103c34','1c6c58')):
    b=ecke(grundkarte(ho),z,f,ho); y,x=np.mgrid[0:KH,0:KB]; cx,cy=KB/2,KH/2
    au=feld(cx,cy,186,f); mi=feld(cx,cy,160,f); i_=feld(cx,cy,150,f); b=mische(b,C('d09830'),au); b=mische(b,C('fff0b8'),mi*(1-i_)); v_=rampen(np.clip(.25+.5*(1-np.hypot(x-cx+50,y-cy+60)/260)+.05*rausch2(KH,KB,33,14,14,4),0,1),[(0,ho),(.6,ti),(1,'ffd8c0')]); b=b*(1-i_[...,None])+v_*i_[...,None]
    in_=feld(cx,cy+(-8 if nm!="herz" else 12),72,f); b=mische(b,C('ffd878'),in_); b=mische(b,C(ho),feld(cx,cy+(-8 if nm!="herz" else 12),58,f)); 
    for a in range(8): w=a/8*2*np.pi+.39; b=mische(b,C('ffe8a0'),feld(cx+112*np.cos(w)*0+252*np.cos(w)*.92,cy+252*np.sin(w)*1.08,15,karo)*0+feld(cx+232*np.cos(w),cy+270*np.sin(w),17,karo)*0+feld(cx+227*np.cos(w),cy+264*np.sin(w),13,karo))
    KARTEN[nm]=b
def zeichne(b,fk,k=2): im=Image.fromarray(np.clip(b,0,255).astype('uint8')).resize((KB*k,KH*k),Image.LANCZOS); fk(ImageDraw.Draw(im),k,im); return np.array(im.resize((KB,KH),Image.LANCZOS)).astype(float)
def jokerbild(d,k,im):
    P=lambda L:[(x*k,y*k) for x,y in L]; go,ro,sw,li=rgb('d09830'),rgb('c81830'),rgb('1c1028'),rgb('7c28b0')
    def bez(a,b_,c,e,n=30): t=np.linspace(0,1,n)[:,None]; a,b_,c,e=map(np.array,(a,b_,c,e)); return (1-t)**3*a+3*(1-t)**2*t*b_+3*(1-t)*t*t*c+t**3*e
    for f_,s,L1,L2 in((ro,1,((256,300),(330,150),(470,190),(440,360)),((440,360),(420,270),(380,280),(330,350))),(sw,-1,((256,300),(182,150),(42,190),(72,360)),((72,360),(92,270),(132,280),(182,350))),(li,0,((190,300),(200,120),(290,90),(340,150)),((340,150),(300,170),(310,240),(322,300)))):
        p=np.r_[bez(*L1),bez(*L2)]; d.polygon(P(p),fill=f_,outline=go,width=4*k)
    for x,y in((440,372),(72,372),(346,160)): d.ellipse([(x-20)*k,(y-20)*k,(x+20)*k,(y+20)*k],fill=rgb('ffd060'),outline=sw,width=3*k); d.line(P([(x-10,y+6),(x+10,y+6)]),fill=sw,width=4*k)
    for i in range(9): a=np.pi*(i/8); x,y=256+118*np.cos(a),520+26*np.sin(a); d.polygon(P([(256+60*np.cos(a),505),(x+20*np.cos(a),y+66*np.sin(a)+16),(256+60*np.cos(a+.36),505)]),fill=(ro,sw,li)[i%3],outline=go,width=3*k)
    d.polygon(P(np.r_[bez((160,330),(160,470),(220,520),(256,560)),bez((256,560),(292,520),(352,470),(352,330)),bez((352,330),(330,290),(182,290),(160,330))]),fill=rgb('fff6ea'),outline=sw,width=4*k)
    for s in(-1,1):
        cx=256+s*46; d.polygon(P([(cx,318),(cx+20,372),(cx,440),(cx-20,372)]),fill=ro if s>0 else sw); d.polygon(P([(cx-32,372-6*s*0),(cx,356),(cx+32,372),(cx,386)]),fill=rgb('ffe070'),outline=sw,width=3*k); d.ellipse([(cx-7)*k,364*k,(cx+7)*k,380*k],fill=sw); d.line(P([(cx-34*s,346),(cx+30*s,326)]),fill=sw,width=8*k)
        d.ellipse([(256+s*72-17)*k,418*k,(256+s*72+17)*k,452*k],fill=rgb('ff8c98'))
    d.polygon(P(np.r_[bez((180,436),(210,520),(302,520),(332,436)),bez((332,436),(296,474),(216,474),(180,436))]),fill=rgb('6c0818'),outline=ro,width=5*k)
    for i in range(9): x=200+i*14; y=452+20*np.sin(np.pi*(i+.5)/9); d.polygon(P([(x-7,y),(x+7,y),(x+5,y+15),(x-5,y+15)]),fill=(255,252,240))
    d.polygon(P([(250,390),(262,390),(272,432),(256,440),(244,432)]),fill=rgb('f0c8b8'),outline=sw,width=2*k)
b=grundkarte('7c28b0'); b=zeichne(b,jokerbild); im=Image.fromarray(np.clip(b,0,255).astype('uint8')); vor_=np.array(im).astype(float)
for i,z in enumerate("JOKER"): schrift(im,z,58,76+i*50,46,rgb('8c1428' if i%2 else '1c1028'))
nach_=np.array(im).astype(float); k_=np.clip(np.abs(nach_-vor_).max(-1,keepdims=True)/90,0,1)[::-1,::-1]; KARTEN["joker"]=nach_*(1-k_)+nach_[::-1,::-1]*k_
def gegnerbild(d,k,im):
    P=lambda L:[(x*k,y*k) for x,y in L]; ro,sw,go=rgb('c02838'),rgb('2c0c18'),rgb('d09830'); q=lambda x,y,b_,h,f_:d.rounded_rectangle([(x-b_)*k,(y-h)*k,(x+b_)*k,(y+h)*k],6*k,fill=f_,outline=sw,width=4*k)
    q(256,300,44,42,rgb('f0c8a0')); q(256,398,62,58,ro); [q(256+s*92,398,27,58,rgb('982030')) for s in(-1,1)]; [q(256+s*32,512,29,56,rgb('4c1428')) for s in(-1,1)]
    for s in(-1,1): d.line(P([(256+s*26,286),(256+s*12,300)]),fill=sw,width=5*k); d.line(P([(256+s*12,286),(256+s*26,300)]),fill=sw,width=5*k)
    d.arc([236*k,312*k,276*k,336*k],180,360,fill=sw,width=5*k); [d.line(P([(150+i*42,216),(150+i*42,584)]),fill=go,width=7*k) for i in range(6)]; [d.line(P([(128,y),(384,y)]),fill=go,width=8*k) for y in(216,584)]
b=ecke(grundkarte('c81030'),"2",herz,'982030'); KARTEN["gegner"]=zeichne(b,gegnerbild)
y,x=np.mgrid[0:KH,0:KB]; rand_=np.minimum.reduce([x,KB-1-x,y,KH-1-y]).astype(float); f=rausch2(KH,KB,35,24,24,5); b=rampen(np.clip(.5+.1*f,0,1),[(0,'5c0618'),(1,'b0142c')]); u,w=(x-KB/2)/46.,(y-KH/2)/46.; la=np.minimum(np.abs(((u+w)+.5)%1-.5),np.abs(((u-w)+.5)%1-.5)); b=mische(b,C('e8b040'),np.clip((.055-la)*26,0,1)*.95); pu=np.hypot(((u+w)%1)-.5,((u-w)%1)-.5); b=mische(b,C('ffdc80'),np.clip((.13-pu)*18,0,1))
r=np.hypot(x-KB/2,y-KH/2); a=np.arctan2(y-KH/2,x-KB/2); b=mische(b,C('2c0412'),np.clip((150-r)/3,0,1)); b=mische(b,C('f0b840'),np.clip(3.5-np.abs(r-146),0,1)); ste=np.clip((128*(.42+.58*np.abs(np.cos(a*4))**6)-r)/3,0,1); b=mische(b,C('f4c050'),ste); b=mische(b,C('2c0412'),np.clip((40-r)/2,0,1)); b=mische(b,C('fff0b0'),feld(KB/2,KH/2,30,karo))
b=mische(b,C('fff4e0'),np.clip(16-rand_,0,1)); b=mische(b,C('e8b040'),np.clip(4-np.abs(rand_-24),0,1)); KARTEN["ruecken"]=b
for k_,b in KARTEN.items(): 
    if k_ in("pik","herz","karo","kreuz","joker","ruecken"): tex("gross_"+k_,b)
def klein(b): return np.array(Image.fromarray(np.clip(b,0,255).astype('uint8')).resize((128,180),Image.LANCZOS)).astype(float)
for k_ in("pik","herz","karo","kreuz","joker","gegner"): tex("k_"+k_,np.concatenate([klein(KARTEN[k_]),klein(KARTEN["ruecken"])],1))
# Gesicht des Jokers
n=512; Y,X=(np.mgrid[0:n,0:n]+.5)/n; X=(X-.5)*2; Y=(.5-Y)*2.4; f=rausch2(n,n,41,26,26,5); b=rampen(np.clip(.95+.04*f-.2*np.clip(np.abs(X)-.5,0,1),0,1),[(0,'a88c9c'),(.6,'f4eaea'),(1,'ffffff')])
def male(fa,q,w=.012): 
    global b; b=mische(b,C(fa),np.clip(.5-q/w,0,1))
for s,fa in((1,'c81430'),(-1,'1c1028')): male(fa,karo((X-s*.31)/.20,(Y-.33)/.50)*.2); male('e0a030',np.abs(karo((X-s*.31)/.20,(Y-.33)/.50)*.2)-.012)
male('1c1028',np.hypot((np.abs(X)-.36)/.30,(Y-.60-.30*(np.abs(X)-.30))/.050)*.05-.05,.01); male('f07c88',np.hypot(np.abs(X)-.47,Y+.03)-.13,.09)
ml=Y-(-.47+.62*X*X); mb=.17*np.sqrt(np.clip(1-(X/.56)**2,0,1)); male('b01028',np.maximum(np.abs(ml)-mb-.055,np.abs(X)-.63)); male('e84860',np.hypot(X/.13,(Y+.10)/.16)*.12-.075,.05); male('c81430',np.hypot(X,(Y+.86)*.8)-.07); tex("gesicht",b)
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(Y,X); ALT=.03
alpha("schein",np.clip(1-R_,0,1)**2.2); alpha("funkel",np.clip(np.clip(ALT/(np.abs(X)+.02)*(1-np.abs(Y))**3+ALT/(np.abs(Y)+.02)*(1-np.abs(X))**3,0,1)*np.clip(1.05-R_,0,1)*np.clip((.98-R_)*2.5,0,1)+np.clip(1-R_*3,0,1),0,1))
r=np.random.default_rng(8); s=np.zeros((n,n))
for i in range(60): a=r.uniform(-np.pi,np.pi); s+=np.exp(-(np.angle(np.exp(1j*(W_-a)))/r.uniform(.006,.03))**2)*np.clip(1-R_/r.uniform(.6,1),0,1)*r.uniform(.4,1)
alpha("strahlen",s*np.clip(R_*4,0,1)+np.clip(1-R_*3,0,1)); alpha("ring",np.clip(np.exp(-((R_-.88)/.035)**2)+.25*np.exp(-((R_-.66)/.03)**2),0,1)*(R_<.985)); alpha("scheibe",np.clip((.97-R_)*40,0,1))
alpha("sonne",np.clip(np.clip(.5+np.sin(W_*16)*np.clip(R_*9,.6,9),0,1)*np.clip((R_-.12)*5,0,1)*np.clip((1-R_)*1.6,0,1)**1.2*.8+np.clip(1-R_*2.4,0,1),0,1))                      # Zirkusstrahlen
Y1,X1=(np.mgrid[0:128,0:64]+.5)/[[[128]],[[64]]]; u=np.abs(X1*2-1); alpha("aura",(np.clip(1-u,0,1)**2.6*.8+np.exp(-(u/.10)**2)*.7)*np.clip(np.minimum(Y1,1-Y1)*9,0,1)); b_=.10+.40*Y1; alpha("lichtstrahl",np.clip(1-np.abs(X1-.5)/b_,0,1)**1.2*np.clip(1-Y1*.85,0,1)*np.clip(Y1*20,0,1)*np.clip((1-Y1)*9,0,1)*.8)
f=rausch2(n,n,33,30,26,6); alpha("dunst",np.clip((.55+.28*f)*np.clip(1.05-R_*1.05,0,1)**.8,0,1)*np.clip((1-R_)*5,0,1))
def zk(q): return np.clip(.5-q*60,0,1)*(R_<.99)
for k_,f_ in SYM.items(): q=f_(X/.92,-Y/.92); alpha("z_"+k_,zk(q)*.95)
fl=0
for k_ in range(3): q=herz(X/(.55+.14*k_)+.10*rausch2(n,n,50+k_,16,30,3)*np.clip(.4-Y,0,1)*(.3+.3*k_),-(Y-.05)/(.55+.14*k_)+.0); fl=fl+(1-.25*k_)*np.clip(.5-q*(14-4*k_),0,1)*.55
alpha("flammenherz",np.clip(fl,0,1)*np.clip((1-R_)*6,0,1))
P_=32; q=1-np.abs(((W_/(2*np.pi)*P_)%1)-.5)*2; alpha("deko",np.clip(np.maximum.reduce([np.clip((.012-np.abs(R_-r_))*160,0,1) for r_ in(.97,.93,.60,.36,.33)]+[((R_>.60)&(R_<.93-.10*q))*np.clip((q-.62)*9,0,1),((R_>.36)&(R_<.36+.22*q))*np.clip((q-.30)*8,0,1)]+[np.clip((.30*(.45+.55*np.abs(np.cos(W_*4))**5)-R_)*60,0,1)]),0,1)*(R_<.985))
if __name__=="__main__":
    for k in("j_gesicht","j_kiefer","hand_l","hand_r"): AO[k]=schatten(*M[k][:2])**.55
    schreiben(("j_gesicht","j_kiefer","hand_l","hand_r")+tuple(k for k in M if k[:4] in("rang","kupp","park","vorh","fran","spie","rad","radg","gros")))
    if len(sys.argv)>1:
        B_=[]
        for k,(rgb_,al) in T.items():
            h,w=rgb_.shape[:2]; a=np.ones((h,w)) if al is None else al; im=Image.fromarray(np.clip(rgb_*a[...,None],0,255).astype('uint8')); im.thumbnail((180,240)); q=Image.new("RGB",(186,262),(40,40,48)); q.paste(im,(3,16)); ImageDraw.Draw(q).text((3,2),k,fill=(255,255,255)); B_.append(q)
        S=Image.new("RGB",(186*11,262*((len(B_)+10)//11))); [S.paste(b,(i%11*186,i//11*262)) for i,b in enumerate(B_)]; S.save(sys.argv[1])
