"""Erzeugt alle 3D-Modelle und Texturen des Sonnenfressers als Luau-Module (src/daten/)."""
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
def netz(f,lo,hi,d):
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
def dazu(name,v,t,uv,art=0): assert len(t)<=20000,(name,len(t)); M[name]=(v,t,uv); FL[name]=art; print(name,len(v),len(t))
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

# ---------- Drache (blickt nach -Z, oben +Y) ----------
def rohr_uv(v,sv=1.): w=np.arctan2(v[:,0],v[:,1]); return np.stack([np.abs(w)/np.pi*.98+.01,v[:,2]*sv],-1)   # 0 Rücken, 1 Bauch, ohne Naht
SP=2*np.pi/18                                                                                   # Breite einer Schuppe
def bogen(j,w): a=(w/SP-(j%2)*.5+.5)%1-.5; return .5*(j+.62-2.4*a*a),a                         # hintere Kante der Schuppenreihe j
def rohr(wi,z,R): return np.stack([R*np.sin(wi),R*np.cos(wi)*1.02,z],-1)
def streifen(Z,W,H,sp):                                                                        # Gitter aus Zeilen
    a,b=Z.shape; ix=np.arange(a*b).reshape(a,b); q=np.stack([ix[:-1,:-1],ix[1:,:-1],ix[1:,1:],ix[:-1,1:]],-1).reshape(-1,4)
    v=rohr(W,Z,H).reshape(-1,3); t=np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]; n=normalen(v,t); return v,t if (n[:,:2]*v[:,:2]).sum()>0 else t[:,::-1]
WS=6.5*SP; w=np.linspace(-WS,WS,13*8+1); Z,H=[],[]
for j in(-1,0,1):
    e0,_=bogen(j,w); e1,a=bogen(j+1,w)
    for q,h in((0,.0),(.09,.0),(.13,.045),(.3,.062),(.55,.085),(.8,.1),(.97,.104)): Z.append(e0+(e1-e0)*q); H.append(1+h-(h>.01)*.14*a*a)
Z=np.array(Z); H=np.array(H); W=np.tile(w,(len(Z),1)); v,t=streifen(Z-.55,W,H,0); dazu("segment",v,t,np.stack([W.ravel()/SP/4,Z.ravel()],-1))
w=np.linspace(-np.pi,np.pi,41); Z=np.repeat([[-.8],[.0],[.72]],41,1); v,t=streifen(Z,np.tile(w,(3,1)),np.full(Z.shape,1.012),0); dazu("segment_glut",v,t,np.zeros((len(v),2)))
Z=np.repeat([[-.6],[-.02],[.56]],41,1); v,t=streifen(Z,np.tile(w,(3,1)),np.full(Z.shape,1.095),0); dazu("segment_huelle",v,t,np.zeros((len(v),2)))
w=np.linspace(WS-.05,2*np.pi-WS+.05,29); u=(w-w[0])/(w[-1]-w[0]); Z,H,V_=[],[],[]                # Bauchplatten
for j in(-1,0,1):
    for q,h in((0,.0),(.08,.0),(.13,.05),(.35,.075),(.7,.1),(.98,.105)): Z.append(np.full(29,(j+q)*.5)+.10*np.sin(np.pi*u)); H.append(1+h-.03*np.abs(2*u-1)**4); V_.append(np.full(29,q*.98+.01))
Z=np.array(Z); v,t=streifen(Z-.25,np.tile(w,(len(Z),1)),np.array(H),0); dazu("bauch",v,t,np.stack([np.tile(u,(len(Z),1)).ravel(),np.array(V_).ravel()],-1))
def kamm(p):                                                                                    # Flammenkamm auf dem Rücken
    a=np.full(p.shape[:-1],9.)
    for x,z0,h,l,r in((0,-.35,.95,1.25,.2),(.2,-.1,.6,.9,.14),(-.2,.1,.65,.95,.14),(0,.25,.75,1.05,.17)):
        b=np.array([x*.6,.92,z0]); m=b+[x*.5,h*.6,l*.4]; e=m+[x*.2,h*.4,l*.6]; a=sm(a,sm(kegel(p*[1.5,1,1],b*[1.5,1,1],m*[1.5,1,1],r,r*.75),kegel(p*[1.5,1,1],m*[1.5,1,1],e*[1.5,1,1],r*.75,.01),.08),.05)
    return a*.7
