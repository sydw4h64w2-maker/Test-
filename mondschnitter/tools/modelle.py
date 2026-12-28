"""Erzeugt alle 3D-Modelle und Texturen des Mondschnitters als Luau-Module (src/daten/)."""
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


# ---------- Lamellenpanzer: Reihen aus kleinen Plättchen, die sich überlappen ----------
def blech(F,rows,plat,nu=4,tief=.05,innen=.05,mitte=(0,0,0)):
    """F(u,v) -> Punkte; Reihen laufen in v, Plättchen in u. Jede Reihe steht unten ab und liegt über der nächsten."""
    n=plat*nu; u=np.linspace(0,1,n+1); vs,ts,uv=[],[],[]; o=0; e=1e-3
    def nor(U,V_): a=F(np.clip(U+e,0,1),V_)-F(np.clip(U-e,0,1),V_); b=F(U,np.clip(V_+e,0,1))-F(U,np.clip(V_-e,0,1)); q=np.cross(a,b); return vz*q/np.maximum(np.linalg.norm(q,axis=-1),1e-9)[...,None]
    vz=1.; h_=np.array([.5]); vz=1. if ((F(h_,h_)-np.array(mitte))*nor(h_,h_)).sum()>0 else -1.
    pl=(u*plat)%1; wulst=np.sin(np.pi*pl)**.5
    for j in range(rows):
        P,Uv=[],[]
        for q,h,w in((0,.0,0),(.10,.35,.0),(.5,.7,.45),(.93,1.0,.6),(1.06,1.0,.6),(1.09,.8,.4),(1.09,.0,0)):
            V_=np.clip((j+q-.0*wulst)/rows,0,1.0+.09/rows); V_=np.full(n+1,V_) if np.ndim(V_)==0 else V_; b=F(u,V_); P.append(b+nor(u,np.clip(V_,0,1))*(tief*(h+w*.35*wulst))[:,None]); Uv.append(np.stack([u*plat/8,np.full(n+1,min(q,1.0)*.96+.02)],-1))
        P=np.array(P); Uv=np.array(Uv); a,b=P.shape[:2]; ix=np.arange(a*b).reshape(a,b); q=np.stack([ix[:-1,:-1],ix[1:,:-1],ix[1:,1:],ix[:-1,1:]],-1).reshape(-1,4); vs.append(P.reshape(-1,3)); ts.append(np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]+o); uv.append(Uv.reshape(-1,2)); o+=a*b
    if innen:                                                                                     # Rückseite
        U=np.linspace(0,1,plat+1); W=np.linspace(0,1,rows*2+1); U,W=np.meshgrid(U,W); b=F(U,W)-nor(U,W)*innen; a_,b_=U.shape; ix=np.arange(a_*b_).reshape(a_,b_); q=np.stack([ix[:-1,:-1],ix[1:,:-1],ix[1:,1:],ix[:-1,1:]],-1).reshape(-1,4)
        vs.append(b.reshape(-1,3)); ts.append(np.r_[q[:,[0,2,1]],q[:,[0,3,2]]]+o); uv.append(np.stack([U.ravel()*plat/8,np.full(U.size,.05)],-1))
    def dreh(k,ri):                                                                              # Umlaufsinn prüfen
        t=ts[k]; p=np.concatenate(vs); c=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]]); m=p[t].mean(1)-np.array(mitte); g=vz if innen else 1.
        q=(c*m).sum(); ts[k]=t if q*ri>0 else t[:,::-1]
    for k in range(len(ts)): dreh(k,-1 if innen and k==len(ts)-1 else 1)
    return np.concatenate(vs),np.concatenate(ts),np.concatenate(uv)
def rund(rx,rz,y0,y1,w0,w1,prof=lambda v:1+0*v,mz=0.):                                           # Stück eines ovalen Mantels, w=0 ist hinten (+Z)
    def F(u,v): w=w0+(w1-w0)*u; k=prof(v); return np.stack([np.sin(w)*rx*k,y0+(y1-y0)*v,np.cos(w)*rz*k+mz],-1)
    return F
# Harnisch
prof=lambda v: np.interp(v,[0,.13,.34,.62,.82,1],[.80,1.09,1.15,.95,.85,.93])
v,t,uv=blech(rund(1.34,.88,2.75,-.25,0,2*np.pi,prof),8,40,3,.055,innen=0,mitte=(0,1.2,.01)); dazu("brust",v,t,uv)
# Schulterschild, auch für den Schurz: hängt von y=0 nach unten, wölbt sich nach außen (+Z ist außen)
def schild(u,v): x=(u-.5)*1.62*(1+.10*v); return np.stack([x,-2.05*v,.30-.62*x*x/ (1.62*.5)**2*.55+.18*np.sin(v*np.pi*.9)+.1*v],-1)
v,t,uv=blech(schild,6,14,4,.07,mitte=(0,-1,-9)); dazu("schild",v,t,uv)
# Nackenschutz
pn=lambda v: 1.0+.62*v**1.1
v,t,uv=blech(rund(1.12,1.2,.02,-1.02,-2.05,2.05,pn),5,30,3,.06,mitte=(0,-2.5,-.4)); dazu("nacken",v,t,uv)
# Unterarm
v,t,uv=blech(rund(.40,.42,.05,-1.38,0,2*np.pi,lambda v:1.08-.30*v+.10*np.sin(v*np.pi)),7,14,3,.05,innen=0,mitte=(0,-.6,.01)); dazu("unterarm",v,t,uv)

def spiegel(p): q=p.copy(); q[...,0]=np.abs(p[...,0]); return q
def ell(p,c,r): r=np.array(r,float); q=(p-np.array(c,float))/r; k=np.linalg.norm(q,axis=-1); return (k-1)*r.min()
# Helm
def helm(p):
    q=spiegel(p); x,y,z=q[...,0],q[...,1],q[...,2]; w=np.arctan2(p[...,0],-p[...,2]); el=np.clip(y/1.1,0,1)
    k=np.sqrt((x/1.12)**2+(np.maximum(y,-9)/1.02)**2+(z/1.22)**2); a=(k-1)*1.02-.05*np.clip(np.cos(w*16),0,1)**10*(1-el**4)                            # Rippen
    a=np.maximum(a,-(y+.03)); b=np.sqrt((x/1.2)**2+(z/1.3)**2); rand=np.maximum(np.abs(b-1)*1.15-.07,np.abs(y-.03)-.09)-.02; a=sm(a,rand,.05)                      # Stirnband
    s=np.maximum.reduce([ell(q,(0,-.05,-.55),(1.12,.5,1.15)),-ell(q,(0,-.17,-.5),(1.08,.47,1.09)),z+.62,-(y+.02)]); a=sm(a,s,.03)                                  # Schirm
    fl=np.maximum(np.abs(((q-[1.32,.02,-.78])@np.array([.80,.0,-.6]))+.32*(y)**2)-.05,np.sqrt(((q-[1.32,.02,-.78])@np.array([.6,0,.8])/.42)**2+((y-.02)/.50)**2)-1)*.5; a=np.minimum(a,fl)       # Seitenflügel
    a=sm(a,kegel(q,(0,1.0,0),(0,1.18,0),.17,.10),.05); return a
