"""Gemeinsames Werkzeug: Netze aus Formeln, Drehteile, Papierschnitte, Texturen, Schreiben als Luau-Module."""
import base64, sys
from pathlib import Path
import numpy as np
from skimage.measure import marching_cubes
from PIL import Image
from PIL import ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter as G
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
def stern(U,W):
    k=kugel(U,W); a=np.abs(k); s=.62; r=(a[...,0]**s+a[...,1]**s+a[...,2]**s)**(-1/s); return k*r[...,None]*np.array([1,1.35,1])
def linse(U,W): k=kugel(U,W); y=k[...,1]; b=.5*(1-np.abs(y))**.9; h=np.hypot(k[...,0],k[...,2])+1e-9; return np.stack([k[...,0]/h*b*.5,k[...,2]/h*b*.16,-y*.5],-1)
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
def klinge_(y,b,d):                                                                                  # flache Raute entlang Y
    k=len(y); y,b,d=map(np.array,(y,b,d)); v=np.stack([np.stack(q,-1) for q in((b,y,0*y),(0*y,y,d),(-b,y,0*y),(0*y,y,-d))]).reshape(-1,3); ix=np.arange(4*k).reshape(4,k); q=np.stack([ix[:,:-1],np.roll(ix,-1,0)[:,:-1],np.roll(ix,-1,0)[:,1:],ix[:,1:]],-1).reshape(-1,4); t=np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]; return v,aussen(v,t)
def spiegel(p): q=p.copy(); q[...,0]=np.abs(p[...,0]); return q
def ell(p,c,r): r=np.array(r,float); q=(p-np.array(c,float))/r; k=np.linalg.norm(q,axis=-1); return (k-1)*r.min()
beide=lambda f: ver(f,lage(f,None,(0,0,0),(-1,1,1)))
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
def C(h): return np.array([int(h[i:i+2],16) for i in (0,2,4)],float)
def kachel(w,h,seed,fx,fy,n=26):   # nahtloses Rauschen
    r=np.random.default_rng(seed); y,x=np.mgrid[0:h,0:w]; x=x/w*2*np.pi; y=y/h*2*np.pi; o=0
    for _ in range(n): o=o+np.sin(r.integers(-fx,fx+1)*x+r.integers(-fy,fy+1)*y+r.uniform(0,6.28))
    return o/np.sqrt(n/2)
def mische(b,f,a): return b+(f-b)*np.clip(a,0,1)[...,None]
def rampen(l,st): return np.stack([np.interp(l,[a for a,_ in st],[C(b)[i] for _,b in st]) for i in range(3)],-1)
T={}
def tex(name,rgb,alpha=None): T[name]=(rgb,alpha)
def marmor(w,h,seed,st,ader,fx=2,fy=2):
    a,b=kachel(w,h,seed,fx,fy),kachel(w,h,seed+1,fx+2,fy+2); l=np.clip(.5+.22*a+.12*np.sin(b*2+a*2),0,1); r=rampen(l,st); return mische(r,C(ader),np.clip(1-np.abs(np.sin(a*2.2+b))*7,0,1)*.9)
H={}                                                                                           # Höhenbilder: daraus entsteht im Spiel das Relief (Normal Map)
def relief(name,h,staerke): H[name]=(h,staerke)
def palette(rgba,k):                                                                           # bis 4096 Farben, mit feinem Rauschen gegen Streifen
    h,w=rgba.shape[:2]; q=rgba.reshape(-1,rgba.shape[2]).astype(float); r=np.random.default_rng(1)
    from scipy.spatial import cKDTree
    from sklearn.cluster import MiniBatchKMeans
    m=MiniBatchKMeans(k,random_state=1,batch_size=8192,max_iter=60,n_init=1).fit(q[r.choice(len(q),min(90000,len(q)),False)]); ce=np.clip(m.cluster_centers_,0,255); d=cKDTree(ce); ab,_=d.query(q[::97]); return ce.round().astype(int),d.query(q+r.uniform(-1,1,q.shape)*np.median(ab)*.7)[1].reshape(h,w)
def schreiben():
    B="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"; BB=np.frombuffer(B.encode(),'u1')
    zwei=lambda x: np.stack([BB[x.ravel()//64],BB[x.ravel()%64]],-1).tobytes().decode()
    stuecke=[]
    for k,(v,t,uv) in M.items():
        lo,hi=v.min(0),v.max(0); q=np.round((v-lo)/np.maximum(hi-lo,1e-9)*65535).astype('<u2'); ul,uh=uv.min(0),uv.max(0)
        w=np.round((uv-ul)/np.maximum(uh-ul,1e-9)*65535).astype('<u2')
        d=base64.b64encode(q.tobytes()+(b'' if FL[k]==3 else w.tobytes())+t.astype('<u2').tobytes()).decode()
        z=lambda a:"{"+",".join(f"{x:.5g}" for x in a)+"}"
        stuecke.append((f'{k}={{art="netz",fl={FL[k]},ao=0,n={len(v)},t={len(t)},lo={z(lo)},hi={z(hi)},ul={z(ul)},uh={z(uh)},',d))
    for k,(rgb,al) in T.items():
        h,w=rgb.shape[:2]; al=np.ones((h,w)) if al is None else al; q=np.clip(np.c_[rgb.reshape(-1,3),al.ravel()*255],0,255).reshape(h,w,4)
        if np.ptp(rgb)==0: pal=np.c_[np.full((64,3),rgb.ravel()[0]).astype(int),np.arange(64)*255//63]; d=BB[np.round(al*63).astype(int).ravel()].tobytes().decode(); g=1
        else:
            g=1 if w*h<=128*128 or k in KLEIN else 2; pal,ix=palette(q,63 if g==1 else 2048); d=BB[ix.ravel()].tobytes().decode() if g==1 else zwei(ix)
        stuecke.append((f'bild_{k}={{art="bild",k={g},b={w},h={h},pal="{"".join("%02x"%x for x in pal.ravel())}",',d))
    for k,(h,st) in H.items(): a=(h-h.min())/np.ptp(h); stuecke.append((f'relief_{k}={{art="relief",b={h.shape[1]},h={h.shape[0]},f={st*np.ptp(h):.5g},',zwei(np.round(a*4095).astype(int))))
    for f in AUS.glob("*.luau"): f.unlink()
    LIM=180000; teile=[[]]; g=0     # Studio erlaubt höchstens 200.000 Zeichen pro Script
    zeilen=[]
    for kopf,d in stuecke:                                                                         # Langes auf mehrere Module verteilen
        n0=170000-len(kopf); st=[d[:n0]]+[d[i:i+170000] for i in range(n0,len(d),170000)]; name=kopf.split("=")[0]; zeilen.append(kopf+f'st={len(st)},d="{st[0]}"}},\n'); zeilen+=[f'{name}__{i+2}={{d="{x}"}},\n' for i,x in enumerate(st[1:])]
    for s in zeilen:
        if g+len(s)>LIM: teile.append([]); g=0
        teile[-1].append(s); g+=len(s)
    for i,t in enumerate(teile): (AUS/f"Daten{i+1}.luau").write_text("-- Automatisch erzeugt von tools/modelle.py: Modelle und Texturen\nreturn {\n"+"".join(t)+"}\n")
    print("Module",len(teile),sum(len(v) for v,_,_ in M.values()),"Punkte",sum(len(d) for _,d in stuecke)//1000,"KB")
KLEIN=set()