v,t=netz(kamm,(-.6,.7,-.7),(.6,2.1,1.5),.055); dazu("kamm",v,t,np.stack([np.arctan2(v[:,0],v[:,1])*2.5,-(v[:,1]-.9)/1.15*.9],-1))
def schaedel(p):
    q=p.copy(); q[...,0]=np.abs(p[...,0]); x,y,z=q[...,0],q[...,1],q[...,2]
    a=kegel(q*[1,1.12,1],(0,.12,.75),(0,.3,-.3),.98,.9)                                        # Schädel
    a=sm(a,kasten(q,(0,.02,-1.35),(.56,.3,1.15),.28),.4)                                       # Schnauze
    a=sm(a,kegel(q,(.24,.2,-2.35),(.2,.3,-2.05),.34,.3),.22)                                   # Nüstern
    a=sm(a,kegel(q,(.34,.32,-1.9),(.42,.55,-.75),.14,.2),.2)                                   # Nasenrücken
    a=sm(a,kegel(q,(.38,.72,-.95),(1.02,1.25,.35),.27,.05),.14)                                # Brauen
    a=sm(a,kegel(q,(.75,-.05,-.1),(1.55,-.25,1.1),.4,.01),.2); a=sm(a,kegel(q,(.72,.3,.3),(1.5,.55,1.5),.34,.01),.16)
    a=sm(a,kegel(q,(.6,-.35,-.3),(1.15,-.85,.75),.3,.01),.16)
    for k in range(4): a=sm(a,kegel(q,(0,.95-.1*abs(k-1),-.55+k*.42),(0,1.5+.12*k,.05+k*.55),.17,.01),.1)
    a=-sm(-a,kegel(q,(.62,.5,-.78),(.95,.62,-.62),.23,.23),.06)                                # Augenhöhlen
    a=-sm(-a,np.linalg.norm(q-np.array([.3,.3,-2.68]),axis=-1)-.12,.05)
    a=-sm(-a,kasten(q,(0,-.62,-1.3),(.42,.42,1.6),.1),.08)                                     # Gaumen
    return a+.02*np.sin(z*13)*np.clip(.5-np.abs(x-.55),0,1)*(z<-.8)
v,t=netz(schaedel,(-1.85,-1.25,-2.95),(1.85,2.15,2.1),.068); kiste("schaedel",v,t,1.7)
def kiefer(p):                                                                                 # Drehpunkt im Ursprung
    q=p.copy(); q[...,0]=np.abs(p[...,0]); a=kasten(q,(0,-.12,-1.2),(.5,.17,1.25),.16)
    a=sm(a,kegel(q,(.55,-.02,.1),(.45,-.1,-1.4),.27,.16),.18); a=sm(a,kegel(q,(0,-.2,-2.2),(0,-.75,-2.55),.24,.01),.15)
    for z in(-.5,-1.2,-1.8): a=sm(a,kegel(q,(.38,-.2,z),(.62,-.62,z+.45),.15,.01),.1)
    return -sm(-a,kasten(q,(0,.12,-1.2),(.3,.16,1.0),.1),.06)
v,t=netz(kiefer,(-1.0,-1.1,-2.85),(1.0,.5,.55),.055); kiste("kiefer",v,t,1.7)
def viele(liste):                                                                              # mehrere Kegelnetze zu einem
    vs,ts=[],[]; n=0
    for a,b,r,seg in liste:
        a,b=np.array(a,float),np.array(b,float); d=b-a; l=np.linalg.norm(d); d/=l; h=np.array([1,0,0]) if abs(d[1])>.8 else np.array([0,1,0]); e=np.cross(d,h); e/=np.linalg.norm(e); f=np.cross(d,e)
        w=np.arange(seg)/seg*2*np.pi; ring=np.cos(w)[:,None]*e+np.sin(w)[:,None]*f
        v=np.r_[a+ring*r,a+d*l*.55+ring*r*.6,[b],[a]]; i=np.arange(seg); j=(i+1)%seg
        t=np.r_[np.c_[i,j,j+seg],np.c_[i,j+seg,i+seg],np.c_[i+seg,j+seg,np.full(seg,2*seg)],np.c_[j,i,np.full(seg,2*seg+1)]]
        vs.append(v); ts.append(aussen(v-v.mean(0),t)+n); n+=len(v)
    return np.concatenate(vs),np.concatenate(ts)