v,t=netz(helm,(-2.0,-.7,-1.95),(2.0,1.45,1.45),.062); kiste("helm",v,t,1.4)
def helmgold(p):                                                                                 # Goldleisten auf den Rippen, Niete, Rand
    a=helm(p); q=spiegel(p); x,y,z=q[...,0],q[...,1],q[...,2]; r=np.hypot(p[...,0],p[...,2]); w=np.arctan2(p[...,0],-p[...,2]); d=np.abs(((w*16/(2*np.pi)+.5)%1)-.5)*2*np.pi/16*r
    m=np.minimum.reduce([np.maximum(d-.022,.12-y),np.abs(y-.115)-.028,np.maximum(.93-y,r-.3),np.maximum(-(np.sqrt(np.maximum((x/1.12)**2+((z+.55)/1.15)**2,0))-.925)*.9,np.maximum(z+.62,y-.0)),np.where((x>1.15)&(z<-.45),np.minimum(-(np.sqrt(((q-[1.32,.02,-.78])@np.array([.6,0,.8])/.42)**2+((y-.02)/.50)**2)-.86)*.45,np.hypot(z+.78,y-.02)-.14),9.)])
    return np.maximum(np.maximum(a-.022,m),-(a+.05))
v,t=netz(helmgold,(-2.0,-.7,-1.95),(2.0,1.45,1.45),.042,16000); kiste("helmgold",v,t,1.4)
def hoerner(p):                                                                                  # große goldene Stirnsichel mit Sonne
    q=spiegel(p); z=(q[...,2]+1.32+.16*q[...,1]); f=q.copy(); f[...,2]=z*2.6; a=np.full(p.shape[:-1],9.); P=[(.16,.28),(.62,.62),(1.10,1.25),(1.38,2.05),(1.32,2.85),(1.02,3.45)]; r=[.13,.22,.25,.21,.13,.01]
    for i in range(5): a=sm(a,kegel(f,(*P[i],0),(*P[i+1],0),r[i],r[i+1]),.05)
    a=sm(a,kegel(f,(1.2,1.5,0),(1.72,1.95,0),.13,.01),.06)
    d=np.hypot(q[...,0],q[...,1]-.62); a=np.minimum(a,np.maximum(d-.34,np.abs(z)-.10)); a=np.maximum(a,-np.maximum(np.abs(d-.235)-.03,-(z+.055))) ; return a*.55
v,t=netz(hoerner,(-2.0,.0,-2.25),(2.0,3.65,-.95),.052); dazu("hoerner",v,t,np.stack([v[:,0]/2,-v[:,1]/2],-1))
# Dämonenmaske
def maske(p):
    q=spiegel(p); x,y,z=q[...,0],q[...,1],q[...,2]
    a=ell(q,(0,-.28,-.3),(.84,1.0,.80)); a=sm(a,kegel(q,(.52,-.22,-.86),(.66,.0,-.62),.24,.2),.16)                                    # Wangen
    a=sm(a,kegel(q,(.10,.13,-1.16),(.50,.27,-1.00),.13,.15),.08); a=sm(a,kegel(q,(.50,.27,-1.0),(.86,.56,-.60),.15,.05),.07)           # zornige Brauen
    a=sm(a,kegel(q,(0,.10,-1.12),(0,-.27,-1.36),.09,.15),.09); a=sm(a,kegel(q,(.13,-.33,-1.23),(.17,-.31,-1.12),.105,.09),.06)          # Nase
    a=-sm(-a,np.linalg.norm(q-np.array([.105,-.415,-1.29]),axis=-1)-.055,.03)
    for k,(b,e,r) in enumerate((((.22,-.32,-1.16),(.56,-.62,-.90),.065),((.36,-.28,-1.08),(.70,-.52,-.74),.05),((.04,.36,-1.12),(.10,.52,-.99),.07),((.62,-.72,-.72),(.5,-1.0,-.75),.07))): a=sm(a,kegel(q,b,e,r,r*.6),.05)
    a=-sm(-a,ell((q-np.array([.37,.045,-1.02]))@np.array([[.94,-.34,0],[.34,.94,0],[0,0,1.]]).T,(0,0,0),(.205,.088,.26)),.035)          # Augenschlitze
    m=np.maximum(ell(q,(0,-.80,-1.05),(.50,.20,.42)),-(y+.80+.55*(x)**2-.13)*1+0*x-.26); a=-sm(-a,m,.05)                                # aufgerissenes Maul
    a=sm(a,kegel(q,(0,-.575,-1.20),(.30,-.60,-1.10),.055,.055),.04); a=sm(a,kegel(q,(.30,-.60,-1.10),(.53,-.80,-.90),.055,.05),.04)      # Lippen
    a=sm(a,kegel(q,(0,-1.02,-1.12),(.32,-.98,-1.03),.065,.06),.05); a=sm(a,kegel(q,(.32,-.98,-1.03),(.53,-.82,-.90),.06,.05),.04)
    a=sm(a,kegel(q,(0,-1.18,-1.0),(0,-1.30,-1.10),.21,.10),.1)
    return a+.010*np.sin(y*30+6*x*x)*np.exp(-((y-.42)/.16)**2)*(z<-.6)+.009*np.sin((x*1.0+y*.9)*34)*np.exp(-((x-.62)/.16)**2-((y+.30)/.25)**2)
v,t=netz(maske,(-1.0,-1.5,-1.65),(1.0,.75,.0),.034,18000); dazu("maske",v,t,np.stack([v[:,0]/2+.5,.40-v[:,1]/2.3],-1))
z=[]
for s in(-1,1):
    for k,(x_,l,r) in enumerate(((.07,.12,.05),(.18,.13,.05),(.31,.34,.075),(.41,.12,.045))): z.append(((s*x_,-.62-.12*x_,-1.12+.36*x_**1.5),(s*(x_*1.03),-.62-l-.12*x_,-1.16+.36*x_**1.5),r,7))
    for k,(x_,l,r) in enumerate(((.06,.10,.045),(.15,.11,.045),(.25,.30,.07),(.36,.10,.045))): z.append(((s*x_,-1.0+.1*x_,-1.08+.36*x_**1.5),(s*(x_*1.1),-1.0+l+.1*x_,-1.13+.36*x_**1.5),r,7))
v,t=viele(z); dazu("zaehne",v,t,plan_uv(v,1,1))
def bart(p):
    q=spiegel(p); a=np.full(p.shape[:-1],9.); rg=np.random.default_rng(4)
    for k in range(5): l=1-.12*k; m=(.42+.05*k,-.60-.03*k,-1.22+.03*k); a=sm(a,sm(kegel(q,(.06,-.50-.02*k,-1.26),m,.075,.07),kegel(q,m,(.95*l+.12*k,-.86-.24*k,-1.02+.05*k),.07,.005),.05),.03)
    for k in range(6): x_=.05+.07*k; m=(x_*1.5,-1.55+.03*k,-1.14+.05*k); a=sm(a,sm(kegel(q,(x_*.75,-1.16,-1.02+.03*k),m,.075,.06),kegel(q,m,(x_*1.6,-2.3+.16*k,-1.0+.08*k),.06,.003),.05),.012)
    return a
