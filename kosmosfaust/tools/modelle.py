"""Erzeugt alle 3D-Modelle und Texturen der Kosmosfaust als Luau-Module (src/daten/)."""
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
    v=v+np.array(lo); return v,aussen(v,t)
def aussen(v,t):
    vol=np.einsum('ij,ij->i',v[t[:,0]],np.cross(v[t[:,1]],v[t[:,2]])).sum()
    return t if vol>0 else t[:,::-1]
def normalen(v,t):
    n=np.zeros_like(v); c=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])
    for i in range(3): np.add.at(n,t[:,i],c)
    return n/np.maximum(np.linalg.norm(n,axis=1),1e-9)[:,None]
def plan_uv(v,sx,sy): return np.stack([(v[:,0]+v[:,2]*.8)/sx,-v[:,1]/sy],-1)

# Glut-Adern: Netz entlang |f|<w sauber ausschneiden
def adern(v,t,f,w,hoch):
    n=normalen(v,t); P=v+n*hoch; polys=[[(P[i],f[i]) for i in tri] for tri in t if np.abs(f[tri]).min()<w*3 or np.ptp(np.sign(f[tri]))>0]
    vs,ts=[],[]
    def clip(poly,g):
        o=[]
        for i in range(len(poly)):
            (a,fa),(b,fb)=poly[i],poly[(i+1)%len(poly)]; ga,gb=g(fa),g(fb)
            if ga>=0: o.append((a,fa))
            if ga*gb<0: s=ga/(ga-gb); o.append((a+(b-a)*s,fa+(fb-fa)*s))
        return o
    for q in polys:
        q=clip(q,lambda x:w-x)
        if len(q)>2: q=clip(q,lambda x:x+w)
        if len(q)>2:
            b=len(vs); vs+= [x[0] for x in q]; ts+=[[b,b+i,b+i+1] for i in range(1,len(q)-1)]
    vs=np.array(vs); key=np.round(vs/0.004).astype(int); _,ix,inv=np.unique(key,axis=0,return_index=True,return_inverse=True)
    ts=inv.reshape(-1)[np.array(ts)]; ts=ts[(ts[:,0]!=ts[:,1])&(ts[:,1]!=ts[:,2])&(ts[:,0]!=ts[:,2])]
    return vs[ix],ts

M={}
def dazu(name,v,t,uv): M[name]=(v,t,uv); print(name,len(v),len(t))
def mit_adern(name,v,t,uv,f,w,hoch=.02):
    dazu(name,v,t,uv); a,b=adern(v,t,f,w,hoch); dazu(name+"_glut",a,b,np.zeros((len(a),2)))

# ---------- Hand (Handgelenk 0, Finger +Y, Handfläche -Z, Daumen -X) ----------
def glied(l,d,kralle=False):
    r=d/2
    def f(p):
        x,y,z=p[...,0],p[...,1],p[...,2]
        a=kegel(p,(0,0,0),(0,l*.92,0),r*1.02,r*(.86 if not kralle else .8))
        a=sm(a,kasten(p,(0,l*.5,r*.35),(r*.86,l*.52,r*.62),r*.3),.16)          # Rückenplatte
        a=sm(a,kegel(p,(0,l*.35,r*.75),(0,-l*.2,r*1.75),r*.42,.01),.12)         # Gelenkdorn
        a=sm(a,kegel(p,(0,l*.45,-r*.45),(0,l*.75,-r*.4),r*.62,r*.5),.15)        # Polster
        if kralle: a=sm(a,kegel(p,(0,l*.8,0),(0,l*1.95,-l*.55),r*.72,.01),.16)
        return a+.045*np.sin(x*9+rausch(p,3,2.2)*1.6)*.6+.02*rausch(p,5,5)
    return netz(f,(-r-.35,-l*.45-.35,-r-.8),(r+.35,l*(2.1 if kralle else 1.2)+.3,r*2+.3),.105)
for i,(l,d) in enumerate([(1.75,.98),(1.25,.9),(1.0,.8)]):
    v,t=glied(l,d,i==2); mit_adern(f"glied{i+1}",v,t,plan_uv(v+[i*1.3,i*2,0],5,8),rausch(v,21+i,2.6)+.15,.13)