z=[]
for s in(-1,1):
    for k,(zz,l) in enumerate([(-2.35,.62),(-1.95,.36),(-1.6,.42),(-1.25,.34),(-.9,.36),(-.55,.28)]): z.append(((s*(.44+.02*k),-.2,zz),(s*(.46+.02*k),-.2-l,zz+.12),.1 if k else .14,7))
v,t=viele(z); dazu("zahn_oben",v,t,plan_uv(v,1,1))
z=[]
for s in(-1,1):
    for k,(zz,l) in enumerate([(-2.15,.55),(-1.75,.34),(-1.4,.36),(-1.05,.3),(-.7,.28)]): z.append(((s*.4,0,zz),(s*.42,l,zz+.1),.09 if k else .13,7))
v,t=viele(z); dazu("zahn_unten",v,t,plan_uv(v,1,1))
def horn(p):                                                                                   # Geweih, rechte Seite; links gespiegelt
    q=p.copy(); q[...,0]=np.abs(p[...,0]); a=np.full(p.shape[:-1],9.)
    P=[(.42,.75,.45),(.72,1.55,.95),(1.0,2.0,1.75),(1.05,2.75,2.45),(1.45,3.5,2.75)]; r=[.24,.2,.16,.12,.02]
    for i in range(4): a=sm(a,kegel(q,P[i],P[i+1],r[i],r[i+1]),.06)
    for b,e,w in((P[1],(1.45,2.2,.75),.14),(P[2],(1.75,2.35,2.0),.12),(P[2],(.75,2.95,1.55),.1),(P[3],(.75,3.3,3.0),.09)): a=sm(a,kegel(q,b,e,w,.01),.06)
    return a+.012*np.sin(q[...,1]*22)
v,t=netz(horn,(-2,.4,.0),(2,3.75,3.25),.062); dazu("horn",v,t,plan_uv(np.abs(v),2,2.4))
def maehne(p):
    q=p.copy(); q[...,0]=np.abs(p[...,0]); a=np.full(p.shape[:-1],9.); rg=np.random.default_rng(3)
    for k in range(9):
        w=.12+k*.31; c,s=np.sin(w),np.cos(w); l=rg.uniform(1.5,2.5)*(1.1-.05*k); h=rg.uniform(.5,1.05)
        b=np.array([c*.85,s*.85,.55]); m=b+[c*h*.75,s*h*.75,l*.5]; e=m+[c*h*.1,s*h*.1+.25,l*.62]
        a=sm(a,sm(kegel(q,b,m,.3,.19),kegel(q,m,e,.19,.01),.1),.07)
    return a
v,t=netz(maehne,(-2.5,-1.9,.1),(2.5,2.6,4.),.085); dazu("maehne",v,t,np.stack([np.arctan2(np.abs(v[:,0]),v[:,1])*2,-(v[:,2]-.3)/3.6],-1))
KR=[]
def bein(p):
    KR.clear()                                                                                   # Schulter im Ursprung, nach -Y
    a=kegel(p,(0,.1,0),(.25,-.85,.55),.52,.32); a=sm(a,kegel(p,(.25,-.85,.55),(.2,-1.75,-.05),.3,.2),.14); a=sm(a,kegel(p,(.25,-.85,.6),(.35,-.7,1.35),.18,.01),.1)
    for i,w in enumerate((-.75,-.25,.25,.75)):
        k=np.array([.2+np.sin(w)*.6,-1.95,-.05-np.cos(w)*.62]); a=sm(a,kegel(p,(.2,-1.8,-.08),k,.2,.15),.08); KR.append((k+[0,.02,0],(k[0]+np.sin(w)*.4,-2.5,k[2]-np.cos(w)*.5),.13,9))
    KR.append(((.2,-1.9,.2),(.2,-2.35,.72),.13,9)); return sm(a,kegel(p,(.2,-1.8,0),(.2,-1.95,.3),.16,.12),.08)
v,t=netz(bein,(-1.1,-2.6,-1.4),(1.35,.75,1.6),.062); kiste("bein",v,t,1.7); v,t=viele(KR); dazu("krallen",v,t,plan_uv(v,1,1))
def schweif(p):
    a=np.full(p.shape[:-1],9.); rg=np.random.default_rng(5)
    for k in range(9):
        w=k*.7; h=rg.uniform(.25,.95); l=rg.uniform(2,4.2); m=np.array([np.cos(w)*h*.8,np.sin(w)*h,l*.45]); e=m*[.75,.75,1]+[0,.2,l*.55]
        a=sm(a,sm(kegel(p,(0,0,-.2),m,.42,.24),kegel(p,m,e,.24,.01),.1),.1)
    return a
