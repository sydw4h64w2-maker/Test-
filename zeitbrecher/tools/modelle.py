"""Erzeugt alle 3D-Modelle und Texturen des Zeitbrechers als Luau-Module (src/daten/)."""
import base64, sys
from pathlib import Path
import numpy as np
from skimage.measure import marching_cubes
from PIL import Image
AUS = Path(__file__).resolve().parent.parent/"src"/"daten"; AUS.mkdir(parents=True, exist_ok=True)

# ---------- Rauschen ----------
def wellen(seed, n, f):
    r = np.random.default_rng(seed); d = r.normal(size=(n,3)); d /= np.linalg.norm(d,axis=1)[:,None]
    return d*f*r.uniform(.6,1.5,(n,1)), r.uniform(0,6.28,n)
def rausch(p, seed, f=1., n=14):
    k,ph = wellen(seed,n,f); o = np.zeros(p.shape[:-1])
    for a,b in zip(k,ph): o += np.sin(p@a+b)
    return o/np.sqrt(n)

# ---------- SDF ----------
def sm(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b*(1-h)+a*h-k*h*(1-h)
def kegel(p,a,b,ra,rb):
    a,b=np.array(a,float),np.array(b,float); ab=b-a
    t=np.clip(((p-a)@ab)/(ab@ab),0,1); return np.linalg.norm(p-a-t[...,None]*ab,axis=-1)-(ra+(rb-ra)*t)
def kasten(p,c,h,r):
    q=np.abs(p-np.array(c,float))-np.array(h,float)+r
    return np.linalg.norm(np.maximum(q,0),axis=-1)+np.minimum(q.max(-1),0)-r
def netz(f,lo,hi,d,grenze=12500):                                                                          # so fein wie erlaubt: höchstens 20.000 Dreiecke
    while True:
        v,t=netz1(f,lo,hi,d)
        if len(t)<=grenze: return v,t
        d*=max((len(t)/grenze*1.03)**.5,1.02)
def netz1(f,lo,hi,d):
    ax=[np.arange(l,h+d,d) for l,h in zip(lo,hi)]
    P=np.stack(np.meshgrid(*ax,indexing='ij'),-1); v,t,_,_=marching_cubes(f(P),0,spacing=(d,)*3)
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components                   # lose Krümel an dünnen Spitzen weg
    _,k=connected_components(coo_matrix((np.ones(len(t)),(t[:,0],t[:,1])),shape=(len(v),)*2),False); gr=np.bincount(k); gut=gr[k]>.04*len(v)
    neu=np.cumsum(gut)-1; t=neu[t[gut[t].all(1)]]; v=v[gut]
    v=v+np.array(lo); return v,aussen(v,t)
def aussen(v,t):
    vol=np.einsum('ij,ij->i',v[t[:,0]],np.cross(v[t[:,1]],v[t[:,2]])).sum()
    return t if vol>0 else t[:,::-1]
def normalen(v,t):
    n=np.zeros_like(v); c=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])
    for i in range(3): np.add.at(n,t[:,i],c)
    return n/np.maximum(np.linalg.norm(n,axis=1),1e-9)[:,None]
def plan_uv(v,sx,sy): return np.stack([(v[:,0]+v[:,2]*.8)/sx,-v[:,1]/sy],-1)

M={}
FL={}                                                                                          # 1 = harte Facetten, 2 = gleichmäßig beleuchtet
def dazu(name,v,t,uv,art=0): assert len(t)<=20000,(name,len(t)); assert np.isfinite(v).all() and np.isfinite(uv).all(),name; M[name]=(v,t,uv); FL[name]=art; print(name,len(v),len(t))
def kiste(name,v,t,k):                                                                         # Textur von allen Seiten auflegen, damit nichts verzerrt
    n=normalen(v,t); m=np.abs(n[t].mean(1))*[1,1,.8]; ax=m.argmax(1); vs,ts,uv,o=[],[],[],0; A=4*2*np.pi/18
    for a in range(3):
        q=t[ax==a]
        if not len(q): continue
        ix,inv=np.unique(q,return_inverse=True); p=v[ix]; vs.append(p); ts.append(inv.reshape(-1,3)+o); o+=len(ix)
        uv.append(np.stack([p[:,1] if a==0 else p[:,0],-p[:,1]*.7 if a==2 else p[:,2]],-1)*[k/A,k]*(1.5 if a==2 else 1))
    dazu(name,np.concatenate(vs),np.concatenate(ts),np.concatenate(uv))
def hart(name,v,t,uvf=None):                                                                   # jede Fläche einzeln
    p=v[t].reshape(-1,3); r=np.random.default_rng(3); lo,hi=v[:,1].min(),v[:,1].max(); uv=np.stack([np.tile([0.02,.98,.5],len(t)),1-(p[:,1]-lo)/(hi-lo)*.96-.02],-1) if uvf is None else uvf
    dazu(name,p,np.arange(len(p)).reshape(-1,3),uv,1)

def viele(liste):                                                                              # mehrere Kegelnetze zu einem
    vs,ts=[],[]; n=0
    for a,b,r,seg in liste:
        a,b=np.array(a,float),np.array(b,float); d=b-a; l=np.linalg.norm(d); d/=l; h=np.array([1,0,0]) if abs(d[1])>.8 else np.array([0,1,0]); e=np.cross(d,h); e/=np.linalg.norm(e); f=np.cross(d,e)
        w=np.arange(seg)/seg*2*np.pi; ring=np.cos(w)[:,None]*e+np.sin(w)[:,None]*f
        v=np.r_[a+ring*r,a+d*l*.55+ring*r*.6,[b],[a]]; i=np.arange(seg); j=(i+1)%seg
        t=np.r_[np.c_[i,j,j+seg],np.c_[i,j+seg,i+seg],np.c_[i+seg,j+seg,np.full(seg,2*seg)],np.c_[j,i,np.full(seg,2*seg+1)]]
        vs.append(v); ts.append(aussen(v-v.mean(0),t)+n); n+=len(v)
    return np.concatenate(vs),np.concatenate(ts)
from scipy.spatial import ConvexHull
def huelle(name,seed,n,st,uv=None):
    r=np.random.default_rng(seed); p=r.normal(size=(n,3)); p/=np.linalg.norm(p,axis=1)[:,None]; p=p*r.uniform(.75,1.1,(n,1))*st; h=ConvexHull(p); t=h.simplices.copy(); f=(np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]])*h.equations[:,:3]).sum(1)<0; t[f]=t[f][:,::-1]; hart(name,p,t,None if uv is None else uv(p[t].reshape(-1,3)))
def gitter(F,nu,nv,zu=True):
    u=np.linspace(0,1,nu+1); w=np.linspace(0,1,nv+1); U,W=np.meshgrid(u,w,indexing='ij'); v=F(U,W).reshape(-1,3)
    i=np.arange(nu)[:,None]*(nv+1)+np.arange(nv)[None]; i=i.ravel()
    t=np.concatenate([np.stack([i,i+nv+1,i+nv+2],-1),np.stack([i,i+nv+2,i+1],-1)]); return v,t,np.stack([U.ravel(),W.ravel()],-1)
def putz(v,t): # entartete Dreiecke raus
    a=np.linalg.norm(np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]),axis=1); return aussen(v,t[a>1e-9])
def kugel(U,W): a,b=U*2*np.pi,W*np.pi; return np.stack([np.sin(b)*np.cos(a),np.cos(b),np.sin(b)*np.sin(a)],-1)
v,t,uv=gitter(kugel,40,20); dazu("kugel",v,putz(v,t),uv)
def stern(U,W):
    k=kugel(U,W); a=np.abs(k); s=.62; r=(a[...,0]**s+a[...,1]**s+a[...,2]**s)**(-1/s); return k*r[...,None]*np.array([1,1.35,1])
v,t,uv=gitter(stern,24,16); dazu("stern",v,putz(v,t),uv)
def linse(U,W): k=kugel(U,W); y=k[...,1]; b=.5*(1-np.abs(y))**.9; h=np.hypot(k[...,0],k[...,2])+1e-9; return np.stack([k[...,0]/h*b*.5,k[...,2]/h*b*.16,-y*.5],-1)
v,t,uv=gitter(linse,10,14); dazu("linse",v,putz(v,t),uv)


# ---------- Harte Mechanik: Ringe, Stäbe, Drehteile mit gefasten Kanten ----------
def ver(*L):
    vs,ts,o=[],[],0
    for v,t in L: vs.append(v); ts.append(t+o); o+=len(v)
    return np.concatenate(vs),np.concatenate(ts)