def palm(p):
    a=kasten(p,(0,2.2,0),(2.05,1.9,.72),.55)
    a=sm(a,kasten(p,(0,.3,0),(1.45,1.1,.7),.6),.5)
    a=sm(a,kegel(p,(-1.35,.7,-.35),(-1.9,1.5,-.5),.8,.6),.4)
    a=sm(a,kegel(p,(1.45,.8,-.3),(1.5,2.2,-.35),.65,.5),.4)
    a=sm(a,kasten(p,(0,2.2,.62),(1.5,1.35,.35),.3),.25)
    for i in range(4):
        x=(i-1.5)*1.02; a=sm(a,kegel(p,(x,3.9,.1),(x,3.7,.1),.6,.6),.22)
        a=sm(a,kegel(p,(x,3.55,.6),(x*1.12,3.9+.12*(i%2),1.95),.36,.01),.16)
    for s in (-1,1): a=sm(a,kegel(p,(s*1.7,1.4,.4),(s*2.7,.2,1.3),.4,.01),.2)
    hohl=np.linalg.norm((p-np.array([0,2.3,-1.25]))*[1,1,1.3],axis=-1)-.9
    a=-sm(-a,hohl,.35)
    return a+.05*np.sin(p[...,1]*2+p[...,0]*5+rausch(p,8,1.6)*2)+.02*rausch(p,9,4)
v,t=netz(palm,(-3.2,-1.4,-1.7),(3.2,5,2.4),.135); mit_adern("palme",v,t,plan_uv(v,5,8),rausch(v,37,2.1)+.12,.085)
def arm(p):
    y=p[...,1]; w=np.arctan2(p[...,2],p[...,0])
    r=np.hypot(p[...,0],p[...,2]); u=np.clip(-y/9,0,1.4)
    R=1.12+.85*u**.8+.12*np.sin(w*5+y*1.3)+.07*np.sin(w*9-y*2.1)
    a=np.maximum(r-R,np.maximum(y-.6,-y-8.2))*.8
    for yy,n,l in ((-1.0,7,1.0),(-3.6,8,1.5),(-6.2,9,2.0)):
        rr=1.0+.85*(-yy/9)**.8
        for i in range(n):
            g=i/n*6.283+yy; c,s=np.cos(g),np.sin(g)
            a=sm(a,kegel(p,(c*rr*.95,yy,s*rr*.95),(c*(rr+l*.62),yy-l,s*(rr+l*.62)),.38,.01),.2)
    for i in range(9):                                                        # zerfetztes Ende
        g=i/9*6.283; c,s=np.cos(g),np.sin(g); L=2.2+1.9*((i*7)%5)/4
        a=sm(a,kegel(p,(c*1.35,-7.8,s*1.35),(c*(1.5+.25*L),-8.2-L,s*(1.5+.25*L)),.62,.01),.3)
    return a+.03*rausch(p,12,3.5)
v,t=netz(arm,(-3.9,-12.8,-3.9),(3.9,1,3.9),.2); mit_adern("arm",v,t,np.stack([np.arctan2(v[:,2],v[:,0])/6.283*2,-v[:,1]/8],-1),rausch(v*[1,.55,1],41,1.5)+.1,.09,.03)
# UV-Naht am Arm: Rückseite spiegeln statt springen
v,t,uv=M["arm"]; uv[:,0]=np.abs(uv[:,0]); 

# ---------- Umgebung ----------
def dorn(p):
    q=p.copy(); q[...,0]=p[...,0]-.18*np.clip(p[...,1],0,3)**2*.5
    a=kegel(q,(0,-.2,0),(0,2.6,0),.62,.01)
    a=sm(a,kegel(q,(.35,-.2,.2),(.95,1.0,.35),.36,.01),.15); a=sm(a,kegel(q,(-.3,-.2,-.2),(-.9,.75,-.3),.34,.01),.15)
    w=np.arctan2(p[...,2],p[...,0]); return a+.06*np.sin(w*4+p[...,1]*2)+.035*rausch(p,14,4)
v,t=netz(dorn,(-1.6,-.9,-1.2),(2.0,3,1.2),.12); mit_adern("dorn",v,t,plan_uv(v,4,4),rausch(v,51,2)+.2,.13)
def fels(p):                                                     # kantiger Kristallbrocken
    r=np.random.default_rng(6); d=r.normal(size=(13,3)); d/=np.linalg.norm(d,axis=1)[:,None]
    return np.max([p@(k*[1,.62,1])-h for k,h in zip(d,r.uniform(.5,.8,13))],axis=0)+.02*rausch(p,15,3,8)