v,t=netz(schweif,(-1.4,-1.4,-.8),(1.4,1.5,4.6),.085); dazu("schweif",v,t,np.stack([np.abs(np.arctan2(v[:,0],v[:,1])),-(v[:,2]+.5)/4.6],-1))
# ---------- Kristall, Fels ----------
def saeule(R,h,spitz,w0,kipp):                                                                  # geschliffener Sechskant mit versetzter Spitze
    r=np.random.default_rng(int(w0*100)+7); g=w0+np.arange(6)*np.pi/3; rr=R*r.uniform(.8,1.15,6); a=np.stack([np.cos(g)*rr*.72,np.full(6,-.5),np.sin(g)*rr*.72],-1); b=np.stack([np.cos(g)*rr,h*r.uniform(.6,.8,6),np.sin(g)*rr],-1)
    s_=np.array([[R*.2*np.cos(w0),h*(1+spitz),R*.2*np.sin(w0)]]); P=np.r_[a,b,s_]; T=[]; U=[]
    for i in range(6):
        j=(i+1)%6; o=.0; T+=[[i,6+i,6+j],[i,6+j,j],[6+i,12,6+j]]; U+=[[0.02,.98],[.02,.35],[.98,.35],[.02,.98],[.98,.35],[.98,.98],[.02,.35],[.5,.02],[.98,.35]]
    c,sn=np.cos(kipp[0]),np.sin(kipp[0]); y=P[:,1]*c-P[:,2]*sn; z=P[:,1]*sn+P[:,2]*c; c,sn=np.cos(kipp[1]),np.sin(kipp[1]); P=np.stack([P[:,0]*c+y*sn,-P[:,0]*sn+y*c,z],-1); return P,np.array(T),np.array(U)
vs,ts,us,o=[],[],[],0
for q in((.55,3.0,.32,.2,(0,0)),(.36,1.9,.3,.5,(.38,.4)),(.38,2.2,.35,.1,(-.38,-.4)),(.28,1.4,.4,.9,(.5,-.5)),(.24,1.1,.4,1.3,(-.55,.45)),(.2,.9,.5,.3,(.1,-.85))):
    P,T_,U=saeule(*q); T_=T_ if ((np.cross(P[T_[:,1]]-P[T_[:,0]],P[T_[:,2]]-P[T_[:,0]])*(P[T_].mean(1)-P.mean(0))).sum(1)>0).mean()>.5 else T_[:,::-1]
    vs.append(P); ts.append(T_+o); us.append(U); o+=len(P)
hart("kristall",np.concatenate(vs),np.concatenate(ts),np.concatenate(us))
from scipy.spatial import ConvexHull
def huelle(name,seed,n,st,uv=None):
    r=np.random.default_rng(seed); p=r.normal(size=(n,3)); p/=np.linalg.norm(p,axis=1)[:,None]; p=p*r.uniform(.75,1.1,(n,1))*st; h=ConvexHull(p); t=h.simplices.copy(); f=(np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]])*h.equations[:,:3]).sum(1)<0; t[f]=t[f][:,::-1]; hart(name,p,t,None if uv is None else uv(p[t].reshape(-1,3)))
huelle("fels",6,26,np.array([.75,1.0,.75]),lambda p:plan_uv(p,1.6,1.6)); huelle("splitter",11,11,np.array([.34,1.3,.2]))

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