def lage(n,R=None,p=(0,0,0),s=1.): v,t=n; v=v*np.array(s,float); v=v if R is None else v@np.array(R).T; return v+np.array(p,float),(t if np.prod(np.ones(3)*s)>0 else t[:,::-1])
def rx(a): c,s=np.cos(np.radians(a)),np.sin(np.radians(a)); return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def ry(a): c,s=np.cos(np.radians(a)),np.sin(np.radians(a)); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def rz(a): c,s=np.cos(np.radians(a)),np.sin(np.radians(a)); return np.array([[c,-s,0],[s,c,0],[0,0,1]])
def huelle_(p): h=ConvexHull(p); t=h.simplices.copy(); f=(np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]])*h.equations[:,:3]).sum(1)<0; t[f]=t[f][:,::-1]; return p,t
def quader(h,b=.02,c=(0,0,0),R=None,tap=1.):                                                       # Quader mit Fasen; tap verjüngt nach oben
    h=np.array(h,float); b=min(b,h.min()*.6); p=[]
    for s in np.array(np.meshgrid([-1,1],[-1,1],[-1,1])).T.reshape(-1,3):
        for a in range(3): q=s*(h-b); q[a]=s[a]*h[a]; p.append(q)
    p=np.array(p); k=1+(tap-1)*(p[:,1]/h[1]*.5+.5); p[:,0]*=k; p[:,2]*=k; return lage(huelle_(p),R,c)
def stab(a,b,w,d,f=.015,tap=1.):                                                                    # Vierkant von a nach b
    a,b=np.array(a,float),np.array(b,float); y=b-a; l=np.linalg.norm(y); y/=l; h=np.array([0,0,1.]) if abs(y[2])<.9 else np.array([1.,0,0]); x=np.cross(y,h); x/=np.linalg.norm(x); z=np.cross(x,y); return lage(quader((w,l/2,d),f,tap=tap),np.stack([x,y,z],1),(a+b)/2)
def kranz(ri,ro,h,b=.02,n=96,z=0.,prof=None):                                                      # Ring um Z; ri/ro Zahl oder Funktion des Winkels
    w=np.arange(n)/n*2*np.pi; I=np.broadcast_to(ri(w) if callable(ri) else ri,n); O_=np.broadcast_to(ro(w) if callable(ro) else ro,n)
    P=prof or [(0,0,-(h-b)),(0,b,-h),(1,-b,-h),(1,0,-(h-b)),(1,0,h-b),(1,-b,h),(0,b,h),(0,0,h-b)]
    v=np.stack([np.stack([((I if s==0 else O_)+d)*np.sin(w),((I if s==0 else O_)+d)*np.cos(w),np.full(n,z+zz)],-1) for s,d,zz in P]); k=len(P); ix=np.arange(k*n).reshape(k,n); q=np.stack([ix,np.roll(ix,-1,0),np.roll(np.roll(ix,-1,0),-1,1),np.roll(ix,-1,1)],-1).reshape(-1,4)
    t=np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]; v=v.reshape(-1,3); return v,aussen(v,t)
def dreh(prof,n=48,achse='y',tiefe=None):                                                           # Drehteil: Liste (Radius, Höhe)
    P=np.array(prof,float); w=np.arange(n)/n*2*np.pi; k=len(P); v=np.stack([P[:,0,None]*np.sin(w),np.repeat(P[:,1,None],n,1),P[:,0,None]*np.cos(w)],-1)
    if tiefe is not None: v=v*tiefe(w)[None,:,None]**np.array([1,0,1])
    ix=np.arange(k*n).reshape(k,n); a=ix[:-1]; c=ix[1:]; q=np.stack([a,c,np.roll(c,-1,1),np.roll(a,-1,1)],-1).reshape(-1,4); t=np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]; v=v.reshape(-1,3)
    v=np.r_[v,[[0,P[0,1],0],[0,P[-1,1],0]]]; m=k*n; i=np.arange(n); j=(i+1)%n; t=np.r_[t,np.c_[np.full(n,m),i,j],np.c_[np.full(n,m+1),ix[-1][j],ix[-1][i]]]
    ar=np.linalg.norm(np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]),axis=1); t=aussen(v,t[ar>1e-10]); return (v,t) if achse=='y' else lage((v,t),rx(90))
def schlauch(pts,r,n=8,zu=False):                                                                   # Rohr entlang einer Kurve
    P=np.array(pts,float); k=len(P); T_=np.gradient(P,axis=0); T_/=np.linalg.norm(T_,axis=1)[:,None]; r=np.broadcast_to(r,k); h=np.array([0,0,1.]); vs=[]; e=np.cross(T_[0],h if abs(T_[0]@h)<.9 else np.array([1.,0,0])); w=np.arange(n)/n*2*np.pi
    for i in range(k): e=e-T_[i]*(e@T_[i]); e/=np.linalg.norm(e); f=np.cross(T_[i],e); vs.append(P[i]+r[i]*(np.cos(w)[:,None]*e+np.sin(w)[:,None]*f))
    v=np.concatenate(vs+[P[:1],P[-1:]]); ix=np.arange(k*n).reshape(k,n); a=ix[:-1]; c=ix[1:]; q=np.stack([a,c,np.roll(c,-1,1),np.roll(a,-1,1)],-1).reshape(-1,4); i=np.arange(n); j=(i+1)%n
    t=np.r_[q[:,[0,2,1]],q[:,[0,3,2]],np.c_[np.full(n,k*n),j,i],np.c_[np.full(n,k*n+1),ix[-1][i],ix[-1][j]]]; return v,aussen(v,t)
def zahn(n,r,h,f=.5):                                                                               # Außenradius mit Trapezzähnen
    return lambda w: r+h*np.clip((.5-np.abs((w*n/(2*np.pi))%1-.5)*2+f-.25)*5,0,1)-h
# Zahnräder, Radius 1, Achse Z
def speiche(a,ri,ro,b,d,bogen=.25):
    L=[]; m=7
    for i in range(m): 
        q=[ri+(ro-ri)*k/m for k in(i,i+1.12)]; w=[a+bogen*np.sin(k/m*np.pi/1.0) for k in(i,i+1.12)]; L.append(stab((q[0]*np.sin(w[0]),q[0]*np.cos(w[0]),0),(q[1]*np.sin(w[1]),q[1]*np.cos(w[1]),0),b*(1.35-.5*np.sin(i/m*np.pi)),d,.012))
    return ver(*L)
niet=lambda r,k,s,z: [lage(dreh([(s,0),(s,s*.5),(s*.6,s),(.001,s*1.1)],8),rx(q),(r*np.sin(i/k*2*np.pi),r*np.cos(i/k*2*np.pi),zz)) for i in range(k) for q,zz in((-90,-z),(90,z))]
v,t=ver(kranz(.74,zahn(30,1,.10),.085,.018,360),kranz(.76,.80,.10,.012,90),kranz(.12,.27,.12,.02,48),kranz(.05,.13,.15,.015,32),*[speiche(i/6*2*np.pi,.22,.78,.045,.055) for i in range(6)],*niet(.85,18,.018,.085)); kiste("rad_a",v,t,1.6)
loch=[(.5*np.sin(a),.5*np.cos(a)) for a in np.arange(5)/5*2*np.pi]
v,t=ver(kranz(.68,zahn(16,1,.16),.13,.025,320),kranz(.12,.30,.15,.03,48),*[stab((.25*np.sin(a),.25*np.cos(a),0),(.72*np.sin(a),.72*np.cos(a),0),.085,.09,.02) for a in np.arange(5)/5*2*np.pi],*[kranz(.075,.12,.13,.012,20,0) for _ in(0,)],*niet(.76,10,.03,.13)); kiste("rad_b",v,t,1.4)
v,t=ver(kranz(lambda w:.80+.07*(1-np.clip((.5-np.abs((w*60/(2*np.pi))%1-.5)*2+.25)*5,0,1)),.955,.05,.012,480),kranz(.955,1,.085,.018,120),*[stab((.93*np.sin(a),.93*np.cos(a),0),(1.07*np.sin(a),1.07*np.cos(a),0),.028,.05,.012,.35) for a in np.arange(24)/24*2*np.pi]); kiste("ringrad",v,t,1.6)
# Zifferblatt: Lünette mit Minutenstrichen; dahinter eine Scheibe
v,t=ver(kranz(.93,1.0,.05,.018,120),kranz(.60,.615,.03,.006,96),kranz(.885,.895,.03,.004,120),*[stab((.90*np.sin(a),.90*np.cos(a),0),((.93 if i%5 else .95)*np.sin(a),(.93 if i%5 else .95)*np.cos(a),0),.003 if i%5 else .010,.03,.002) for i,a in enumerate(np.arange(60)/60*2*np.pi)]); kiste("luenette",v,t,2)
v,t=dreh([(.94,-.012),(.95,0),(.94,.012)],72,'z'); dazu("scheibe",v,t,v[:,:2]*[.5,-.5]+.5)
# Römische Ziffern, Höhe 1
def ziffer(s):
    B={'I':[((0,-.5),(0,.5),.055)],'V':[((-.24,.5),(0,-.5),.06),((.24,.5),(0,-.5),.035)],'X':[((-.24,.5),(.24,-.5),.06),((.24,.5),(-.24,-.5),.035)]}; W={'I':.20,'V':.56,'X':.56}; g=sum(W[c] for c in s); x=-g/2; L=[]
    for c in s:
        m=x+W[c]/2; x+=W[c]
        for (a,b),(e,f),d in B[c]: L.append(stab((m+a,b,0),(m+e,f,0),d,.06,.015))
        for y in(-.5,.5): 
            if c=='I' : L.append(quader((.095,.022,.06),.008,(m,y,0)))
            elif c=='X' or y>0: L+= [quader((.10,.022,.06),.008,(m+q,y,0)) for q in(-.24,.24)]
    return lage(ver(*L),None,(0,0,0),(-1,1,1))                                                        # von vorne (-Z) gelesen
