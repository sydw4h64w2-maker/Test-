# Echte Strömungssimulation einer Explosion (Feuer, Ruß, Druck, Wirbel). Speichert Temperatur und Rauch als Bildfolge.
# Aufruf: python tools/explosion.py ziel.npz [zellen]   Benötigt numpy, scipy, numba.
import sys, numpy as np, time
from numba import njit, prange, set_num_threads
from scipy.fft import dctn, idctn
from scipy.ndimage import gaussian_filter
N=int(sys.argv[2]) if len(sys.argv)>2 else 96; K=(N,N,int(N*.9)); KERNE=int(sys.argv[3]) if len(sys.argv)>3 else 4; set_num_threads(KERNE)
h=2./N; dt=.0125; rg=np.random.default_rng(12)                 # Raum: 2 x 2 x 1.8, Boden bei z=0
ZEITEN=[.0125,.025,.05,.075,.1,.125,.15,.2,.25,.3,.375,.45,.55,.65,.8,.95,1.1,1.3]
@njit(fastmath=True)
def probe(f,x,y,z):
    a,b,c=f.shape; x=min(max(x,0.),a-1.001); y=min(max(y,0.),b-1.001); z=min(max(z,0.),c-1.001); i=int(x); j=int(y); k=int(z); u=x-i; v=y-j; w=z-k
    return ((f[i,j,k]*(1-u)+f[i+1,j,k]*u)*(1-v)+(f[i,j+1,k]*(1-u)+f[i+1,j+1,k]*u)*v)*(1-w)+((f[i,j,k+1]*(1-u)+f[i+1,j,k+1]*u)*(1-v)+(f[i,j+1,k+1]*(1-u)+f[i+1,j+1,k+1]*u)*v)*w
@njit(parallel=True,fastmath=True)
def trage(f,U,V,W,s,ox,oy,oz):                                 # ox..: Lage der Werte in der Zelle (.5 = Mitte), Laufzeitschritt 2. Ordnung
    r=np.empty_like(f); a,b,c=f.shape
    for i in prange(a):
        for j in range(b):
            for k in range(c):
                x=i+ox; y=j+oy; z=k+oz
                u=probe(U,x,y-.5,z-.5); v=probe(V,x-.5,y,z-.5); w=probe(W,x-.5,y-.5,z)
                xm=x-.5*s*u; ym=y-.5*s*v; zm=z-.5*s*w
                u=probe(U,xm,ym-.5,zm-.5); v=probe(V,xm-.5,ym,zm-.5); w=probe(W,xm-.5,ym-.5,zm)
                r[i,j,k]=probe(f,x-s*u-ox,y-s*v-oy,z-s*w-oz)
    return r
def scharf(f,U,V,W,s,o):                                       # MacCormack: hält die Details scharf
    a=trage(f,U,V,W,s,*o); b=trage(a,U,V,W,-s,*o); r=a+.5*(f-b); from_=np.abs(r-a)>.35*(np.abs(a)+.05); r[from_]=a[from_]; return r
kx=[np.cos(np.pi*np.arange(n)/n) for n in K]; EIG=2*(kx[0][:,None,None]+kx[1][None,:,None]+kx[2][None,None,:]-3)/h**2; EIG[0,0,0]=1
def druck(U,V,W,quelle):
    d=(U[1:]-U[:-1]+V[:,1:]-V[:,:-1]+W[:,:,1:]-W[:,:,:-1])/h-quelle; d-=d.mean()
    p=dctn(d,type=2,workers=KERNE,norm="ortho")/EIG; p[0,0,0]=0; p=idctn(p,type=2,workers=KERNE,norm="ortho").astype(np.float32)
    U[1:-1]-=(p[1:]-p[:-1])/h; V[:,1:-1]-=(p[:,1:]-p[:,:-1])/h; W[:,:,1:-1]-=(p[:,:,1:]-p[:,:,:-1])/h
def wirbel(U,V,W,e):
    u=.5*(U[1:]+U[:-1]); v=.5*(V[:,1:]+V[:,:-1]); w=.5*(W[:,:,1:]+W[:,:,:-1]); g=lambda f,a: np.gradient(f,h,axis=a)
    o=np.stack([g(w,1)-g(v,2),g(u,2)-g(w,0),g(v,0)-g(u,1)]); m=np.sqrt((o**2).sum(0)); n=np.stack(np.gradient(m,h)); n/=np.sqrt((n**2).sum(0))+1e-3
    f=np.cross(n,o,axis=0)*e*h; U[1:-1]+=dt*.5*(f[0][1:]+f[0][:-1]); V[:,1:-1]+=dt*.5*(f[1][:,1:]+f[1][:,:-1]); W[:,:,1:-1]+=dt*.5*(f[2][:,:,1:]+f[2][:,:,:-1])