v,t,uv=gitter(kugel,48,32); dazu("himmel",v,putz(v,t)[:,::-1],np.stack([np.full(len(v),.5),.98-.96*np.clip(v[:,1]/np.abs(v).max()*.5+.5,0,1)],-1),2)   # umgestülpt: man sieht nur die Innenseite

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
def schuppen(w,h,st,rand,glanz):                                                                 # 4 Schuppen breit, 2 Reihen hoch, passt genau auf das Relief
    y,x=np.mgrid[0:h,0:w]; X,Y=(x+.5)/w*4,(y+.5)/h; ww=X*SP; l=np.zeros((h,w)); e=np.ones((h,w)); nr=np.zeros((h,w)); mi=np.zeros((h,w))
    for j in range(-2,3):
        e0,_=bogen(j,ww); e1,a=bogen(j+1,ww); m=(Y>=e0)&(Y<e1); q=(Y-e0)/(e1-e0); l[m]=q[m]; mi[m]=np.abs(a[m]); nr[m]=(np.round(X-a)%4*3.7+(j+1)%2*8.1)[m]
        e[m]=np.minimum(e1-Y,.5)[m]*2
    fein=kachel(w,h,5,6,8)*.5+kachel(w,h,6,3,14)*.5; rippe=np.cos(mi*2*np.pi*7)*.5+.5
    L=.08+.62*l**1.15-.5*mi**2+.07*np.sin(nr*2.3)+.015*fein*l+.09*rippe*l; g=np.exp(-((l-.62)/.16)**2)*np.exp(-(mi/.2)**2)*.32                       # Lichtfleck auf jeder Schuppe
    b=rampen(np.clip(L+g,0,1),st); b=mische(b,C(glanz),np.clip(np.sin(nr*1.7)*.5+.2,0,.32)*l)
    kante=np.clip(1-e/.085,0,1); b=mische(b,C(rand),np.clip(kante*1.5,0,1)*.92); b=mische(b,C('fffbe0'),np.clip(1-np.abs(e-.055)/.02,0,1)*.55)
    return np.clip(b*(1-.75*np.clip(1-l*7,0,1))[...,None],0,255)
tex("schuppen",schuppen(384,256,[(0,'01140a'),(.25,'034a2c'),(.55,'0a9a58'),(.8,'46e08c'),(1,'e2ffe4')],'e0a63a','2a7fe0'))
tex("eisschuppen",schuppen(384,256,[(0,'0c3f86'),(.25,'2a86d8'),(.55,'74cdfb'),(.8,'c8f2ff'),(1,'ffffff')],'f4fdff','8f9cff'))
Y,X=(np.mgrid[0:256,0:128]+.5)/[[[256]],[[128]]]; f=kachel(128,256,9,3,3); q=np.clip(.2+.75*Y**.8-.5*np.abs(X-.5)**2*2+.02*f+.03*np.cos(X*2*np.pi*9),0,1)
b=rampen(q,[(0,'3a1604'),(.25,'b0641a'),(.5,'f0b03c'),(.78,'ffe08a'),(1,'fffbe6')]); tex("bauch",mische(b,C('fff6cf'),np.clip(1-np.abs(Y-.95)/.03,0,1)*.7)*(1-.8*np.clip(1-Y*9,0,1))[...,None])
def marmor(w,h,seed,st,ader,fx=2,fy=2):
    a,b=kachel(w,h,seed,fx,fy),kachel(w,h,seed+1,fx+2,fy+2); l=np.clip(.5+.22*a+.12*np.sin(b*2+a*2),0,1); r=rampen(l,st); return mische(r,C(ader),np.clip(1-np.abs(np.sin(a*2.2+b))*7,0,1)*.9)
tex("gold",marmor(256,256,31,[(0,'5c2c06'),(.35,'b46d14'),(.65,'ffc247'),(1,'fff3c4')],'fffbe6'))
Y,X=(np.mgrid[0:256,0:256]+.5)/256; f=kachel(256,256,41,5,1); f2=kachel(256,256,42,12,1); q=np.clip(Y+.1*f,0,1); st=np.abs(np.sin(X*2*np.pi*7+f*1.6+Y*2.))       # Haarsträhnen: rot an der Wurzel, golden an der Spitze
b=rampen(q,[(0,'fff1b8'),(.18,'ffc948'),(.45,'ff7a1c'),(.75,'c92a10'),(1,'5a0a10')]); tex("maehne",np.clip(b*(.62+.45*st+.1*f2)[...,None]+30*np.clip(st-.9,0,1)[...,None]*8,0,255))
tex("elfenbein",rampen(np.clip((np.mgrid[0:64,0:64][0]/63),0,1),[(0,'fffdf2'),(.6,'f6e7c4'),(1,'b98d5a')]))
Y,X=(np.mgrid[0:256,0:256]+.5)/256; f=kachel(256,256,8,2,2); f2=kachel(256,256,12,7,2); rgk=np.random.default_rng(8)      # Kristall: unten tiefblau, oben hell, Kanten leuchten
b=rampen(np.clip(1-Y+.1*f,0,1),[(0,'0b2f86'),(.3,'2277dd'),(.6,'5cc6ff'),(.85,'c9f4ff'),(1,'ffffff')])
for k_ in range(16):
    a_,c_,n_=rgk.uniform(-1.2,1.2),rgk.uniform(-.2,1.2),rgk.uniform(.004,.05); d_=np.abs(X-c_-a_*(Y-.5)); b=mische(b,C('ffffff' if k_%3 else '0a3aa0'),np.clip(1-d_/n_,0,1)*rgk.uniform(.12,.42))