for i,s in enumerate("I II III IIII V VI VII VIII IX X XI XII".split()): v,t=ziffer(s); kiste(f"z{i+1}",v,t,2)
# Zeiger: zeigen nach +Y, Länge 1 ab der Achse
def klinge_(y,b,d):                                                                                  # flache Raute entlang Y
    k=len(y); y,b,d=map(np.array,(y,b,d)); v=np.stack([np.stack(q,-1) for q in((b,y,0*y),(0*y,y,d),(-b,y,0*y),(0*y,y,-d))]).reshape(-1,3); ix=np.arange(4*k).reshape(4,k); q=np.stack([ix[:,:-1],np.roll(ix,-1,0)[:,:-1],np.roll(ix,-1,0)[:,1:],ix[:,1:]],-1).reshape(-1,4); t=np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]; return v,aussen(v,t)
v,t=ver(klinge_([.05,.10,.42],[.012,.026,.018],[.012,.022,.018]),lage(kranz(.052,.085,.022,.006,48),None,(0,.50,0)),klinge_([.575,.62,.70,.80,.90,1.0],[.012,.05,.075,.045,.018,.0005],[.01,.022,.026,.02,.012,.0005]),lage(kranz(.030,.066,.03,.008,40),None,(0,0,0)),klinge_([-.30,-.24,-.18,-.06],[.0005,.032,.014,.014],[.0005,.02,.012,.012]),klinge_([.415,.43,.445],[.018,.04,.018],[.018,.03,.018]),klinge_([.55,.565,.585],[.018,.045,.015],[.018,.03,.015]),*[lage(klinge_([0,.02,.07],[.004,.014,.0005],[.004,.01,.0005]),rz(a),(np.sin(np.radians(-a))*.083,.50+np.cos(np.radians(-a))*.083,0)) for a in(90,-90)]); kiste("zeiger_h",v,t,4)
v,t=ver(klinge_([.05,.12,.5,.86,1.0],[.010,.024,.030,.020,.0005],[.010,.015,.014,.009,.0005]),lage(kranz(.022,.050,.026,.007,40)),klinge_([-.24,-.2,-.05],[.0005,.03,.012],[.0005,.016,.012]),lage(kranz(.012,.034,.016,.004,32),None,(0,.17,0)),klinge_([.20,.215,.235],[.02,.06,.02],[.015,.02,.012])); kiste("zeiger_m",v,t,4)
# ---------- Chronos ----------
def spiegel(p): q=p.copy(); q[...,0]=np.abs(p[...,0]); return q
def ell(p,c,r): r=np.array(r,float); q=(p-np.array(c,float))/r; k=np.linalg.norm(q,axis=-1); return (k-1)*r.min()
beide=lambda f: ver(f,lage(f,None,(0,0,0),(-1,1,1)))
rippe=lambda y,r,rz_,s,a0=.10,a1=2.62: [(r*np.sin(w),y-.16*(1-np.cos(w))*.9+.10*np.sin(w),rz_*np.cos(w)) for w in np.linspace(a0,a1,22)]
S=[ver(schlauch(rippe(y,r,z,0),np.interp(np.linspace(0,1,22),[0,.5,.93,1],[.075,.085,.06,.03]),8)) for y,r,z in((2.35,.98,.62),(2.02,1.16,.74),(1.68,1.20,.78),(1.34,1.12,.74),(1.02,.96,.66),(.74,.78,.56))]
wirbel=ver(*[ver(lage(dreh([(.15,-.09),(.19,-.06),(.19,.06),(.15,.09)],12),None,(0,y,.50+.12*np.sin(y*1.3))),quader((.05,.05,.13),.02,(0,y,.72+.12*np.sin(y*1.3)),rx(-20)),quader((.24,.035,.05),.015,(0,y,.52+.12*np.sin(y*1.3)))) for y in np.arange(-.1,2.75,.235)])
v,t=ver(beide(ver(*S)),wirbel); kiste("rippen",v,t,1.2)
def brustplatte(p):                                                                                 # zwei Porzellanschalen über den oberen Rippen
    q=spiegel(p); x,y,z=q[...,0],q[...,1],q[...,2]; a=np.abs(ell(q,(.50,1.98,-.18),(.98,.80,.92)))-.045; a=np.maximum(a,z+.18); a=np.maximum(a,.30-x+.22*np.clip(2.1-y,0,2)-.05); a=np.maximum(a,(y-2.52)*.9+.25*(x-.6)**2); a=np.maximum(a,1.42-y+.30*np.abs(x-.75)); return a
v,t=netz(brustplatte,(-1.7,.9,-1.5),(1.7,3,.1),.034,14000); PL=lambda v: np.stack([v[:,0]*.5+.5,1-v[:,1]*.36],-1); dazu("brustplatte",v,t,PL(v))
v,t=ver(beide(schlauch([(.10,2.62,-.50),(.45,2.66,-.62),(.9,2.62,-.50),(1.32,2.50,-.10),(1.42,2.46,.15)],[.05,.09,.09,.08,.05],10)),dreh([(.36,2.52),(.44,2.56),(.44,2.62),(.34,2.66),(.34,2.72),(.40,2.75),(.40,2.80),(.29,2.84),(.27,2.95),(.33,2.98),(.33,3.03),(.25,3.06),(.23,3.18)],36),quader((.09,.44,.05),.02,(0,1.98,-.84),rx(8)),lage(kranz(.10,.2,.05,.015,32),None,(0,2.50,-.72))); kiste("kragen",v,t,1.4)
# Sanduhr als Herz
gl=[(.02,-.42),(.27,-.40),(.29,-.30),(.22,-.15),(.05,-.02),(.05,.02),(.22,.15),(.29,.30),(.27,.40),(.02,.42)]; from scipy.interpolate import PchipInterpolator as Pch
s_=np.linspace(0,1,40); gl=np.array(gl); gl=np.c_[Pch(np.linspace(0,1,10),gl[:,0])(s_),Pch(np.linspace(0,1,10),gl[:,1])(s_)]; v,t=dreh(gl,28); dazu("glas",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/6.283,.5-v[:,1]],-1))
v,t=ver(*[dreh([(.36,y-.04),(.40,y-.02),(.40,y+.02),(.36,y+.04)],24) for y in(-.45,.45)],*[ver(schlauch([(.34*np.sin(a),-.45,.34*np.cos(a)),(.30*np.sin(a),-.2,.30*np.cos(a)),(.30*np.sin(a),.2,.30*np.cos(a)),(.34*np.sin(a),.45,.34*np.cos(a))],.03,6),lage(dreh([(.001,-.06),(.055,0),(.001,.06)],8),None,(.30*np.sin(a),0,.30*np.cos(a)))) for a in np.arange(4)/4*2*np.pi+.78]); kiste("sanduhr",v,t,2)
# Schulter, Arme, Hand
v,t=ver(dreh([(.80,-.32),(.86,-.30),(.86,-.22),(.80,-.16),(.79,-.02),(.74,.16),(.70,.18),(.66,.20),(.62,.30),(.52,.42),(.48,.43),(.45,.46),(.36,.52),(.20,.57),(.18,.64),(.001,.68)],44)); dazu("schulter",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/6.283*3,.62-v[:,1]*.55],-1))
v,t=ver(dreh([(.835,-.34),(.90,-.32),(.90,-.24),(.835,-.21)],44),dreh([(.71,.14),(.755,.155),(.755,.195),(.69,.21)],44),dreh([(.47,.41),(.505,.425),(.505,.46),(.45,.475)],36),dreh([(.10,.60),(.19,.62),(.19,.68),(.12,.72),(.10,.80),(.04,.95),(.001,1.12)],20),*[lage(quader((.035,.10,.03),.01),ry(a),(np.sin(np.radians(a))*.885,-.27,np.cos(np.radians(a))*.885)) for a in range(0,360,30)]); kiste("schultergold",v,t,1.6)
v,t=ver(dreh([(.17,.05),(.25,0),(.27,-.12),(.20,-.18),(.20,-.30),(.13,-.32),(.13,-.95),(.21,-.98),(.24,-1.05),(.24,-1.2),(.16,-1.28),(.12,-1.45)],24),*[ver(schlauch([(.24*np.sin(a),-.12,.24*np.cos(a)),(.23*np.sin(a),-1.05,.23*np.cos(a))],.04,8),lage(dreh([(.065,-.16),(.065,.16)],10),None,(.235*np.sin(a),-.5,.235*np.cos(a)))) for a in np.arange(4)/4*2*np.pi+.4]); kiste("oberarm",v,t,1.6)
v,t=dreh([(.24,-.04),(.33,-.10),(.40,-.30),(.41,-.55),(.36,-.85),(.29,-1.12),(.30,-1.20),(.25,-1.24)],36,tiefe=lambda w:1+.10*np.cos(w)); dazu("unterarm",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/6.283*2,-v[:,1]*.75],-1))
v,t=ver(dreh([(.30,.02),(.36,-.02),(.36,-.09),(.30,-.12)],32),dreh([(.38,-.50),(.45,-.53),(.45,-.60),(.38,-.63)],32,tiefe=lambda w:1+.08*np.cos(w)),dreh([(.26,-1.10),(.34,-1.14),(.34,-1.23),(.24,-1.28),(.20,-1.36),(.22,-1.42)],32),beide(klinge_([-.95,-.5,-.1,.35],[.03,.09,.07,.0005],[.03,.05,.04,.0005]))if 0 else lage(klinge_([-.95,-.45,-.05,.42],[.02,.10,.08,.0005],[.03,.06,.05,.0005]),None,(0,0,.42))); kiste("armgold",v,t,1.6)
F=[]
for i,z in enumerate((-.33,-.11,.11,.33)):                                                           # Finger greifen um Z, Handgelenk oben (+Y)
    g=.098-.006*abs(i-1.3); 
    for (a,b),d in((((.30,.22),(.40,-.06)),g),(((.40,-.10),(.20,-.34)),g*.92),(((.15,-.36),(-.12,-.30)),g*.84)): F.append(stab((a[0],a[1],z),(b[0],b[1],z),d,g*.95,.03))
    for x,y in((.31,.27),(.41,-.08),(.18,-.36)): F.append(lage(dreh([(g*.75,-g*1.02),(g*.95,-g*.8),(g*.95,g*.8),(g*.75,g*1.02)],12),rx(90),(x,y,z)))