v,t=netz(fels,(-1.7,-2.4,-1.7),(1.7,2.4,1.7),.17); mit_adern("fels",v,t,plan_uv(v,4,4),rausch(v,52,2)+.1,.16)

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
def scheibe(U,W): a=U*2*np.pi; q=W*2*np.pi; r=1.75+.36*np.cos(q); return np.stack([r*np.cos(a),.03*np.sin(q),r*np.sin(a)],-1)
v,t,uv=gitter(scheibe,56,8); uv=np.stack([uv[:,0]*4,.1+.8*np.abs(uv[:,1]*2-1)],-1); dazu("scheibe",v,putz(v,t),uv)
def sichel(U,W): # Bogen in der XZ-Ebene, spitz an beiden Enden
    a=(U-.5)*np.radians(235); b=(np.sin(np.pi*U**.8)**.75+1e-3)*.22; q=W*2*np.pi
    r=1-b*.55+b*.55*np.cos(q)+.1*np.sin(np.pi*U); return np.stack([r*np.sin(a),b*.3*np.sin(q)+.1*np.cos(q)*b,-r*np.cos(a)],-1)
v,t,uv=gitter(sichel,48,10); uv=np.stack([np.abs(uv[:,1]*2-1),uv[:,0]],-1); dazu("sichel",v,putz(v,t),uv)
def krone(U,W): # Flammenkranz des Einschlags
    a=U*2*np.pi; z=np.abs(((U*17)%1)*2-1); z2=np.abs(((U*41+.3)%1)*2-1); H=.2+.55*(1-z)**1.6*(.7+.3*np.sin(a*3+1))+.13*(1-z2)
    h=np.abs(W*2-1); innen=np.where(W<.5,1,-1)*.05*np.sin(np.pi*W)**1; hh=1-h; y=hh*H; r=.8+.42*hh**1.7*(.6+.8*H)+innen*(1-hh)
    a=a+.18*hh; return np.stack([r*np.cos(a),y,r*np.sin(a)],-1)
v,t,uv=gitter(krone,204,8); uv=np.stack([uv[:,0]*8,np.abs(uv[:,1]*2-1)*.5],-1); dazu("krone",v,putz(v,t),uv)
def saeule(U,W):
    a=U*2*np.pi; r=(.34+.66*np.exp(-W*9)+.1*W)*(1+.16*np.sin(a*5+W*16)+.08*np.sin(a*9-W*22)); r=r*(1-W**14)*(1-.0*W); a=a+W*2.5
    return np.stack([r*np.cos(a),W,r*np.sin(a)],-1)
v,t,uv=gitter(saeule,40,28); uv=np.stack([uv[:,0]*2,-uv[:,1]*2.5],-1); dazu("saeule",v,putz(v,t),uv)
def portal(U,W): a=U*2*np.pi; r=W*(1+.05*np.sin(a*9)*W**4); return np.stack([r*np.cos(a),.02*(1-W),r*np.sin(a)],-1)
v,t,uv=gitter(portal,54,10); t=t[np.linalg.norm(np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]),axis=1)>1e-9]
if np.cross(v[t[0,1]]-v[t[0,0]],v[t[0,2]]-v[t[0,0]])[1]<0: t=t[:,::-1]
uv=np.stack([uv[:,0]*3+uv[:,1]*.8,uv[:,1]*.7],-1); dazu("portal",v,t,uv)

def akkret(U,W): # Scheibe des Schwarzen Lochs
    a=U*2*np.pi; q=W*2*np.pi; r=2.05+.98*np.cos(q); return np.stack([r*np.cos(a),.035*np.sin(q),r*np.sin(a)],-1)
v,t,uv=gitter(akkret,64,16); uv=np.stack([uv[:,0],(np.hypot(v[:,0],v[:,2])-1.07)/1.96*.94+.03],-1); dazu("akkret",v,putz(v,t),uv)

# ---------- Texturen ----------
def C(h): return np.array([int(h[i:i+2],16) for i in (0,2,4)],float)
def kachel(w,h,seed,fx,fy,n=26):   # nahtloses Rauschen
    r=np.random.default_rng(seed); y,x=np.mgrid[0:h,0:w]; x=x/w*2*np.pi; y=y/h*2*np.pi; o=0
    for _ in range(n): o=o+np.sin(r.integers(-fx,fx+1)*x+r.integers(-fy,fy+1)*y+r.uniform(0,6.28))
    return o/np.sqrt(n/2)
