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


# ---------- Drache (blickt nach -Z, oben +Y) ----------
def rohr_uv(v,sv=1.): w=np.arctan2(v[:,0],v[:,1]); return np.stack([np.abs(w)/np.pi*.98+.01,v[:,2]*sv],-1)   # 0 Rücken, 1 Bauch, ohne Naht
def segment(p):
    x,y,z=p[...,0],p[...,1],p[...,2]; w=np.arctan2(np.abs(x),y); r=np.hypot(x,y*1.04)
    R=.9+.17*np.clip((z+.62)/1.24,0,1)**1.5+.03*np.cos(w*9)*np.clip(z+.7,0,1)
    a=np.maximum(r-R,np.abs(z)-.62)*.85
    a=sm(a,kasten(p,(0,-.95,.02),(.55,.14,.5),.12),.12)                                        # Bauchplatte
    a=sm(a,kegel(p,(0,.8,-.2),(0,1.85,.85),.3,.01),.14); a=sm(a,kegel(p,(0,.8,-.45),(0,1.3,.05),.2,.01),.1)   # Rückenkamm
    for s in(-1,1): a=sm(a,kegel(p,(s*.85,.25,0),(s*1.32,.38,.85),.2,.01),.12)
    return a
v,t=netz(segment,(-1.6,-1.35,-.85),(1.6,2.05,1.15),.105); mit_adern("segment",v,t,rohr_uv(v,.8),np.abs(np.abs(np.arctan2(v[:,0],v[:,1]))-1.35)-.0+.12*np.sin(v[:,2]*5)-.03,.06,.03)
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
    return a+.018*np.sin(z*16)*np.clip(.7-np.abs(y-.4),0,1)
v,t=netz(schaedel,(-1.85,-1.25,-2.95),(1.85,2.15,2.1),.105); mit_adern("schaedel",v,t,rohr_uv(v,.5),rausch(v*[.0,1,1]+np.abs(v)*[1,0,0],7,1.7)+.35,.09,.025)
def kiefer(p):                                                                                 # Drehpunkt im Ursprung
    q=p.copy(); q[...,0]=np.abs(p[...,0]); a=kasten(q,(0,-.12,-1.2),(.5,.17,1.25),.16)
    a=sm(a,kegel(q,(.55,-.02,.1),(.45,-.1,-1.4),.27,.16),.18); a=sm(a,kegel(q,(0,-.2,-2.2),(0,-.75,-2.55),.24,.01),.15)
    for z in(-.5,-1.2,-1.8): a=sm(a,kegel(q,(.38,-.2,z),(.62,-.62,z+.45),.15,.01),.1)
    return -sm(-a,kasten(q,(0,.12,-1.2),(.3,.16,1.0),.1),.06)
v,t=netz(kiefer,(-1.0,-1.1,-2.85),(1.0,.5,.55),.09); mit_adern("kiefer",v,t,np.stack([np.clip(.55-v[:,1]*.6,.02,.98),v[:,2]*.5],-1),rausch(np.abs(v),9,2)+.4,.08,.025)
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
v,t=netz(horn,(-2,.4,.0),(2,3.75,3.25),.1); dazu("horn",v,t,plan_uv(np.abs(v),2,2.4))
def maehne(p):
    q=p.copy(); q[...,0]=np.abs(p[...,0]); a=np.full(p.shape[:-1],9.); rg=np.random.default_rng(3)
    for k in range(9):
        w=.12+k*.31; c,s=np.sin(w),np.cos(w); l=rg.uniform(1.5,2.5)*(1.1-.05*k); h=rg.uniform(.5,1.05)
        b=np.array([c*.85,s*.85,.55]); m=b+[c*h*.75,s*h*.75,l*.5]; e=m+[c*h*.1,s*h*.1+.25,l*.62]
        a=sm(a,sm(kegel(q,b,m,.3,.19),kegel(q,m,e,.19,.01),.1),.07)
    return a