tex("eis",mische(b,C('f2fdff'),np.clip(1-np.minimum(X,1-X)/.035,0,1)*.9))
tex("fels",marmor(192,192,51,[(0,'14161e'),(.5,'3a3f50'),(1,'8088a0')],'ffcf6a'))
U,W=np.meshgrid(np.arange(512)/512,(np.arange(256)+.5)/256); p=kugel(U,W); n=sum(rausch(p,q+60,2.4*1.9**q,16)*.6**q for q in range(5)); d=rausch(p,71,9,20)
tex("sonne",rampen(np.clip(.62+.2*np.abs(n)+.12*d,0,1.05),[(0,'e84a04'),(.35,'ff8a10'),(.6,'ffbe30'),(.85,'ffe680'),(1.05,'fffbe0')]))
# --- Bilder mit Durchsicht
n=256; weiss=np.ones((n,n,3))*255; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.hypot(x,y); w=np.arctan2(y,x)
tex("schein",weiss,np.clip(1-r,0,1)**2.2)
f=np.clip(.03/(np.abs(x)+.02)*(1-np.abs(y))**3+.03/(np.abs(y)+.02)*(1-np.abs(x))**3,0,1)*np.clip(1.05-r,0,1); tex("funkel",weiss,np.clip(f+np.clip(1-r*3,0,1),0,1))
tex("ring",weiss,np.clip(np.exp(-((r-.86)/.035)**2)+.35*np.clip(r/.86,0,1)**7*(r<.86),0,1))
rg=np.random.default_rng(4); st=sum(np.clip(np.cos(w-a),0,1)**k*v for a,k,v in zip(rg.uniform(0,6.28,46),rg.uniform(900,5000,46),rg.uniform(.4,1,46)))
tex("strahlen",weiss,np.clip(st*np.clip(1-r,0,1)**1.1+np.clip(1-r*4,0,1),0,1))
n=384; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.hypot(x,y); w=np.arctan2(y,x)
no=sum(np.sin(w*k+rg.uniform(0,6.28))*v for k,v in((3,.5),(5,.5),(8,.4),(13,.3),(21,.25)))                # Sonnenfinsternis
k=np.clip(np.exp(-np.maximum(r-.36,0)/(.1+.045*no))*(r>=.355),0,1)*np.clip((1-r)*5,0,1); tex("finsternis",rampen(np.clip(k*1.25,0,1),[(0,'ff7a10'),(.5,'ffb840'),(1,'fffdf0')])*(r>=.355)[...,None],np.clip(np.where(r<.36,1,k),0,1))
n=256; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.hypot(x,y); w=np.arctan2(y,x)
def wolke(seed):                                                                               # Wolke wie auf alten Drachenbildern: Schneckenbögen
    r_=np.random.default_rng(seed); al=np.zeros((n,n)); rgb=np.ones((n,n,3))*C('fff6e2')
    L=[(-.55,.2,.3),(.55,.22,.28),(-.2,.28,.3),(.25,.3,.3),(-.36,-.06,.36),(.34,-.02,.34),(0,-.22,.42)]
    for X,Y,R in L:
        e=np.hypot(x-X,(y-Y)*1.1)/R; m=np.clip((1-e)*R*50,0,1); w_=np.arctan2(y-Y,(x-X)*(1 if X<=0 else -1)); sp=np.abs(((e*2.1-w_/6.283+.3)%1)-.5)*2
        c=rampen(np.clip(.55-(y-Y)/R*.5,0,1),[(0,'b8506a'),(.35,'f29a7a'),(.65,'ffd9ae'),(1,'fffaf0')]); c=mische(c,C('c8683c'),np.clip((sp-.86)*9,0,1)*np.clip((e-.12)*8,0,1)*.75); c=mische(c,C('ffffff'),np.clip(1-np.abs(sp-.72)*9,0,1)*np.clip((e-.12)*8,0,1)*.5); c=mische(c,C('ffe9a8'),np.clip((e-.93)*18,0,1))
        rgb=rgb*(1-m[...,None])+c*m[...,None]; al=np.maximum(al,m)
    return rgb,G(al,1)*np.clip((.62-y)*9,0,1)