v,t=netz(bart,(-1.35,-2.4,-1.45),(1.35,-.35,-.7),.045); dazu("bart",v,t,np.stack([v[:,0]*1.6,-(v[:,1]+.4)/2*.9],-1))
def haar(p):                                                                                     # wilde weiße Mähne aus dem Helm
    q=spiegel(p); a=np.full(p.shape[:-1],9.); rg=np.random.default_rng(12)
    for k in range(12):
        w=.05+(k%4)*.36+(k//4)*.12; l=rg.uniform(1.5,2.6); y0=-.12-.22*(k//4); b=np.array([np.sin(w)*.9,y0,np.cos(w)*.95]); m=b+[np.sin(w)*rg.uniform(.35,.8),-.55*l*.7,np.cos(w)*rg.uniform(.35,.8)]; e=m+[np.sin(w)*rg.uniform(.0,.5),-.9*l*.75,rg.uniform(.05,.55)]
        a=sm(a,sm(kegel(q,b,m,.26,.24),kegel(q,m,e,.24,.01),.15),.06)
    return a
v,t=netz(haar,(-2.5,-3.9,-.2),(2.5,.3,2.6),.085); dazu("haar",v,t,np.stack([np.arctan2(v[:,0],v[:,2])*1.6,-v[:,1]/3.6*.92+.04],-1))
def stoffarm(p): x,y,z=p[...,0],p[...,1],p[...,2]; w=np.arctan2(x,z); return kegel(p,(0,.05,0),(0,-1.45,0),.50,.44)-.05*np.sin(y*11+1.6*np.sin(w*2+y*2))*np.exp(-((y+.75)/.7)**2)-.03*np.sin(w*5+y*4)
v,t=netz(stoffarm,(-.75,-2.0,-.75),(.75,.7,.75),.062); w_=np.arctan2(v[:,0],v[:,2]); dazu("aermel",v,t,np.stack([np.abs(w_)/np.pi*2,-v[:,1]],-1))
def faust(p):                                                                                    # Griff läuft durch den Ursprung entlang Z, Handgelenk oben
    a=kasten(p,(.02,.30,0),(.27,.20,.40),.12); a=sm(a,kegel(p,(0,.42,0),(0,.85,0),.27,.30),.1)
    for k,z_ in enumerate((-.33,-.11,.11,.32)):
        g=.100-.006*abs(k-1); P=[(.24,.32),(.36,.04),(.25,-.24),(-.05,-.30),(-.24,-.14)]
        for i in range(4): a=sm(a,kegel(p,(*P[i],z_),(*P[i+1],z_),g*(1.08 if i<2 else .95),g*.95),.012)
        a=np.minimum(a,kasten(p,(.44,.12,z_),(.045,.13,.085),.03)); a=np.minimum(a,kasten(p,(.33,.42,z_),(.06,.10,.09),.03))
    a=sm(a,kegel(p,(-.22,.30,-.28),(-.36,.05,-.40),.13,.12),.06); return sm(a,kegel(p,(-.36,.05,-.40),(-.18,-.20,-.42),.12,.09),.04)
v,t=netz(faust,(-.65,-.55,-.62),(.65,1.15,.62),.042); kiste("faust",v,t,1.2)
def seil(p):                                                                                     # geflochtenes Kultseil um die Hüfte mit Knoten
    x,y,z=p[...,0],p[...,1],p[...,2]; w=np.arctan2(x,z); d=np.hypot(x/1.30,z/1.02); a=np.sqrt(((d-1)*1.12)**2+(y+.02*np.cos(w*2))**2); ph=np.arctan2(y,(d-1)); a=a-.155-.045*np.cos(3*ph+w*14)
    for k,(b,e,r,s) in enumerate((((-.30,.05,-1.22),(.30,-.08,-1.22),.20,1),((-.15,-.05,-1.26),(-.42,-1.25,-1.20),.12,1),((.15,-.05,-1.26),(.38,-1.05,-1.20),.12,-1))): b_,e_=np.array(b),np.array(e); l=(p-b_)@(e_-b_)/np.linalg.norm(e_-b_); a=sm(a,kegel(p,b,e,r,r*1.05)-.022*np.sin(l*26+np.arctan2(p[...,0]-b[0],p[...,2]-b[2])*2),.03)
    for e in((-.42,-1.25,-1.20),(.38,-1.05,-1.20)): e=np.array(e); a=sm(a,kegel(p,e,e+[0,-.42,0],.13,.23)-.016*np.sin(np.arctan2(p[...,0]-e[0],p[...,2]-e[2])*9),.03)
    return a*.8
v,t=netz(seil,(-1.7,-1.85,-1.65),(1.7,.32,1.4),.062); dazu("seil",v,t,np.stack([np.arctan2(v[:,0],v[:,2])*3,v[:,1]*2],-1))
def wappen(p):                                                                                   # Kirschblüte als Goldwappen
    x,y,z=p[...,0],p[...,1],p[...,2]; w=np.arctan2(x,y); q=np.abs(((w/(2*np.pi/5)+.5)%1)-.5)*2; r=np.hypot(x,y); R=.60-.30*q**2.2-.10*np.clip(1-q*5,0,1); a=np.maximum((r-R)*.7,np.abs(z)-.07-.05*np.clip(1-r,0,1)); a=np.maximum(a,-np.maximum(np.abs(q*r*.6-.0)-.016,np.maximum(.2-r,z+.075)))
    return np.minimum(a,np.linalg.norm(p*[1,1,.8]-np.array([0,0,-.07]),axis=-1)-.11)
v,t=netz(wappen,(-.7,-.7,-.25),(.7,.7,.2),.034); dazu("wappen",v,t,plan_uv(v,1,1))

# ---------- Katana: Ursprung am Stichblatt, Klinge nach -Z, Schneide nach -Y ----------
KL=5.4; bog=lambda s: .42*(s/KL)**2                                                               # Krümmung nach oben
def klinge():
    S=np.r_[np.linspace(-.12,KL-.42,34),KL-.28,KL-.15,KL-.05,KL]; vs,ts,uv,o=[],[],[],0; P=[]
    for s in S:
        x=np.clip((s-(KL-.42))/.42,0,1); b=.31-.07*np.clip(s/KL,0,1); o_=bog(max(s,0))+.13; u_=o_-b; u_=u_+(o_-u_)*x**1.35*.98; d=.052*(1-.35*s/KL)*(1-.9*x); m=o_-(o_-u_)*.36
        P.append([(0,o_,-s),(d,m,-s),(0,u_,-s),(-d,m,-s)])
    P=np.array(P); n=len(S)
    for k in range(4):
        a,b=P[:,k],P[:,(k+1)%4]; vs.append(np.concatenate([a,b])); i=np.arange(n-1); ts.append(np.r_[np.c_[i,i+n,i+1],np.c_[i+1,i+n,i+n+1]]+o); va,vb=(0.02,.36,.98,.36)[k],(.36,.98,.36,.02)[k]; uv.append(np.concatenate([np.c_[S/2.7,np.full(n,va)],np.c_[S/2.7,np.full(n,vb)]])); o+=2*n
    v,t,w=np.concatenate(vs),np.concatenate(ts),np.concatenate(uv); c=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]); m=v[t].mean(1); mi=np.stack([0*m[:,0],np.interp(-m[:,2],S,P[:,:,1].mean(1)),m[:,2]],-1); f=(c*(m-mi)).sum(1)<0; t[f]=t[f][:,::-1]; return v,t,w