v,t=netz(maehne,(-2.5,-1.9,.1),(2.5,2.6,4.),.13); dazu("maehne",v,t,np.stack([np.arctan2(np.abs(v[:,0]),v[:,1])*2,-(v[:,2]-.3)/3.6],-1))
def bein(p):                                                                                   # Schulter im Ursprung, nach -Y
    a=kegel(p,(0,.1,0),(.25,-.85,.55),.52,.32); a=sm(a,kegel(p,(.25,-.85,.55),(.2,-1.75,-.05),.3,.2),.14); a=sm(a,kegel(p,(.25,-.85,.6),(.35,-.7,1.35),.18,.01),.1)
    for i,w in enumerate((-.75,-.25,.25,.75)):
        k=np.array([.2+np.sin(w)*.6,-1.95,-.05-np.cos(w)*.62]); a=sm(a,kegel(p,(.2,-1.8,-.08),k,.2,.14),.1); a=sm(a,kegel(p,k,(k[0]+np.sin(w)*.35,-2.4,k[2]-np.cos(w)*.42),.13,.01),.05)
    return sm(a,kegel(p,(.2,-1.8,0),(.2,-2.2,.62),.15,.01),.08)
v,t=netz(bein,(-1.1,-2.6,-1.4),(1.35,.75,1.6),.1); dazu("bein",v,t,np.stack([np.clip(.35+v[:,0]*.25,.02,.9),v[:,1]*.6],-1))
def schweif(p):
    a=np.full(p.shape[:-1],9.); rg=np.random.default_rng(5)
    for k in range(9):
        w=k*.7; h=rg.uniform(.25,.95); l=rg.uniform(2,4.2); m=np.array([np.cos(w)*h*.8,np.sin(w)*h,l*.45]); e=m*[.75,.75,1]+[0,.2,l*.55]
        a=sm(a,sm(kegel(p,(0,0,-.2),m,.42,.24),kegel(p,m,e,.24,.01),.1),.1)
    return a
v,t=netz(schweif,(-1.4,-1.4,-.8),(1.4,1.5,4.6),.14); dazu("schweif",v,t,np.stack([np.abs(np.arctan2(v[:,0],v[:,1])),-(v[:,2]+.5)/4.6],-1))
# ---------- Kristall, Fels ----------
def facetten(p,seed,n,st,lo,hi):
    r=np.random.default_rng(seed); d=r.normal(size=(n,3)); d/=np.linalg.norm(d,axis=1)[:,None]
    return np.max([p@(k*st)-h for k,h in zip(d,r.uniform(lo,hi,n))],axis=0)
def saeulchen(p,w0,R,h,spitz):                                                                 # Sechskant mit schräger Spitze
    a=np.full(p.shape[:-1],-9.)
    for i in range(6):
        g=w0+i*np.pi/3; c,s=np.cos(g),np.sin(g); q=p[...,0]*c+p[...,2]*s; a=np.maximum(a,q-R*(1-.05*p[...,1]/h)); a=np.maximum(a,(q+(p[...,1]-h)*spitz*(1+.25*(i%2)))/np.hypot(1,spitz))
    return np.maximum(a,-p[...,1]-.35)
def dreh(p,ax,az): c,s=np.cos(ax),np.sin(ax); y=p[...,1]*c-p[...,2]*s; z=p[...,1]*s+p[...,2]*c; c,s=np.cos(az),np.sin(az); x=p[...,0]*c-y*s; return np.stack([x,p[...,0]*s+y*c,z],-1)
def kristall(p):
    a=saeulchen(p,.2,.52,3.1,.42)
    for ax,az,R,h,w in((.35,.42,.32,1.9,.5),(-.4,-.38,.34,2.1,.1),(.5,-.5,.24,1.3,.9)): a=np.minimum(a,saeulchen(dreh(p,ax,az),w,R,h,.45))
    return a
v,t=netz(kristall,(-1.9,-.6,-1.9),(1.9,4.4,1.9),.12); dazu("kristall",v,t,plan_uv(v,3,4))
v,t=netz(lambda p:facetten(p,6,13,[1,.62,1],.5,.8),(-1.7,-2.4,-1.7),(1.7,2.4,1.7),.2); dazu("fels",v,t,plan_uv(v,4,4))
v,t=netz(lambda p:facetten(p,11,9,[1.3,.5,1.5],.35,.6),(-1.5,-2.8,-1.5),(1.5,2.8,1.5),.2); dazu("splitter",v,t,plan_uv(v,3,3))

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