def mische(b,f,a): return b+(f-b)*np.clip(a,0,1)[...,None]
def rampen(l,st): return np.stack([np.interp(l,[a for a,_ in st],[C(b)[i] for _,b in st]) for i in range(3)],-1)
def malerei(w,h,seed,fx,fy,schwarz,tief,hell,rot,glut,staub=0):
    a,b=kachel(w,h,seed,fx,fy),kachel(w,h,seed+1,fx,fy); c=kachel(w,h,seed+2,fx+1,fy+1)
    y,x=np.mgrid[0:h,0:w]; warp=a*.55+.35*np.sin(b*1.7+a)
    falte=(warp*1.5+b*.45)%1; falte2=(warp*2.1-c*.5+.4)%1
    img=np.ones((h,w,3))*C(schwarz)
    img=mische(img,C(tief),np.clip((c+.55)*1.6,0,1)*(1-falte)*1.2)
    img=mische(img,C(hell),np.clip((.16-falte2)*9,0,1)*np.clip(b*2+.5,0,1)*.95)
    m=np.clip(a*2.2+.35,0,1); img=mische(img,C(rot),(1-falte)**2.6*m)
    img=mische(img,C(glut),np.clip((.055-falte)*30,0,1)*np.clip(m*1.6-.7,0,1))
    img*= (1-.9*np.clip((falte-.93)*14,0,1))[...,None]                          # harte Schattenkante
    r=np.random.default_rng(seed+9)
    for _ in range(staub):
        X,Y,q=r.integers(2,w-3),r.integers(2,h-3),r.uniform(.4,1); img[Y,X]=mische(img[Y,X][None],C('ffe9f0'),np.array([q]))[0]
        if q>.8:
            for dx,dy in((1,0),(-1,0),(0,1),(0,-1)): img[Y+dy,X+dx]=mische(img[Y+dy,X+dx][None],C('ff9ab8'),np.array([.5]))[0]
    return np.clip(img,0,255)
T={}
def tex(name,rgb,alpha=None): T[name]=(rgb,alpha)
tex("fluss",malerei(256,512,5,3,3,'050209','2c1080','6a34ff','c8102e','ff6a5a',420))
tex("streif",malerei(128,512,15,4,1,'050209','2c1080','6a34ff','d3122f','ffb0a0'))
def fb(p,seed,f,okt=5):
    return sum(rausch(p,seed+q,f*1.9**q,16)*.55**q for q in range(okt))
def planet(k,i,f):                                               # echte Planetenoberflächen, nahtlos auf der Kugel
    U,W=np.meshgrid(np.arange(256)/256,(np.arange(128)+.5)/128); p=kugel(U,W); y=p[...,1]; n=fb(p,300+i*20,2.2); d=fb(p,310+i*20,6.)
    st=[(0,f[0]),(.3,f[1]),(.6,f[3]),(.85,f[2]),(1.1,f[4])]
    if k in("kupfer","magenta"):                                  # Gasriese: Bänder mit Wirbeln
        b=.5+.32*np.sin(y*15+n*.55+d*.25)+.16*np.sin(y*34+n*.8)+.06*d
        q=np.linalg.norm(p-np.array([-.35,-.33,-.87]),axis=-1); b=np.where(q<.3,1.02-.35*np.cos(q*42),b)
    elif k=="azur":                                               # Ozean, Land, Wolken
        l=rampen(np.clip(.45+n*.3,0,1),[(0,'03102e'),(.5,'0a3f9c'),(.62,'1f8fe0')]); land=rampen(np.clip(.5+d*.3,0,1),[(0,'123c24'),(.6,'3f7a3a'),(1,'b09a5a')])
        l=mische(l,land,np.clip((n-.35)*7,0,1)); w=fb(p*[1,2.2,1]+n[...,None]*.12,380,3.2); return mische(l,C('f4fbff'),np.clip((w-.15)*1.6,0,.95))
    elif k=="sonne": b=.72+.16*np.abs(d)+.22*np.clip(n,-1,1)
    elif k=="glut": b=np.clip(1.05-np.abs(n)*3.2,0,1)*.95+.12+.06*d   # Lavarisse
    else: b=.48+.2*n+.13*d
    return rampen(np.clip(b,0,1.1),st)
P=dict(kupfer=('120503','7a2c0c','ff9a3c','d8480f','ffe0a0'),azur=('020614','0f2f9a','35b8ff','1f5cff','c8f4ff'),sonne=('c03000','ff6a08','ffd060','ff7a10','fff6c8'),
 magenta=('0c0212','5a1088','d060ff','e01890','ffc0ec'),jade=('020c0a','0a5a50','30f0b0','0fa070','d0ffe8'),glut=('0c0202','6a0a14','ff5a3a','d81222','ffc890'),mond=('0a0a12','3c3c5c','b8b8e8','7a6ab0','ffffff'))