F+=[quader((.30,.10,.44),.05,(.02,.33,0)),quader((.10,.22,.40),.04,(-.30,.20,0),rz(-14)),stab((-.32,.10,-.36),(-.36,-.14,-.44),.11,.11,.03),stab((-.35,-.16,-.44),(-.14,-.36,-.40),.10,.10,.03),dreh([(.22,.38),(.27,.42),(.27,.52),(.20,.56),(.20,.66)],24)]
v,t=ver(*F); kiste("hand",v,t,1.6); v,t=lage((v,t),None,(0,0,0),(1,1,-1)); kiste("hand_l",v,t,1.6)
O_=[]
for i,z in enumerate((-.42,-.14,.14,.42)):                                                           # offene Hand
    g=.098-.006*abs(i-1.3); w=z*.35; q=[(.10,-.02,z*.8),(.20,-.36,z+w*.5),(.17,-.66-.05*(i in(1,2)),z+w),(.05,-.90-.06*(i in(1,2)),z+w*1.4)]
    for a,b,k in((0,1,1),(1,2,.92),(2,3,.82)): O_.append(stab(np.array(q[a])*.94+np.array(q[b])*.06,q[b],g*k,g*k*.95,.03)); O_.append(lage(dreh([(g*.75*k,-g),(g*.95*k,-g*.8),(g*.95*k,g*.8),(g*.75*k,g)],12),rx(90),q[a]))
O_+=[quader((.14,.26,.42),.05,(.04,.20,0)),stab((-.02,.12,-.42),(-.10,-.16,-.70),.11,.11,.03),stab((-.10,-.18,-.71),(-.16,-.46,-.80),.10,.10,.03),dreh([(.22,.38),(.27,.42),(.27,.52),(.20,.56),(.20,.66)],24),lage(kranz(.10,.18,.05,.012,28),ry(90),(.19,.20,0))]
v,t=ver(*O_); kiste("hand_offen",v,t,1.6)
v,t=ver(*[quader((.13,.03,.085),.02,(.31,.40,z),rz(-35)) for z in(-.33,-.11,.11,.33)],quader((.22,.03,.36),.025,(0,.44,0)),lage(kranz(.10,.17,.04,.012,28),rx(90),(0,.47,0))); kiste("handgold",v,t,1.6)
# Porzellanmaske: ruhig, streng, mit hohlen Augen
def antlitz(p):
    q=spiegel(p); x,y,z=q[...,0],q[...,1],q[...,2]
    a=ell(p,(0,.10,.0),(.74,1.02,.80)); a=sm(a,ell(q,(.0,-.52,-.12),(.46,.52,.62)),.22); a=sm(a,kegel(q,(.06,.36,-.70),(.50,.42,-.56),.09,.04),.12)          # Brauen
    a=sm(a,kegel(p,(0,.34,-.76),(0,-.14,-.98),.055,.085),.09); a=sm(a,kegel(q,(.03,-.16,-.90),(.085,-.17,-.84),.05,.045),.04)                                   # Nase
    a=sm(a,ell(q,(.40,-.14,-.50),(.24,.20,.22)),.16)                                                                                                              # Wangen
    a=-sm(-a,ell(q,(.30,.14,-.80),(.215,.135,.20)),.035)                                                                                                          # Augenhöhlen
    a=sm(a,ell(p,(0,-.44,-.73),(.20,.060,.10)),.035); a=sm(a,ell(p,(0,-.555,-.71),(.15,.065,.10)),.035); a=-sm(-a,kegel(q,(0,-.497,-.86),(.20,-.475,-.74),.012,.006),.015) # Mund
    a=sm(a,ell(p,(0,-.84,-.60),(.18,.14,.15)),.10)                                             # Kinn, Naht
    return np.maximum(a,z-.12)
v,t=netz(antlitz,(-1.0,-1.25,-1.3),(1.0,1.35,.3),.034,18500); dazu("antlitz",v,t,np.stack([v[:,0]*.5+.5,.5-v[:,1]*.42],-1))
v,t=ver(dreh([(.10,-.62),(.42,-.60),(.60,-.35),(.70,0),(.68,.40),(.55,.75),(.30,.98),(.001,1.05)],30),*[lage(kranz(.10,.16,.05,.012,24),ry(90),(s*.74,-.05,.10)) for s in(-1,1)],*[lage(kranz(.20,zahn(14,.33,.06),.06,.015,140),ry(90),(s*.74,-.05,.10)) for s in(-1,1)]); v=v+[0,0,.12]; kiste("schaedel",v,t,1.4)
K=[]
for i in range(13):                                                                                   # Krone aus Uhrzeigern
    a=(i-6)*15; h=1.05-.42*abs(i-6)/6+(.42 if i==6 else 0)-(.18 if i%2 else 0); K.append(lage(ver(klinge_([0,.12,.5,.8,1.],[.05,.075,.05,.03,.0005],[.03,.035,.025,.015,.0005]),lage(kranz(.045,.08,.03,.008,20),None,(0,.60,0))),rz(-a)@rx(-8),(np.sin(np.radians(a))*.80,np.cos(np.radians(a))*.80+.10,.02),(1,h,1)))
K+=[lage(kranz(.76,.90,.09,.02,96),None,(0,.10,.02)),lage(kranz(.10,.17,.06,.015,28),None,(0,.96,-.08)),lage(dreh([(.001,-.09),(.09,0),(.001,.09)],10),None,(0,.96,-.08))]
v,t=ver(*K); v=v*[1,1,1]; t=t[(v[t][:,:,1].mean(1)>-.18)]; kiste("krone",v,t,1.6)
# Hüfte: Zahnkranz, Kugelgelenk, Ketten; Mantel
v,t=ver(dreh([(.30,.20),(.52,.16),(.60,.06),(.60,-.06),(.50,-.14),(.40,-.22),(.34,-.42),(.38,-.48),(.38,-.56),(.28,-.62),(.22,-.95),(.26,-1.0),(.26,-1.08),(.16,-1.14),(.10,-1.5),(.001,-1.95)],36),lage(kranz(.56,zahn(26,.86,.10),.07,.015,260),rx(90))); kiste("huefte",v,t,1.3)
def mantel(U,W):                                                                                      # zerschlissener Umhang, offen nach vorne (-Z), hängt von y=0
    w=(U-.5)*2*2.25; f=.5+.5*np.sin(w*9+1.3*np.sin(w*3)); l=3.9+.55*np.sin(w*7.3)+.30*np.sin(w*17+1)+.12*np.sin(w*41); r=.82+.55*W**.8+W*(.55+.16*f)+.10*np.sin(w*9+W*4)*W; y=-W*l+.10*np.cos(w)
    return np.stack([np.sin(w)*r*1.22,y,np.cos(w)*r*.92+.16*W*W*2],-1)