v,t,uv=gitter(kugel,48,24); dazu("himmel",v,putz(v,t)[:,::-1],uv)                                # umgestülpt: man sieht nur die Innenseite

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
def schuppen(w,h,nx,ny,st,rand,bauch):                                                          # gemalte Schuppenreihen, unten goldene Bauchplatten
    y,x=np.mgrid[0:h,0:w]; X,Y=(x+.5)/w,(y+.5)/h; d=np.zeros((h,w)); fern=np.full((h,w),9.); nr=np.zeros((h,w))
    for k in range(3):                                                                         # vordere Reihen überdecken hintere
        zy=np.floor(Y*ny)-k+1; off=(zy%2)*.5; zx=np.floor(X*nx-off)+.5+off; e=np.hypot((X*nx-zx)*1.05,(Y*ny-zy)*.72); m=(e<.66)&(fern>8)
        fern[m]=e[m]; nr[m]=(zx*7.3+(zy%ny)*3.1)[m]
    fern=np.minimum(fern,.66)/.66; var=.12*np.sin(nr*2.7); l=np.clip(1-fern**1.6+var,0,1)
    b=rampen(l,st); b=mische(b,C(rand),np.clip((fern-.84)*12,0,1)); b=b*(1-.35*np.clip(1-X*6,0,1))[...,None]
    n=kachel(w,h,5,2,3); b=mische(b,C('7af7d0'),np.clip(n*.8-.9,0,.45))
    p=(Y*ny*1.0)%1; q=rampen(np.clip(1-np.abs(p-.55)*1.5+.1*n,0,1),bauch); q=q*(1-.8*np.clip((p-.88)*14,0,1))[...,None]
    return np.clip(mische(b,q,np.clip((X-.74)*26,0,1)),0,255)
tex("schuppen",schuppen(256,256,9,8,[(0,'021a22'),(.3,'05483f'),(.65,'0c8f6d'),(1,'4be8ae')],'f2c14e',[(0,'5a2f08'),(.45,'c98a22'),(.8,'ffd978'),(1,'fff4cf')]))
def marmor(w,h,seed,st,ader,fx=2,fy=2):
    a,b=kachel(w,h,seed,fx,fy),kachel(w,h,seed+1,fx+2,fy+2); l=np.clip(.5+.22*a+.12*np.sin(b*2+a*2),0,1); r=rampen(l,st); return mische(r,C(ader),np.clip(1-np.abs(np.sin(a*2.2+b))*7,0,1)*.9)
tex("gold",marmor(128,128,31,[(0,'5c2c06'),(.35,'b46d14'),(.65,'ffc247'),(1,'fff3c4')],'fffbe6'))
g=marmor(128,256,41,[(0,'fff0c0'),(.4,'ffb52e'),(.75,'f0601a'),(1,'8a1408')],'fff8dc',2,1); tex("maehne",g)
def eis(w,h,seed):                                                                             # Facetten: jedes Feld einfarbig, helle Kanten
    r=np.random.default_rng(seed); P=r.uniform(0,1,(26,2)); y,x=np.mgrid[0:h,0:w]; X,Y=x/w,y/h; D=[]
    for a,b in P: dx=np.abs(X-a); dy=np.abs(Y-b); D.append(np.hypot(np.minimum(dx,1-dx),np.minimum(dy,1-dy)))
    D=np.array(D); o=np.argsort(D,0); d1=np.take_along_axis(D,o[:1],0)[0]; d2=np.take_along_axis(D,o[1:2],0)[0]; ton=r.uniform(.1,1,26)[o[0]]
    l=np.clip(ton*.8+.25*(1-d1*4),0,1); return mische(rampen(l,[(0,'2f8fe0'),(.35,'6cc8ff'),(.7,'c4f1ff'),(1,'ffffff')]),C('ffffff'),np.clip(1-(d2-d1)*55,0,1))