for i,(k,f) in enumerate(P.items()): tex(k,planet(k,i,f))
def rauch(seed):
    from scipy.ndimage import gaussian_filter as g
    n=128; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.random.default_rng(seed); d=np.zeros((n,n)); licht=np.zeros((n,n))
    fb=sum(g(r.normal(size=(n,n)),s)*s*w for s,w in((9,1.2),(4.5,.9),(2.2,.55),(1.1,.3)))*2.2
    for q0,m,lo,hi in((.0,8,.4,.5),(.42,16,.26,.36),(.56,22,.17,.25)):        # großer Kern, kleine Puffs am Rand
        for _ in range(m):
            a,q=r.uniform(0,6.28),q0*r.uniform(.6,1.1); X,Y,R=q*np.cos(a),q*np.sin(a),r.uniform(lo,hi)
            e=np.sqrt((x-X)**2+(y-Y)**2)/R+fb*.05; k=np.clip((1-e)*5,0,1); d=np.maximum(d,k)
            h=np.clip(.42-((y-Y)*.75+(x-X)*.45)/R*.45,0,1); licht=licht*(1-k)+h*k
    return np.clip(g(licht,1.6)*.8+fb*.1,0,1),np.clip(g(d,1.6)*np.clip((1.0-np.hypot(x,y))*7,0,1),0,1)
from scipy.ndimage import gaussian_filter as G, map_coordinates
def rampen(l,st): return np.stack([np.interp(l,[a for a,_ in st],[C(b)[i] for _,b in st]) for i in range(3)],-1)
n=128; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.hypot(x,y)
for i in (1,2):                                            # Rauch: oben kühl violett, unten von Glut angestrahlt
    l,al=rauch(i); rgb=rampen(l,[(0,'0a0416'),(.35,'221046'),(.65,'4c2590'),(1,'8a48c8')])
    unten=np.clip((y+.05)*1.1,0,1)*np.clip(l*1.5,0,1); tex(f"rauch{i}",mische(rgb,C('c8142e'),unten*.75),al)
weiss=np.ones((n,n,3))*255
tex("schein",weiss,np.clip(1-r,0,1)**2.2)
f=np.clip(.03/(np.abs(x)+.02)*(1-np.abs(y))**3+.03/(np.abs(y)+.02)*(1-np.abs(x))**3,0,1)*np.clip(1.05-r,0,1); tex("funkel",weiss,np.clip(f+np.clip(1-r*3,0,1),0,1))
tex("ring",weiss,np.clip(np.exp(-((r-.86)/.035)**2)+.35*np.clip(r/.86,0,1)**7*(r<.86),0,1))
tex("photon",weiss,np.clip(np.exp(-((r-.5)/.03)**2)+.55*np.exp(-np.maximum(r-.5,0)/.12)*(r>=.5)*np.clip((1-r)*4,0,1),0,1))
w=np.arctan2(y,x); rg=np.random.default_rng(4); st=sum(np.clip(np.cos((w-a)*1)**1,0,1)**k*v for a,k,v in zip(rg.uniform(0,6.28,46),rg.uniform(900,5000,46),rg.uniform(.4,1,46)))
tex("strahlen",weiss,np.clip(st*np.clip(1-r,0,1)**1.1+np.clip(1-r*4,0,1),0,1))
def flamme(seed):                                          # lodernde Zungen, Kern schwarz, Rand glühend
    a=kachel(n,n,seed,4,3); b=kachel(n,n,seed+1,7,5); h=(1-y)/2                          # h: 0 unten, 1 oben
    xx=x+.2*h*np.sin(y*5+a)+.09*b*h; breite=.62*np.clip(1-h,0,1)**.75*(1-np.exp(-h*9))*(1+.28*np.sin(xx*11+a*2+y*4)*h**.5)
    e=breite-np.abs(xx); al=np.clip(e*14,0,1); k=np.clip(e/.3,0,1)
    return rampen(k,[(0,'fff0d8'),(.12,'ff5a34'),(.34,'d01030'),(.62,'3a0a50'),(1,'07020e')]),al