v,t,uv=klinge(); dazu("klinge",v,t,uv,1)
def rohr2(S,R,w=20,flach=1.3,hoch=0.):                                                            # ovales Rohr entlang -Z
    U=np.linspace(0,2*np.pi,w+1); v=np.stack([np.stack([np.sin(U)*r,np.cos(U)*r*flach+(bog(max(s,0)) if hoch else 0),np.full(w+1,-s)],-1) for s,r in zip(S,R)]); a,b=v.shape[:2]; ix=np.arange(a*b).reshape(a,b); q=np.stack([ix[:-1,:-1],ix[1:,:-1],ix[1:,1:],ix[:-1,1:]],-1).reshape(-1,4); t=np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]
    uv=np.stack([np.tile(U/(2*np.pi)*2,(a,1)),np.tile((np.array(S)-S[0])[:,None],(1,b))],-1); return v.reshape(-1,3),aussen(v.reshape(-1,3),t),uv.reshape(-1,2)
v,t,uv=rohr2([-1.62,-1.60,-1.2,-.8,-.4,-.06],[.0,.125,.118,.112,.118,.125]); dazu("griff",v,t,uv*[1,1/.42])
def tsuba(p): x,y,z=p[...,0],p[...,1],p[...,2]; w=np.arctan2(x,y); r=np.hypot(x,y); a=np.maximum(r-.36-.035*np.abs(np.cos(w*2.5)),np.abs(z)-.045); h=np.maximum(np.abs(r-.235)-.045,.05-np.abs(((w/(2*np.pi/5))%1)-.5)*r*1.2); a=np.maximum(a,-h); a=np.minimum(a,np.maximum(np.hypot(x,y/1.35)-.15,np.abs(z)-.10)); return np.minimum(a,np.maximum(np.hypot(x,y/1.35)-.145,np.abs(z-1.58)-.09))
v,t=netz(tsuba,(-.5,-.5,-.2),(.5,.5,1.75),.027); dazu("tsuba",v,t,plan_uv(v,.8,.8))
s_=np.r_[0,.02,.12,.14,np.linspace(.3,KL,22),KL+.12,KL+.18]; r_=np.r_[0,.19,.19,.165,np.linspace(.165,.135,22),.13,0]
v,t,uv=rohr2(s_,r_,20,1.35,1); dazu("scheide",v,t,uv*[.5,1/6])
def scheidenband(p): y0=np.where(-p[...,2]>0,.42*(np.clip(-p[...,2],0,9)/KL)**2,0); q=p.copy(); q[...,1]-=y0; r=np.hypot(q[...,0],q[...,1]/1.35); s=-p[...,2]; a=np.maximum(np.abs(r-.175)-.035,np.minimum.reduce([np.abs(s-c)-b for c,b in((1.0,.05),(1.16,.05),(1.32,.05),(5.35,.14),(.07,.09))])); a=sm(a,kegel(q,(.17,.05,-1.16),(.42,-.55,-1.05),.05,.05),.03); return sm(a,kegel(q,(.42,-.55,-1.05),(.40,-.95,-1.05),.07,.11),.03)
v,t=netz(scheidenband,(-.35,-1.15,-5.7),(.65,1.0,.15),.036); dazu("schnur",v,t,plan_uv(v,.5,.5))

# ---------- Kulisse ----------
SCHNITT=np.radians(13)                                                                             # Neigung des großen Schnitts
def torii(p):
    q=spiegel(p); x,y,z=q[...,0],q[...,1],q[...,2]; a=kegel(q,(3.35,-1.2,0),(3.02,6.3,0),.46,.38)
    a=np.minimum(a,np.maximum(np.hypot(x-3.3,z)-.62,np.abs(y-.45)-.5)); h=.055*x*x*.55
    a=np.minimum(a,kasten(np.stack([x,y-6.55-h,z],-1),(0,0,0),(4.75,.24,.42),.04)); a=np.minimum(a,kasten(np.stack([x,y-7.02-h*1.15,z],-1),(0,0,0),(5.15,.22,.56),.05))
    a=np.minimum(a,kasten(q,(0,5.05,0),(4.05,.27,.24),.04)); a=np.minimum(a,kasten(q,(0,5.85,0),(.36,.55,.20),.03)); a=np.minimum(a,kasten(q,(3.05,5.05,0),(.62,.12,.50),.03)); return a
nn=np.array([-np.sin(SCHNITT),np.cos(SCHNITT),0]); eb=lambda p: (p-np.array([0,4.15,0]))@nn
def toruv(v): return np.stack([(v[:,0]+v[:,2])/3,.98-np.clip((v[:,1]+1)/9,0,1)*.96],-1)
v,t=netz(lambda p: np.maximum(torii(p),-eb(p)),(-5.6,2.0,-.8),(5.6,8.9,.8),.095); dazu("torii_oben",v,t,toruv(v))
v,t=netz(lambda p: np.maximum(torii(p),eb(p)),(-4.2,-1.3,-.8),(4.2,5.6,.8),.095); dazu("torii_unten",v,t,toruv(v))
def baum(p):                                                                                      # knorriger Kirschbaum
    a=np.full(p.shape[:-1],9.); q=p+np.stack([.10*np.sin(p[...,1]*2.1),0*p[...,1],.10*np.cos(p[...,1]*1.7)],-1)
    A=[((0,-.4,0),(.25,1.2,.1),.52,.36),((.25,1.2,.1),(-.15,2.5,0),.36,.30),((-.15,2.5,0),(-1.1,3.6,.3),.28,.18),((-1.1,3.6,.3),(-2.4,4.3,.1),.18,.08),((-.15,2.5,0),(.75,3.7,-.3),.27,.18),((.75,3.7,-.3),(2.1,4.5,.1),.18,.08),((.25,1.6,.1),(1.5,2.5,.7),.19,.10),((1.5,2.5,.7),(2.6,2.9,.7),.10,.05),((-.1,2.6,0),(-.2,4.3,-.6),.2,.1),((-.2,4.3,-.6),(.2,5.4,-.5),.1,.04),((-1.1,3.6,.3),(-1.5,4.9,.5),.13,.05),((.75,3.7,-.3),(1.0,5.0,-.6),.13,.05)]
    for b,e,r0,r1 in A: a=sm(a,kegel(q,b,e,r0,r1),.12)
    for k in range(6): w=k*1.05; a=sm(a,kegel(q,(np.cos(w)*.25,.25,np.sin(w)*.25),(np.cos(w)*1.0,-.45,np.sin(w)*1.0),.24,.08),.14)
    return a-.03*np.sin(np.arctan2(p[...,0],p[...,2])*7+p[...,1]*2.5)
