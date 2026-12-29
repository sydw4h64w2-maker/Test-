"""Erzeugt alle Modelle und Materialien von „Kettensturm“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
from grund import *
import math
from pathlib import Path
from scipy.ndimage import map_coordinates, minimum_filter, maximum_filter
SONNE=np.array([-.55,.42,.72]); SONNE/=np.linalg.norm(SONNE)
S01=lambda x,a,b: (lambda q:q*q*(3-2*q))(np.clip((x-a)/(b-a),0,1))

# ---------- Nahtloses Rauschen über Fourier: Stärke fällt mit 1/f^beta ----------
def spek(n,seed,beta=1.,lo=1,hi=1e9,streck=(1,1)):
    r=np.random.default_rng(seed); f=np.fft.fftfreq(n)*n; fy,fx=np.meshgrid(f*streck[1],f*streck[0],indexing='ij'); k=np.hypot(fx,fy); a=np.where((k>=lo)&(k<=hi),1/np.maximum(k,1)**(beta+1),0)
    o=np.fft.ifft2(np.fft.fft2(r.normal(size=(n,n)))*a).real; return (o-o.mean())/o.std()
def bei(a,x,y): return map_coordinates(a,[y%a.shape[0],x%a.shape[1]],order=1,mode='grid-wrap')
def zellen(n,z,seed,vx=0,vy=0):                                                                # Voronoi: Abstand 1, 2, Nummer der Zelle, Versatz (nahtlos)
    r=np.random.default_rng(seed); px,py=r.uniform(0,1,(z,z)),r.uniform(0,1,(z,z)); y,x=np.mgrid[0:n,0:n]/n*z; x=x+vx; y=y+vy; ix,iy=np.floor(x).astype(int),np.floor(y).astype(int); d1=np.full((n,n),9.); d2=d1.copy(); nr=np.zeros((n,n),int); ox=np.zeros((n,n)); oy=ox.copy()
    for a in(-1,0,1):
        for b in(-1,0,1):
            cx,cy=ix+a,iy+b; qx,qy=cx+px[cy%z,cx%z]-x,cy+py[cy%z,cx%z]-y; d=np.hypot(qx,qy); m=d<d1; d2=np.where(m,d1,np.minimum(d2,d)); d1=np.where(m,d,d1); nr=np.where(m,(cy%z)*z+cx%z,nr); ox=np.where(m,qx,ox); oy=np.where(m,qy,oy)
    return d1,d2,nr,ox,oy
def flaechen(n,z,seed,w):                                                                      # gebrochener Stein: jede Zelle eine schräge Ebene
    r=np.random.default_rng(seed+9); d1,d2,nr,ox,oy=zellen(n,z,seed,w*spek(n,seed+1,1.2),w*spek(n,seed+2,1.2)); a,b,c=r.normal(size=z*z),r.normal(size=z*z),r.normal(size=z*z); return a[nr]*ox+b[nr]*oy+.35*c[nr],d2-d1
def warm(h): return np.array([int(h[i:i+2],16) for i in(0,2,4)],float)
def stoff(name,rgb,rauh,hoehe,st): T[name]=(np.clip(rgb,0,255),np.clip(rauh,0,1)); relief(name,hoehe,st)
def klein(a,n): k=a.shape[0]//n; return a.reshape(n,k,n,k,*a.shape[2:]).mean((1,3))

# Fels: Bruchflächen in drei Größen, Risse, Schichten, feines Korn
n=1024; f1,e1=flaechen(n,5,1,.30); f2,e2=flaechen(n,13,2,.32); f3,e3=flaechen(n,37,3,.35)
risse=np.minimum(.45+.55*S01(e1,0,.03),.75+.25*S01(e2,0,.035)); schicht=spek(n,5,1.2,2,60,(1,.12))
h=1.*f1+.42*f2+.16*f3+.10*schicht+.10*spek(n,6,.9,8)+.035*spek(n,7,.1,120)-.45*(1-risse); hoch=h-G(h,14,mode='wrap'); fein=h-G(h,3,mode='wrap')
ton=np.clip(.5+.16*spek(n,8,1.3)+.35*hoch/hoch.std()*.4+.25*fein/fein.std()*.35,0,1); rgb=rampen(ton,[(0,'1f2023'),(.25,'46464a'),(.5,'74716e'),(.75,'9a948c'),(1,'c4bdb2')])
rgb=mische(rgb,warm('7d5f45'),.55*S01(spek(n,9,1.4),.5,1.8)); rgb=mische(rgb,warm('8f9684'),.5*S01(spek(n,10,.7,5),1.1,2.0)*S01(hoch/hoch.std(),-.3,.6)); rgb*=(.45+.55*risse)[...,None]
stoff("fels",klein(rgb,512),klein(.93-.16*ton,512),h[::1,::1].reshape(512,2,512,2).mean((1,3)),16.)
# Schnee: vom Wind geriffelt, feine Kristalle glitzern
n=512; wx=spek(n,20,1.4,1,20)*9; r1=spek(n,21,1.1,2,40,(1,.33)); yy,xx=np.mgrid[0:n,0:n].astype(float); r1=bei(r1,xx+wx,yy+wx*.5); h=.9*r1+.35*spek(n,22,.8,10)+.10*spek(n,23,0,90); tief=np.clip(.5+.22*(h-G(h,10,mode='wrap'))/.35,0,1)
glitz=(np.random.default_rng(4).uniform(size=(n,n))>.992)*1.; stoff("schnee",rampen(tief,[(0,'c9d6ea'),(.5,'e9eff8'),(1,'fbfcff')]),.90-.08*tief-.35*glitz,h,1.8)
# Eisen: geschmiedet, zerkratzt, mit Rost in den Mulden
n=256; h=.8*spek(n,30,1.1,2)+.35*flaechen(n,14,31,.1)[0]; kr=np.zeros((n,n)); r=np.random.default_rng(5); y,x=np.mgrid[0:n,0:n]
for _ in range(70):
    a,b,l,w=r.uniform(0,n),r.uniform(0,n),r.uniform(10,60),r.uniform(0,3.14); dx,dy=(x-a+n/2)%n-n/2,(y-b+n/2)%n-n/2; u,v_=dx*np.cos(w)+dy*np.sin(w),-dx*np.sin(w)+dy*np.cos(w); kr=np.maximum(kr,np.clip(1.1-np.abs(v_),0,1)*(np.abs(u)<l))
t_=np.clip(.5+.2*h,0,1); rgb=rampen(t_,[(0,'2c2d33'),(.5,'6d7079'),(1,'aab0bb')]); rgb=mische(rgb,warm('e2e6ee'),.7*kr); rost=S01(spek(n,33,1.2),.9,1.9)*(1-kr); rgb=mische(rgb,warm('7a4426'),.7*rost); stoff("eisen",rgb,.42-.12*t_-.12*kr+.4*rost,h-1.2*kr,1.1)
T["metall1"]=(np.stack([1-.75*rost]*3,-1)*255,None)
# Umhang: gewebter roter Stoff
n=256; y,x=np.mgrid[0:n,0:n]; k=2*np.pi/8; web=np.where(((x//8)+(y//8))%2==0,np.abs(np.sin(x*k/2)),np.abs(np.sin(y*k/2))); fl=spek(n,40,1.); rgb=rampen(np.clip(.25+.5*web+.05*fl,0,1),[(0,'4a0508'),(.5,'a81014'),(1,'dc2a22')]); stoff("tuch",rgb,.86+0*web,web+.3*fl,2.2)
# Nadeln und Rinde
n=256; h=spek(n,50,.5,6,200,(1,.12)); t_=np.clip(.5+.24*h,0,1); stoff("nadel",rampen(t_,[(0,'08140c'),(.5,'1f3b22'),(1,'4c6b3a')]),.85-.1*t_,h,2.5)
h=flaechen(n,9,51,.35)[0]+.6*spek(n,52,.8,3,200,(1,.2)); t_=np.clip(.5+.25*h,0,1); stoff("rinde",rampen(t_,[(0,'17110d'),(.5,'4a382c'),(1,'8a7260')]),.93-.05*t_,h,4.)

# ---------- Gebirge: Rauschen, dessen Steilheit die nächste Lage dämpft (wirkt wie Erosion) ----------
def rauschen_ab(x,y,seed):
    r=np.random.default_rng(seed); g=r.uniform(-1,1,(256,256)); ix,iy=np.floor(x).astype(int),np.floor(y).astype(int); u,v=x-ix,y-iy; q=lambda a,b:g[(iy+b)%256,(ix+a)%256]; a,b,c,d=q(0,0),q(1,0),q(0,1),q(1,1)
    su,sv=u**3*(u*(u*6-15)+10),v**3*(v*(v*6-15)+10); du,dv=30*u*u*(u*(u-2)+1),30*v*v*(v*(v-2)+1); return a+(b-a)*su+(c-a)*sv+(a-b-c+d)*su*sv,du*((b-a)+(a-b-c+d)*sv),dv*((c-a)+(a-b-c+d)*su)
def berg(n,seed,okt=11):
    y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; X,Y=x*1.7+3.1,y*1.7+7.7; o=0; a=1.; gx=gy=0
    for i in range(okt):
        w,p,q=rauschen_ab(X,Y,seed+i); w=(1-2*np.abs(w))*.6 if i<4 else w; s=-1.2*np.sign(rauschen_ab(X,Y,seed+i)[0]) if i<4 else 1.; gx=gx+p*s*.9; gy=gy+q*s*.9; o=o+a*w/(1+.55*(gx*gx+gy*gy)*(.35 if i<2 else 1)); a*=.5; X,Y=(X*1.6-Y*1.2)+5.3,(X*1.2+Y*1.6)+1.7
    r=np.hypot(x,y); kegel_=np.clip(1-r,0,1); return kegel_**.85*1.05+o*.30*np.clip(kegel_*2.6,0,1),x,y
def bergnetz(name,seed,H_):
    n=1024; h,x,y=berg(n,seed); h=np.clip(h,-.02,None)*H_; z=2/(n-1); gy,gx=np.gradient(h,z); st=np.hypot(gx,gy); ru=G(h,6); mulde=(h-G(h,9))/H_
    schnee=S01(-st+1.25+.55*spek(n,seed+50,1.)+22*(-mulde)+.5*(h/H_-.4),-.12,.22); fk=rampen(np.clip(.5+.2*spek(n,seed+51,.9)+14*mulde+.035*np.sin(h/H_*42+3*spek(n,seed+52,1.3)),0,1),[(0,'3c3d44'),(.5,'75737a'),(1,'aea69c')])
    rgb=mische(fk,warm('eef3fb'),schnee); ao=np.clip(1+9*(h-G(h,20))/H_,.62,1.04); rgb=rgb*ao[...,None]; k=99; i=np.linspace(0,n-1,k+1); hb=G(h,3.); yy,xx=np.meshgrid(i,i,indexing='ij'); hv=map_coordinates(hb,[yy,xx],order=1)
    grob=map_coordinates(hv,[np.mgrid[0:n,0:n][0]/(n-1)*k,np.mgrid[0:n,0:n][1]/(n-1)*k],order=1); v=np.stack([xx/(n-1)*2-1,hv,yy/(n-1)*2-1],-1).reshape(-1,3); ix=np.arange((k+1)**2).reshape(k+1,k+1); a,b,c,d=ix[:-1,:-1].ravel(),ix[:-1,1:].ravel(),ix[1:,:-1].ravel(),ix[1:,1:].ravel(); t=np.r_[np.c_[a,c,d],np.c_[a,d,b]]; m=v[t][:,:,1].max(1)>.0005; t=t[m]
    u,inv=np.unique(t,return_inverse=True); v=v[u]; t=inv.reshape(-1,3); dazu(name,v,t,np.c_[(v[:,0]+1)/2,(v[:,2]+1)/2]); stoff(name+"_t",klein(rgb,512),klein(.9-.25*schnee,512),klein((h-grob)*n/2,512),.5); return h
bergnetz("berg1",11,.95); bergnetz("berg2",47,.80)

# ---------- Himmel: echte Wolken, Schritt für Schritt vom Licht durchquert ----------
def himmel():
    lager=Path(__file__).parent/"__pycache__"/"himmel.npy"
    if lager.exists(): return np.load(lager)
    n=96; r=np.random.default_rng(8); f=np.fft.fftfreq(n)*n; k=np.sqrt(f[:,None,None]**2+f[None,:,None]**2+f[None,None,:]**2); V_=np.fft.ifftn(np.fft.fftn(r.normal(size=(n,)*3))*np.where(k>=2,1/np.maximum(k,1)**2.35,0)).real; V_=(V_/V_.std()).astype('f4')
    fein=np.fft.ifftn(np.fft.fftn(r.normal(size=(n,)*3))*np.where(k>=5,1/np.maximum(k,1)**1.9,0)).real; fein=(fein/fein.std()).astype('f4')
    W,Hh=768,384; s=(np.arange(Hh)+.5)/Hh; el=np.radians(-8+98*(1-s)**1.4); az=(np.arange(4*W)+.5)/(4*W)*2*np.pi; E,A=np.meshgrid(el,az,indexing='ij'); d=np.stack([np.cos(E)*np.sin(A),np.sin(E),np.cos(E)*np.cos(A)],-1).astype('f4')
    mu=d@SONNE; y=np.clip(d[...,1],0,1); hz=np.exp(-y*5.5); blau=np.array([.115,.26,.55])+(np.array([.74,.78,.86])-np.array([.115,.26,.55]))*(hz**.8)[...,None]; w=np.clip(mu,0,1); blau=blau+np.array([1.,.72,.42])*(.55*w**5*hz**.6+.45*w**48)[...,None]
    L=np.array([1.,.80,.58]); sichel=.55*(1-.2)/(1.2-2*.42*mu+.2)**1.0; hg=lambda g:(1-g*g)/(1+g*g-2*g*mu)**1.5; ph=.55*hg(.55)+.45*hg(-.15)
    lo,hi=1.,1.75; m=d[...,1]>.012; D=d[m]; ph=ph[m]; T0=lo/D[:,1]; T1=np.minimum(hi/D[:,1],T0+6.); N=30; dt=(T1-T0)/N; tr=np.ones(len(D),'f4'); farbe=np.zeros((len(D),3),'f4'); z=r.uniform(0,1,len(D)).astype('f4')
    def dichte(p):
        q=p*np.array([.42,.9,.42],'f4')*n/2.4; a=map_coordinates(V_,q.T,order=1,mode='grid-wrap'); b=map_coordinates(fein,(q*2.7).T,order=1,mode='grid-wrap'); u=(p[:,1]-lo)/(hi-lo); return np.clip((a+.34*b-.92-1.5*np.abs(u-.30)**1.4)*2.2,0,2.2)*(u>0)*(u<1)
    for i in range(N):
        p=D*(T0+(i+z)*dt)[:,None]; q=np.zeros(len(D),'f4'); an=tr>.02; q[an]=dichte(p[an]); g=q>.001
        if g.any():
            od=sum(dichte(p[g]+SONNE.astype('f4')*s_)*w_ for s_,w_ in((.05,.07),(.14,.11),(.30,.2),(.6,.3))); licht=np.exp(-od*3.6)*.8+.24*np.exp(-od*.8); u=((p[g,1]-lo)/(hi-lo))[:,None]; c=L*(licht*np.clip(ph[g],.35,2.6)*1.25)[:,None]+np.array([.40,.50,.68])*(.42+.4*u); st=1-np.exp(-q[g]*np.minimum(dt[g],.09)*17); farbe[g]+=(tr[g]*st)[:,None]*c; tr[g]*=1-st
    al=np.zeros(m.shape+(1,),'f4'); fa=np.zeros(m.shape+(3,),'f4'); al[m]=(1-tr)[:,None]; fa[m]=farbe; fern=np.exp(-np.maximum(1/np.maximum(d[...,1],.012)-3,0)*.075)[...,None]; al*=fern; fa*=fern
    q=rausch2(Hh,4*W,3,60,3,6); zi=np.clip(q*.5-.15,0,1)*S01(y,.10,.45)*.30; blau=mische(blau,np.array([1.,.97,.93]),zi); aus=blau*(1-al)+fa; aus=np.clip(1-np.exp(-aus*1.55),0,1)**(1/1.5); aus=G(aus,(.6,.6,0)); np.save(lager,aus); return aus
def rausch2(h,w,seed,sx,sy,okt=5):
    r=np.random.default_rng(seed); o=0; g=1
    for k in range(okt): a=G(r.normal(size=(h,w)),(sy/2**k,sx/2**k),mode='wrap'); o=o+g*a/a.std(); g*=.55
    return o/o.std()
(Path(__file__).parent/"__pycache__").mkdir(exist_ok=True); HI=himmel(); NEBEL=np.array([196,206,222])/255.
for i in range(4): T[f"himmel{i+1}"]=(np.clip((HI[:,i*768:(i+1)*768]-NEBEL*.30)/.70,0,1)*255,None)                      # der Dunst im Spiel legt sich noch darüber
def schale(U,W): a=U*np.pi/2; e=np.radians(-8+98*np.clip(1-W,0,1)**1.4); return np.stack([np.cos(e)*np.sin(a),np.sin(e),np.cos(e)*np.cos(a)],-1)
v,t,uv=gitter(schale,18,18); k=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]); t=t if (k*v[t[:,0]]).sum()<0 else t[:,::-1]; dazu("himmel",v,t,np.clip(uv,.0016,.9984),2)

# ---------- Gelände: Hochfläche, Kante, Hang ----------
def hang(z): d=np.maximum(z-56,0); return -(.50*d+14*(1-np.exp(-d/22)))
def wellen2(x,z,seed,f,n=22): r=np.random.default_rng(seed); o=0; [None for _ in()]; 
def feld(x,z,seed,f):
    o=0; a=1
    for i in range(5): w,_,_=rauschen_ab(x*f*2**i+13.7*i,z*f*2**i+4.1*i,seed+i); o=o+a*w; a*=.5
    return o
def hoehe(x,z):
    y=hang(z)+np.maximum(-128-z,0)**1.25*.16; ax=np.abs(x); u=np.where(z>56,1.,0); frei=np.where(z>56,24+4*np.sin(z*.05),74); s=S01(ax,frei,frei+46); buckel=feld(x,z,60,.022)*9+feld(x,z,70,.09)*2
    y=y+s*(9+buckel)-1.15*np.maximum(ax-104,0)**1.12; return y+.16*feld(x,z,80,.12)+(1-s)*np.where(z<-110,1,0)*S01(-z,110,150)*buckel*.8-.12
def gelaende(name,x0,x1,nx,z0,z1,nz,k):
    x,z=np.meshgrid(np.linspace(x0,x1,nx+1),np.linspace(z0,z1,nz+1),indexing='ij'); v=np.stack([x,hoehe(x,z),z],-1).reshape(-1,3); i=(np.arange(nx)[:,None]*(nz+1)+np.arange(nz)[None]).ravel(); t=np.r_[np.c_[i,i+1,i+nz+2],np.c_[i,i+nz+2,i+nz+1]]; dazu(name,*richt(v,t,1),np.c_[v[:,0]/k,v[:,2]/k])
def richt(v,t,ax,s=1):
    f=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,ax].sum(); return v,(t if f*s>0 else t[:,::-1])
gelaende("boden",-150,150,99,-250,62,99,13.); gelaende("hang",-150,150,70,55,470,140,13.)

# ---------- Fels ----------
def brocken(seed,n=13,lang=(1,1,1),st=.10):                                                   # von schrägen Ebenen beschnittener Klotz mit rauer Haut
    r=np.random.default_rng(seed); N=r.normal(size=(n,3)); N/=np.linalg.norm(N,axis=1)[:,None]; c=r.uniform(.62,.95,n); L=np.array(lang,float)
    return lambda p: (np.maximum((((p/L)@N.T)-c).max(-1),np.linalg.norm(p/L,axis=-1)-1.12)*.8+st*rausch(p,seed+3,3.2,16)*.35+st*.30*np.abs(rausch(p,seed+4,8.,16)))*L.min()
def kappe(f,dick): return lambda p: np.maximum(f(p-np.array([0,dick,0]))+.12*dick,-1e9)*.9
for i,(sd,L) in enumerate([(1,(1,.8,.9)),(2,(1.2,.6,.8)),(3,(.8,1.1,.9))]):
    f=brocken(sd,13,L); hi=np.array(L)*1.35; v,t=netz(f,-hi,hi,.05,5200); kiste(f"fels{i+1}",v,t,.42); g=kappe(f,.10); v,t=netz(lambda p:np.maximum(g(p),-(p[...,1]+.12*L[1])),-hi,hi+[0,.2,0],.06,3000); kiste(f"fels{i+1}_s",v,t,.30)
for i in range(3): f=brocken(20+i,11,(1,.7,.85),.05); v,t=netz(f,(-1.3,)*3,(1.3,)*3,.16,420); kiste(f"split{i+1}",v,t,.35)
for i,(sd,H0) in enumerate([(31,60),(37,60)]):                                                # Felsnadeln, 60 hoch, unten bei y=-4
    r=np.random.default_rng(sd); teile=[]
    for k in range(9): u=k/8; teile.append((np.array([r.uniform(-1,1)*1.6*(1-u*.4),2+u*50,r.uniform(-1,1)*1.6*(1-u*.4)]),brocken(sd*10+k,12,(8.2*(1-.62*u)+r.uniform(-.5,.7),9.5,7.8*(1-.62*u)+r.uniform(-.5,.7)),.06)))
    f=lambda p: np.minimum.reduce([g(p-c) for c,g in teile]); v,t=netz(f,(-13,-5,-13),(13,64,13),.8,15000); print("nadel",v[:,1].max()); kiste(f"nadel{i+1}",v,t,.052); print("Spitze",v[v[:,1].argmax()].round(1)); g2=kappe(f,1.0); v,t=netz(g2,(-13,-5,-13),(13,66,13),.8,9000); q=normalen(v,t); m=(q[t].mean(1)[:,1]>.30); t=t[m]; u,inv=np.unique(t,return_inverse=True); kiste(f"nadel{i+1}_s",v[u],inv.reshape(-1,3),.075)
f=brocken(61,12,(2.9,.42,4.3),.05); f2=lambda p: np.maximum(f(p),np.abs(p[...,1])-.36); v,t=netz(f2,(-4,-1,-5.6),(4,1,5.6),.12,7000); kiste("platte",v,t,.12)
r=np.random.default_rng(3); L=[]                                                             # Krater: aufgeworfene Schollen
for i in range(30): a=i*2.39996; R=r.uniform(12,17.5); s=r.uniform(1.6,3.6); w=ConvexHull(r.normal(size=(14,3))*[1,.42,.8]); V0=w.points; V0,T0=huelle_(V0); L.append(lage((V0,T0),ry(np.degrees(a))@rx(-r.uniform(28,62)),(math.sin(a)*R,r.uniform(-.4,.9),math.cos(a)*R),s))
v,t=ver(*L); hart_=v[t].reshape(-1,3); kiste("krater",hart_,np.arange(len(hart_)).reshape(-1,3),.11)
a_=np.linspace(0,2*np.pi,97)[:-1]; rad=np.r_[0,2,4,6,8,10,12,13.5]; g=1+.10*np.sin(a_*5+1)+.07*np.sin(a_*11); P=np.stack([np.stack([np.sin(a_)*R*g,np.full(96,.32-.020*R**1.15+.35*np.sin(a_*7+R)*(R>9)*.4),np.cos(a_)*R*g],-1) for R in rad]).reshape(-1,3); ix=np.arange(96*8).reshape(8,96); q=np.stack([ix[:-1],ix[1:],np.roll(ix[1:],-1,1),np.roll(ix[:-1],-1,1)],-1).reshape(-1,4); v,t=richt(P,np.r_[q[:,[0,1,2]],q[:,[0,2,3]]],1); v,t=v,t[np.linalg.norm(np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]),axis=1)>1e-9]; dazu("kraterboden",v,t,v[:,[0,2]]/9.)

# ---------- Schneeverwehter Baum ----------
def tanne(seed):
    r=np.random.default_rng(seed); N_,S_=[],[]; stamm=dreh([(.01,-1),(.55,-1),(.42,3),(.22,14),(.03,23)],9)
    def wedel(l,b,k):                                                                         # Ast mit gezackten Rändern, hängt nach außen durch
        P=[]; F=[]; m=k
        for i in range(m+1): u=i/m; x=l*u; y=-.34*l*u**1.7+.10*l*u; w=b*math.sin(math.pi*min(.12+u*.92,1))**.8; P+=[(x,y,0),(x-.10*l,y-.16*w-.05,w),(x-.10*l,y-.16*w-.05,-w)]
        for i in range(m): a=3*i; F+=[(a,a+1,a+3),(a,a+3,a+2)]
        P=np.array(P,float); F=np.array(F); return np.r_[P,P-[0,.07*b+.02,0]],np.r_[F,F[:,::-1]+len(P)]
    y=2.4; j=0
    while y<22.6:
        u=(y-2.4)/20.2; l=5.9*(1-u)**.85+.35; z=max(int(8-3*u),4)
        for i in range(z): a=360/z*i+j*37+r.uniform(-12,12); L_=l*r.uniform(.82,1.12); R=ry(a)@rz(r.uniform(-9,3)+16*u); w=wedel(L_,.25*L_+.18,6); N_.append(lage(w,R,(0,y,0))); q=lage(wedel(L_*.90,(.25*L_+.18)*.72,5),R,(0,y+.13+.02*l,0)); S_.append(q)
        y+=.92*(1-.45*u); j+=1
    return stamm,ver(*N_),ver(*S_)
for i in range(1):
    st,nd,sn=tanne(3); dazu("tanne_h",*st,np.c_[np.arctan2(st[0][:,0],st[0][:,2])/3.14,st[0][:,1]/4]); dazu("tanne_n",*nd,plan_uv(nd[0],3.,3.)); dazu("tanne_s",*sn,plan_uv(sn[0],5,5))

# ---------- Kette, Haken, Umhang ----------
b=[]; R0=.30; La=.36
for a in np.linspace(0,2*np.pi,25): b.append((R0*math.cos(a),(La if math.sin(a)>1e-6 else -La if math.sin(a)<-1e-6 else 0)+R0*math.sin(a),0))
v,t=schlauch(b,.125,9); dazu("glied",v,t,plan_uv(v,.8,.8))                                     # 0,96 lang innen, dreht sich abwechselnd um 90°
def kralle(a):
    P=[(.10+.85*math.sin(u*2.5)*1.0,-.9+1.9*(1-math.cos(u*1.9))*.62,0) for u in np.linspace(0,1.35,13)]; v,t=schlauch(P,np.linspace(.20,.03,13),7); return lage((v*[1,1,.62],t),ry(a))
v,t=ver(dreh([(.01,-1.05),(.26,-1.0),(.30,-.6),(.17,-.35),(.15,1.0),(.24,1.12),(.24,1.35),(.01,1.42)],14),*[kralle(90*i) for i in range(4)],lage(schlauch([(.32*math.cos(a),1.72+.32*math.sin(a),0) for a in np.linspace(0,2*np.pi,19)],.09,7))); dazu("haken",v,t,plan_uv(v,1.1,1.1))
v,t,uv=gitter(lambda U,W: np.stack([(U-.5)*2.,-W*9.,0*U],-1),6,26); dazu("umhang",np.r_[v+[0,0,.03],v-[0,0,.03]],np.r_[t,t[:,::-1]+len(v)],np.r_[uv,uv]*[1.6,7.])
v,t=dreh([(.01,-.5),(.5,-.5),(.5,.5),(.01,.5)],10); einf=lambda n_,v,t: dazu(n_,v,t,plan_uv(v,9,9),3); einf("strahl",v,t)
v,t,_=gitter(kugel,8,6); v=v*[.5,1,.5]; einf("funke",v,putz(v,t))

# ---------- Rauch, Schneestaub, Feuer, Licht (weiche Bilder) ----------
def puff(seed,dunkel,hell,feder=.22,licht=(-.42,-.72,.55)):                                  # quellende Wolke: große Ballen, darauf mittlere, darauf kleine
    n=256; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.random.default_rng(seed); z=np.full((n,n),-.6)
    def ballen(cx,cy,q,basis): return basis+np.sqrt(np.clip(q*q-(x-cx)**2-(y-cy)**2,0,None))-9.*((x-cx)**2+(y-cy)**2>=q*q)
    for _ in range(24): a=r.uniform(0,6.283); d=.50*r.uniform(0,1)**.6; q=r.uniform(.24,.38)*(1.1-d*.7); z=np.maximum(z,ballen(d*np.cos(a),d*np.sin(a),q,-.25*d))
    for zahl,klein_,gross in((110,.085,.16),(260,.035,.075)):
        zg=G(z,3.)
        for _ in range(zahl):
            a=r.uniform(0,6.283); d=.78*r.uniform(0,1)**.5; cx,cy=d*np.cos(a),d*np.sin(a); b=zg[int((cy+1)/2*(n-1)),int((cx+1)/2*(n-1))]
            if b>-.35: q=r.uniform(klein_,gross); z=np.maximum(z,ballen(cx,cy,q,b-q*.55))
    w=spek(n,seed+2,1.); k=spek(n,seed+1,1.); z=map_coordinates(z,[(y+1)/2*(n-1)+4*w,(x+1)/2*(n-1)+4*k],order=1,mode='nearest'); zz_=G(z,1.3); gy,gx=np.gradient(zz_,2/n); nn=np.stack([-gx,-gy,np.ones_like(z)*1.25],-1); nn/=np.linalg.norm(nn,axis=-1)[...,None]
    tief=np.clip(.5+2.6*(zz_-G(zz_,9)),0,1); l=np.clip(.30+.52*np.clip(nn@(np.array(licht)/np.linalg.norm(licht)),0,1)+.34*(tief-.5)-.16*y+.10*(zz_-.1),0,1)
    rand=G((z>-.4)*1.,11.); al=S01(rand+.06*w,feder,.97)*np.clip((1-np.hypot(x,y))*5,0,1); return warm(dunkel)+(warm(hell)-warm(dunkel))*S01(l,.10,.86)[...,None],al*.97
for i in range(3): T[f"staub{i+1}"]=puff(80+i*5,'93a6c8','fffefb'); KLEIN.add(f"staub{i+1}")
T["rauch1"]=puff(120,'5a5450','c9c0b8'); KLEIN.add("rauch1")
n=128; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; R=np.hypot(x,y); W_=np.arctan2(y,x)
al=lambda name,a: T.__setitem__(name,(np.ones(a.shape+(3,))*255,np.clip(a,0,1)))
al("schein",np.clip(1-R,0,1)**2.2); al("ring",np.exp(-((R-.80)/.07)**2)*.9*(R<.98)+.35*np.clip((R-.3)/.5,0,1)*(R<.8))
al("strahlen",np.clip(1-R,0,1)**1.4*np.clip(.18+.9*np.abs(np.sin(W_*4+.7*np.sin(W_*3)))**9+.7*np.abs(np.sin(W_*7+1))**15,0,1)+np.clip(1-R*2.6,0,1)**1.5); al("funkel",np.clip(.030/(np.abs(x)+.012)*np.clip(1-np.abs(y),0,1)**3+.030/(np.abs(y)+.012)*np.clip(1-np.abs(x),0,1)**3,0,1)*np.clip(1.2-R,0,1)**2*.8)
for i in range(2):
    n=128; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; w=spek(n,130+i,1.,2,30); g=spek(n,140+i,.7,3); yy=(y+1)/2; b=np.clip(1-((x+.20*w*(1-yy))/(.12+.62*yy**.8*(1-yy**6)))**2,0,1)*S01(yy,0,.35)*np.clip((1-yy)*7,0,1); f_=np.clip(b*(1.25+.45*g),0,1); T[f"flamme{i+1}"]=(rampen(f_,[(0,'b01800'),(.35,'ff5a08'),(.7,'ffb428'),(1,'fff6c8')]),S01(f_,.08,.75))
if __name__=="__main__":
    schreiben()
    if len(sys.argv)>1:
        z=[]
        for k,(rgb,al_) in T.items():
            h,w=rgb.shape[:2]; g=250/max(h,w); a=1 if al_ is None or k in H else al_[...,None]; im=np.clip(rgb*a+np.array([60,80,120])*(1-a),0,255).astype('uint8'); z.append((k,Image.fromarray(im).resize((int(w*g),int(h*g)))))
        B=Image.new("RGB",(8*256,((len(z)+7)//8)*270),(30,30,36)); d=ImageDraw.Draw(B)
        for i,(k,im) in enumerate(z): B.paste(im,(i%8*256+3,i//8*270+16)); d.text((i%8*256+3,i//8*270+2),k,fill=(255,255,255))
        B.save(sys.argv[1])
        import json; np.savez(sys.argv[1]+".npz",**{k:np.array([0]) for k in M})