v1,t1,u1=gitter(mantel,150,30); n1=normalen(v1,t1); t1=t1 if (n1*(v1*[1,0,1])).sum()>0 else t1[:,::-1]; n1=normalen(v1,t1)
dazu("mantel",np.r_[v1,v1-n1*.03],np.r_[t1,t1[:,::-1]+len(v1)],np.r_[u1*[4,1.6],u1*[4,1.6]])
v,t=ver(dreh([(.02,0),(.02,-1.55)],8),dreh([(.02,-1.42),(.30,-1.50),(.36,-1.62),(.30,-1.74),(.001,-1.80)],32,tiefe=lambda w:.35+.65*np.abs(np.sin(w))),*[]); kiste("pendel",v,t,2)
v,t=ver(*[lage(schlauch([(.10*np.cos(a),.17*np.sin(a),0) for a in np.linspace(0,2*np.pi,17)],.035,6),ry(90*(i%2)),(0,-.24*i-.12,0)) for i in range(9)]); kiste("kette",v,t,2)
def scheibe_(U,W): a=U*2*np.pi; return np.stack([np.minimum(W*1.02,1)*np.sin(a),-.02*np.clip(W*50-49,0,1),np.minimum(W*1.02,1)*np.cos(a)],-1)
v,t,uv=gitter(scheibe_,96,50); t=putz(v+[0,1,0],t); n1=normalen(v,t)[:,1].sum(); t=t if n1>0 else t[:,::-1]; dazu("platte",v,t,uv*[12,2])
# ---------- Taschenuhr (Radius 1, Blatt zeigt nach -Z, Krone oben) ----------
v,t=ver(lage(dreh([(.80,.16),(.86,.17),(.97,.12),(1.0,.0),(.97,-.12),(.80,-.22),(.3,-.26),(.001,-.26)],56),rx(-90)),kranz(.80,.88,.03,.012,72,-.165),lage(dreh([(.10,.98),(.10,1.10),(.17,1.12),(.19,1.16),(.19,1.28),(.15,1.32),(.001,1.33)],18)),lage(kranz(.20,.26,.035,.012,36),None,(0,1.42,0))); kiste("uhr",v,t,1.6)
v,t=ver(lage(dreh([(.001,.12),(.35,.115),(.70,.08),(.90,.02),(.94,-.02),(.90,-.05),(.6,.02),(.001,.06)],56),rx(-90)),kranz(.50,.54,.02,.008,60,-.115),kranz(.66,.68,.02,.006,60,-.095)); v=v+[0,.94,0]; kiste("deckel",v,t,1.6)   # Scharnier im Ursprung
# ---------- Kulisse ----------
kan=lambda w:1-.045*np.abs(np.cos(w*9))**.7
def saeule(h): return ver(dreh([(.70,0),(.72,.02),(.72,.18),(.62,.22),(.66,.30),(.62,.38),(.50,.44)],40),dreh([(.48,.44),(.46,h*.5),(.42,h)],72,tiefe=kan))
v,t=ver(saeule(5.4),dreh([(.44,5.4),(.52,5.46),(.52,5.56),(.46,5.60),(.60,5.80),(.66,5.84)],40),quader((.72,.10,.72),.03,(0,5.94,0)),*[ver(schlauch([(s*(.62+.13*np.cos(a)*(1-a/16)),5.76+.13*np.sin(a)*(1-a/16),z) for a in np.linspace(1.57,11,26)],.045,6)) for s in(-1,1) for z in(-.58,.58)]); dazu("saeule",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/6.283*2,-v[:,1]*.25],-1))
def bruch(p): r=np.hypot(p[...,0],p[...,2]); w=np.arctan2(p[...,0],p[...,2]); a=np.maximum(r-(.47-.012*p[...,1])*kan(w),-p[...,1]+.3); return np.maximum(a,(p[...,1]-2.7-.55*p[...,0]-.35*np.sin(p[...,2]*5)-.22*np.sin(p[...,0]*9+1))*.75)
v0,t0=netz(bruch,(-.6,.2,-.6),(.6,3.6,.6),.045); v,t=ver((v0,t0),dreh([(.70,0),(.72,.02),(.72,.18),(.62,.22),(.66,.30),(.62,.38),(.50,.44)],40)); dazu("stumpf",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/6.283*2,-v[:,1]*.25],-1))
def insel(p): r=np.hypot(p[...,0],p[...,2]); y=p[...,1]; n_=rausch(p,71,3.2,16)*.055+rausch(p,72,8,16)*.022; g=1.0+.03*np.sin(np.arctan2(p[...,0],p[...,2])*7); return np.maximum((r-g*np.interp(y,[-1.1,-.75,-.4,-.12,0],[.02,.30,.68,.97,1.0]))*.7+n_*np.clip(-y*6,0,1),y)
v,t=netz(insel,(-1.2,-1.25,-1.2),(1.2,.06,1.2),.045,14000); kiste("insel",v,t,2.4)
v,t=ver(kranz(.93,1.0,.035,.012,120),kranz(.86,.885,.03,.006,120),*[lage(quader((.02,.045,.045),.01),rz(a),(np.sin(np.radians(-a))*.905,np.cos(np.radians(-a))*.905,0)) for a in range(0,360,10)]); v=v@rx(90).T; kiste("rand",v,t,3)   # goldener Rand der Plattform
huelle("fels",5,26,(1,.8,1),lambda q: np.stack([q[:,0]*.5+q[:,2]*.4,-q[:,1]*.6],-1))
huelle("brocken",9,14,(1,.7,.85),lambda q: np.stack([q[:,0]*.5+q[:,2]*.4,-q[:,1]*.6],-1))
for i in(1,2,3):                                                                                      # Glasscherben der Wirklichkeit
    r=np.random.default_rng(40+i); a=np.sort(r.uniform(0,6.28,5+i%2)); p=np.c_[np.cos(a)*r.uniform(.6,1,len(a)),np.sin(a)*r.uniform(.6,1,len(a))]; p-=p.mean(0); q=np.r_[np.c_[p,np.full(len(p),.02)],np.c_[p,np.full(len(p),-.02)]]; h=ConvexHull(q); t=h.simplices.copy(); f=(np.cross(q[t[:,1]]-q[t[:,0]],q[t[:,2]]-q[t[:,0]])*h.equations[:,:3]).sum(1)<0; t[f]=t[f][:,::-1]; hart(f"scherbe{i}",q,t)
def flamme(p):                                                                                        # eingefrorene Explosionszunge: wächst nach +Y, krümmt sich nach -Z
    a=9.; q=spiegel(p)
    for x0,y1,b,k in((0,2.5,.50,.0),(.30,1.95,.36,.45),(.62,1.15,.27,.75)):
        for s in range(6):
            u,w_=s/6,(s+1)/6; P_=lambda u:(x0+k*u*u*.8+.13*np.sin(u*6+x0*5),y1*u,-.75*u*u*(y1/2.5)+.05*np.sin(u*9)); a=sm(a,kegel(q,P_(u),P_(w_),b*(1-u)**1.05+.012,b*(1-w_)**1.05+.012),.10)
    return np.maximum(a,-p[...,1]-.02)
v,t=netz(flamme,(-1.5,-.1,-1.4),(1.5,2.8,.7),.055); dazu("flamme",v,t,np.stack([v[:,0]*.4+.5,.98-v[:,1]/2.6*.96],-1))
def himmel(U,W): k=kugel(U,W); return k
v,t,uv=gitter(lambda U,W:kugel(U,W),48,40); t=putz(v,t)[:,::-1]; dazu("himmel",v,t,np.stack([uv[:,0],uv[:,1]*.98+.01],-1),2)
def wind(U,W): x=(U-.5)*2; y=W; return np.stack([x*.5*(1-y)**.7,y*0,0*y],-1)
AO={}
def schatten(v,t,weit=.32):
    n=normalen(v,t); key=np.round(v,4); _,ix,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); nn_=np.zeros((len(ix),3)); np.add.at(nn_,inv,n); nn_/=np.maximum(np.linalg.norm(nn_,axis=1),1e-9)[:,None]; p=v[ix]
    c=v[t].mean(1); k=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]); A=np.linalg.norm(k,axis=1)/2; k/=np.maximum(2*A,1e-12)[:,None]
    if len(c)>6000: g=np.random.default_rng(1).choice(len(c),6000,False); c,k,A=c[g],k[g],A[g]*len(t)/6000
    R=weit*np.ptp(v,0).max(); o=np.zeros(len(p),'f4'); c=c.astype('f4'); k=k.astype('f4'); A=A.astype('f4'); p=p.astype('f4'); nn_=nn_.astype('f4')
    for i in range(0,len(p),512):
        d=c[None]-(p[i:i+512,None]+nn_[i:i+512,None]*.012*R); l2=(d*d).sum(-1)+1e-9; l=np.sqrt(l2); co=np.einsum('ijk,ik->ij',d,nn_[i:i+512])/l; ce=np.abs((d*k[None]).sum(-1))/l
        o[i:i+512]=(A/(np.pi*l2+A)*np.clip(co,0,1)*(.25+.75*ce)*np.clip(1-l/R,0,1)).sum(1)
    return np.clip(1.08-1.35*np.sqrt(np.clip(o,0,None))*.9,.22,1)[inv]