v,t=netz(baum,(-2.8,-.6,-1.4),(3.0,5.7,1.5),.082); dazu("baum",v,t,np.stack([np.arctan2(v[:,0],v[:,2])*.6,-v[:,1]/2],-1))
def woge(p):                                                                                      # große Welle mit Schaumkrallen, bricht nach -Z
    x,y,z=p[...,0],p[...,1],p[...,2]; h=2.5+.35*np.sin(x*1.3+.5)-.22*x*x; c=np.array([0,0,0.]); u=np.clip(y/np.maximum(h,.2),0,1.2); mz=.95-2.0*u**2.6+.12*np.sin(x*3+y*2); d=1.05*np.clip(1-u,0,1)**.8+.13
    a=np.maximum(np.abs(z-mz)-d,y-h)*.55; a=np.maximum(a,-(y+.5))
    a=a-.035*np.sin((x*2.6+np.sin(y*1.5)*.7)*3.2)*np.clip(1-u*.5,0,1); rg=np.random.default_rng(8)
    for k in range(11):
        X=-1.75+k*.35+rg.uniform(-.06,.06); H=2.5+.35*np.sin(X*1.3+.5)-.22*X*X; b=np.array([X,H-.12,-.98]); m=b+[rg.uniform(-.12,.12),rg.uniform(.02,.22),-.45*rg.uniform(.8,1.2)]; e=m+[rg.uniform(-.12,.12),-rg.uniform(.35,.65),-rg.uniform(.05,.3)]; a=sm(a,sm(kegel(p,b,m,.20,.13),kegel(p,m,e,.13,.02),.08),.07)
        for j in(-1,1): e2=m+[j*.17,-rg.uniform(.15,.35),-rg.uniform(.1,.3)]; a=sm(a,kegel(p,m,e2,.09,.015),.04)
    return a
v,t=netz(woge,(-2.35,-.4,-2.2),(2.35,3.3,2.3),.082); u=np.clip(v[:,1]/2.8,0,1); dazu("woge",v,t,np.stack([v[:,0]*.5,.98-.96*np.clip(u+np.clip(-(v[:,2]+.95),0,1)*.35,0,1)],-1))
def sichel(U,W):                                                                                  # flacher Halbmond für den Schnitt, Radius 1, offen nach +Z
    a=(U-.5)*np.radians(205); d=np.sin(np.pi*U)**.75; r=1-.30*d*W; y=.012*np.sin(np.pi*W)*d; return np.stack([np.sin(a)*r,y,-np.cos(a)*r],-1)
v,t,uv=gitter(sichel,48,6); n_=len(v); v=np.r_[v,v*[1,-1,1]]; t=np.r_[t,t[:,::-1]+n_]; dazu("sichel",v,t if normalen(v,t)[n_//2,1]>0 else t[:,::-1],np.r_[uv,uv])
def blatt(U,W): x=(U-.5)*2; y=W; b=np.sin(np.pi*np.clip(y,0,1)**.8)**.8*.42; return np.stack([x*b,.16*x*x*b*2+.14*np.sin(y*np.pi),(y-.5)-.10*np.clip(y-.85,0,1)/.15*(1-np.abs(x))],-1)
v,t,uv=gitter(blatt,4,6); n_=len(v); a=np.linalg.norm(np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]),axis=1); t=t[a>1e-7]; dazu("blatt",np.r_[v,v-[0,.004,0]],np.r_[t,t[:,::-1]+n_],np.r_[uv,uv],2)
w=np.linspace(0,2*np.pi,65)[:-1]; v=np.r_[[[0,0,0]],np.stack([np.sin(w)*.5,0*w,np.cos(w)*.5],-1),[[0,-1.,0],[.0001,-1.,0],[0,-1.,.0001]]]; i=np.arange(64); t=np.r_[np.c_[np.zeros(64,int),i+1,(i+1)%64+1],[[65,66,67]]]; dazu("see",v,t,np.zeros((len(v),2)),2)      # Wasserfläche; der Punkt weit unten sorgt dafür, dass sie vor allem anderen Durchsichtigen gezeichnet wird
huelle("fels",6,40,np.array([1.0,.62,.9]),lambda p:plan_uv(p,1.6,1.6))
v,t,uv=gitter(kugel,48,32); dazu("himmel",v,putz(v,t)[:,::-1],np.stack([np.full(len(v),.5),.98-.96*np.clip(v[:,1]/np.abs(v).max()*.5+.5,0,1)],-1),2)

# ---------- Eingebackene Schatten: jeder Punkt fragt, wie viel Fläche ihm im Weg steht ----------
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
    if k_ not in("himmel","see","linse","stern","blatt","sichel","kugel","klinge"): AO[k_]=schatten(*M[k_][:2])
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
# Lamellen: 8 Plättchen breit, 1 Reihe hoch. Schwarzer Lack, rote Seidenschnüre, Goldkante
h_,w_=128,512; y,x=(np.mgrid[0:h_,0:w_]+.5)/[[[h_]],[[w_]]]; X=x*8; pl=X%1; f=kachel(w_,h_,3,14,4); f2=kachel(w_,h_,4,60,3)
b=rampen(np.clip(.12+.42*np.sin(np.pi*pl)**2.2*np.clip(y*1.5,0,1)+.03*f+.35*np.exp(-((pl-.36)/.09)**2-((y-.62)/.22)**2),0,1),[(0,'050409'),(.3,'1b1626'),(.6,'41384f'),(1,'cbb8d8')]); b=b*(1-.85*np.clip(1-np.minimum(pl,1-pl)/.045,0,1))[...,None]
def schnur(b,c,br,y0,y1,schraeg=0.):
    d=np.abs(((pl-c-schraeg*(y-.5)+.5)%1)-.5)/br; m=np.clip((1-d)*8,0,1)*np.clip((y-y0)*40,0,1)*np.clip((y1-y)*40,0,1); z_=np.abs(((y*9+d*.8)%1)-.5)*2; s=np.clip(.25+.55*(1-d**2)+.25*z_-.1,0,1); c_=rampen(s,[(0,'3a0310'),(.35,'9c0e22'),(.7,'e8283a'),(1,'ff9a8a')]); return b*(1-m[...,None]*.98)*(1-.55*np.clip(1-np.abs(d-1.15)*4,0,1)*(m<.2))[...,None]+c_*m[...,None]*.98
b=schnur(b,.27,.105,-.1,.70); b=schnur(b,.73,.105,-.1,.70)
g=rampen(np.clip(.45+.28*f+.35*np.cos((y-.86)*36),0,1),[(0,'4a2404'),(.4,'b87318'),(.75,'ffcf5c'),(1,'fff6cc')]); m=np.clip((y-.80)*50,0,1)*np.clip((.965-y)*50,0,1); b=b*(1-m[...,None])+g*m[...,None]; r=np.hypot((pl-.5)*1.0,(y-.745)*2.0); m=np.clip((.07-r)*60,0,1); b=mische(b,C('ffd976'),m)
tex("lamellen",np.clip(b*(1-.8*np.clip(1-y*7,0,1)-.7*np.clip((y-.965)*28,0,1))[...,None],0,255))
def lack(seed,st,gold,n=256):                                                                    # Lack mit feinem Goldstaub
    f=kachel(n,n,seed,3,3); f2=kachel(n,n,seed+1,40,40); r=rampen(np.clip(.42+.2*f,0,1),st); return mische(r,C(gold),np.clip((f2-2.1)*1.6,0,1)*.55)