tex("eis",eis(192,192,8))
tex("fels",marmor(128,128,51,[(0,'14161e'),(.5,'3a3f50'),(1,'8088a0')],'ffcf6a'))
U,W=np.meshgrid(np.arange(256)/256,(np.arange(128)+.5)/128); p=kugel(U,W); n=sum(rausch(p,q+60,2.4*1.9**q,16)*.6**q for q in range(5)); d=rausch(p,71,9,20)
tex("sonne",rampen(np.clip(.62+.2*np.abs(n)+.12*d,0,1.05),[(0,'ff7a10'),(.35,'ffa51c'),(.6,'ffd24a'),(.85,'fff0a0'),(1.05,'ffffff')]))
# --- Bilder mit Durchsicht
weiss=np.ones((128,128,3))*255; n=128; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.hypot(x,y); w=np.arctan2(y,x)
tex("schein",weiss,np.clip(1-r,0,1)**2.2)
f=np.clip(.03/(np.abs(x)+.02)*(1-np.abs(y))**3+.03/(np.abs(y)+.02)*(1-np.abs(x))**3,0,1)*np.clip(1.05-r,0,1); tex("funkel",weiss,np.clip(f+np.clip(1-r*3,0,1),0,1))
tex("ring",weiss,np.clip(np.exp(-((r-.86)/.035)**2)+.35*np.clip(r/.86,0,1)**7*(r<.86),0,1))
rg=np.random.default_rng(4); st=sum(np.clip(np.cos(w-a),0,1)**k*v for a,k,v in zip(rg.uniform(0,6.28,46),rg.uniform(900,5000,46),rg.uniform(.4,1,46)))
tex("strahlen",weiss,np.clip(st*np.clip(1-r,0,1)**1.1+np.clip(1-r*4,0,1),0,1))
n=256; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.hypot(x,y); w=np.arctan2(y,x)
no=sum(np.sin(w*k+rg.uniform(0,6.28))*v for k,v in((3,.5),(5,.5),(8,.4),(13,.3),(21,.25)))                # Sonnenfinsternis
k=np.clip(np.exp(-np.maximum(r-.36,0)/(.1+.045*no))*(r>=.355),0,1)*np.clip((1-r)*5,0,1); tex("finsternis",rampen(np.clip(k*1.25,0,1),[(0,'ff7a10'),(.5,'ffb840'),(1,'fffdf0')])*(r>=.355)[...,None],np.clip(np.where(r<.36,1,k),0,1))
n=128; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.hypot(x,y); w=np.arctan2(y,x)
def wolke(seed):                                                                               # Wolke wie auf alten Drachenbildern: Schneckenbögen
    r_=np.random.default_rng(seed); al=np.zeros((n,n)); rgb=np.ones((n,n,3))*C('fff6e2')
    L=[(-.55,.2,.3),(.55,.22,.28),(-.2,.28,.3),(.25,.3,.3),(-.36,-.06,.36),(.34,-.02,.34),(0,-.22,.42)]
    for X,Y,R in L:
        e=np.hypot(x-X,(y-Y)*1.1)/R; m=np.clip((1-e)*R*26,0,1); w_=np.arctan2(y-Y,(x-X)*(1 if X<=0 else -1)); sp=np.abs(((e*2.1-w_/6.283+.3)%1)-.5)*2
        c=rampen(np.clip(.55-(y-Y)/R*.5,0,1),[(0,'e08a3a'),(.4,'ffd08a'),(.75,'fff2d6'),(1,'ffffff')]); c=mische(c,C('b0561c'),np.clip((sp-.82)*9,0,1)*np.clip((e-.12)*8,0,1)); c=mische(c,C('a04a18'),np.clip((e-.9)*12,0,1))
        rgb=rgb*(1-m[...,None])+c*m[...,None]; al=np.maximum(al,m)
    return rgb,G(al,.6)*np.clip((.62-y)*9,0,1)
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
n=192; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.hypot(x,y); w=np.arctan2(y,x); rg=np.random.default_rng(9)       # Eisblumen am Boden
P=rg.uniform(-1,1,(90,2)); D=np.sort(np.array([np.hypot(x-a,y-b) for a,b in P]),0); k=np.clip(1-(D[1]-D[0])*26,0,1); rad=.8+.12*np.sin(w*7)+.07*np.sin(w*17+1)
tex("frost",mische(np.ones((n,n,3))*C('8fdcff'),C('ffffff'),k),np.clip((rad-r)*9,0,1)*(.42+.58*k))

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