for k_ in M:
    if k_ not in("himmel","linse","stern","kugel","glas","scheibe","scherbe1","scherbe2","scherbe3","flamme","platte"): AO[k_]=schatten(*M[k_][:2])
# ---------- Texturen ----------
def C(h): return np.array([int(h[i:i+2],16) for i in (0,2,4)],float)
def kachel(w,h,seed,fx,fy,n=26):   # nahtloses Rauschen
    r=np.random.default_rng(seed); y,x=np.mgrid[0:h,0:w]; x=x/w*2*np.pi; y=y/h*2*np.pi; o=0
    for _ in range(n): o=o+np.sin(r.integers(-fx,fx+1)*x+r.integers(-fy,fy+1)*y+r.uniform(0,6.28))
    return o/np.sqrt(n/2)
def mische(b,f,a): return b+(f-b)*np.clip(a,0,1)[...,None]
def rampen(l,st): return np.stack([np.interp(l,[a for a,_ in st],[C(b)[i] for _,b in st]) for i in range(3)],-1)

from scipy.ndimage import gaussian_filter as G
T={}
def tex(name,rgb,alpha=None): T[name]=(rgb,alpha)
def marmor(w,h,seed,st,ader,fx=2,fy=2):
    a,b=kachel(w,h,seed,fx,fy),kachel(w,h,seed+1,fx+2,fy+2); l=np.clip(.5+.22*a+.12*np.sin(b*2+a*2),0,1); r=rampen(l,st); return mische(r,C(ader),np.clip(1-np.abs(np.sin(a*2.2+b))*7,0,1)*.9)

def stoffbild(w,h,seed): return kachel(w,h,seed,6,6)
# Metall, Porzellan, Stoff, Stein
f=kachel(256,256,31,2,2); f2=kachel(256,256,32,3,50); f3=kachel(256,256,33,30,30); tex("gold",rampen(np.clip(.55+.07*f+.012*f2+.02*f3,0,1),[(0,'6a3206'),(.35,'c47c1a'),(.62,'ffca54'),(1,'fff6d0')]))
f=kachel(256,256,34,3,3); f2=kachel(256,256,35,4,46); f3=kachel(256,256,36,34,34); b=rampen(np.clip(.48+.07*f+.025*f2+.035*f3,0,1),[(0,'1c0f12'),(.35,'5a3420'),(.62,'a8693a'),(1,'f0b878')]); tex("bronze",mische(b,C('2f8f86'),np.clip(kachel(256,256,37,5,5)*.5-.85,0,1)*.9))
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n; f=kachel(n,n,41,2,2); f2=kachel(n,n,42,5,5); por=rampen(np.clip(.62+.10*f+.03*f2,0,1),[(0,'8d95b8'),(.45,'d3d8ea'),(.7,'f3f2f6'),(1,'ffffff')])
def adern(seed,m,b): # goldene Risse wie bei Kintsugi
    from scipy.spatial import cKDTree
    r=np.random.default_rng(seed); P=r.uniform(0,1,(m,2)); Q=np.concatenate([P+[i,j] for i in(-1,0,1) for j in(-1,0,1)]); q=np.stack([X+.02*f2,Y+.02*f],-1).reshape(-1,2); d,_=cKDTree(Q).query(q,2); return np.clip(1.6-(d[:,1]-d[:,0]).reshape(n,n)/b,0,1)
g_=adern(3,9,.007)*np.clip(kachel(n,n,43,3,3)*.8+.55,0,1); tex("porzellan",mische(mische(por,C('7c86b0'),adern(3,9,.022)*.25),C('e09a28'),g_))
xs=np.abs(X-.5); b=por.copy(); b=mische(b,C('3a4470'),np.clip(1-np.hypot((xs-.15)/.115,(Y-.44)/.068),0,1)*2.2)                                                       # Gesicht
b=mische(b,C('c98a2a'),np.clip(1-np.abs(np.hypot((xs-.15)/.125,(Y-.44)/.080)-1)/.07,0,1)); b=mische(b,C('e0a030'),np.clip(1.4-np.abs(xs-.004-.10*np.clip(.33-Y,0,1))*160,0,1)*(Y<.33)); b=mische(b,C('b03a4a'),np.clip(1-np.hypot(xs/.085,(Y-.708)/.036),0,1)*1.6)
for q0,w0 in((.60,.006),(.0,.0)): b=mische(b,C('e0a030'),np.clip(1.4-np.abs(xs-(.15+.03*np.sin(Y*26)))/.006,0,1)*(Y>.50)*(Y<.80)*(q0>0))
tex("antlitz",mische(b,C('e09a28'),adern(8,7,.006)*(X>.55)*np.clip((.5-Y)*6,0,1)))
f=kachel(256,256,15,3,3); f2=kachel(256,256,16,60,60); b=rampen(np.clip(.38+.17*f+.05*f2,0,1),[(0,'060a22'),(.5,'14235c'),(1,'3a5cb4')]); r_=np.random.default_rng(12); st=np.zeros((n,n)); P=r_.uniform(.04,.96,(34,2))
for i,(a_,b_) in enumerate(P):                                                                      # Sternbilder
    st=np.maximum(st,np.clip(1.5-np.hypot(X-a_,Y-b_)/(.008+.006*(i%4==0)),0,1)); 
    if i%3: 
        c_,d_=P[i-1]; 
        if np.hypot(a_-c_,b_-d_)<.45: h=np.clip(((X-a_)*(c_-a_)+(Y-b_)*(d_-b_))/((c_-a_)**2+(d_-b_)**2),0,1); st=np.maximum(st,.55*np.clip(1.4-np.hypot(X-a_-h*(c_-a_),Y-b_-h*(d_-b_))/.0028,0,1))