tex("lack",lack(21,[(0,'08060e'),(.5,'1d1828'),(1,'544866')],'ffd27a'))
Y,X=(np.mgrid[0:256,0:256]+.5)/256; f=kachel(256,256,9,4,4)
b=rampen(np.clip(.52+.18*f-.28*np.clip((Y-.62)*2.2,0,1),0,1),[(0,'3c0208'),(.4,'9a0a14'),(.7,'d8202a'),(1,'ff7a66')]); xs=np.abs(X-.5)                                     # Maske: roter Lack, goldene Linien
for bx,by,l_ in((.10,.24,.20),(.16,.20,.18),(.22,.18,.14)): b=mische(b,C('ffcf5a'),np.clip(1-np.abs(Y-(by-.35*(xs-bx)))/.010,0,1)*np.clip((l_*.5-np.abs(xs-bx-.04))*40,0,1)*.9)
b=mische(b,C('200206'),np.clip(1-np.hypot((xs-.185)/.13,(Y-.385)/.075),0,1)*1.5*.8); b=mische(b,C('ffcf5a'),np.clip(1-np.abs(np.hypot(xs/.30,(Y-.74)/.115)-1)/.05,0,1)*.85); tex("maske",b)
f=kachel(256,256,31,2,2); f2=kachel(256,256,32,3,50); f3=kachel(256,256,33,30,30); tex("gold",rampen(np.clip(.54+.13*f+.015*f2+.02*f3,0,1),[(0,'6a3206'),(.35,'c47c1a'),(.62,'ffca54'),(1,'fff6d0')]))
tex("elfenbein",rampen(np.clip((np.mgrid[0:64,0:64][0]/63),0,1),[(0,'fffdf2'),(.6,'f6e7c4'),(1,'b98d5a')]))
def meerwellen(n,k,st):                                                                          # Seigaiha: Wellenmuster auf Stoff
    y,x=(np.mgrid[0:n,0:n]+.5)/n*k; o=np.zeros((n,n)); 
    for j in range(int(2*k)+3,-3,-1):
        cy=j*.5; cx=(j%2)*.5; dx=((x-cx+.5)%1)-.5; d=np.hypot(dx,(y-cy)); m=(d<.5)&(y<=cy+.001); o=np.where(m,.12+.88*(np.cos(d*2*np.pi*6)*.5+.5>.5)*(d>.06),o)
    return o
f=kachel(256,256,15,3,3); f2=kachel(256,256,16,60,60); o=G(meerwellen(256,4,0),.6); b=rampen(np.clip(.4+.18*f+.05*f2,0,1),[(0,'22031a'),(.5,'5a0a34'),(1,'a02456')]); tex("stoff",mische(b,C('f0b85a'),np.clip(o-.1,0,1)*.72))
y,x=(np.mgrid[0:128,0:256]+.5)/128; u_,v_=x*2,y*2; d1=np.abs(((u_+v_)%1)-.5)*2; d2=np.abs(((u_-v_)%1)-.5)*2; band=np.maximum(d1,d2); f=kachel(256,128,18,60,30); b=rampen(np.clip((band-.45)*2+.12*f,0,1),[(0,'e9d9b2'),(.06,'c8b48a'),(.13,'12060c'),(.2,'3c0614'),(.6,'a01028'),(1,'ff5a5a')]); tex("wickel",b)
y,x=(np.mgrid[0:128,0:512]+.5)/[[[128]],[[512]]]; ha=.70+.045*np.sin(x*2*np.pi*7)+.03*np.sin(x*2*np.pi*17+1)+.012*np.sin(x*2*np.pi*41); f=kachel(512,128,19,8,40)                                                                      # Klinge mit Härtelinie
b=rampen(np.clip(.42+.10*f+.35*np.exp(-((y-.30)/.05)**2)-.25*np.exp(-((y-.16)/.07)**2),0,1),[(0,'1c2036'),(.4,'6f7898'),(.7,'c3cbe2'),(1,'ffffff')]); b=mische(b,C('fff4fa'),np.clip((y-ha)*26,0,1)); b=mische(b,C('ffffff'),np.exp(-((y-ha)/.02)**2)); tex("klinge",b)
Y,X=(np.mgrid[0:256,0:256]+.5)/256; f=kachel(256,256,41,9,1); f2=kachel(256,256,42,34,1); st=np.abs(np.sin(X*2*np.pi*8+f*1.5)); q=np.clip(Y+.06*f,0,1)
b=rampen(q,[(0,'8a7fa8'),(.2,'d9d0ea'),(.55,'ffffff'),(.8,'ffc9dc'),(1,'ff5f92')]); tex("weisshaar",np.clip(b*(.50+.5*st+.10*f2)[...,None],0,255))
f=kachel(128,256,44,9,2); f2=kachel(128,256,45,3,9); tex("rinde",rampen(np.clip(.4+.25*f+.12*f2,0,1),[(0,'120a14'),(.5,'3a2636'),(1,'8a6678')]))
Y,X=(np.mgrid[0:256,0:128]+.5)/[[[256]],[[128]]]; f=kachel(128,256,46,24,2); b=rampen(np.clip(.55+.14*f-.1*np.abs(Y-.5),0,1),[(0,'4a0508'),(.5,'b81a1c'),(1,'ff6a4a')]); b=mische(b,C('17121e'),np.clip((.185-Y)*60,0,1)); b=mische(b,C('17121e'),np.clip((Y-.86)*60,0,1)); tex("torii",b)
Y,X=(np.mgrid[0:256,0:256]+.5)/256; f=kachel(256,256,47,3,3); f2=kachel(256,256,48,12,2); st=np.sin((X*2*np.pi*6)+f*1.4+np.sin(Y*7)*1.3)                                                                                     # Welle wie im Holzschnitt: Streifen, oben Schaum
b=rampen(np.clip(.25+.55*(1-Y)+.05*f2,0,1),[(0,'0a1238'),(.35,'14306e'),(.65,'2f6cb8'),(1,'9ad4f2')]); b=mische(b,C('cfe8ff'),np.clip((np.abs(st)-.86)*9,0,1)*np.clip(1.25-Y,0,1)*.75); b=mische(b,C('0a1030'),np.clip(1-np.abs(np.abs(st)-.80)/.05,0,1)*.6); sch=np.clip((.30+.09*np.sin(X*2*np.pi*9+f*2)+.05*np.sin(X*2*np.pi*21)-Y)*22,0,1); b=mische(b,C('ffffff'),sch); b=mische(b,C('ffb8d2'),np.clip(1-np.abs(sch-.5)*2.6,0,1)*.5); tex("woge",b)
tex("fels",marmor(192,192,51,[(0,'0d0b16'),(.5,'2c2740'),(1,'6d6488')],'8f7fb8'))
# --- Himmel, Mond
v=np.tile(np.linspace(1,0,128)[:,None],(1,16)); tex("nacht",rampen(v,[(0,'070722'),(.16,'120c34'),(.30,'301650'),(.40,'66245c'),(.46,'a03c5e'),(.495,'d86c70'),(.505,'ff8f8a'),(.54,'e0587e'),(.60,'93337e'),(.70,'46206e'),(.84,'1a1148'),(1,'070722')]))
n=512; y,x=(np.mgrid[0:n,0:n]+.5)/n*2-1; r=np.hypot(x,y); z=np.sqrt(np.clip(1-r*r,0,1)); p=np.stack([x,y,z],-1); f=sum(rausch(p,300+k,2.0*1.9**k,20)*.58**k for k in range(6)); hoch=.55*f; rg=np.random.default_rng(77)
for _ in range(70):                                                                               # Krater mit hellem Rand
    c=rg.normal(size=3); c[2]=abs(c[2]); c/=np.linalg.norm(c); R=rg.uniform(.02,.055) if _>9 else rg.uniform(.07,.15); d=np.arccos(np.clip(p@c,-1,1))/R; hoch=hoch-.5*np.exp(-(d/.75)**4)*min(R*14,1)+.55*np.exp(-((d-1)/.17)**2)*min(R*14,1)
