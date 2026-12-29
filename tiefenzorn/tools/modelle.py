"""Erzeugt alle Modelle und Texturen von „Tiefenzorn“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
from grund import *
import math
def alpha(name,a): T[name]=(np.ones(a.shape+(3,))*255,np.clip(a,0,1))
def rausch2(h,w,seed,sx,sy,okt=5):
    r=np.random.default_rng(seed); o=0; g=1
    for k in range(okt): a=G(r.normal(size=(h,w)),(sy/2**k,sx/2**k),mode='wrap'); o=o+g*a/a.std(); g*=.55
    return o/o.std()
def glatt(name,v,t,k=4.): dazu(name,v,t,plan_uv(v,k,k))
def einfarbig(name,v,t): dazu(name,v,t,plan_uv(v,9,9),3)
def doppelt(v,t,uv,d): n=len(v); return np.r_[v,v-np.array(d,float)],np.r_[t,t[:,::-1]+n],np.r_[uv,uv]
def richt(v,t,ax,s=1):
    f=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,ax].sum(); return v,(t if f*s>0 else t[:,::-1])
def flach(name,v,t,k=16.,ky=None):                                                         # harte Kanten, Textur von der Seite aufgelegt
    ky=ky or k; p=v[t].reshape(-1,3); n=np.cross(p[1::3]-p[0::3],p[2::3]-p[0::3]); a=np.abs(n*[1,.8,1]).argmax(1).repeat(3); uv=np.where((a==0)[:,None],p[:,[2,1]],np.where((a==1)[:,None],p[:,[0,2]],p[:,[0,1]]))/[k,ky]*[1,-1]; dazu(name,p,np.arange(len(p)).reshape(-1,3),uv,1)
wuerfel=lambda c,h,b=.05,R=None: quader(h,b,c,R)

# ---------- Meer: Oberseite, Unterseite, Meeresgrund ----------
def hoehe(x,z,s): r=np.hypot(x,z); a=(1.1+2.8*np.clip((r-60)/300,0,1)); return a*(np.sin(x*.075+z*.03+s)+.8*np.sin(-x*.05+z*.085+1.3*s)+.45*np.sin(x*.16+z*.13+2*s)+.35*np.sin(z*.21-x*.1))
def meer_(U,W): r=865*W**1.9; a=U*2*np.pi; x,z=r*np.sin(a),r*np.cos(a); return np.stack([x,hoehe(x,z,0.),z],-1)
v,t,uv=gitter(meer_,140,70); v,t=richt(v,putz(v,t),1); dazu("meer",v,t,v[:,[0,2]]/52,0); dazu("meer_u",v,t[:,::-1],v[:,[0,2]]/70,2)
def grund_(U,W): r=760*W**1.8; a=U*2*np.pi; x,z=r*np.sin(a),r*np.cos(a); q=np.hypot(x/1.0,(z+36)/1.6); f=rausch(np.stack([x,0*x,z],-1)/26,5,1.); return np.stack([x,-7-np.clip((q-46)/160,0,1)**1.2*16+np.clip((q-46)/60,0,1)*(1.9*f)*(1+1.2*np.clip((q-120)/200,0,1))+.5*np.sin(x*.5+f)*np.clip((q-34)/20,0,1),z],-1)
v,t,uv=gitter(grund_,130,70); v,t=richt(v,putz(v,t),1); dazu("riffboden",v,t,v[:,[0,2]]/30,0)

# ---------- Die große Woge, von +Z nach -Z, Höhe 1, Breite ±1.8; Schaumkrallen wie im Holzschnitt ----------
PR=np.array([(2.3,0),(1.6,.16),(1.05,.42),(.62,.72),(.30,.92),(.02,1.0),(-.22,.985),(-.42,.90),(-.53,.77),(-.50,.70),(-.38,.76),(-.22,.76),(-.08,.66),(.02,.50),(.03,.33),(-.04,.18),(-.20,.07),(-.55,.0)])
from scipy.interpolate import CubicSpline
q_=np.r_[0,np.cumsum(np.linalg.norm(np.diff(PR,axis=0),axis=1))]; q_/=q_[-1]; SP_=CubicSpline(q_,PR); LP=q_[8]                                     # LP: Spitze der Lippe
form_=lambda x: (.62+.38*np.cos(np.clip(x/1.8,-1,1)*np.pi*.5)**.8)*(1+.05*np.sin(x*5.1)+.03*np.sin(x*11))
def woge(U,W):
    x=(U*2-1)*1.8; p=SP_(W); h=form_(x); b=.10*np.sin(x*3.2+1)+.55*(x/1.8)**2; return np.stack([x,p[...,1]*h+.012*np.sin(x*40+W*9)*np.sin(W*np.pi),p[...,0]*h+b],-1)
v,t,uv=gitter(woge,150,64); f=v[t].mean(1); v,t=v,t; nn=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]); t=t if nn[np.abs(f[:,2]-1.5)<.4][:,1].sum()>0 else t[:,::-1]; dazu("woge",v,t,np.stack([uv[:,0]*7,uv[:,1]*.98+.01],-1))
r=np.random.default_rng(4); N=[]; N2=[]
lippe=lambda x,w=LP: woge(np.array((x/1.8+1)/2),np.array(w))
for i in range(74):
    x=-1.72+3.44*(i+.5)/74+r.uniform(-.01,.01); c=lippe(x); s=r.uniform(.7,1.3)
    for j in range(3):                                                                      # Krallen
        a=r.uniform(-.7,.7)+(j-1)*.55; l=.165*s*r.uniform(.7,1.2); p=[c+np.array([math.sin(a)*l*u*.8,-l*.9*u**1.4+.03*math.sin(u*3),-l*1.15*math.sin(u*1.9)*(1-.25*u)]) for u in np.linspace(0,1,6)]; N.append(schlauch(p,np.array([.022,.023,.020,.016,.010,.002])*s,5))
blob=lambda c,g,s1,s2: lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,s1,s2)),None,c,g)
for i in range(150): x=r.uniform(-1.76,1.76); c=lippe(x,r.uniform(LP-.06,LP+.015))+r.normal(size=3)*.012; g=r.uniform(.022,.055); N2.append(blob(c,(g,g*.85,g),8,6))
einfarbig("krallen",*ver(*N)); v,t=ver(*N2); dazu("schaum",v,t,plan_uv(v,.4,.4),2)

# ---------- Tempel im Meer ----------
N=[]
for i,(h,y) in enumerate(((0,0),(3,-2.2),(6,-4.4))): N.append(wuerfel((0,y-1.1,-36),(27+h,1.1,56+h),.18))
flach("terrasse",*ver(*N),18)
def scheibe(U,W): r_=W; a=U*2*np.pi; return np.stack([r_*np.sin(a),0*a+.02*(W>.9),r_*np.cos(a)],-1)
v,t,uv=gitter(scheibe,72,12); v,t=richt(v,putz(v,t),1); v=np.r_[v,[[0,-.05,0],[.01,-.05,0],[0,-.05,.01]]]; t=np.r_[t,[[len(v)-3,len(v)-2,len(v)-1]]]; dazu("scheibe",v,t,v[:,[0,2]]*.499+.5,1)
def saeule(H,seed=0):
    N=[wuerfel((0,.35,0),(3.0,.35,3.0),.1),dreh([(2.75,.7),(2.9,1.0),(2.75,1.35),(2.4,1.5)],36)]
    w=lambda a: 1-.045*np.abs(np.sin(a*10)); k=[(2.35-.35*(y/26)**1.3,y) for y in np.linspace(1.4,H,9)]
    if H>20: return ver(*N,dreh(k,120,tiefe=w),dreh([(2.02,H-.1),(2.2,H+.25),(2.05,H+.5),(2.4,H+.9),(3.0,H+1.5)],36),wuerfel((0,H+1.95,0),(3.1,.45,3.1),.1))
    v,t=dreh(k,120,tiefe=w); g=v[:,1]>H-1.2; v[g,1]+=1.6*np.sin(np.arctan2(v[g,0],v[g,2])*1+seed)+.6*np.sin(np.arctan2(v[g,0],v[g,2])*5+seed); return ver(*N,(v,t))
for n_,H in(("saeule",25),("saeule_b",11)): v,t=saeule(H,2.); dazu(n_,v,t,np.stack([np.arctan2(v[:,0],v[:,2])/np.pi*1.5+(np.hypot(v[:,0],v[:,2])>2.6)*v[:,0]*.1,-v[:,1]/9],-1))
v,t=lage(dreh([(2.0,-4),(2.02,-3.5),(2.05,3.5),(2.0,4)],120,tiefe=lambda a:1-.045*np.abs(np.sin(a*10))),rz(90)); glatt("trommel",v,t,9)
N=[wuerfel((0,.8,0),(12.6,.8,2.4),.1),wuerfel((0,2.6,0),(12.4,1.0,2.0),.08),wuerfel((0,4.0,0),(13.2,.42,2.9),.1)]+[wuerfel((x,2.6,s*2.05),(.55,.85,.16),.04) for x in np.arange(-11,12,3.1) for s in(-1,1)]+[wuerfel((x+d,2.6,s*2.24),(.10,.8,.05),.02) for x in np.arange(-11,12,3.1) for s in(-1,1) for d in(-.33,0,.33)]
flach("gebaelk",*ver(*N),12)
N=[]                                                                                          # Giebel mit Wellenrand
for z in(-1.6,1.6): N.append(huelle_(np.array([(x,y,z+d) for x,y in((-13,0),(13,0),(0,5.4)) for d in(-.35,.35)],float)))
N+=[stab((-13.4,.1,0),(0,5.9,0),2.6,.42,.08),stab((13.4,.1,0),(0,5.9,0),2.6,.42,.08)]; flach("giebel",*ver(*N),12)
v,t,_=gitter(lambda U,W:(lambda a,r_:np.stack([r_*np.sin(a)*(1+.0*a),.34*(1-(r_)**2.2)+.05*np.cos(a*13)*r_**2*1.0,r_*np.cos(a)-.0],-1))((U-.5)*np.pi*1.15,W*(1+.035*np.cos((U-.5)*np.pi*1.15*13))),104,14); v[:,2]-=.0
v2,t2,uv2=doppelt(v,t,plan_uv(v,1,1),(0,.045,0)); f_=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,1].sum()>0; dazu("muschel",v2,t2 if f_ else t2[:,::-1],np.stack([np.arctan2(v2[:,0],v2[:,2]+1e-6)/3.6+.5,np.hypot(v2[:,0],v2[:,2])],-1))

# ---------- Korallen und Tang, Höhe etwa 1 ----------
def ast(p,d,l,rad,tief,r,L,flachheit=1.):
    q=[p]; e=d
    for i in range(3): e=e+r.normal(size=3)*.16*[1,1,flachheit]; e/=np.linalg.norm(e); q.append(q[-1]+e*l/3)
    L.append(schlauch(q,np.linspace(rad,rad*.72,4),6))
    if tief==0: L.append(blob(q[-1],(rad*.95,)*3,6,4)); return
    for k in range(3 if tief>1 else 2): f=e+r.normal(size=3)*.62*[1,.6,flachheit]; f[1]=abs(f[1])+.2; f/=np.linalg.norm(f); ast(q[-1],f,l*.74,rad*.70,tief-1,r,L,flachheit)
def koralle(name,seed,fl,tief,n,k):
    r=np.random.default_rng(seed); L=[]
    for i in range(n): d=np.array([r.normal()*.5,1.,r.normal()*.5*fl]); ast(np.array([r.normal()*.10,-.05,r.normal()*.06]),d/np.linalg.norm(d),.34,.062,tief,r,L,fl)
    v,t=ver(*L); dazu(name,v,t,plan_uv(v,k,k))
koralle("geweih",3,1.,3,3,.5); koralle("faecher",8,.10,4,2,.5)
N=[]; r=np.random.default_rng(6)
for i in range(11): a=i*2.4; q=.085*math.sqrt(i); h=r.uniform(.45,1.05)*(1-q*.6); w=r.uniform(.075,.115); p=np.array([math.sin(a)*q,0,math.cos(a)*q]); N.append(lage(dreh([(w*.7,0),(w*.85,h*.5),(w*1.08,h*.94),(w*1.15,h),(w*.95,h*1.01),(w*.72,h*.94),(w*.6,h*.6)],14),rz(-math.sin(a)*16)@rx(math.cos(a)*16),p))
glatt("roehren",*ver(*N),.5)
def hirn(U,W): k=kugel(U,W*.56); a=np.arctan2(k[...,0],k[...,2]); d=1+.055*np.sin(9*a+5*np.sin(W*13))*np.sin(W*np.pi)+.03*np.sin(W*42+3*np.sin(a*4)); return k*d[...,None]*[.62,.46,.62]
v,t,uv=gitter(hirn,110,46); glatt("hirn",v,putz(v,t),.45)
N=[]; r=np.random.default_rng(9)
for i in range(60): a=i*2.39996; q=.30*math.sqrt(i/60); l=r.uniform(.42,.62); o=np.array([math.sin(a)*q,.16,math.cos(a)*q]); e=np.array([math.sin(a)*q*2.3,1,math.cos(a)*q*2.3]); e/=np.linalg.norm(e); f=r.normal(size=3)*.10; p=[o+e*l*u+f*u*u for u in np.linspace(0,1,5)]; N+=[schlauch(p,[.032,.030,.026,.022,.020],5),blob(p[-1],(.036,)*3,6,4)]
N.append(dreh([(.30,0),(.27,.1),(.33,.2),(.30,.23)],24)); v,t=ver(*N); dazu("anemone",v,t,np.stack([v[:,0]*.5+v[:,2]*.5,1-v[:,1]/.85],-1))
def tang_(U,W): x=(U-.5)*(.11+.05*np.sin(W*40))*np.sin(np.clip(W*1.06,0,1)*np.pi)**.5; a=W*5; b=.10*np.sin(W*7)*W; return np.stack([x*np.cos(a)+b,W,x*np.sin(a)+.05*np.sin(W*9+1)],-1)
L=[]; L2=[]
for i in range(4): v,t,uv=gitter(tang_,3,34); v,t,uv=doppelt(v,t,uv,(0,0,.006)); L.append(lage((v,t),ry(i*97),(.13*math.sin(i*2.1),0,.13*math.cos(i*2.1)),(1,1-.17*i,1))); L2.append(uv)
v,t=ver(*L); dazu("tang",v,t,np.concatenate(L2)*[1,3],2)

# ---------- Fische, Qualle, Schildkröte ----------
def fisch(p): q=spiegel(p); k=ell(p,(0,0,.08),(.13,.24,.42)); k=sm(k,ell(p,(0,0,-.34),(.05,.10,.20)),.08); f=np.maximum(np.abs(p[...,0])-.016,np.maximum(np.hypot(p[...,1],p[...,2]+.86)-.40,-(np.hypot(p[...,1],p[...,2]+1.06)-.36))); f=np.maximum(f,-(p[...,2]+.42)*-1-.0); k=np.minimum(k,np.maximum(f,p[...,2]+.40)); b=np.maximum(np.abs(p[...,0])-.014,np.maximum(np.hypot(p[...,1]-.10,p[...,2]+.02)-.27,-(p[...,1]-.12))); k=np.minimum(k,b); return np.minimum(k,ell(q,(.17,-.05,.06),(.09,.02,.07)))
v,t=netz(fisch,(-.3,-.45,-.95),(.3,.45,.6),.030,1500); dazu("fisch",v,t,np.stack([(v[:,2]+.95)/1.5,.5-v[:,1]/.9],-1))
v,t,uv=gitter(lambda U,W:(lambda k:k*(1+.05*np.cos(U*2*np.pi*10)*W[...,None][...,0]**3)[...,None]*[1,.82,1])(kugel(U,W*.60)),60,16); v2,t2=v,putz(v,t); dazu("qualle",v2,t2,np.stack([uv[:,0]*10,uv[:,1]],-1))
N=[]; r=np.random.default_rng(12)
for i in range(16): a=i/16*2*np.pi; q=.86 if i%2 else .40; N.append(schlauch([(math.sin(a+.25*math.sin(u*7+i))*q*(1-.35*u),-.10-u*(2.2 if i%2 else 1.5),math.cos(a+.25*math.sin(u*7+i))*q*(1-.35*u)) for u in np.linspace(0,1,14)],np.linspace(.030 if i%2 else .07,.006,14),4))
einfarbig("quallenfaden",*ver(*N))

# ---------- Krake: Kopf nach +Z, Augen bei (±.40,.05,.36) ----------
def krake(p):
    q=spiegel(p); s=p.copy(); y,z=p[...,1]-.62,p[...,2]+.38; c,s_=math.cos(.5),math.sin(.5); s[...,1]=y*c-z*s_; s[...,2]=y*s_+z*c
    m=ell(s,(0,.30,0),(.66,1.02,.62)); m=m+.018*np.sin(np.arctan2(s[...,0],s[...,2])*9)*np.clip(s[...,1]+.2,0,1); k=sm(m,ell(q,(0,0,0),(.60,.48,.50)),.22)
    k=sm(k,ell(q,(.36,.25,.30),(.27,.15,.24)),.10); k=sm(k,ell(q,(.38,-.17,.30),(.24,.10,.22)),.08); k=np.maximum(k,-(np.linalg.norm(q-np.array([.42,.05,.42]),axis=-1)-.195))
    for i in range(5): a=.35+i*.62; k=sm(k,kegel(q,(math.sin(a)*.25,-.30,math.cos(a)*.25),(math.sin(a)*1.05,-.95,math.cos(a)*.95),.27,.20),.16)
    for i in range(3): k=sm(k,kegel(q,(.16+.10*i,.52+.12*i,.36-.10*i),(.20+.13*i,.78+.13*i,.42-.10*i),.055,.012),.05)
    return k
haut=lambda v,k=1.1: np.stack([(v[:,0]+v[:,2]*.7)/k,-v[:,1]/k],-1)
v,t=netz(krake,(-1.4,-1.3,-2.0),(1.4,2.8,1.4),.050,17000); dazu("k_kopf",v,t,haut(v))
v,t,uv=gitter(kugel,36,24); t=putz(v,t); dazu("k_auge",v,t,np.stack([.5+v[:,0]*.5*(np.where(v[:,2]>0,1,2-0*v[:,2])),.5-v[:,1]*.5],-1),0)                   # Pupille nach +Z
v,t,uv=gitter(lambda U,W:kugel(U*.5,W),24,16); v=v[:,[0,2,1]]*[1,1,1]; v[:,1]=np.abs(v[:,1]); v2,t2,u2=doppelt(v,t,haut(v,.9),(0,0,0)); v2=v2*np.r_[np.full(len(v),1.0),np.full(len(v),.95)][:,None]; f_=(np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])*v[t].mean(1)).sum(); dazu("k_lid",v2,t2 if f_>0 else t2[:,::-1],u2)                    # obere Halbschale
sg=dreh([(.86,-.06),(1.0,.02),(1.03,.12),(.99,.5),(.955,.9),(.93,1.0),(.84,1.05)],22); N=[sg]                                   # Armglied mit Saugnäpfen auf +Z
for s in(-1,1):
    for j in(0,1): R=ry(s*24)@rx(90); c=ry(s*24)@np.array([0,0,.97]); N.append(lage(dreh([(.20,0),(.27,.10),(.25,.17),(.16,.17),(.10,.08)],12),R,c+[0,.27+.5*j,0]))
v,t=ver(*N); dazu("k_glied",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/(2*np.pi)*2+.5,-v[:,1]*.5+.0],-1))

# ---------- Hai: Nase nach +Z, Maul zwischen z=.25 und .98 ----------
ZR=np.array([(-2.35,.045),(-2.0,.085),(-1.5,.17),(-1.0,.28),(-.5,.38),(0,.445),(.4,.42),(.75,.31),(1.0,.18),(1.16,.05),(1.22,.0)]); rad=lambda z: np.interp(z,ZR[:,0],G(np.interp(np.linspace(-2.4,1.3,400),ZR[:,0],ZR[:,1]),7)[np.linspace(0,399,11).astype(int)] if False else ZR[:,1])
_z=np.linspace(-2.5,1.35,600); _r=G(np.interp(_z,ZR[:,0],ZR[:,1]),9); rad=lambda z: np.interp(z,_z,_r)
def finne(d,z,u,vorn,hinten,ende,dick): return np.maximum(np.maximum((np.abs(d)-dick*(1-.85*u))*1.0,np.maximum((z-vorn)*.72,(hinten-z)*.8)),ende)
def hai(p):
    x,y,z=p[...,0],p[...,1],p[...,2]; r_=rad(z); k=np.hypot(x/1.02,y-.04*np.clip(z,0,2)-.0)-r_; k=k*.80; k=np.maximum(k,z-1.2)
    u=np.clip((y-.30)/.66,0,1); return sm(k,np.maximum(finne(x,z,u,.12-.62*u,-.40-.13*u**2,y-.95,.034),.2-y),.045)
maul=lambda p: p[...,1]+.115+.10*(p[...,2]-.3)-.12*np.clip(p[...,2]-.75,0,1)                              # Maulspalte: darüber Oberkiefer
hoehle=lambda p: np.maximum(ell(p,(0,-.13,.52),(.325,.17,.52)),hai(p)+.052)                       # die Kieferwand bleibt stehen
def rumpf(p): z=p[...,2]; a=np.maximum(hai(p),-hoehle(p)); return np.maximum(np.maximum(a,-(z+.72)),np.minimum(-maul(p),1e3)*np.where(z>.18,1,-1)*0+np.where(z>.18,-maul(p),-1))
def kiefer(p): z=p[...,2]; a=np.maximum(hai(p),-hoehle(p)); return np.maximum(np.maximum(a,maul(p)+.012),.18-z)
def huv(v): r_=np.maximum(rad(v[:,2]),.05); return np.stack([v[:,2]/1.6,np.clip(.5-.47*v[:,1]/r_,.01,.99)],-1)
v,t=netz(rumpf,(-.6,-.6,-.8),(.6,1.05,1.3),.034,17000); dazu("h_rumpf",v,t,huv(v))
v,t=netz(kiefer,(-.55,-.6,.1),(.55,.2,1.25),.026,7000); dazu("h_kiefer",v,t,huv(v))
teil_=lambda a,b: (lambda p: np.maximum(np.maximum(hai(p),p[...,2]-b),a-p[...,2]))
v,t=netz(teil_(-1.42,-.62),(-.5,-.5,-1.5),(.5,.6,-.5),.040,3500); dazu("h_schwanz1",v,t,huv(v))
def heck(p):
    x,y,z=p[...,0],p[...,1],p[...,2]; k=np.maximum(np.maximum(hai(p),z+1.32),-2.28-z); u=np.clip(y/1.02,0,1); w=np.clip(-y/.66,0,1); f=np.where(y>0,finne(x,z,u,-1.92-.98*u,-2.30-.60*u**1.2,y-1.0,.030),finne(x,z,w,-1.92-.62*w,-2.30-.26*w**1.2,-y-.65,.030)); return sm(k,f,.04)
v,t=netz(heck,(-.4,-.8,-3.1),(.4,1.1,-1.25),.034,5000); dazu("h_schwanz2",v,t,huv(v))
def flosse(p): x,y,z=p[...,0],p[...,1],p[...,2]; u=np.clip(x/1.0,0,1); return finne(y,z,u,.24-.88*u**1.25,-.26-.42*u**1.8,np.maximum(x-.985,-x-.05),.036)
v,t=netz(flosse,(-.1,-.08,-1.2),(1.05,.08,.35),.022,3000); dazu("h_flosse",v,t,np.stack([v[:,0]*.6,.12+0*v[:,0]+v[:,2]*.06],-1))
def rand_(a,oben):                                                                              # Kieferrand unter Winkel a
    d=np.array([math.sin(a),0,math.cos(a)]); c=np.array([0,0,.50]); lo,hi=0,.95
    for _ in range(30):
        m=(lo+hi)/2; p=c+d*m; p[1]=-.115-.10*(p[2]-.3)+.12*max(p[2]-.75,0); lo,hi=(m,hi) if hai(p[None])[0]<0 else (lo,m)
    p=c+d*lo; p[1]=-.115-.10*(p[2]-.3)+.12*max(p[2]-.75,0); return p,d
for n_,s in(("h_zahn_o",-1),("h_zahn_u",1)):
    N=[]
    for reihe in range(3):
        for i in range(25):
            a=(-1+2*(i+.5*(reihe%2))/24.5)*2.05; p,d=rand_(a,s<0); g=(.072 if s<0 else .060)*(1.12-.35*abs(a)/2.05)*(1-.14*reihe); q=np.array([math.cos(a),0,-math.sin(a)]); u=np.array([0,s,0])-d*(.10+.34*reihe); u/=np.linalg.norm(u); o=p-d*(.022+.036*reihe)-np.array([0,s*.012,0])
            w=np.cross(q,u); N.append(huelle_(np.array([o-q*g*.52-w*.012,o+q*g*.52-w*.012,o-q*g*.52+w*.012,o+q*g*.52+w*.012,o-q*g*.30+u*g*.75-w*.008,o+q*g*.30+u*g*.75+w*.008,o+u*g*1.75])))
    v,t=ver(*N); hart(n_,v,t)
def lippe_(oben): P_=[(lambda p,d: p-d*.030+np.array([0,.004 if oben else -.010,0]))(*rand_(a,oben)) for a in np.linspace(-2.25,2.25,60)]; return schlauch(P_,np.r_[.004,.018,np.full(56,.024),.018,.004],8)     # wulstige Lippe über der Schnittkante
innen=lambda p: np.maximum(np.abs(hoehle(p)+.014)-.013,hai(p)+.012)
v,t=netz(lambda p: np.maximum(innen(p),np.where(p[...,2]>.18,-maul(p),-1)),(-.5,-.5,-.1),(.5,.3,1.2),.026,5000); v,t=ver((v,t),lippe_(True)); dazu("h_gaumen",v,t,plan_uv(v,.5,.5))
v,t=netz(lambda p: np.maximum(np.maximum(innen(p),maul(p)+.014),.18-p[...,2]),(-.5,-.5,.1),(.5,.2,1.2),.026,3500); z_=netz(lambda p: np.maximum(ell(p,(0,-.235,.48),(.16,.045,.30)),hai(p)+.035),(-.3,-.5,.0),(.3,-.1,1.),.03,1500); v,t=ver((v,t),z_,lippe_(False)); dazu("h_schlund",v,t,plan_uv(v,.5,.5))
def auf(z,w,d=.012):                                                                            # Punkt auf der Haut: Winkel w ab Bauch, seitlich
    lo,hi=0,1.; e=np.array([math.sin(w),-math.cos(w),0]); c=np.array([0,0,z])
    for _ in range(26): m=(lo+hi)/2; lo,hi=(m,hi) if hai((c+e*m)[None])[0]<d else (lo,m)
    return c+e*lo
N=[]
for s in(-1,1):
    M_=[1,1,1] if s>0 else [-1,1,1]
    def linie(L,r_=.011): P_=np.array([auf(z,w) for z,w in L])*M_; N.append(schlauch(P_,np.r_[.002,np.full(len(P_)-2,r_),.002],5))
    for i in range(5): linie([(.20-.075*i-.05*math.sin(u*math.pi),1.15+.75*u) for u in np.linspace(0,1,10)],.014)
    linie([(1.02-.06*j-0*j,1.95+.22*math.sin(j*.55)) for j in range(28)]); linie([(.70-.09*j,2.35+.16*math.sin(j*.8+1)) for j in range(15)])
    for i in range(6): linie([(-.05-.10*i+.045*math.cos(u*5.2)*(1-u*.7),1.62+.16*math.sin(u*5.2)*(1-u*.7)) for u in np.linspace(0,1,12)],.009)
einfarbig("h_linien",*ver(*N))
N=[lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,14,10)),None,np.array(auf(.80,2.02,-.004))*[s,1,1],(.026,.036,.040)) for s in(-1,1)]; einfarbig("h_auge",*ver(*N))
N=[lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,12,8)),None,np.array(auf(.80,2.02,.012))*[s,1,1],(.018,.031,.011)) for s in(-1,1)]; einfarbig("h_pupille",*ver(*N))

# ---------- Dreizack, Korallenkrone, Flaschenpost ----------
def zacke(s): return [klinge_(np.array([3.05,3.25,3.9,4.25,4.8]),np.array([.10,.16,.12,.17,.004]),np.array([.07,.09,.07,.08,.002])*1.)] if s==0 else [schlauch([(0,2.70,0),(s*.32,2.62,0),(s*.62,2.82,0),(s*.70,3.2,0),(s*.62,3.75,0)],[.10,.10,.095,.085,.07],8),lage(klinge_(np.array([0,.18,.46,.95]),np.array([.08,.16,.12,.003]),np.array([.07,.08,.06,.002])),None,(s*.62,3.6,0)),huelle_(np.array([(s*.66,3.55,-.03),(s*.66,3.55,.03),(s*.98,3.30,0),(s*.70,3.82,0),(s*.62,3.7,0)]))]
N=[dreh([(.055,-3.0),(.10,-2.9),(.115,-2.75),(.075,-2.6),(.080,2.2),(.12,2.3),(.15,2.45),(.13,2.6),(.17,2.72),(.10,2.95),(.06,3.2)],14)]+zacke(0)+zacke(1)+zacke(-1)
for i in range(9): N.append(lage(dreh([(.082,-.03),(.108,0),(.082,.03)],12),None,(0,-2.2+.18*i if i<4 else .4+.22*i,0)))
N+= [lage(kranz(.20,.29,.05,.02,28),None,(0,2.72,0))]; glatt("dreizack",*ver(*N),1.1)
einfarbig("dreizackstein",*ver(lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,14,10)),None,(0,2.72,0),(.19,.19,.12))))
N=[schlauch([(.092*math.sin(u*17+o),-.55+1.05*u+.35,.092*math.cos(u*17+o)) for u in np.linspace(0,1,60)],.017,5) for o in(0,np.pi)]+[schlauch([(s*(.62+.075*math.sin(u*3)),2.88+.75*u,.075) for u in np.linspace(0,1,8)],.014,4) for s in(-1,1)]+[schlauch([(.0+.03*math.sin(u*9),3.3+1.1*u,.10-.05*u) for u in np.linspace(0,1,10)],.014,4)]; einfarbig("dreizackband",*ver(*N))
# Krone: Reif auf Höhe .35, Kopfbreite 1.2
N=[lage(kranz(.86,.93,.07,.025,48),rx(90),(0,.33,0),(1,1,.92))]
for i in range(9): a=(i-4)*.36+np.pi; h=.62-.055*abs(i-4); o=np.array([math.sin(a)*.90,.36,math.cos(a)*.83]); N+=[lage(klinge_(np.array([0,.16,h*.62,h]),np.array([.06,.11,.07,.003]),np.array([.03,.045,.035,.002])),ry(math.degrees(a))@rx(9),o)]
N+=[lage(kranz(.10,.15,.04,.015,20),None,(0,.40,-.87))]; glatt("krone",*ver(*N),.7)
L=[]; r=np.random.default_rng(21)
for i in range(10): a=(i-4.5)*.36+np.pi; ast(np.array([math.sin(a)*.88,.36,math.cos(a)*.80]),np.array([math.sin(a)*.35,1,math.cos(a)*.35]),.20,.036,2,r,L)
v,t=ver(*L); dazu("kronenkoralle",v,t,plan_uv(v,.4,.4))
v,t=ver(lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,14,10)),None,(0,.40,-.88),(.09,.09,.06)),*[lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,10,8)),None,(math.sin(a)*.94,.33,math.cos(a)*.865),(.05,.05,.05)) for a in np.arange(12)/12*2*np.pi+.26]); einfarbig("kronenperlen",v,t)
v,t=lage(dreh([(.9,-2.6),(1.22,-2.45),(1.3,-2.1),(1.3,1.1),(1.2,1.6),(.75,2.05),(.46,2.35),(.42,3.0),(.52,3.05),(.52,3.25),(.40,3.27)],40),rx(90)); glatt("flasche",v,t,2.)
L=[lage(kranz(.50,.56,.05,.02,30),None,(0,0,3.12)),lage(kranz(1.27,1.325,.03,.012,40),None,(0,0,1.15)),lage(kranz(1.27,1.325,.03,.012,40),None,(0,0,-2.1))]+[schlauch([(1.31*math.sin(a),1.31*math.cos(a),z) for z in np.linspace(z0,z1,6)],[.004,.035,.04,.04,.035,.004],5) for a,z0,z1 in((.55,-1.9,.9),(.78,-1.2,.2),(-2.3,-1.7,.7))]; einfarbig("flaschenkante",*ver(*L))
v,t=lage(dreh([(.36,2.85),(.40,2.95),(.40,3.55),(.34,3.62)],20),rx(90)); glatt("korken",v,t,.8)
v,t,uv=gitter(lambda U,W:(lambda a,z:np.stack([1.24*np.sin(a)*np.where(np.cos(a)>.05,1,1),np.minimum(-1.24*np.cos(a),-.35+.06*np.sin(z*5)),z],-1))(U*2*np.pi,W*3.9-2.4),36,20); dazu("flaschenwasser",v,putz(v,t),np.stack([v[:,0]/3,v[:,2]/3],-1))
# ---------- Wasserkrone, Wassersäule, Brocken ----------
def krone_(U,W): a=U*2*np.pi; k=(.5+.5*np.cos(a*17+.6*np.sin(a*3)))**2.2; k2=.7+.3*np.sin(a*4+1); h=(.42+.40*k*k2)*W; r_=.72+.10*W+.42*W**2.2*(1+.25*k); return np.stack([r_*np.sin(a),h,r_*np.cos(a)],-1)
v,t,uv=gitter(krone_,208,12); v,t,uv=doppelt(v,t,uv,(0,0,0)); n_=len(v)//2; v[n_:,[0,2]]*=.955; f_=(np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])*v[t].mean(1)*[1,0,1])[:len(t)//2].sum(); dazu("wasserkrone",v,t if f_>0 else t[:,::-1],uv*[8,1])
r=np.random.default_rng(31); N=[blob((math.sin(a)*1.12*q,h,math.cos(a)*1.12*q),(g,)*3,7,5) for a,h,g,q in((r.uniform(0,6.28),r.uniform(.35,1.05),r.uniform(.015,.045),r.uniform(.8,1.15)) for _ in range(110))]; v,t=ver(*N); dazu("tropfen",v,t,plan_uv(v,1,1),2)
def saeul(U,W): a=U*2*np.pi; r_=(1.0-.62*W**.6+.30*np.clip(W-.75,0,1)*4*(W-.75))*(1+.10*np.sin(a*7+W*9)+.05*np.sin(a*13-W*17)); return np.stack([r_*np.sin(a),W+.06*np.sin(a*5)*W,r_*np.cos(a)],-1)
v,t,uv=gitter(saeul,72,26); t=putz(v,t); dazu("wassersaeule",v,t,uv*[5,2])
huelle("brocken",7,22,(1,.55,.9),lambda p:np.stack([p[:,0]+p[:,2],p[:,1]],-1)/2.4)

# ================= Texturen =================
def pfl(n,seed,fx,fy): return kachel(n,n,seed,fx,fy)
def zellen(n,k,seed):                                                                          # nahtlose Zellen: Abstand zur Kante
    from scipy.spatial import cKDTree
    p=np.random.default_rng(seed).uniform(0,n,(k,2)); y,x=np.mgrid[0:n,0:n]; d=cKDTree(p,boxsize=n).query(np.stack([x,y],-1).reshape(-1,2),2)[0].reshape(n,n,2); return (d[...,1]-d[...,0])/n*math.sqrt(k)
n=512; f,g=pfl(n,1,4,4),pfl(n,2,9,9); z=zellen(n,46,3)+.05*g; b=rampen(np.clip(.5+.22*f+.08*g,0,1),[(0,'04283c'),(.35,'08506c'),(.65,'0c7c94'),(1,'2cb4bc')]); sa=np.clip((.10-z)*16,0,1)*np.clip(.35+.55*f,0,1); b=mische(b,C('d8fff8'),sa); b=mische(b,C('58d8d4'),np.clip((.2-z)*7,0,1)*.4); tex("wasser",b)
z=zellen(n,30,5)+.05*pfl(n,6,8,8); b=rampen(np.clip(.5+.2*pfl(n,7,3,3),0,1),[(0,'0c6c98'),(1,'2cb0c8')]); b=mische(b,C('d8fff8'),np.clip((.13-z)*9,0,1)*.9); b=mische(b,C('64dce0'),np.clip((.30-z)*4,0,1)*.4); tex("unterseite",b)
alpha("kaustik",np.clip((.13-z)*9,0,1)*.9+np.clip((.3-z)*3,0,1)*.25)
y,x=(np.mgrid[0:n,0:n]+.5)/n; f=rausch2(n,n,11,26,46,4); w=np.sin(2*np.pi*(x*9+.10*f)); w2=np.sin(2*np.pi*(x*23+.16*f)); hh_=1-np.abs(((y*2)%1)*2-1)                 # Streifen der Woge
b=rampen(np.clip(.44+.24*w+.12*w2,0,1),[(0,'08306c'),(.3,'0c5ca0'),(.55,'1c94c4'),(.8,'5cd4dc'),(1,'d4fcf4')]); li=np.clip(1-np.abs(y-LP-.10)/.12,0,1); b=mische(b,C('58f0dc'),li*.62*(.75+.25*w)); b=mische(b,C('083060'),np.clip((y-.93)*9,0,1)*.35); b=mische(b,C('f4fffc'),np.clip((np.abs(w)-.955)*30,0,1)*.75); b=mische(b,C('f0fffc'),np.clip((np.exp(-((y-LP+.02)/.030)**2)*1.5+.35*f*np.exp(-((y-LP+.02)/.09)**2)-.25)*2,0,1)); b=mische(b,C('e8fffa'),np.clip(.9*rausch2(n,n,12,14,14,4)-1.45,0,1)); tex("woge_t",b)
b=rampen(np.clip(.6+.2*rausch2(256,256,14,18,18,4),0,1),[(0,'6cbccc'),(.5,'a4dce0'),(1,'d8f4f4')]); tex("schaum_t",b)
f=rausch2(256,256,15,9,30,4); b=rampen(np.clip(.5+.26*f,0,1),[(0,'1890b0'),(.45,'58d0dc'),(.75,'c0f8f4'),(1,'ffffff')]); tex("spritz_t",b)
n=512; f,g=rausch2(n,n,21,60,60,6),rausch2(n,n,22,8,8,3); ad=np.clip(1-np.abs(np.sin(f*2.1+.4*g))*7,0,1); b=rampen(np.clip(.6+.17*f+.05*g,0,1),[(0,'8ca8a8'),(.5,'d4dcd0'),(1,'fcf8ec')]); b=mische(b,C('7c9898'),ad*.55); y,x=np.mgrid[0:n,0:n]; fu=np.minimum(np.minimum(x%256,256-x%256),np.minimum(y%256,256-y%256)); bl=((x//256+y//256)%2)[...,None]; b=b*(1-.07*bl); b=mische(b,C('3c5c60'),np.clip((4-fu)/3,0,1)*.85); b=mische(b,C('5c9c84'),np.clip(rausch2(n,n,23,34,34,5)-.75,0,1)*.7); tex("marmor",b)
b=rampen(np.clip(.6+.17*f+.05*g,0,1),[(0,'90acac'),(.5,'dce0d4'),(1,'fffaf0')]); b=mische(b,C('80a0a0'),ad*.5); b=mische(b,C('4c9484'),np.clip(rausch2(n,n,24,26,60,5)-.6,0,1)*.8); s=np.clip(rausch2(n,n,25,5,5,2)-2.0,0,1); b=mische(b,C('f8f4e4'),s*2); tex("saeule_t",b)
f=rausch2(n,n,27,46,46,6); ri=np.sin((np.mgrid[0:n,0:n][0]/n*2*np.pi*12)+f*1.3); b=rampen(np.clip(.52+.16*f+.13*ri,0,1),[(0,'6c7c6c'),(.4,'b8a880'),(.75,'e8d8a4'),(1,'fcf4cc')]); b=mische(b,C('b85c74'),np.clip(rausch2(n,n,28,16,16,4)-1.25,0,1)*.8); b=mische(b,C('3c8c84'),np.clip(rausch2(n,n,29,30,30,4)-.9,0,1)*.7); tex("sandgrund",b)
# Bodenmosaik: Dreizack, Wellen, Krakenarme
def mosaik():
    N_=512; k=2; im=Image.new("RGB",(N_*k,)*2,(214,206,184)); d=ImageDraw.Draw(im); c=N_*k/2; K=lambda r_,f_: d.ellipse([c-r_*c,c-r_*c,c+r_*c,c+r_*c],fill=f_)
    for r_,f_ in((1.,(26,70,104)),(.965,(232,186,84)),(.93,(20,96,130)),(.76,(236,228,204)),(.73,(200,74,60)),(.70,(16,74,110))): K(r_,f_)
    for i in range(20):
        a=i/20*2*math.pi; P_=[(c+c*(.775+.12*u*0+.115*(.5+.5*math.sin(u*math.pi*1.0)) )*math.cos(a+.30*u),c+c*(.775+.115*math.sin(u*math.pi))*math.sin(a+.30*u)) for u in np.linspace(0,1,14)]; d.line(P_,fill=(240,250,240),width=int(.022*c),joint="curve"); q=a+.23; r_=.835; d.arc([c+c*r_*math.cos(q)-.036*c,c+c*r_*math.sin(q)-.036*c,c+c*r_*math.cos(q)+.036*c,c+c*r_*math.sin(q)+.036*c],0,300,fill=(240,250,240),width=int(.016*c))
    for i in range(8):
        a=i/8*2*math.pi+.39; P_=[]
        for u in np.linspace(0,1,40): r_=.16+.50*u; b_=a+.75*math.sin(u*3.4)*u; P_.append((c+c*r_*math.cos(b_),c+c*r_*math.sin(b_)))
        for j,(x_,y_) in enumerate(P_): w_=c*(.062*(1-j/46)); d.ellipse([x_-w_,y_-w_,x_+w_,y_+w_],fill=(196,62,74))
        for j,(x_,y_) in enumerate(P_[::3]): w_=c*.020*(1-j/16); d.ellipse([x_-w_,y_-w_,x_+w_,y_+w_],fill=(255,196,150))
    K(.215,(232,186,84)); K(.19,(16,74,110)); go=(255,214,110)
    d.line([(c,c+.16*c),(c,c-.10*c)],fill=go,width=int(.022*c)); [d.line([(c+x_*c,c-.02*c),(c+x_*c,c-.13*c)],fill=go,width=int(.018*c)) for x_ in(-.07,0,.07)]; d.line([(c-.07*c,c-.02*c),(c+.07*c,c-.02*c)],fill=go,width=int(.018*c))
    a=np.array(im.resize((N_,N_),Image.LANCZOS)).astype(float); y,x=np.mgrid[0:N_,0:N_]; s=zellen(N_,2600,40); a=a*(1+.09*rausch2(N_,N_,41,2,2,2))[...,None]; return mische(np.clip(a,0,255),C('24383c'),np.clip((.10-s)*9,0,1)*.65)
tex("mosaik",mosaik())
n=256; y,x=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(x,y); W_=np.arctan2(y,x); b=rampen(np.clip(R_+.05*np.sin(W_*9)+.03*np.sin(W_*21),0,1),[(0,'000408'),(.55,'010a14'),(.8,'04283c'),(.93,'0c4c5c'),(1,'2c7078')]); tex("abgrund",b)
def korallentex(name,a,b_,c_,seed): f=rausch2(128,128,seed,10,10,4); q=rausch2(128,128,seed+1,2.2,2.2,1); b=rampen(np.clip(.5+.26*f,0,1),[(0,a),(.55,b_),(1,c_)]); tex(name,mische(b,C('fff4e0'),np.clip(q-1.35,0,1)*1.6))
korallentex("korall_rot",'8c1c34','e8444c','ff8c74',50); korallentex("korall_lila",'4c1c7c','a044cc','e88cf4',52); korallentex("korall_gelb",'a45410','f4a42c','ffe06c',54); korallentex("korall_gruen",'0c5c5c','1cb494','8cf4c0',56)
yy=np.linspace(0,1,128)[:,None]; b=rampen(np.clip(np.repeat(yy,32,1)+.06*rausch2(128,32,58,3,12,3),0,1),[(0,'ffd4f4'),(.25,'ff74b4'),(.7,'b43c9c'),(1,'5c1c6c')]); tex("anemone_t",b)
xx=np.linspace(-1,1,32)[None]; b=rampen(np.clip(.5+.25*rausch2(128,32,59,4,16,3)-.5*np.exp(-(xx/.12)**2),0,1),[(0,'0c4434'),(.5,'2c8c4c'),(1,'b4dc5c')]); tex("tang_t",b)
def fischtex(name,a,b_,c_,st):
    y,x=(np.mgrid[0:64,0:96]+.5)/[[[64]],[[96]]]; s=np.sin((x*st+.10*np.sin(y*6))*2*np.pi)>.15; b=np.where(s[...,None],C(a),C(b_)); b=mische(b,C(c_),np.clip((.30-x)*8,0,1)*.9); b=mische(b,C('ffffff'),np.clip((y-.66)*4,0,1)*.45); q=np.hypot((x-.895)/.030,(y-.45)/.050); b=mische(b,C('ffffff'),np.clip((1.45-q)*4,0,1)); tex(name,mische(b,C('081018'),np.clip((.85-q)*5,0,1)))
fischtex("fisch1",'ff7c24','fff4e4','ffb02c',2.6); fischtex("fisch2",'2458e4','28a4f4','ffd834',1.4); fischtex("fisch3",'74f4e4','28b4c8','e4fffa',4.)
yy,xx=(np.mgrid[0:64,0:64]+.5)/64; b=rampen(np.clip(yy+.16*np.cos(xx*2*np.pi),0,1),[(0,'fff0ff'),(.3,'f4a4f4'),(.62,'9c64ec'),(.9,'48c8f4'),(1,'dcffff')]); tex("qualle_t",b)
n=512; f,g=rausch2(n,n,61,40,40,6),rausch2(n,n,62,7,7,3); b=rampen(np.clip(.48+.19*f+.07*g,0,1),[(0,'240828'),(.35,'5c1440'),(.65,'a42c4c'),(1,'e8745c')]); r=np.random.default_rng(63); y,x=np.mgrid[0:n,0:n]
for i in range(90): a_,b_=r.uniform(0,n,2); g_=r.uniform(5,17); q=np.hypot((x-a_+n/2)%n-n/2,(y-b_+n/2)%n-n/2)/g_; b=mische(b,C('ffb878'),np.exp(-((q-.8)/.16)**2)*.75); b=mische(b,C('3c0c34'),np.clip((.6-q)*4,0,1)*.7)
tex("krake_t",b)
b=b*.95; xx=(x/n*2)%1; nap=np.clip((.16-np.abs(xx-.5))*9,0,1); b=mische(b,C('f4c4ac'),nap*.8); tex("krakenarm",b[::2,::2])
n=256; y,x=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(x,y); W_=np.arctan2(y,x); f=np.sin(W_*46+3*np.sin(W_*7))+.6*np.sin(W_*87); b=rampen(np.clip(R_/.62+.07*f*np.clip(R_*2,0,1),0,1),[(0,'fff484'),(.45,'ffb41c'),(.8,'e45c0c'),(1,'6c1408')]); b=mische(b,C('f0dcc0'),np.clip((R_-.62)*22,0,1)); b=mische(b,C('b43c30'),np.clip((R_-.70)*3,0,1)*np.clip(.5+.5*np.sin(W_*23+5*np.sin(R_*9)),0,1)**3); pu=np.hypot(x/.44,y/(.15+.05*np.cos(x*3)))+.10*np.cos(x*10); b=mische(b,C('080208'),np.clip((1-pu)*8,0,1)); b=mische(b,C('ffffff'),np.clip((.10-np.hypot(x+.20,y+.24))*24,0,1)); tex("krakenauge",b)
f=rausch2(256,512,71,30,16,5); y=(np.mgrid[0:256,0:512][0]+.5)/256; l=np.clip((y+.035*f-.56)*16,0,1); b=rampen(np.clip(.45+.18*f-.5*(y-.2),0,1),[(0,'142c44'),(.5,'2c5874'),(1,'6ca0ac')]); b=mische(b,rampen(np.clip(.7+.15*f,0,1),[(0,'b0c4c8'),(1,'fcfcf4')])*1.,l); r=np.random.default_rng(72); im=Image.new("L",(1024,512),0); d=ImageDraw.Draw(im)
for i in range(16): a_,b_=r.uniform(0,1024),r.uniform(40,300); q=r.uniform(-.5,.5); l_=r.uniform(40,130); [d.line([(a_+j*9,b_+j*3),(a_+j*9+l_*math.cos(q),b_+j*3+l_*math.sin(q))],fill=255,width=4) for j in range(int(r.integers(1,4)))]
b=mische(b,C('b4d4d8'),np.array(im.resize((512,256),Image.LANCZOS))/255.*.75); tex("hai_t",b)
b=rampen(np.clip(.5+.2*rausch2(128,128,74,14,14,4)+.18*np.sin(np.mgrid[0:128,0:128][0]/128*2*np.pi*6),0,1),[(0,'5c0818'),(.5,'c42c40'),(1,'ff8078')]); tex("rachen_t",b)
yy=np.linspace(0,1,64)[:,None]; tex("zahn_t",rampen(np.clip(np.repeat(yy,16,1),0,1),[(0,'ffffff'),(.6,'fcf4dc'),(1,'e4b890')]))
f=rausch2(256,256,76,22,22,4); y,x=np.mgrid[0:256,0:256]/256.; tex("gold",rampen(np.clip(.50+.13*f+.10*np.sin(x*6.28*2+f*.6),0,1),[(0,'5c3408'),(.35,'b87418'),(.6,'f0b840'),(.85,'ffe48c'),(1,'fff8dc')]))
y,x=(np.mgrid[0:128,0:256]+.5)/[[[128]],[[256]]]; b=rampen(np.clip(.5+.42*np.cos(x*2*np.pi*14)+.08*np.sin(y*40),0,1),[(0,'e87c94'),(.5,'ffc4c0'),(1,'fff4e8')]); tex("muschel_t",mische(b,C('fff0d8'),np.clip((.35-y)*3,0,1)))
tex("glas",rampen(np.clip(.6+.2*rausch2(64,64,78,20,20,3),0,1),[(0,'7cd8c4'),(1,'e0fff4')])); tex("kork_t",rampen(np.clip(.5+.25*rausch2(64,64,79,4,4,3),0,1),[(0,'7c4c24'),(1,'e0b078')]))
# Himmel: Sturm und Abend danach
hb,hh=1024,512; Y,X=(np.mgrid[0:hh,0:hb]+.5)/[[[hh]],[[hb]]]; ho=np.clip((1-Y*2)*1.1,0,1); f=rausch2(hh,hb,91,64,17,6); q=np.clip(.5+.28*f,0,1)
b=rampen(ho,[(0,'5c9490'),(.06,'387478'),(.2,'1c4454'),(.5,'102838'),(1,'08141f')]); b=mische(b,rampen(q,[(0,'08141f'),(.5,'1c3c4c'),(.8,'4c7c84'),(1,'98c4bc')]),np.clip(ho*7,0,1)*.8); T["himmel_t"]=(b,None)
f=rausch2(hh,hb,93,90,12,6); b=rampen(ho,[(0,'fff0a4'),(.05,'ffc05c'),(.13,'ff8454'),(.26,'e85c78'),(.45,'8c54a8'),(.7,'3c50a4'),(1,'182c74')]); q=np.clip(.55*f-.10,0,1)*np.clip(ho*8,0,1)*np.clip(1.15-ho*1.1,0,1); b=mische(b,rampen(np.clip(ho*1.6,0,1),[(0,'fff8c4'),(.4,'ffa484'),(1,'c47cc4')]),q); T["himmel_m"]=(b,None)
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(Y,X); ALT=.03
alpha("schein",np.clip(1-R_,0,1)**2.2); alpha("funkel",np.clip(np.clip(ALT/(np.abs(X)+.02)*(1-np.abs(Y))**3+ALT/(np.abs(Y)+.02)*(1-np.abs(X))**3,0,1)*np.clip(1.05-R_,0,1)*np.clip((.98-R_)*2.5,0,1)+np.clip(1-R_*3,0,1),0,1))
r=np.random.default_rng(8); s=np.zeros((n,n))
for i in range(60): a=r.uniform(-np.pi,np.pi); s+=np.exp(-(np.angle(np.exp(1j*(W_-a)))/r.uniform(.006,.03))**2)*np.clip(1-R_/r.uniform(.6,1),0,1)*r.uniform(.4,1)
alpha("strahlen",s*np.clip(R_*4,0,1)+np.clip(1-R_*3,0,1)); alpha("ring",np.clip(np.exp(-((R_-.88)/.035)**2)+.25*np.exp(-((R_-.66)/.03)**2),0,1)*(R_<.985)); alpha("sonne",np.clip(np.clip((.52-R_)*30,0,1)+np.clip(1-(R_-.5)/.5,0,1)**2.5*.6,0,1)*(R_<.99))
alpha("blase",np.clip(np.exp(-((R_-.90)/.05)**2)*.9+.10*(R_<.9)+np.clip(R_-.45,0,1)*.45*(R_<.9)+np.clip((.16-np.hypot((X+.42)/1.3,Y+.48))*12,0,1)*.9+np.clip((.07-np.hypot(X-.40,Y-.50))*14,0,1)*.6,0,1)*(R_<.985))
f=rausch2(n,n,33,30,26,6); alpha("dunst",np.clip((.55+.28*f)*np.clip(1.05-R_*1.05,0,1)**.8,0,1)*np.clip((1-R_)*5,0,1)); f=rausch2(n,n,34,22,22,6); alpha("gischt",np.clip((.98+.24*f-R_*1.35)*2.4,0,1)*np.clip((1-R_)*6,0,1))
f=rausch2(n,n,35,34,20,5); alpha("wolke",np.clip((.95+.34*f-np.hypot(X*1.05,Y*1.7))*2.2,0,1)*np.clip((1-np.abs(X))*5,0,1)*np.clip((1-np.abs(Y))*5,0,1))
Y1,X1=(np.mgrid[0:128,0:64]+.5)/[[[128]],[[64]]]; u=np.abs(X1*2-1); alpha("aura",(np.clip(1-u,0,1)**2.6*.8+np.exp(-(u/.10)**2)*.7)*np.clip(np.minimum(Y1,1-Y1)*9,0,1)); alpha("lichtschacht",np.clip(1-u,0,1)**1.3*np.clip(1-Y1,0,1)**.9*np.clip(Y1*12,0,1)*(.8+.2*rausch2(128,64,48,3,60,3).clip(-1,1)))
def blitz(d,k):
    r=np.random.default_rng(17)
    def zweig(x,y,x2,y2,w,t):
        P_=[(x,y)]
        for i in range(1,12): u=i/11; P_.append((x+(x2-x)*u+r.normal()*13*(u<1),y+(y2-y)*u))
        d.line([(a*k,b*k) for a,b in P_],fill=255,width=max(int(w*k),1),joint="curve")
        if t: [zweig(*P_[j],P_[j][0]+r.uniform(-90,90),min(P_[j][1]+r.uniform(60,150),500),w*.45,t-1) for j in(3,5,7)]
    zweig(120,0,140,508,7,2)
im=Image.new("L",(512,1024),0); blitz(ImageDraw.Draw(im),2); a=np.array(im.resize((256,512),Image.LANCZOS))/255.; alpha("blitz",np.clip(a+G(a,3)*1.2+G(a,10)*.9,0,1))
q=1-R_; hue=np.clip((R_-.70)/.26,0,1); b=rampen(hue,[(0,'9c4cf4'),(.2,'3c74ff'),(.4,'2ce0d0'),(.58,'7cf04c'),(.75,'fff04c'),(.88,'ff9c2c'),(1,'ff3c3c')]); T["regenbogen"]=(b,np.clip(np.minimum((R_-.70)*22,(.96-R_)*22),0,1)*.9)
def siegel(d,k):
    c=256*k
    for r_,w in((.985,.012),(.80,.010),(.76,.005),(.46,.012)): d.ellipse([c-r_*c,c-r_*c,c+r_*c,c+r_*c],outline=255,width=int(w*c))
    for i in range(18):
        a=i/18*2*math.pi; P_=[(c+c*(.825+.12*math.sin(u*math.pi))*math.cos(a+.33*u),c+c*(.825+.12*math.sin(u*math.pi))*math.sin(a+.33*u)) for u in np.linspace(0,1,12)]; d.line(P_,fill=255,width=int(.016*c),joint="curve"); q=a+.25; d.arc([c+c*.875*math.cos(q)-.04*c,c+c*.875*math.sin(q)-.04*c,c+c*.875*math.cos(q)+.04*c,c+c*.875*math.sin(q)+.04*c],0,290,fill=255,width=int(.012*c))
    for i in range(6):
        a=i/6*2*math.pi; e=lambda r_,w: (c+c*(r_*math.cos(a)-w*math.sin(a)),c+c*(r_*math.sin(a)+w*math.cos(a))); d.line([e(.46,0),e(.72,0)],fill=255,width=int(.014*c)); d.line([e(.66,-.07),e(.57,-.07),e(.57,.07),e(.66,.07)],fill=255,width=int(.014*c),joint="curve")
    for i in range(3): a=i/3*2*math.pi-math.pi/2; P_=[(c+c*.44*u*math.cos(a+2.6*(1-u)),c+c*.44*u*math.sin(a+2.6*(1-u))) for u in np.linspace(0,1,24)]; d.line(P_,fill=255,width=int(.024*c),joint="curve")
im=Image.new("L",(1024,1024),0); siegel(ImageDraw.Draw(im),2); a=np.array(im.resize((512,512),Image.LANCZOS))/255.; alpha("siegel",np.maximum(a,G(a,2)*1.4))
v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=2

if __name__=="__main__":
    schreiben(tuple(k for k in M if k in("meer","meer_u","riffboden","himmel","scheibe","flasche","flaschenwasser","schaum","tropfen","tang","qualle","wasserkrone","wassersaeule","fisch","k_auge","woge")))
    if len(sys.argv)>1:
        B_=[]
        for k,(rgb_,al) in T.items():
            h,w=rgb_.shape[:2]; a=np.ones((h,w)) if al is None else al; im=Image.fromarray(np.clip(rgb_*a[...,None],0,255).astype('uint8')); im.thumbnail((180,240)); q=Image.new("RGB",(186,262),(40,40,48)); q.paste(im,(3,16)); ImageDraw.Draw(q).text((3,2),k,fill=(255,255,255)); B_.append(q)
        S=Image.new("RGB",(186*11,262*((len(B_)+10)//11))); [S.paste(b,(i%11*186,i//11*262)) for i,b in enumerate(B_)]; S.save(sys.argv[1])