for i in(1,2): tex(f"wolke{i}",*[q if i==1 else q[:,::-1] for q in wolke(i)])
h_,w_=128,256; q=(np.arange(w_)/w_)[None]; yy=(np.arange(h_)/h_)[:,None]; m=kachel(w_,1,77,14,0)[0][None]; wel=.58+.13*np.sin(q*9+1)+.05*np.sin(q*23)   # Polarlicht
a=np.clip((yy-.05)/wel,0,1)**2.2*(yy<wel+.02)*(.68+.22*m)*np.sin(q*np.pi)**.8*np.clip((wel+.02-yy)*22,0,1); tex("polarlicht",np.ones((h_,w_,3))*255,np.clip(G(a,1),0,1))
def staub(seed):
    r_=np.random.default_rng(seed); d=np.zeros((n,n)); li=np.zeros((n,n))
    for q0,m,lo,hi in((.0,8,.4,.5),(.42,16,.26,.36),(.56,22,.17,.25)):
        for _ in range(m):
            a,q=r_.uniform(0,6.28),q0*r_.uniform(.6,1.1); X,Y,R=q*np.cos(a),q*np.sin(a),r_.uniform(lo,hi); k=np.clip((1-np.hypot(x-X,y-Y)/R)*3.2,0,1); d=np.maximum(d,k); li=li*(1-k)+np.clip(.5-((y-Y)*.8+(x-X)*.3)/R*.5,0,1)*k
    return rampen(G(li,1.5),[(0,'9c9cb0'),(.45,'d2d2de'),(.8,'f6f6fb'),(1,'ffffff')]),np.clip(G(d,3.2)*np.clip((1-r)*7,0,1),0,1)
tex("staub1",*staub(3)); tex("staub2",*staub(4))
n=320; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.hypot(x,y); w=np.arctan2(y,x); rg=np.random.default_rng(9)       # Eisblumen am Boden
P=rg.uniform(-1,1,(90,2)); D=np.sort(np.array([np.hypot(x-a,y-b) for a,b in P]),0); k=np.clip(1-(D[1]-D[0])*26,0,1); rad=.8+.12*np.sin(w*7)+.07*np.sin(w*17+1)
tex("frost",mische(np.ones((n,n,3))*C('8fdcff'),C('ffffff'),k),np.clip((rad-r)*9,0,1)*(.42+.58*k))

# --- Bühne: Himmel, Berge, Arena, Milchstraße
v=np.tile(np.linspace(1,0,64)[:,None],(1,16)); tex("abend",rampen(v,[(0,'7a4a58'),(.46,'e8825a'),(.505,'f7b67c'),(.55,'ee9a78'),(.62,'c97f96'),(.72,'7583bd'),(.86,'2f5fa4'),(1,'10306a')]))
def berg(seed):
    r_=np.random.default_rng(seed); n=448; y,x=np.mgrid[0:n,0:n]/(n-1); y=1-y; a=np.zeros((n,n)); rgb=np.zeros((n,n,3)); p=np.stack([x*6,y*6,x*0],-1); f=sum(rausch(p,seed+k,2.2*1.9**k,14)*.55**k for k in range(4))
    for t_ in range(3):                                                                         # drei Ebenen, vorne dunkler
        top=np.zeros(n); X=np.arange(n)/n
        for _ in range(4+t_): c_,b_,h_=r_.uniform(.15,.85),r_.uniform(.05,.12),r_.uniform(.45,.95)*(1-.22*t_); top=np.maximum(top,h_*np.clip(1-np.abs((X-c_)/b_)**2.6*.55,0,1)*(.96+.04*np.sin(X*90+c_*50)))
        top=top+.012*np.sin(X*140+seed)+.01*np.sin(X*61); d=top[None]-y+.02*f; m=np.clip(d*150,0,1)*(top[None]>.05); li=np.clip(.62+.28*f+.5*np.roll(f,3,1)-.5*f-.25*t_+.3*y,0,1)
        c=rampen(li,[(0,'3a3f63'),(.5,'7f86ad'),(1,'f3e6ea')]); c=mische(c,C('2f6b5c'),np.clip((np.sin(f*5+x*40)*.5+.3)*np.clip(1-d*9,0,1),0,.6)); rgb=rgb*(1-m[...,None])+c*m[...,None]; a=np.maximum(a,m)
    k=np.clip(1-y*1.7,0,1)**1.3; rgb=mische(rgb,C('d9b9bd'),k*.92); return rgb,a*np.clip(y*4.5,0,1)*np.clip(np.minimum(x,1-x)*14,0,1)