meer=np.clip((sum(rausch(p,400+k,1.5*2**k,16)*.5**k for k in range(4))+.05)*1.5,0,1); gx,gy=np.gradient(G(hoch,1.0)); li=np.clip(.70+.16*z-meer*.62+(gx*.7+gy*.9)*5+.07*f,0,1.1)
mo=rampen(li,[(0,'4a0a26'),(.25,'8e1c38'),(.5,'d2424a'),(.72,'f58a6a'),(.88,'ffc79a'),(1.05,'ffeed2')]); mo=mische(mo,C('c01c44'),np.clip((r-.70)*2.6,0,1)*.6); al=np.clip((1-r)*n/2*.7,0,1); h=n//2
tex("mond_oben",mo[:h+1],al[:h+1]); tex("mond_unten",mo[h-1:],al[h-1:])
y,x=(np.mgrid[0:192,0:384]+.5)/[[[96]],[[192]]]-1; r=np.hypot(x,y); w=np.arctan2(y,x); f=kachel(384,192,81,12,12)                 # Schnittfläche: glühender Kern
tex("schnitt",rampen(np.clip(1-r+.05*f+.04*np.sin(r*40+f*2),0,1),[(0,'7a1034'),(.12,'d02a55'),(.3,'ff6a5c'),(.5,'ffb35a'),(.72,'fff0a8'),(1,'ffffff')]),np.clip((1-r)*60,0,1))
# --- Bilder mit Durchsicht
n=256; weiss=np.ones((n,n,3))*255; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.hypot(x,y); w=np.arctan2(y,x)
tex("schein",weiss,np.clip(1-r,0,1)**2.2)
f=np.clip(.03/(np.abs(x)+.02)*(1-np.abs(y))**3+.03/(np.abs(y)+.02)*(1-np.abs(x))**3,0,1)*np.clip(1.05-r,0,1); tex("funkel",weiss,np.clip(f+np.clip(1-r*3,0,1),0,1))
tex("ring",weiss,np.clip(np.exp(-((r-.86)/.035)**2)+.35*np.clip(r/.86,0,1)**7*(r<.86),0,1))
tex("kreis",weiss,np.clip(sum(np.exp(-((r-R_)/.012)**2)*g for R_,g in((.93,1),(.80,.6),(.66,.35),(.5,.2))),0,1))                    # Wellenringe
rg=np.random.default_rng(4); st=sum(np.clip(np.cos(w-a),0,1)**k*v for a,k,v in zip(rg.uniform(0,6.28,46),rg.uniform(900,5000,46),rg.uniform(.4,1,46)))
tex("strahlen",weiss,np.clip(st*np.clip(1-r,0,1)**1.1+np.clip(1-r*4,0,1),0,1))
yy,xx=(np.mgrid[0:64,0:256]+.5)/[[[32]],[[128]]]-1; tex("glanz",np.ones((64,256,3))*255,np.clip(1-np.abs(yy)/(np.clip(1-np.abs(xx),0,1)**1.5*.9+1e-3),0,1)**1.3)
def wolke(seed):                                                                               # Wolke wie auf alten Drachenbildern: Schneckenbögen
    r_=np.random.default_rng(seed); al=np.zeros((n,n)); rgb=np.ones((n,n,3))*C('5a3488')
    L=[(-.55,.2,.3),(.55,.22,.28),(-.2,.28,.3),(.25,.3,.3),(-.36,-.06,.36),(.34,-.02,.34),(0,-.22,.42)]
    for X,Y,R in L:
        e=np.hypot(x-X,(y-Y)*1.1)/R; m=np.clip((1-e)*R*50,0,1); w_=np.arctan2(y-Y,(x-X)*(1 if X<=0 else -1)); sp=np.abs(((e*2.1-w_/6.283+.3)%1)-.5)*2
        c=rampen(np.clip(.55-(y-Y)/R*.5,0,1),[(0,'1e1244'),(.35,'4a2a78'),(.65,'a04a94'),(1,'ff9ab0')]); c=mische(c,C('1a0e38'),np.clip((sp-.86)*9,0,1)*np.clip((e-.12)*8,0,1)*.75); c=mische(c,C('ffb0c8'),np.clip(1-np.abs(sp-.72)*9,0,1)*np.clip((e-.12)*8,0,1)*.5); c=mische(c,C('ffa8bc'),np.clip((e-.93)*18,0,1))
        rgb=rgb*(1-m[...,None])+c*m[...,None]; al=np.maximum(al,m)
    return rgb,G(al,1)*np.clip((.62-y)*9,0,1)
for i in(1,2): tex(f"wolke{i}",*[q if i==1 else q[:,::-1] for q in wolke(i)])
def staub(seed):
    r_=np.random.default_rng(seed); d=np.zeros((n,n)); li=np.zeros((n,n))
    for q0,m,lo,hi in((.0,8,.4,.5),(.42,16,.26,.36),(.56,22,.17,.25)):
        for _ in range(m):
            a,q=r_.uniform(0,6.28),q0*r_.uniform(.6,1.1); X,Y,R=q*np.cos(a),q*np.sin(a),r_.uniform(lo,hi); k=np.clip((1-np.hypot(x-X,y-Y)/R)*3.2,0,1); d=np.maximum(d,k); li=li*(1-k)+np.clip(.5-((y-Y)*.8+(x-X)*.3)/R*.5,0,1)*k
    return rampen(G(li,1.5),[(0,'9c9cb0'),(.45,'d2d2de'),(.8,'f6f6fb'),(1,'ffffff')]),np.clip(G(d,3.2)*np.clip((1-r)*7,0,1),0,1)
tex("staub1",*staub(3)); tex("staub2",*staub(4))
tex("staub1",*staub(3)); tex("staub2",*staub(4))
def gischt(seed):                                                                                 # Wasserspritzer
    r_=np.random.default_rng(seed); a=np.zeros((n,n)); X,Y=(x+1)/2,(1-y)/2
    for _ in range(26): w0,l=r_.normal(0,.55),r_.uniform(.35,.95); s_=np.clip(((X-.5)*np.sin(w0)+Y*np.cos(w0))/l,0,1); d=np.hypot(X-.5-np.sin(w0)*l*s_,Y-np.cos(w0)*l*s_); a=np.maximum(a,np.clip(1-d/(.032*(1-s_*.75)),0,1))
    for _ in range(150): w0,l=r_.normal(0,.6),r_.uniform(.3,1.0)**.6; q=r_.uniform(.004,.016); a=np.maximum(a,np.clip((q-np.hypot(X-.5-np.sin(w0)*l,Y-np.cos(w0)*l*.95))/q*3,0,1)*.95)
    a=np.maximum(a,np.clip(1-np.hypot((X-.5)/.42,Y/.30),0,1)*.9); return rampen(np.clip(.4+a*.6-.2*(1-Y),0,1),[(0,'8fb6e8'),(.6,'dcecff'),(1,'ffffff')]),np.clip(a,0,1)*np.clip(Y*20,0,1)