for i in (1,2): tex(f"flamme{i}",*flamme(80+i*5))
h,w=192,256; no=kachel(w,h,140,2,16,40); no2=kachel(w,h,141,5,26,40); q=np.arange(h)/(h-1)     # glühende Spiralbahnen
for i in range(h): v0=int(q[i]**.7*w*1.2); no[i]=np.roll(no[i],v0); no2[i]=np.roll(no2[i],v0)
l=np.clip((1.12-q[:,None]*.95)+no*.17+no2*.1,0,1.2)*np.clip((1-q[:,None])*9,.15,1)
tex("akkret",rampen(l,[(0,'0a0104'),(.2,'4a0512'),(.42,'c81a1e'),(.62,'ff6a18'),(.82,'ffc860'),(1.05,'fffbe8')]))
n=256; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.hypot(x,y)+1e-6; w=np.arctan2(y,x)            # Galaxie
rg=np.random.default_rng(12); no=sum(G(rg.normal(size=(n,n)),q)*q*v for q,v in((12,1.),(6,.8),(3,.6),(1.5,.45)))*1.6
ph=w*2+np.log(r+.05)*5.2+no*.55; arm=(.5+.5*np.cos(ph))**2.2; huelle=np.clip(1-r,0,1)**.9
hell=np.clip(arm*huelle*1.35+np.exp(-(r/.08)**2)*1.0+np.exp(-(r/.26)**2)*.3+no*.1*huelle,0,1.4)
rgb=rampen(hell,[(0,'0a0322'),(.25,'2c0f86'),(.5,'8a22c8'),(.72,'ff3a6a'),(.95,'ffb080'),(1.2,'fffaf0')])
stb=np.zeros((n,n)); idx=rg.integers(8,n-8,(2,900)); stb[idx[0],idx[1]]=rg.uniform(.3,1,900)*(huelle[idx[0],idx[1]]>.12)
rgb=mische(rgb,C('ffffff'),stb+G(stb,.8)*1.2); al=np.clip(hell*1.7+huelle*.55+stb,0,1)*np.clip((1-r)*6,0,1); tex("galaxie",rgb,al)

# ---------- Schreiben ----------
B="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
stuecke=[]
for k,(v,t,uv) in M.items():
    lo,hi=v.min(0),v.max(0); q=np.round((v-lo)/np.maximum(hi-lo,1e-9)*65535).astype('<u2'); ul,uh=uv.min(0),uv.max(0)
    w=np.round((uv-ul)/np.maximum(uh-ul,1e-9)*65535).astype('<u2')
    d=base64.b64encode(q.tobytes()+w.tobytes()+t.astype('<u2').tobytes()).decode()
    z=lambda a:"{"+",".join(f"{x:.5g}" for x in a)+"}"
    stuecke.append((f'{k}={{art="netz",n={len(v)},t={len(t)},lo={z(lo)},hi={z(hi)},ul={z(ul)},uh={z(uh)},',d))
for k,(rgb,al) in T.items():
    h,w=rgb.shape[:2]
    if al is None:
        im=Image.fromarray(rgb.astype('uint8')).quantize(64,method=0,dither=0); pal=np.array(im.getpalette()[:192]+[0]*192)[:192].reshape(64,3); ix=np.array(im); pal=np.c_[pal,np.full(64,255)]
    elif np.ptp(rgb)==0: ix=np.round(al*63).astype(int); pal=np.c_[np.full((64,3),255),np.arange(64)*255//63]
    else:
        from scipy.cluster.vq import kmeans2,vq
        q=np.c_[rgb.reshape(-1,3)*(.25+.75*al.reshape(-1,1)),al.ravel()*300]; m=q[al.ravel()>.02]; z=np.random.default_rng(1)
        ce,_=kmeans2(m[z.choice(len(m),min(6000,len(m)),False)],63,seed=1,minit='++'); ce=np.r_[ce,[[0,0,0,0]]]; ix,_=vq(q,ce); ix[al.ravel()<.03]=63; a=np.clip(ce[:,3]/300,0,1); a[63]=0
        pal=np.c_[np.clip(ce[:,:3]/(.25+.75*a[:,None]),0,255),a*255].astype(int); ix=ix.reshape(h,w)
    d="".join(B[i] for i in ix.ravel()); stuecke.append((f'{k}={{art="bild",b={w},h={h},pal="{"".join("%02x"%x for x in pal.ravel())}",',d))
for f in AUS.glob("*.luau"): f.unlink()
LIM=180000; teile=[[]]; g=0     # Studio erlaubt höchstens 200.000 Zeichen pro Script
for kopf,d in stuecke:
    s=kopf+f'd="{d}"}},\n'; assert len(s)<LIM,(kopf,len(s))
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