tex("berg1",*berg(21)); tex("berg2",*berg(34))
n=640; y,x=(np.mgrid[0:n,0:n]+.5)/n; r=np.hypot(x,y); w=np.arctan2(y,x)                          # Viertel der Arena, wird viermal gedreht
ln=lambda d,b: np.clip(1.5-np.abs(d)/b*1.5,0,1)
A=sum(ln(r-R_,b_) for R_,b_ in((.1,.005),(.3,.004),(.325,.007),(.6,.004),(.68,.004),(.695,.003),(.86,.003),(.97,.008),(.945,.003)))
def falte(k): q=(w/(np.pi/2)*k)%1-.5; return q
q=falte(4); A=A+ln(np.abs(q)-.47*np.sin(np.clip((r-.1)/.2,0,1)*np.pi)**.8,.03)*(r>.1)*(r<.3)+ln(np.abs(q)-.25*np.sin(np.clip((r-.1)/.15,0,1)*np.pi)**.8,.035)*(r>.1)*(r<.25)
MU=np.array([[1,1,1,1,1,1,0],[1,0,0,0,0,1,0],[1,0,1,1,0,1,0],[1,0,1,0,0,1,0],[1,0,1,1,1,1,0],[1,0,0,0,0,0,0],[1,1,1,1,1,1,1]]); u_=((w/(np.pi/2)*22)%1*7).astype(int).clip(0,6); v_=((.68-r)/.08*7).astype(int); A=A+np.where((r>.6)&(r<.68),MU[v_.clip(0,6),u_],0)*.9
q=falte(2); s_=q*r*np.pi/4; z_=(r-.35)/.045; ba=((z_%1)<.55)&(z_>0)&(z_<5)&(np.abs(s_)<.1); lk=(np.floor(z_)%2==1)&(np.abs(s_)<.014); A=A+(ba&~lk)*.85                     # Trigramme
q=falte(8); A=A+ln((r-.86)-.075*np.abs(np.cos(q*np.pi)),.006)*(r>.86)+ln(np.hypot(q*r*np.pi/16,r-.78)-.045,.004)+ln(np.hypot(q*r*np.pi/16,r-.78)-.02,.006)
tex("arena",np.ones((n,n,3))*255,np.clip(np.clip(A,0,1)+.35*G(np.clip(A,0,1),5),0,1)*(r<.985))
y,x=(np.mgrid[0:128,0:256]+.5)/[[[128]],[[256]]]; p=np.stack([x*5,y*2.5,x*0],-1); f=sum(rausch(p,90+k,1.6*2**k,14)*.6**k for k in range(5)); q=np.exp(-((y-.5-.08*np.sin(x*5))/.16)**2)
tex("milch",np.ones((128,256,3))*255,np.clip(q*(.45+.4*f),0,1)*np.sin(x*np.pi)**.7)

# ---------- Schreiben ----------
B="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
stuecke=[]
for k,(v,t,uv) in M.items():
    lo,hi=v.min(0),v.max(0); q=np.round((v-lo)/np.maximum(hi-lo,1e-9)*65535).astype('<u2'); ul,uh=uv.min(0),uv.max(0)
    w=np.round((uv-ul)/np.maximum(uh-ul,1e-9)*65535).astype('<u2')
    d=base64.b64encode(q.tobytes()+w.tobytes()+t.astype('<u2').tobytes()).decode()
    z=lambda a:"{"+",".join(f"{x:.5g}" for x in a)+"}"
    stuecke.append((f'{k}={{art="netz",fl={FL[k]},n={len(v)},t={len(t)},lo={z(lo)},hi={z(hi)},ul={z(ul)},uh={z(uh)},',d))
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