tex("gischt1",*gischt(5)); tex("gischt2",*gischt(6))
def blueten(seed):                                                                                # Büschel Kirschblüten
    r_=np.random.default_rng(seed); a=np.zeros((n,n)); rgb=np.ones((n,n,3))*C('8a2f62'); L=sorted([(np.sqrt(r_.uniform())*.80,r_.uniform(0,6.28),r_.uniform(.10,.17)) for _ in range(150)],key=lambda q:r_.uniform())
    for i,(q,w0,R) in enumerate(L):
        X,Y=q*np.cos(w0),q*np.sin(w0)*.85; dx,dy=x-X,y-Y; e=np.hypot(dx,dy)/R; w1=np.arctan2(dy,dx)+i; pe=np.abs(((w1/(2*np.pi/5)+.5)%1)-.5)*2; m=np.clip((1-.32*pe**2-e)*R*60,0,1); t_=i/len(L); hell=np.clip(.30+.40*t_-.32*Y-.15*pe+.12*e,0,1); c=rampen(hell,[(0,'7a2050'),(.35,'d9588f'),(.65,'ffa9c8'),(1,'fff0f4')]); c=mische(c,C('c01850'),np.clip(1-e*4,0,1)); rgb=rgb*(1-m[...,None])+c*m[...,None]; a=np.maximum(a,m)
    return rgb,a
tex("bluete1",*blueten(1)); tex("bluete2",*blueten(2))
def berg(seed):
    r_=np.random.default_rng(seed); n=448; y,x=np.mgrid[0:n,0:n]/(n-1); y=1-y; a=np.zeros((n,n)); rgb=np.zeros((n,n,3)); p=np.stack([x*6,y*6,x*0],-1); f=sum(rausch(p,seed+k,2.2*1.9**k,14)*.55**k for k in range(4))
    for t_ in range(3):                                                                         # drei Ebenen, vorne dunkler
        top=np.zeros(n); X=np.arange(n)/n
        for _ in range(4+t_): c_,b_,h_=r_.uniform(.15,.85),r_.uniform(.05,.12),r_.uniform(.45,.95)*(1-.22*t_); top=np.maximum(top,h_*np.clip(1-np.abs((X-c_)/b_)**2.6*.55,0,1)*(.96+.04*np.sin(X*90+c_*50)))
        top=top+.012*np.sin(X*140+seed)+.01*np.sin(X*61); d=top[None]-y+.02*f; m=np.clip(d*150,0,1)*(top[None]>.05); li=np.clip(.62+.28*f+.5*np.roll(f,3,1)-.5*f-.25*t_+.3*y,0,1)
        c=rampen(li,[(0,'3c3766'),(.5,'8279b4'),(1,'ffe2ee')]); c=mische(c,C('5b3f86'),np.clip((np.sin(f*5+x*40)*.5+.3)*np.clip(1-d*9,0,1),0,.6)); rgb=rgb*(1-m[...,None])+c*m[...,None]; a=np.maximum(a,m)
    k=np.clip(1-y*1.7,0,1)**1.3; rgb=mische(rgb,C('f0a8c0'),k*.92); return rgb,a*np.clip(y*4.5,0,1)*np.clip(np.minimum(x,1-x)*14,0,1)
B_=[berg(21),berg(34)]
for i,(a_,b_) in enumerate(B_): tex(f"berg{i+1}",a_,b_); tex(f"berg{i+1}_see",a_[::-2,::2],b_[::-2,::2])
y,x=(np.mgrid[0:128,0:256]+.5)/[[[128]],[[256]]]; p=np.stack([x*5,y*2.5,x*0],-1); f=sum(rausch(p,90+k,1.6*2**k,14)*.6**k for k in range(5)); q=np.exp(-((y-.5-.08*np.sin(x*5))/.16)**2)
tex("milch",np.ones((128,256,3))*255,np.clip(q*(.45+.4*f),0,1)*np.sin(x*np.pi)**.7)
ln=lambda d,b: np.clip(1.5-np.abs(d)/b*1.5,0,1)
n=512; y,x=(np.mgrid[0:n,0:n]+.5)/n; r=np.hypot(x,y); w=np.arctan2(y,x)                          # Viertel des Heiligenscheins: Flammenrad
q=lambda k: (w/(np.pi/2)*k)%1-.5
A=sum(ln(r-R_,b_) for R_,b_ in((.44,.010),(.47,.004),(.62,.004),(.645,.009)))
A=A+(np.abs(q(4))*r*np.pi/8<.012)*(r>.47)*(r<.62)+ln(np.hypot(q(4)*r*np.pi/8,r-.545)-.028,.008)+ln((r-.545)-.05*np.cos(q(4)*2*np.pi),.005)*(r>.47)*(r<.62)
zunge=lambda k,s_,l: np.clip(((.66+l*(1-np.abs(np.clip((q(k)-.18*s_*np.clip((r-.66)/l,0,1)**1.2)*2.4,-1,1)))**1.4)-r)*60,0,1)*(r>.655)
F=np.maximum(zunge(4,1,.30),.75*zunge(8,1,.17)); F2=np.maximum(zunge(4,1,.20),0)*(r>.655); A=np.maximum(np.clip(A,0,1),np.clip(F-.62*F2,0,1)); tex("halo",np.ones((n,n,3))*255,np.clip(np.clip(A,0,1)+.35*G(np.clip(A,0,1),6),0,1)*(r<.985))
n=640; y,x=(np.mgrid[0:n,0:n]+.5)/n; r=np.hypot(x,y); w=np.arctan2(y,x)                          # Viertel des Bannkreises
def bl(k,ro,R_):                                                                                  # Ring aus Kirschblüten
    a_=q(k)*np.pi/2/k*ro; dx,dy=a_,r-ro; e=np.hypot(dx,dy)/R_; v_=np.arctan2(dx,dy); pe=np.abs(((v_/(2*np.pi/5)+.5)%1)-.5)*2; return ln((e-(1-.36*pe**2.2-.13*np.clip(1-pe*6,0,1)))*R_,.006)+ln(e*R_-.012,.008)+(np.abs(np.sin(v_*2.5))<.10)*(e>.3)*(e<.62)*.8
A=sum(ln(r-R_,b_) for R_,b_ in((.10,.005),(.30,.004),(.32,.007),(.52,.003),(.70,.004),(.72,.007),(.90,.003),(.965,.008)))+bl(2,.42,.085)+bl(5,.81,.07)
for R_ in np.arange(.535,.70,.027): A=A+ln(np.hypot(q(12)*np.pi/24*R_*1.0,(r-R_))-.026,.0035)*(r>R_-.004)*.9
A=A+ln(np.abs(q(4))-.42*np.sin(np.clip((r-.1)/.2,0,1)*np.pi)**.8,.03)*(r>.1)*(r<.3)
tex("kreis_gross",np.ones((n,n,3))*255,np.clip(np.clip(A,0,1)+.35*G(np.clip(A,0,1),5),0,1)*(r<.985))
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