st=np.maximum(st,np.clip(1.5-np.abs(Y-.03)/.010,0,1)); st=np.maximum(st,np.clip(1.5-np.abs(Y-.965)/.016,0,1)); tex("mantel",mische(b,C('ffcf6a'),st)); Y_,X_=Y*2-1,X*2-1; R=np.hypot(X_,Y_); W_=np.arctan2(X_,-Y_)
b=rampen(np.clip(.62-.5*R+.10*f,0,1),[(0,'050818'),(.5,'0f1f55'),(1,'2c62b8')]); b=mische(b,C('7fe8ff'),np.clip(1.4-np.abs(((W_*24/6.283)%1)-.5)*R*22,0,1)*(R>.62)*(R<.88)*.18); b=mische(b,C('ffcf6a'),st*(R<.58)*.8); tex("emaille",b)
f=kachel(256,256,61,3,3); f2=kachel(256,256,62,7,7); b=rampen(np.clip(.60+.15*f+.05*f2,0,1),[(0,'5c668e'),(.45,'a9b2d0'),(1,'f2f3fb')]); b=mische(b,C('525c86'),np.clip(1-np.abs(np.sin(f*2.2+f2*.6))*9,0,1)*.6); tex("marmor",mische(b,C('e0a840'),np.clip(1-np.abs(np.sin(f2*1.4+f*.9+1))*16,0,1)*.8))
f=kachel(256,256,81,3,3); f2=kachel(256,256,82,9,9); Yp,Xp=(np.mgrid[0:256,0:256]+.5)/256; z_=(Yp*2).astype(int); xq=(Xp*2+z_*.5); ton=np.array([.02,.10,-.06,.05,-.09,.07])[(z_*2+np.floor(xq).astype(int)%2)]; fg=np.minimum(np.minimum(xq%1,1-xq%1)*.5,np.minimum(Yp*2%1,1-Yp*2%1)*.5)
b=rampen(np.clip(.50+.09*f+.035*f2+ton,0,1),[(0,'1c2850'),(.45,'4d5f94'),(1,'a9b6dc')]); b=mische(b,C('28356a'),np.clip(1-np.abs(np.sin(f*2.2+f2*.6))*9,0,1)*.4); b=mische(b,C('c8d4f4'),np.clip(1-np.abs(fg-.020)/.006,0,1)*.5); tex("pflaster",mische(b,C('0a1028'),np.clip((.014-fg)/.006,0,1)))
tex("fels",marmor(192,192,51,[(0,'10142a'),(.5,'36406a'),(1,'8893bd')],'55639a'))
# Himmel: blaue Stunde und Morgen
v=np.tile(np.linspace(1,0,128)[:,None],(1,16)); tex("nacht",rampen(v,[(0,'0a1838'),(.30,'12305e'),(.42,'1d5480'),(.485,'4d9aa8'),(.505,'ffd49a'),(.525,'f0a878'),(.56,'7f8fae'),(.63,'2f5f98'),(.76,'142f6a'),(1,'060b26')]))
tex("morgen",rampen(v,[(0,'a86048'),(.35,'d08a58'),(.47,'f0b070'),(.50,'ffdc98'),(.535,'f8bc7c'),(.60,'e89a80'),(.70,'b088bc'),(.84,'5f86d0'),(1,'2f56ac')]))
# Zifferblätter: weiß mit Durchsicht
from PIL import ImageDraw
ROEM="XII I II III IIII V VI VII VIII IX X XI".split()
def blattbild(n,gross):
    k=3; im=Image.new("L",(n*k,n*k),0); d=ImageDraw.Draw(im); m=n*k/2; P_=lambda r,a:(m+r*m*np.sin(a),m-r*m*np.cos(a))
    def kr(r,b,h=255): d.ellipse([m-r*m-b*m,m-r*m-b*m,m+r*m+b*m,m+r*m+b*m],fill=None,outline=h,width=max(int(2*b*m),1))
    for r,b in((.965,.010),(.93,.003),(.70,.004),(.68,.002)): kr(r,b)
    for i in range(60): a=i/60*2*np.pi; d.line([P_(.86 if i%5 else .84,a),P_(.93,a)],fill=255,width=int((.006 if i%5 else .016)*m))
    for i,s in enumerate(ROEM):
        a=i/12*2*np.pi; W={'I':.030,'V':.066,'X':.066}; g=sum(W[c] for c in s); x=-g/2; h=.052; q=lambda u,v:(m+m*((.77-v)*np.sin(a)+u*np.cos(a)),m-m*((.77-v)*np.cos(a)-u*np.sin(a)))
        for c in s:
            c0=x+W[c]/2; x+=W[c]; L={'I':[(0,-1,0,1,.012)],'V':[(-.026,-1,0,1,.013),(.026,-1,0,1,.006)],'X':[(-.026,-1,.026,1,.013),(.026,-1,-.026,1,.006)]}[c]
            for a_,b_,c_,d_,w_ in L: d.line([q(c0+a_,b_*h),q(c0+c_,d_*h)],fill=255,width=int(w_*m))
            for y in(-1,1): d.line([q(c0-W[c]*.45,y*h),q(c0+W[c]*.45,y*h)],fill=255,width=int(.006*m))
    if gross:                                                                                        # Mitte: Räderwerk und Tierkreis-Sterne
        for R_,cx,cy,z in((.27,.0,.0,24),(.155,.335,.17,14),(.155,-.335,.17,14),(.155,.0,-.40,14),(.10,.30,-.27,10),(.10,-.30,-.27,10)):
            p=[]
            for i in range(z*4): a=i/(z*4)*2*np.pi; r=R_*(1.10 if i%4 in(0,1) else .98); p.append((m+m*(cx+r*np.sin(a)),m-m*(cy+r*np.cos(a))))
            d.line(p+p[:2],fill=255,width=int(.007*m)); c=(m+m*cx,m-m*cy)
            for r in(R_*.80,R_*.25): d.ellipse([c[0]-r*m,c[1]-r*m,c[0]+r*m,c[1]+r*m],outline=255,width=int(.006*m))
            for i in range(6): a=i/6*2*np.pi+cx; d.line([(c[0]+R_*.25*m*np.sin(a),c[1]+R_*.25*m*np.cos(a)),(c[0]+R_*.8*m*np.sin(a),c[1]+R_*.8*m*np.cos(a))],fill=255,width=int(.008*m))
        for r,b in((.60,.003),(.585,.0015)): kr(r,b)
        for i in range(36): a=i/36*2*np.pi; d.line([P_(.60,a),P_(.68,a+np.pi/36)],fill=200,width=int(.004*m)); d.line([P_(.60,a),P_(.68,a-np.pi/36)],fill=200,width=int(.004*m))
    a=np.array(im.resize((n,n),Image.LANCZOS))/255; return np.ones((n,n,3))*255,np.clip(a+.40*G(a,4),0,1)
tex("zifferblatt",*blattbild(384,False)); tex("bodenuhr",*blattbild(768,True))
# --- Bilder mit Durchsicht
n=256; weiss=np.ones((n,n,3))*255; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.hypot(x,y); w=np.arctan2(y,x)
tex("schein",weiss,np.clip(1-r,0,1)**2.2)
f=np.clip(.03/(np.abs(x)+.02)*(1-np.abs(y))**3+.03/(np.abs(y)+.02)*(1-np.abs(x))**3,0,1)*np.clip(1.05-r,0,1); tex("funkel",weiss,np.clip(f+np.clip(1-r*3,0,1),0,1))
tex("ring",weiss,np.clip(np.exp(-((r-.86)/.035)**2)+.35*np.clip(r/.86,0,1)**7*(r<.86),0,1))
tex("kreis",weiss,np.clip(sum(np.exp(-((r-R_)/.012)**2)*g for R_,g in((.93,1),(.80,.6),(.66,.35),(.5,.2))),0,1))                    # Wellenringe
rg=np.random.default_rng(4); st=sum(np.clip(np.cos(w-a),0,1)**k*v for a,k,v in zip(rg.uniform(0,6.28,46),rg.uniform(900,5000,46),rg.uniform(.4,1,46)))
tex("strahlen",weiss,np.clip(st*np.clip(1-r,0,1)**1.1+np.clip(1-r*4,0,1),0,1))
yy,xx=(np.mgrid[0:64,0:256]+.5)/[[[32]],[[128]]]-1; tex("glanz",np.ones((64,256,3))*255,np.clip(1-np.abs(yy)/(np.clip(1-np.abs(xx),0,1)**1.5*.9+1e-3),0,1)**1.3)
def staub(seed):
    r_=np.random.default_rng(seed); d=np.zeros((n,n)); li=np.zeros((n,n))
    for q0,m,lo,hi in((.0,8,.4,.5),(.42,16,.26,.36),(.56,22,.17,.25)):
        for _ in range(m):
            a,q=r_.uniform(0,6.28),q0*r_.uniform(.6,1.1); X,Y,R=q*np.cos(a),q*np.sin(a),r_.uniform(lo,hi); k=np.clip((1-np.hypot(x-X,y-Y)/R)*3.2,0,1); d=np.maximum(d,k); li=li*(1-k)+np.clip(.5-((y-Y)*.8+(x-X)*.3)/R*.5,0,1)*k
    return rampen(G(li,1.5),[(0,'9c9cb0'),(.45,'d2d2de'),(.8,'f6f6fb'),(1,'ffffff')]),np.clip(G(d,3.2)*np.clip((1-r)*7,0,1),0,1)
tex("staub1",*staub(3)); tex("staub2",*staub(4))
y,x=(np.mgrid[0:128,0:256]+.5)/[[[128]],[[256]]]; p=np.stack([x*5,y*2.5,x*0],-1); f=sum(rausch(p,90+k,1.6*2**k,14)*.6**k for k in range(5)); q=np.exp(-((y-.5-.08*np.sin(x*5))/.16)**2)
tex("milch",np.ones((128,256,3))*255,np.clip(q*(.45+.4*f),0,1)*np.sin(x*np.pi)**.7)
def wolkenbild(seed):                                                                            # Haufenwolke für das Wolkenmeer
    r_=np.random.default_rng(seed); h,w=192,384; y,x=np.mgrid[0:h,0:w]; x=x/w*4-2; y=y/h*2-1; d=np.zeros((h,w)); li=np.zeros((h,w))
    for i in range(80):
        X=r_.normal(0,.72); Y=.42-r_.uniform(0,1)**1.2*.95*np.exp(-(X/.95)**2)+.05; Rr=r_.uniform(.15,.36)*(1-.25*abs(X)/2); 
        if abs(X)>1.55: continue
        k=np.clip((1-np.hypot(x-X,y-Y)/Rr)*3.0,0,1); d=np.maximum(d,k); li=li*(1-k)+np.clip(.55-((y-Y)*.9)/Rr*.42-.30*(Y),0,1)*k
    return rampen(G(li,1.6),[(0,'27407a'),(.35,'5a7cb0'),(.62,'a9c0dc'),(.85,'ffe6c4'),(1,'fffaf0')]),np.clip(G(d,2.2),0,1)*np.clip((.86-y)*3,0,1)