x,y,z=np.meshgrid(*[(np.arange(n)+.5)*h for n in K],indexing="ij"); x=x-1; y=y-1
def rauschen(b): r=gaussian_filter(rg.normal(size=K),b*N/96); return (r/r.std()).astype(np.float32)
# Zündung: Ladung mit unregelmäßigen Ausläufern in alle Richtungen
r=np.sqrt(x*x+y*y+(z-.10)**2); form=.13+.02*rauschen(5); stoss=np.zeros((3,)+K,np.float32)
for _ in range(22):
    w=rg.uniform(0,2*np.pi); e=rg.uniform(.1,1.4)**1.1; d=np.array([np.cos(w)*np.cos(e),np.sin(w)*np.cos(e),np.sin(e)]); c=(x*d[0]+y*d[1]+(z-.1)*d[2])/(r+1e-3); a=np.exp((c-1)*rg.uniform(30,80)); q=rg.uniform(.35,1.); form+=.27*q*a; stoss+=(d*q*3.4)[:,None,None,None]*a
brenn=(np.clip((form-r)/.03,0,1)*(1+.35*rauschen(2.5)).clip(.2,2)).astype(np.float32); T=brenn.copy()*.9; S=np.zeros(K,np.float32)
U=np.zeros((K[0]+1,K[1],K[2]),np.float32); V=np.zeros((K[0],K[1]+1,K[2]),np.float32); W=np.zeros((K[0],K[1],K[2]+1),np.float32)
stoer=np.stack([rauschen(3.) for _ in range(3)]); dreh=[np.gradient(stoer[2],axis=1)-np.gradient(stoer[1],axis=2),np.gradient(stoer[0],axis=2)-np.gradient(stoer[2],axis=0),np.gradient(stoer[1],axis=0)-np.gradient(stoer[0],axis=1)]
maske=np.exp(-(r/.45)**2); U[1:]+=(dreh[0]*1.6+stoss[0])*maske; V[:,1:]+=(dreh[1]*1.6+stoss[1])*maske; W[:,:,1:]+=(dreh[2]*1.6+stoss[2])*maske
aus={}; t=0.; i=0; t0=time.time()
while i<len(ZEITEN):
    rate=np.minimum(brenn,dt*(9*brenn+.4*(brenn>.02))); brenn-=rate; T+=rate*1.5; S+=rate*2.6
    T*=np.exp(-dt*(.9+2.2*np.clip(1-T,0,1))).astype(np.float32); S*=1-dt*.35
    W[:,:,1:-1]+=dt*.5*((T*1.7-S*.12)[:,:,1:]+(T*1.7-S*.12)[:,:,:-1])
    wirbel(U,V,W,11. if t<.5 else 6.); br=(1-dt*(2.6 if t<.45 else 1.1)); U*=br; V*=br; W*=br
    druck(U,V,W,(rate/dt*4.6).astype(np.float32)); s=dt/h
    T,S,brenn=[np.maximum(scharf(f,U,V,W,s,(.5,.5,.5)),0) for f in(T,S,brenn)]
    U,V,W=scharf(U,U,V,W,s,(0,.5,.5)),scharf(V,U,V,W,s,(.5,0,.5)),scharf(W,U,V,W,s,(.5,.5,0))
    for q,a in((U,0),(V,1)): q[(slice(None),)*a+(0,)]=0; q[(slice(None),)*a+(-1,)]=0
    W[:,:,0]=0; W[:,:,-1]=0; t+=dt
    if t>=ZEITEN[i]-1e-6:
        aus[f"T{i}"]=T.astype(np.float16); aus[f"S{i}"]=S.astype(np.float16)
        q=S+T>.25; print(i,round(t,3),"R",np.round(np.abs(x[q]).max(),2),"H",np.round(z[q].max(),2),"T",np.round(T.max(),2),"S",np.round(S.max(),2),round(time.time()-t0,1),flush=True); i+=1
np.savez_compressed(sys.argv[1],zeiten=ZEITEN,h=h,**aus)