tex("wolke1",*wolkenbild(5)); tex("wolke2",*wolkenbild(8))
def ruine(seed):                                                                                  # ferne schwebende Stadt: Türme auf einer Felsscholle
    r_=np.random.default_rng(seed); k=2; w,h=320*k,320*k; im=Image.new("L",(w,h),0); li=Image.new("L",(w,h),90); d=ImageDraw.Draw(im); e=ImageDraw.Draw(li); base=int(h*.60)
    for i in range(15):
        x=r_.normal(.5,.17); 
        if not .12<x<.88: continue
        x*=w; b=r_.uniform(.022,.055)*w; H=r_.uniform(.12,.5)*h*np.exp(-((x/w-.5)/.26)**2)+.05*h; t=base-H; s=int(r_.uniform(70,150)); d.rectangle([x-b,t,x+b,base],fill=255); e.rectangle([x-b,t,x+b,base],fill=s); e.rectangle([x-b,t,x-b*.3,base],fill=min(s+70,255)); d.rectangle([x-b*1.25,t-4*k,x+b*1.25,t],fill=255); e.rectangle([x-b*1.25,t-4*k,x+b*1.25,t],fill=230)
        if i%3==0: d.polygon([(x-b*1.2,t-4*k),(x,t-b*3.2),(x+b*1.2,t-4*k)],fill=255); e.polygon([(x-b*1.2,t-4*k),(x,t-b*3.2),(x+b*1.2,t-4*k)],fill=s+30)
        elif i%3==1: d.pieslice([x-b,t-4*k-b,x+b,t-4*k+b],180,360,fill=255); e.pieslice([x-b,t-4*k-b,x+b,t-4*k+b],180,360,fill=200)
        for y in np.arange(t+10*k,base-6*k,11*k): 
            if r_.uniform()<.6: e.rectangle([x-b*.35,y,x+b*.35,y+5*k],fill=255 if r_.uniform()<.6 else 20)
        if b>.042*w: e.ellipse([x-b*.7,t+3*k,x+b*.7,t+3*k+b*1.4],fill=255); e.line([(x,t+3*k+b*.7),(x,t+5*k)],fill=20,width=2*k); e.line([(x,t+3*k+b*.7),(x+b*.4,t+3*k+b*.9)],fill=20,width=2*k)
    p=[(w*.08,base)]+[(w*(.08+.84*j/24),base+h*(.30*np.exp(-((j/24-.5)/.23)**2)*r_.uniform(.7,1.2)+.03)) for j in range(1,24)]+[(w*.92,base)]; d.polygon(p,fill=255); e.polygon(p,fill=60)
    for j in range(40): x=r_.uniform(.15,.85)*w; e.line([(x,base+2),(x+r_.normal(0,8),base+h*.22)],fill=int(r_.uniform(30,110)),width=3*k)
    e.rectangle([w*.08,base-3*k,w*.92,base+2*k],fill=170); a=np.array(im.resize((320,320),Image.LANCZOS))/255; l=np.array(li.resize((320,320),Image.LANCZOS))/255; return rampen(l,[(0,'16244e'),(.35,'3a5688'),(.7,'86a8c8'),(.9,'ffd89a'),(1,'fff0c0')]),a
tex("ruine1",*ruine(3)); tex("ruine2",*ruine(6))
def rissbild(seed,n=512):                                                                          # Sprung im Glas
    r_=np.random.default_rng(seed); k=2; im=Image.new("L",(n*k,n*k),0); d=ImageDraw.Draw(im); m=n*k/2; A=np.sort(r_.uniform(0,2*np.pi,19)); S=[]
    for a in A:
        p=[(m,m)]; r=0; b=a
        while r<1.35: r+=r_.uniform(.05,.14); b=a+r_.normal(0,.05); p.append((m+r*m*np.sin(b),m+r*m*np.cos(b)))
        S.append(p)
        for i in range(len(p)-1): d.line([p[i],p[i+1]],fill=255,width=max(int((3.4-2.8*i/len(p))*k*.6),1))
    for j,(p,q) in enumerate(zip(S,S[1:]+S[:1])):
        for i in range(1,min(len(p),len(q))-1):
            if r_.uniform()<.62: d.line([p[i],q[min(i+r_.integers(0,2),len(q)-1)]],fill=int(r_.uniform(130,255)),width=int(r_.uniform(.6,1.8)*k*.6)+1)
    a=np.array(im.resize((n,n),Image.LANCZOS))/255; return np.ones((n,n,3))*255,np.clip(a+.22*G(a,2),0,1)
tex("riss",*rissbild(4))
# ---------- Schreiben ----------
B="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
stuecke=[]
for k,(v,t,uv) in M.items():
    lo,hi=v.min(0),v.max(0); q=np.round((v-lo)/np.maximum(hi-lo,1e-9)*65535).astype('<u2'); ul,uh=uv.min(0),uv.max(0)
    w=np.round((uv-ul)/np.maximum(uh-ul,1e-9)*65535).astype('<u2')
    d=base64.b64encode(q.tobytes()+w.tobytes()+t.astype('<u2').tobytes()+(np.round(AO[k]*255).astype('u1').tobytes() if k in AO else b'')).decode()
    z=lambda a:"{"+",".join(f"{x:.5g}" for x in a)+"}"
    stuecke.append((f'{k}={{art="netz",fl={FL[k]},ao={int(k in AO)},n={len(v)},t={len(t)},lo={z(lo)},hi={z(hi)},ul={z(ul)},uh={z(uh)},',d))
for k,(rgb,al) in T.items():
    h,w=rgb.shape[:2]
    if al is None:
        im=Image.fromarray(rgb.astype('uint8')).quantize(64,method=0,dither=1 if w>64 else 0); pal=np.array(im.getpalette()[:192]+[0]*192)[:192].reshape(64,3); ix=np.array(im); pal=np.c_[pal,np.full(64,255)]
    elif np.ptp(rgb)==0: ix=np.round(al*63).astype(int); pal=np.c_[np.full((64,3),255),np.arange(64)*255//63]
    else:
        from scipy.cluster.vq import kmeans2,vq
        q=np.c_[rgb.reshape(-1,3)*(.25+.75*al.reshape(-1,1)),al.ravel()*300]; m=q[al.ravel()>.02]; z=np.random.default_rng(1)
        ce,_=kmeans2(m[z.choice(len(m),min(6000,len(m)),False)],63,seed=1,minit='++'); ce=np.r_[ce,[[0,0,0,0]]]; ix,_=vq(q+z.uniform(-9,9,(len(q),1))*[1,1,1,.4]*(al.ravel()>.5)[:,None],ce); ix[al.ravel()<.03]=63; a=np.clip(ce[:,3]/300,0,1); a[63]=0
        pal=np.c_[np.clip(ce[:,:3]/(.25+.75*a[:,None]),0,255),a*255].astype(int); ix=ix.reshape(h,w)
    d="".join(B[i] for i in ix.ravel()); stuecke.append((f'bild_{k}={{art="bild",b={w},h={h},pal="{"".join("%02x"%x for x in pal.ravel())}",',d))
for f in AUS.glob("*.luau"): f.unlink()
LIM=180000; teile=[[]]; g=0     # Studio erlaubt höchstens 200.000 Zeichen pro Script
zeilen=[]
for kopf,d in stuecke:                                                                         # Langes auf mehrere Module verteilen
    st=[d[i:i+170000] for i in range(0,len(d),170000)]; name=kopf.split("=")[0]; zeilen.append(kopf+f'st={len(st)},d="{st[0]}"}},\n'); zeilen+=[f'{name}__{i+2}={{d="{x}"}},\n' for i,x in enumerate(st[1:])]
for s in zeilen:
    if g+len(s)>LIM: teile.append([]); g=0
    teile[-1].append(s); g+=len(s)
for i,t in enumerate(teile): (AUS/f"Daten{i+1}.luau").write_text("-- Automatisch erzeugt von tools/modelle.py: Modelle und Texturen\nreturn {\n"+"".join(t)+"}\n")
print("Module",len(teile),sum(len(v) for v,_,_ in M.values()),"Punkte")
if len(sys.argv)>1:
    b=Image.new("RGB",(1300,800),(120,190,215)); X=Y=0
    for k,(rgb,al) in T.items():
        im=Image.fromarray(rgb.astype('uint8')); 
        if X+im.width>1300: X=0;Y+=130
        b.paste(im,(X,Y),None if al is None else Image.fromarray((al*255).astype('uint8'))); X+=im.width+8
    b.save(sys.argv[1])
