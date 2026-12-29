"""Erzeugt alle Modelle und Texturen von „Frostfuchs“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
from grund import *
import math
def alpha(name,a): T[name]=(np.ones(a.shape+(3,))*255,np.clip(a,0,1))
def rausch2(h,w,seed,sx,sy,okt=5):
    r=np.random.default_rng(seed); o=0; g=1
    for k in range(okt): a=G(r.normal(size=(h,w)),(sy/2**k,sx/2**k),mode='wrap'); o=o+g*a/a.std(); g*=.55
    return o/o.std()
def glatt(name,v,t,k=4.): dazu(name,v,t,plan_uv(v,k,k))
def einfarbig(name,v,t): dazu(name,v,t,plan_uv(v,9,9),3)
def richt(v,t,ax,s=1):
    f=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,ax].sum(); return v,(t if f*s>0 else t[:,::-1])
KG=lambda q,a,b,ra,rb: kegel(q,a,b,ra,rb)
def kugeln(L,nu=16,nv=10): return ver(*[lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,nu,nv)),None if len(e)<3 else e[2],e[0],e[1]) for e in L])
def oberflaeche(f,p,d,weit=14.):                                                              # von außen auf die Fläche: Punkt p, Blickrichtung d
    d=np.array(d,float); d/=np.linalg.norm(d); s=np.linspace(-weit,weit,900); q=np.array(p,float)-d*s[::-1,None]; w=f(q); i=np.argmax(w<0); return q[max(i-1,0)] if (w<0).any() else np.array(p,float)
def linie(f,P,d,r,n=26,heb=.05):                                                              # leuchtende Linie, die der Fläche folgt
    P=np.array(P,float); u=np.linspace(0,len(P)-1,n); k=np.stack([np.interp(u,range(len(P)),P[:,i]) for i in range(3)],-1); k=np.stack([G(k[:,i],1.2,mode='nearest') for i in range(3)],-1); d=np.array(d,float); q=np.array([oberflaeche(f,x,d)-d/np.linalg.norm(d)*heb for x in k])
    q=np.stack([G(q[:,i],.8,mode='nearest') for i in range(3)],-1); x=np.linspace(0,1,n); return schlauch(q,r*np.sin(np.pi*np.clip(x*.94+.03,0,1))**.6,6)

# ---------- Der Fuchs, Blick nach -Z, Maße in Studs ----------
def fell(p,seed,h): return h*np.abs(rausch(p*np.array([1.,.45,.6]),seed,1.7,18))
def leib(p):                                                                                  # Ursprung: Mitte des Rumpfs
    q=spiegel(p); k=ell(q,(0,.6,-6),(5.0,6.0,7.2)); k=sm(k,ell(q,(0,0,2),(4.2,4.6,8.5)),3); k=sm(k,ell(q,(0,.6,8),(4.7,5.4,5.6)),3); k=sm(k,KG(q,(0,3.5,-8.5),(0,8.6,-12.6),4.8,3.7),2)
    for a,b,r in(((0,-1,-10.5),(0,-5.6,-13.2),2.6),((1.9,0,-10.6),(2.6,-4.2,-13.2),2.1),((2.4,3.4,-11),(4.4,.4,-14),2.0),((3.4,5.8,-10),(6.4,4,-11.2),1.9),((1.6,7.4,-8.5),(2.4,8.6,-4.6),1.9),((0,7.2,-7.5),(0,7.6,-2.4),2.0),((3.0,-2.8,2),(3.4,-6.0,3.6),1.6),((0,-3.6,4),(0,-6.4,6.4),1.7),((3.6,.5,9),(5.6,-1.6,12.8),1.8)): k=sm(k,KG(q,a,b,r,.12),.7)
    return k-fell(p,3,.28)
v,t=netz(leib,(-8,-8,-18),(8,14,15),.42,17000); kiste("fu_leib",v,t,.055)
def kopf(p,innen=True):                                                                       # Ursprung: Halsansatz
    q=spiegel(p); k=ell(q,(0,2.6,-2.6),(4.5,4.0,4.4)); k=sm(k,KG(q,(0,1.7,-5.0),(0,.95,-11.0),2.35,1.05),1.4); k=sm(k,ell(q,(2.0,1.0,-4.6),(1.9,1.5,2.2)),1.0)
    for a,b,r in(((3.4,1.4,-2.8),(6.8,-.8,-1.4),2.0),((3.2,.2,-2.6),(5.2,-3.0,-1.2),1.8),((3.4,2.8,-1.6),(6.6,2.0,.8),1.8),((0,6.2,-2.8),(0,8.0,.2),1.1),((1.0,6.0,-2.6),(1.6,7.4,.3),1.0)): k=sm(k,KG(q,a,b,r,.10),.6)
    o=KG(q*np.array([1,1,1.5]),(2.7,5.2,-2.4),(4.5,12.4,-1.2),2.2,.14); k=sm(k,o,.7); k=np.maximum(k,-KG(q*np.array([1,1,1.5]),(2.9,5.6,-4.2),(4.4,11.0,-2.7),1.35,.10))
    k=sm(k,KG(q,(1.1,4.7,-6.2),(3.6,5.3,-4.4),.55,.40),.35); return k-fell(p,5,.12)
kopf0=lambda p: kopf(p)
v,t=netz(lambda p: np.maximum(kopf(p),-kasten(p,(0,-.62,-10),(2.6,.13,3.6),.05)),(-8,-4.5,-13),(8,13.5,4),.30,17000); kiste("fu_kopf",v,t,.075)
v,t=netz(lambda p: sm(KG(spiegel(p),(.8,-.75,-4.6),(0,-.75,-10.0),1.15,.62),KG(spiegel(p),(0,-1.4,-9.4),(0,-2.9,-9.6),.6,.08),.4),(-2.6,-3.6,-11.5),(2.6,1,-2.6),.2,3000); kiste("fu_kiefer",v,t,.075)
einfarbig("fu_nase",*kugeln([((0,1.55,-11.75),(.85,.62,.62))]))
AU=[oberflaeche(kopf0,(s*2.25,3.55,-6.2),(-.42*s,-.10,.9)) for s in(-1,1)]
einfarbig("fu_auge",*kugeln([(AU[i]+np.array([0,0,.12]),(1.12,.66,.42),ry(-24*s)@rz(20*s)) for i,s in enumerate((-1,1))],18,10))
einfarbig("fu_pupille",*kugeln([(AU[i]+np.array([-.10*s,.02,-.22]),(.25,.60,.24),ry(-24*s)@rz(6*s)) for i,s in enumerate((-1,1))],12,8))
N=[linie(kopf0,[(0,4.6,-9),(.9*0,6.0,-9),(0,7.4,-9)],(0,-.55,.83),.24)]+[linie(kopf0,[(s*.7,5.2,-9),(s*1.5,6.2,-9),(s*1.2,7.6,-9)],(0,-.55,.83),.20) for s in(-1,1)]+[linie(kopf0,[(s*2.6,1.9,-7),(s*4.2,1.6,-6),(s*5.4,.7,-4)],(-.55*s,0,.83),.20) for s in(-1,1)]+[linie(kopf0,[(s*2.5,1.0,-7),(s*3.8,.6,-6),(s*4.7,-.6,-4)],(-.55*s,0,.83),.16) for s in(-1,1)]
einfarbig("fu_zeichen_k",*ver(*N))
def spirale(cy,cz,r,n=30): a=np.linspace(.4,4.2*np.pi,n); return [(0,cy+r*x/a[-1]*np.sin(x),cz+r*x/a[-1]*np.cos(x)) for x in a]
N=[]
for s in(-1,1):
    N.append(linie(leib,[(s*9,y,z) for _,y,z in spirale(1.4,-6,3.2)],(-s,0,0),.24,60)); N.append(linie(leib,[(s*9,y,z) for _,y,z in spirale(.8,8.2,2.7)],(-s,0,0),.22,52))
    for k in range(3): N.append(linie(leib,[(s*9,2.6-1.7*k,-1.8+.5*k),(s*9,3.3-1.7*k,1.2),(s*9,2.4-1.7*k,4.4-.4*k)],(-s,0,0),.20))
einfarbig("fu_zeichen_l",*ver(*N))
def glied(l,r0,r1,pfote=0,seed=7):                                                            # Bein von 0 nach +Y; vorne = +Z
    def f(p):
        k=KG(p,(0,0,0),(0,l,0),r0,r1); k=sm(k,KG(p,(0,l*.25,-r0*.5),(0,l*.75,-r0*1.35),r0*.75,.1),.5)
        if pfote:
            k=sm(k,ell(p,(0,l+.1,.8),(1.75,1.05,2.3)),.6)
            for x in(-.95,0,.95): k=sm(k,ell(p,(x,l+.25,2.6),(.62,.75,.9)),.25)
        return k-fell(p,seed,.14)
    return netz(f,(-r0-2,-r0-1.5,-r0-2.5),(r0+2,l+2,r0+3.8),.26,5200)
kiste("fu_bein1",*glied(8,2.35,1.55),.075); kiste("fu_bein2",*glied(8.4,1.5,1.05,1,8),.075); kiste("fu_schenkel",*glied(8,3.3,1.7,0,9),.075)
def puschel(p):                                                                               # Schweifstück entlang +Z, Radius 1, mit Zotteln nach hinten
    k=ell(p,(0,0,0),(1,1,1.25))
    for i in range(9): a=i/9*6.283+.3; k=sm(k,KG(p,(.62*math.cos(a),.62*math.sin(a),.2),(1.08*math.cos(a+.25),1.08*math.sin(a+.25),1.55),.42,.03),.16)
    return k-.035*np.abs(rausch(p*np.array([4,4,1.4]),12,1.,16))
v,t=netz(puschel,(-1.4,-1.4,-1.4),(1.4,1.4,1.8),.075,6500); w=np.arctan2(v[:,1],v[:,0]); dazu("fu_schweif",v,t,np.stack([v[:,0]*.5+.5,v[:,2]*.32+.5],-1))
v,t=netz(lambda p: sm(KG(p,(0,0,-1),(0,.25,1.6),.95,.05),ell(p,(0,0,-.8),(1.,1.,1.)),.3)-.03*np.abs(rausch(p*4,13,1.,16)),(-1.3,-1.3,-2),(1.3,1.4,1.9),.075,5000); dazu("fu_spitze",v,t,np.stack([v[:,0]*.5+.5,v[:,2]*.32+.5],-1))

# ---------- Fächer: Drehpunkt im Ursprung, Blätter nach +Y, Vorderseite +Z ----------
NF,RI,RA=13,1.0,3.7; WI=11.2
def segment(i):
    a0=np.radians(-WI/2); a1=-a0; n=5; v=[]; uv=[]; t=[]
    for z in(.02,-.02):
        o=len(v)
        for j in range(n+1):
            a=a0+(a1-a0)*j/n; knick=.055*(1 if j%2 else -1)*0+.07*np.cos(np.pi*j/n)
            for k in range(7):
                r=RI+(RA-RI)*k/6; r=r+(.06*np.cos(np.pi*(j/n*2-1)) if k==6 else 0); v.append((np.sin(a)*r,np.cos(a)*r,z+knick)); uv.append(((i+j/n)/NF*.996+.002,1-(k/6)*.996-.002))
        for j in range(n):
            for k in range(6):
                a_,b_,c_,d_=o+j*7+k,o+(j+1)*7+k,o+(j+1)*7+k+1,o+j*7+k+1; q=[(a_,c_,b_),(a_,d_,c_)]; t+=[x if z<0 else x[::-1] for x in q]
    v,t=np.array(v,float),np.array(t); f=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,2]; v0=v[t].mean(1)[:,2]; m=np.arange(len(t))<len(t)//2; fl=np.where(m,f<0,f>0); t[fl]=t[fl][:,::-1]; return v,t,np.array(uv)
for i in range(NF): v,t,uv=segment(i); dazu(f"fa_blatt{i+1}",v,t,uv,2)
glatt("fa_rippe",*ver(quader((.075,1.75,.045),.02,(0,1.75,0),tap=.55),lage(klinge_((3.3,3.8,4.35),(.05,.16,.004),(.03,.05,.004)),None,(0,0,0))),1.5)
glatt("fa_knauf",*ver(kugeln([((0,0,0),(.24,.24,.18))]),lage(kranz(.22,.36,.06,.02,24),None,(0,0,0)),quader((.10,.34,.10),.03,(0,-.36,0)),kugeln([((0,-.78,0),(.15,.15,.15))])),1.5)
v,t=ver(*[schlauch([(.05*math.cos(a),-.9,.05*math.sin(a)),(.10*math.cos(a),-1.5,.10*math.sin(a)),(.14*math.cos(a),-2.2,.14*math.sin(a))],[.05,.05,.02],5) for a in np.arange(9)/9*6.283]); einfarbig("fa_quaste",v,t)

# ---------- Kapuze mit Fellrand und Kragen, Kopfmitte im Ursprung, Gesicht nach -Z ----------
def kapuze(p):
    q=spiegel(p); a=np.maximum(ell(q,(0,.06,.14),(.92,.98,.96)),-ell(q,(0,-.02,.02),(.78,.84,.80))); a=np.maximum(a,-(p[...,2]+.42)); return np.minimum(a,np.maximum(KG(q,(0,.5,.6),(0,.1,1.5),.52,.10),-ell(q,(0,-.02,.02),(.78,.84,.80))))
glatt("kapuze",*netz(kapuze,(-1.1,-1.1,-.8),(1.1,1.2,1.8),.055,7000),1.4)
N=[]; r=np.random.default_rng(4)
for i in range(30): a=i/30*6.283; c,s=np.cos(a),np.sin(a); N.append(((c*.84,s*.90+.05,-.40),(c*1.16,s*1.24+.05,-.62+r.uniform(-.1,.1)),.20,6)); N.append(((c*.82,s*.88+.05,-.36),(c*1.10,s*1.16+.05,-.12+r.uniform(-.1,.1)),.18,6))
for s in(-1,1): N+=[((s*.62,.72,-.05),(s*.86,1.52,-.02),.24,8)]
glatt("fellrand",*viele(N),1.4)
N=[((np.cos(a)*.95,-.78,np.sin(a)*.62),(np.cos(a)*1.42,-1.10+.1*(i%2),np.sin(a)*1.02),.26,7) for i,a in enumerate(np.arange(22)/22*6.283)]; glatt("fellkragen",*ver(viele(N),lage(kranz(.52,1.0,.14,.06,40),rx(90),(0,-.80,0),(1,1,.72))),1.4)

# ---------- Zugefrorener See; Ursprung = Mitte des Lochs ----------
RL=24.
def ringnetz(r0,r1,nr,nw,hoehe,exp_=1.6):
    def f(U,W): a=U*2*np.pi; r=r0+(r1-r0)*W**exp_; x,z=np.sin(a)*r,np.cos(a)*r; return np.stack([x,hoehe(x,z,r),z],-1)
    v,t,_=gitter(f,nw,nr); return richt(v,t,1)
rand_=lambda x,z: 1+.05*np.sin(np.arctan2(x,z)*7)+.03*np.sin(np.arctan2(x,z)*13+1)
v,t=ringnetz(RL,215.,36,120,lambda x,z,r: 0*r); a=np.arctan2(v[:,0],v[:,2]); r=np.hypot(v[:,0],v[:,2]); inn=np.isclose(r,RL); k=np.where(inn,1+.09*np.sign(np.sin(a*15))*.6,1.); v[:,0]*=k; v[:,2]*=k; dazu("see",v,t,np.stack([v[:,0]/70,v[:,2]/70],-1),2)
v,t=dreh([(.01,0),(RL*1.10,0),(RL*1.10,-.4),(.01,-.4)],60); dazu("deckel",v,t,np.stack([v[:,0]/70,v[:,2]/70],-1),2)
v,t=ringnetz(RL*.93,RL*1.06,2,90,lambda x,z,r: -4.5+4.5*(r-RL*.93)/(RL*.13)); dazu("bruchkante",v,t,np.stack([np.arctan2(v[:,0],v[:,2])*4,v[:,1]/6],-1))
def huegel(x,z,r):
    d=np.clip((r-205)/70,0,1); h=d*d*(3-2*d)*(9+7*np.sin(x*.012+1)*np.cos(z*.014)+4*np.sin(x*.031+z*.02)+.035*np.maximum(r-250,0)); return h-.7*(1-d)
v,t=ringnetz(196,1000,44,150,huegel,1.5); dazu("schneeland",v,t,np.stack([v[:,0]/170,v[:,2]/170],-1),2)
def berg(seed,zack):
    def f(U,W):
        a=U*2*np.pi; r=W; p=np.stack([np.sin(a)*r*6.5,np.cos(a)*r*6.5,0*r],-1); g=1-np.abs(rausch(p,seed,1.,10)); g2=1-np.abs(rausch(p*2.3,seed+1,1.,12)); h=(1-r)**1.15*(1+.0*g)+np.maximum((.50*(g-.45)+.24*(g2-.45))*np.clip(r*5,0,1)*np.clip(1-r,0,1)**.7*zack,-.6*(1-r)); r2=r*(1+.10*rausch(p*.8,seed+2,1.,6)); return np.stack([np.sin(a)*r2,h,np.cos(a)*r2],-1)
    v,t,uv=gitter(f,110,44); t=putz(v,t); v,t=richt(v,t,1); n=normalen(v,t); steil=1-np.clip(n[:,1],0,1); fels=np.clip(steil*2.6-.62+.32*rausch(v*9,seed+5,1.,10),0,1); return v,t,np.stack([v[:,0]*3+v[:,2]*2,fels*.96+.02],-1)
for i,(s,z) in enumerate(((21,1.),(33,1.3),(47,.8))): dazu(f"berg{i+1}",*berg(s,z))
# Eiswelle: gefrorene Sprungschanze, Anlauf bei z=0, Kante bei z=-110 (y=62)
def welle(U,W): x=(U*2-1)*(19+7*np.sin(W*3)); u=W; z=-112*u; y=62*u**2.1+1.4*np.cos(x*.12)*0+ (np.abs(U*2-1)**6)*3.0; return np.stack([x,y,z],-1)
v,t,uv=gitter(welle,30,60); v,t=richt(v,t,1); k=len(v); v2=v.copy(); v2[:,1]=np.maximum(v[:,1]-5-16*uv[:,1]*(1-.55*uv[:,1]),-1.5); V=np.r_[v,v2]; tt=[t,t[:,::-1]+k]; nu,nv=30,60; ID=np.arange((nu+1)*(nv+1)).reshape(nu+1,nv+1)
for r_,fl in((ID[0],0),(ID[-1],1),(ID[:,-1],0)):
    a,b=r_[:-1],r_[1:]; q=np.r_[np.c_[a,b,b+k],np.c_[a,b+k,a+k]]; tt.append(q)
T_=np.concatenate(tt); c0=V.mean(0)
for g0 in range(2,5):                                                                         # Seitenflächen nach außen drehen
    q=tt[g0]; n=np.cross(V[q[:,1]]-V[q[:,0]],V[q[:,2]]-V[q[:,0]]).sum(0); ziel=[np.array([-1,0,0]),np.array([1,0,0]),np.array([0,0,-1])][g0-2]; tt[g0]=q if n@ziel>0 else q[:,::-1]
dazu("schanze",V,np.concatenate(tt),np.stack([V[:,0]/30+V[:,2]*.004,V[:,2]/40+V[:,1]/40],-1))
r=np.random.default_rng(8); N=[]
for i in range(26): u=r.uniform(.45,1); s=r.choice([-1,1]); x=s*(19+7*np.sin(u*3))*r.uniform(.9,1.02); N.append(((x,62*u**2.1-2,-112*u),(x+s*r.uniform(2,6),62*u**2.1+r.uniform(3,12),-112*u-r.uniform(2,9)),r.uniform(1,2.4),6))
hart("schanzeneis",*viele(N))
N=[]; 
for i in range(5): y=3.2+i*3.1; r_=5.6-i*1.02; w=np.arange(16)/16*6.283; N.append(dreh([(.01,y+4.4),(r_*.45,y+2.0),(r_,y-.6),(r_*.8,y-.9),(.01,y+.2)],14,tiefe=lambda a,i=i:1+.13*np.cos(a*7+i)))
glatt("tanne",*ver(*N),5); N=[]
for i in range(5): y=3.2+i*3.1; r_=5.6-i*1.02; N.append(dreh([(.01,y+4.75),(r_*.47,y+2.35),(r_*.86,y+.15),(r_*.80,y-.15),(.01,y+1.5)],14,tiefe=lambda a,i=i:1+.16*np.cos(a*7+i+.5)))
glatt("tannenschnee",*ver(*N),6); glatt("tannenstamm",*dreh([(.01,-1),(.9,-1),(.7,4),(.01,4)],9),3)
N=[]                                                                                          # Blockhütte 14 x 11, Tür zu +Z
for i in range(6):
    y=.8+i*1.4
    for z in(-5.5,5.5): N.append(lage(dreh([(.01,-8),(.75,-8),(.75,8),(.01,8)],8),rz(90),(0,y,z)))
    for x in(-7,7): N.append(lage(dreh([(.01,-6.5),(.75,-6.5),(.75,6.5),(.01,6.5)],8),rx(90),(x,y+.7,0)))
g_=huelle_(np.array([(x,8.4,z) for x in(-7,7) for z in(-5.4,5.4)]+[(x,13.6,0) for x in(-7,7)])); N+=[g_,quader((1.1,2.4,1.1),.15,(4,13.2,-2)),quader((1.5,3.0,.3),.1,(0,3.0,6.0))]; glatt("huette",*ver(*N),7)
N=[]
for s in(-1,1): N.append(lage(quader((8.6,.65,4.8),.5),rx(43*s),(0,11.3,s*3.4)))
N+=[lage(kugeln([((0,0,0),(8.4,.9,1.2))]),None,(0,14.4,0)),lage(kugeln([((0,0,0),(1.5,.7,1.5))]),None,(4,15.7,-2))]+[((lambda a:a)(viele([((x,8.0,6.6*s),(x,8.0-l,6.6*s),.28,6)]))) for x,l,s in((-6,1.6,1),(-4.4,2.4,1),(-3,1.2,1),(-1,2.0,1),(1.4,1.4,1),(3.2,2.6,1),(5,1.5,1),(6.6,2.1,1))]; glatt("huettenschnee",*ver(*N),9)
einfarbig("huettenlicht",*ver(*[quader((1.2,1.1,.2),.05,(x,4.6,6.35)) for x in(-4,4)],*[quader((.2,1.1,1.2),.05,(x,4.6,0)) for x in(-7.85,7.85)]))

# ---------- Eis: Schollen, Blütenblatt, Riesenflocke, Würfel ----------
for i in range(3):
    r=np.random.default_rng(60+i); n=9; a=(np.arange(n)+r.uniform(-.3,.3,n))/n*6.283; R=r.uniform(.75,1.1,n); p=np.r_[np.c_[np.sin(a)*R,np.full(n,.16),np.cos(a)*R],np.c_[np.sin(a)*R*.86,np.full(n,-.2),np.cos(a)*R*.86]]; v,t=huelle_(p); hart(f"scholle{i+1}",v,t,(lambda P:np.stack([P[:,0]*.45+.5,P[:,2]*.45+P[:,1]*.6+.5],-1))(v[t].reshape(-1,3)))
def blatt(U,W): s=U*2-1; b=.36*np.sin(np.pi*np.clip(W,0,1)**.72)**.85*(1-.0*W); x=s*b; y=W; z=.30*W**2+.16*s*s*b*2.2-.10*np.sin(W*np.pi); return np.stack([x,y,z],-1)
v,t,uv=gitter(blatt,10,16); d=.035*np.sin(np.pi*uv[:,1])*(1-(uv[:,0]*2-1)**2); v2=v.copy(); v[:,2]+=d; v2[:,2]-=d+.004; k=len(v); V=np.r_[v,v2]; q=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,2].sum(); t=t if q>0 else t[:,::-1]; tt=np.r_[t,t[:,::-1]+k]; dazu("eisblatt",V,tt,np.r_[uv,uv]*[1,.98]+[0,.01])
def arm(l=1.):                                                                                # ein Arm der Riesenflocke, unterschiedlich lange Zweige
    K=[klinge_((0,.12,.55,.86,1.0),(.02,.050,.040,.06,.002),(.02,.045,.035,.045,.002))]
    for y,b,w in((.24,.17,58),(.40,.26,56),(.56,.22,54),(.71,.15,52),(.83,.09,50)):
        for s in(-1,1): K.append(lage(klinge_((0,b*.3,b*.7,b),(.012,.026,.03,.002),(.012,.024,.024,.002)),rz(-w*s),(0,y,0)))
    return ver(*K)
hart("flocke",*ver(*[lage(arm(),rz(60*k)) for k in range(6)],*[lage(klinge_((0,.08,.17,.22),(.01,.05,.05,.002),(.01,.05,.05,.002)),rz(60*k+30)) for k in range(6)],lage(quader((.09,.09,.06),.02),rz(45))),lambda P=None:None) if False else None
v,t=ver(*[lage(arm(),rz(60*k)) for k in range(6)],*[lage(klinge_((0,.08,.17,.24),(.01,.05,.05,.002),(.01,.05,.05,.002)),rz(60*k+30)) for k in range(6)],lage(dreh([(.01,-.06),(.11,-.05),(.11,.05),(.01,.06)],6),rx(90))); P=v[t].reshape(-1,3); dazu("flocke",P,np.arange(len(P)).reshape(-1,3),np.stack([np.arctan2(P[:,0],P[:,1])*.5,np.hypot(P[:,0],P[:,1])],-1),1)
def wuerfel(p): return kasten(p,(0,3.2,0),(2.7,3.2,2.2),.5)-.10*np.abs(rausch(p*.9,31,1.,12))
glatt("wuerfel",*netz(wuerfel,(-3.4,-.6,-3),(3.4,7,3),.3,5000),5)
r=np.random.default_rng(71); N=[]
for i in range(16): a=r.uniform(0,6.283); l=r.uniform(.5,1.15)*(1 if i<9 else .6); e=r.uniform(0,.30); q=r.uniform(.1,.75); N.append(((np.sin(a)*e,-.08,np.cos(a)*e),(np.sin(a)*(e+q*l),l,np.cos(a)*(e+q*l)),r.uniform(.07,.16),6))
hart("kristalle",*viele(N))
huelle("splitter1",81,12,np.array([.5,1.3,.4])); huelle("splitter2",82,12,np.array([.7,.9,.5]))
einfarbig("funke",*klinge_((-1,-.2,1),(0.001,.12,.001),(0.001,.12,.001)))
r=np.random.default_rng(11); N=[]
for i in range(54): a=r.uniform(0,6.283); e=r.uniform(-.15,.75); d=np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)]); r0=r.uniform(.45,.75); N.append((d*r0,d*r.uniform(.85,1.05),r.uniform(.004,.013),4))
einfarbig("funkenkranz",*viele(N))
def haufen(p): q=p; return np.maximum(sm(ell(q,(0,0,0),(3.6,2.6,3.2)),ell(q,(1.6,.2,1.2),(2.2,1.7,2.0)),1.)-.16*np.abs(rausch(p*.8,91,1.,10)),-p[...,1]-.3)
glatt("schneehaufen",*netz(haufen,(-4.5,-.6,-4.2),(4.6,3.4,4.2),.24,5000),6)
glatt("schneemuetze",*netz(lambda p: np.maximum(sm(ell(p,(0,.98,.1),(1.0,.62,.95)),ell(p,(.25,1.45,.15),(.5,.36,.5)),.3)-.05*np.abs(rausch(p*2.4,92,1.,10)),-(p[...,1]-.72)),(-1.3,.5,-1.2),(1.3,2.2,1.4),.08,3500),3)

# ---------- Pinguine als Punktrichter: 4 hoch, Blick +Z ----------
def pin_(p): q=spiegel(p); k=ell(q,(0,1.75,0),(1.25,1.75,1.10)); k=sm(k,ell(q,(0,3.35,.05),(.92,.86,.88)),.5); return sm(k,KG(q,(0,.5,-.9),(0,.1,-1.5),.4,.08),.2)
glatt("pi_schwarz",*netz(pin_,(-1.6,-.3,-1.8),(1.6,4.5,1.5),.10,5000),3)
v,t=netz(lambda p: np.maximum(pin_(p)-.05,-(np.minimum(np.minimum(-ell(spiegel(p),(0,1.6,1.1),(1.0,1.45,.9)),-ell(spiegel(p),(.36,3.34,.9),(.46,.56,.5))),99))*0+np.minimum(ell(spiegel(p),(0,1.6,1.1),(1.0,1.45,.9)),ell(spiegel(p),(.36,3.34,.9),(.46,.56,.5)))),(-1.3,0,-.2),(1.3,4.2,1.6),.08,4000); glatt("pi_weiss",v,t,3)
einfarbig("pi_gelb",*ver(viele([((0,3.20,.85),(0,3.06,1.65),.24,8)]),kugeln([((s*.55,.08,.55),(.42,.14,.66)) for s in(-1,1)])))
einfarbig("pi_auge",*kugeln([((s*.34,3.50,.94),(.12,.15,.08)) for s in(-1,1)]))
v,t=netz(lambda p: KG(p*np.array([1,1,2.2]),(0,0,0),(.35,-1.7,.1),.34,.12),(-.6,-2.1,-.4),(.9,.5,.4),.08,1500); glatt("pi_fluegel",v,t,3)
glatt("pi_schal",*ver(lage(kranz(.74,1.12,.20,.10,30),rx(90),(0,2.62,.02)),quader((.24,.62,.09),.05,(.5,2.05,1.10),rx(-8))),1.6)
v,t=quader((1.25,.95,.07),.05,(0,0,0)); P=v[t].reshape(-1,3); dazu("pi_tafel",P,np.arange(len(P)).reshape(-1,3),np.stack([np.clip(P[:,0]/2.5+.5,.01,.99),np.clip(.5-P[:,1]/1.9,.01,.99)],-1),2)
glatt("pi_stiel",*dreh([(.01,-2.6),(.09,-2.6),(.09,-.8),(.01,-.8)],8),2)

v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=2

# ---------- Texturen ----------
n=256; f=rausch2(n,n,1,5,22,5); g=kachel(n,n,2,2,2); tex("fell_t",rampen(np.clip(.60+.13*f+.10*g,0,1),[(0,'7ca4d8'),(.35,'b8d4f4'),(.6,'e8f4ff'),(1,'ffffff')]))
Y,X=(np.mgrid[0:n,0:n]+.5)/n; tex("schweif_t",rampen(np.clip(Y*.95+.05*f,0,1),[(0,'f4fcff'),(.35,'c4f8f0'),(.6,'5cecd0'),(.82,'58a4f0'),(1,'c070f0')])); tex("spitze_t",rampen(np.clip(Y*.9+.05*f,0,1),[(0,'68c8f4'),(.45,'a47cf4'),(.8,'f07ce0'),(1,'ffc4f0')]))
n=512; f=kachel(n,n,5,4,4); r1=1-np.abs(kachel(n,n,6,4,4,30)); r2=1-np.abs(kachel(n,n,7,9,9,44)); r3=1-np.abs(kachel(n,n,8,17,17,60)); b=rampen(np.clip(.45+.17*f,0,1),[(0,'0c2c5c'),(.4,'14508c'),(.7,'2484b8'),(1,'5cbcdc')]); b=mische(b,C('d8f8ff'),np.clip((r1-.955)*22,0,1)*.9); b=mische(b,C('a8e4f8'),np.clip((r2-.93)*13,0,1)*.6); b=mische(b,C('90d0f0'),np.clip((r3-.92)*12,0,1)*.30); tex("eissee_t",b)
n=256; f=kachel(n,n,11,5,5); g=kachel(n,n,12,30,30,90); tex("schnee_t",rampen(np.clip(.62+.10*f+.05*g,0,1),[(0,'8cb0e4'),(.4,'bcd4f4'),(.7,'e4f0ff'),(1,'ffffff')]))
Y,X=(np.mgrid[0:n,0:n]+.5)/n; f=kachel(n,n,13,9,3); g=kachel(n,n,14,22,22,80); sn=rampen(np.clip(.6+.10*f+.05*g,0,1),[(0,'90b4e8'),(.5,'d0e4fc'),(1,'ffffff')]); fe=rampen(np.clip(.45+.18*f+.10*g,0,1),[(0,'1c2850'),(.5,'3c4c80'),(1,'6c80b4')]); tex("berg_t",mische(sn,fe,np.clip((Y-.42+.05*g)*5,0,1)))
f=rausch2(n,n,21,20,20,5); ri=np.abs(rausch2(n,n,22,30,30,3)); tex("eis_t",mische(rampen(np.clip(.52+.17*f,0,1),[(0,'2c84c8'),(.35,'68c4ec'),(.65,'b4ecfc'),(1,'ffffff')]),C('ffffff'),np.clip(1-ri*9,0,1)*.8))
Y,X=(np.mgrid[0:n,0:n]+.5)/n; ad=np.abs(X-.5)*2; q=np.abs(np.sin((X-.5)*np.sign(X-.5)*0+(Y*9+ad*4)*np.pi)); b=rampen(np.clip(1-Y+.05*f,0,1),[(0,'f8ffff'),(.25,'a8f0fc'),(.55,'58b8f0'),(.8,'8c80ec'),(1,'e08cf0')]); b=mische(b,C('ffffff'),np.clip((.10-q)*8,0,1)*.55+np.clip((.05-ad)*30,0,1)*.8); tex("blatt_t",b)
f=rausch2(n,n,23,4,26,4); tex("holz_t",rampen(np.clip(.5+.2*f,0,1),[(0,'3c1c14'),(.5,'7c4428'),(1,'b87848')])); f=rausch2(n,n,24,8,12,4); tex("tanne_t",rampen(np.clip(.45+.2*f,0,1),[(0,'08302c'),(.5,'146050'),(1,'3c9c78')]))
f=rausch2(128,128,25,9,9,4); tex("silber",rampen(np.clip(.5+.2*f,0,1),[(0,'7888b0'),(.45,'c0d0ec'),(.8,'f4faff'),(1,'ffffff')])); tex("stoff_t",rampen(np.clip(.5+.16*rausch2(128,128,26,3,3,3),0,1),[(0,'143c74'),(.5,'2464ac'),(1,'4490d8')])); tex("pinguin_t",rampen(np.clip(.4+.16*rausch2(128,128,27,6,6,3),0,1),[(0,'141c30'),(.6,'283450'),(1,'50608c')])); tex("weiss_t",rampen(np.clip(.7+.1*rausch2(128,128,28,6,6,3),0,1),[(0,'c4d4ec'),(1,'ffffff')])); tex("schal_t",rampen(np.clip(.5+.45*np.sign(np.sin((np.mgrid[0:64,0:64][1]+.5)/64*2*np.pi*3)),0,1),[(0,'d83048'),(1,'fff4ec')]))
FO=ImageFont.truetype(FONT+"dejavu/DejaVuSans-Bold.ttf",150)
for z in("10","9","3"):
    im=Image.new("RGB",(256,192),(250,250,244)); d=ImageDraw.Draw(im); d.rectangle([5,5,250,186],outline=(36,72,140),width=9); w=d.textbbox((0,0),z,font=FO); d.text((128-(w[0]+w[2])/2,96-(w[1]+w[3])/2),z,font=FO,fill=(220,48,72) if z=="3" else (30,54,120)); tex("t_"+z,np.array(im).astype(float))
def fuchs2d(w,h,ph=0,s=1.):                                                                   # laufender Fuchs als Schattenriss, Blick nach rechts; Werte < 0 innen
    y,x=np.mgrid[0:h,0:w]; p=np.stack([(x+.5)/h-w/h/2,.5-(y+.5)/h,0*x],-1).astype(float); K=lambda a,b,ra,rb: kegel(p,(*a,0),(*b,0),ra,rb); st=.12*np.cos(ph); sm_=lambda a,b: sm(a,b,.03)
    k=K((-.20,.02),(.20,.05),.085,.10); k=sm_(k,K((.20,.08),(.33,.17),.075,.06)); k=sm_(k,K((.36,.19),(.39,.18),.066,.055)); k=sm_(k,K((.40,.18),(.50,.145),.04,.012)); k=np.minimum(k,K((.33,.23),(.31,.34),.030,.003)); k=np.minimum(k,K((.38,.23),(.38,.34),.028,.003))
    for x0,q in((.20,1),(.14,-1)): k=sm_(k,K((x0,0),(x0+.14*q*np.cos(ph)+.04,-.15),.045,.028)); k=sm_(k,K((x0+.14*q*np.cos(ph)+.04,-.15),(x0+.26*q*np.cos(ph)+.06,-.27+.05*q*np.sin(ph)),.027,.016))
    for x0,q in((-.20,1),(-.14,-1)): k=sm_(k,K((x0,0),(x0-.13*q*np.cos(ph),-.13),.060,.030)); k=sm_(k,K((x0-.13*q*np.cos(ph),-.13),(x0-.27*q*np.cos(ph),-.27+.05*q*np.sin(ph)),.028,.016))
    k=sm_(k,K((-.26,.04),(-.42,.12),.035,.080)); k=sm_(k,K((-.42,.12),(-.58,.17),.080,.075)); k=sm_(k,K((-.58,.17),(-.74,.15),.070,.004)); return k
for i,ph in enumerate((.2,1.5,2.9)): k=fuchs2d(384,192,ph); alpha(f"fuchslicht{i+1}",np.clip(-k*60,0,1)*.9+.5*np.exp(-np.clip(k,0,1)*16)*(k>0)*np.clip(1-np.clip(k,0,1)*5,0,1))
def faecher():
    w,h=1024,384; Y,X=(np.mgrid[0:h,0:w]+.5)/[[[h]],[[w]]]; b=rampen(Y,[(0,'101c54'),(.45,'145088'),(.8,'1c94a8'),(1,'78d8dc')]); f=rausch2(h,w,41,120,30,3)
    for y0,a,c1,k in((.24,.10,'58f4c0',1.),(.36,.07,'78c8ff',.8),(.16,.06,'e07cf4',.75)): m=y0+a*np.sin(X*9+k*5)+.03*f; d_=(m+.02-Y); g=np.where(d_>0,np.exp(-d_*9),np.exp(d_*60)); b=mische(b,C(c1),g*k*.85*(.75+.25*np.sin(X*170+f*3)))
    r=np.random.default_rng(3)
    for _ in range(130): x,y=r.uniform(0,1),r.uniform(0,.5); b=mische(b,C('ffffff'),np.clip(1.6-np.hypot((X-x)*w,(Y-y)*h)/r.uniform(.8,2.),0,1))
    b=mische(b,C('fffbe0'),np.clip((26-np.hypot((X-.76)*w,(Y-.26)*h))/2,0,1)); b=mische(b,C('fffbe0'),.35*np.exp(-np.hypot((X-.76)*w,(Y-.26)*h)/38))
    for y0,a,c1,s_ in((.62,.13,'4878b8',5),(.74,.10,'a0d0f0',9)): m=y0-a*np.abs(np.sin(X*s_*3.1+s_))**1.4-.02*f; b=mische(b,C(c1),np.clip((Y-m)*60,0,1)); b=mische(b,C('ffffff'),np.clip((Y-m)*60,0,1)*np.clip((m+.05-Y)*30,0,1)*.9)
    k=fuchs2d(400,200,.2); kk=np.full((h,w),1.); y0,x0=112,312; kk[y0:y0+200,x0:x0+400]=k; b=mische(b,C('123468'),np.clip((.012-kk)*200,0,1)); b=mische(b,C('ffffff'),np.clip(-kk*200,0,1)); b=mische(b,C('f4fcff'),np.clip((.035-Y)*80,0,1)); b=mische(b,C('c8dcf4'),np.clip((Y-.955)*60,0,1)); return b
tex("faecher_t",faecher())
hb,hh=1024,512; Y,X=(np.mgrid[0:hh,0:hb]+.5)/[[[hh]],[[hb]]]; ho=np.clip(1-Y*2,0,1); b=rampen(ho,[(0,'2c6c94'),(.06,'205888'),(.18,'183c78'),(.45,'101c50'),(1,'080c2c')]); b=mische(b,C('1c4c80'),(Y>.5)*1.); r=np.random.default_rng(5)
for _ in range(900):
    x,y=r.integers(0,hb),int(r.uniform(0,.485)*hh); g=r.uniform(.3,1)**2; b[y,x]=b[y,x]*(1-g)+C('f4fbff')*g
    if g>.72: b[y,(x+1)%hb]=b[y,(x+1)%hb]*.5+C('d8f0ff')*.5; b[max(y-1,0),x]=b[max(y-1,0),x]*.5+C('d8f0ff')*.5
T["himmel_t"]=(b,None)
def polarlicht(seed,c0,c1,c2):                                                                # Vorhang: scharfe Unterkante, Strahlen nach oben, kachelt waagerecht
    w,h=512,256; Y,X=(np.mgrid[0:h,0:w]+.5)/[[[h]],[[w]]]; f=kachel(w,1,seed,9,0,12)[0]; s1=kachel(w,1,seed+1,46,0,40)[0]; s2=kachel(w,1,seed+2,20,0,20)[0]; unten=.84+.035*f[None]; hoch=.55+.20*s2[None]; d_=(unten-Y); a=np.where(d_>0,np.exp(-d_/hoch*2.6),np.exp(d_*34))*(.62+.24*s1[None]+.14*s2[None]); a=np.clip(a,0,1)*np.clip(Y*7,0,1)*np.clip((1-Y)*12,0,1); T[f"licht{seed}"]=(rampen(np.clip(d_/.75,0,1),[(0,c0),(.3,c1),(1,c2)]),a); rand_=np.clip(np.minimum(X,1-X)*4,0,1); T[f"spiegel{seed}"]=(rampen(np.clip(d_/.75,0,1),[(0,c0),(.3,c1),(1,c2)]),np.clip(np.exp(-((Y-.6)/.24)**2)*(.55+.45*s1[None]+.25*s2[None]),0,1)*rand_**2*(3-2*rand_))
polarlicht(1,'d8ffe8','40f0a0','30a0f0'); polarlicht(2,'c0fff4','38d8e0','8c60f0'); polarlicht(3,'ffd8f8','e070f0','6050e8')
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(X,-Y)
def kristall(R,W,seed,fein=.028):                                                             # Schneekristall mit sechs gleichen Armen
    r=np.random.default_rng(seed); w=(W+np.pi/6)%(np.pi/3)-np.pi/6; x=np.abs(R*np.sin(w)); y=R*np.cos(w); g=lambda x0,y0,x1,y1,b: (lambda t: np.hypot(x-(x0+(x1-x0)*t),y-(y0+(y1-y0)*t))-b)(np.clip(((x-x0)*(x1-x0)+(y-y0)*(y1-y0))/((x1-x0)**2+(y1-y0)**2),0,1)); k=g(0,0,0,.92,fein)
    for y0 in np.linspace(.24,.78,5): l=r.uniform(.10,.27)*(1.1-.5*y0); k=np.minimum(k,g(0,y0,l*.87,y0+l*.5,fein*.8))
    return np.minimum(k,np.abs(y-.20)-fein*.6+(y>.3)*9)
for i,s in enumerate((3,8,14)): k=kristall(R_,W_,s); alpha(f"flocke{i+1}",np.clip(1-np.clip(k,0,1)*70,0,1)+.35*np.exp(-np.clip(k,0,1)*26)*np.clip((1-R_)*5,0,1))
m=512; Ym,Xm=(np.mgrid[0:m,0:m]+.5)/m*2-1; Rm=np.hypot(Xm,Ym); Wm=np.arctan2(Xm,-Ym); k=kristall(Rm/.74,Wm,8,.018); a=np.clip(1-np.clip(k,0,1)*70,0,1)*(Rm<.74)
for q,b_ in((.97,.010),(.91,.004),(.78,.007)): a=np.maximum(a,np.clip(1-(np.abs(Rm-q)-b_)*150,0,1))
z=(Wm/(2*np.pi)*24)%1-.5; a=np.maximum(a,np.clip(1-(np.hypot(z*Rm*.26,Rm-.845)-.022)*120,0,1)*(np.floor(Wm/(2*np.pi)*24)%2==0)); a=np.maximum(a,np.clip(1-(np.abs(z*Rm*.26)+np.abs(Rm-.845)-.036)*120,0,1)*(np.floor(Wm/(2*np.pi)*24)%2==1)); alpha("siegel",a)
r=np.random.default_rng(51); a=np.zeros((m,m)); vz=.035*rausch2(m,m,52,26,26,4); vy=.035*rausch2(m,m,53,26,26,4)
for q in range(34):                                                                           # viele Eisblumen, innen groß, außen klein
    if q==0: x0,y0,g_=0.,0.,.62
    else: d_=r.uniform(.25,.80); a_=r.uniform(0,6.283); x0,y0,g_=d_*np.sin(a_),d_*np.cos(a_),r.uniform(.12,.30)*(1.15-d_*.5)
    X1,Y1=(Xm+vz-x0)/g_,(Ym+vy-y0)/g_; R1=np.hypot(X1,Y1); k=kristall(R1,np.arctan2(X1,-Y1)+r.uniform(0,1),q+20,.030); a=np.maximum(a,np.clip(1-np.clip(k,0,1)*(26 if q else 40),0,1)*(R1<1.1)*(1 if q<14 else .7))
alpha("frost",np.clip(a+.16*np.exp(-np.clip(Rm,0,1)**2*3),0,1)*np.clip((1-Rm)*4,0,1))
alpha("schein",np.clip(np.exp(-R_**2*4.2)-.015,0,1)**1.1); alpha("ring",np.exp(-((R_-.86)/.035)**2)+.35*np.exp(-((R_-.70)/.05)**2))
r=np.random.default_rng(9); s=np.zeros((n,n))
for _ in range(64): a=r.uniform(-np.pi,np.pi); l=r.uniform(.5,1); d_=np.abs((W_-a+np.pi)%(2*np.pi)-np.pi)*R_; s=np.maximum(s,np.exp(-(d_/(.006+.012*R_*(1-R_)))**2)*np.clip(1-R_/l,0,1)**.8)
alpha("strahlen",s+np.exp(-R_**2*40)); alpha("funkel",np.clip(np.exp(-np.abs(X)*26-np.abs(Y)*3.2)+np.exp(-np.abs(Y)*26-np.abs(X)*3.2)+np.exp(-R_**2*60),0,1)*np.clip((1-R_)*4,0,1))
f=rausch2(n,n,33,30,26,6); alpha("dunst",np.clip((.55+.28*f)*np.clip(1.05-R_*1.05,0,1)**.8,0,1)*np.clip((1-R_)*5,0,1)); f=rausch2(n,n,34,22,22,6); alpha("gischt",np.clip((.98+.24*f-R_*1.35)*2.4,0,1)*np.clip((1-R_)*6,0,1))
f=rausch2(n,n,35,34,26,6); a=np.clip((1.02+.42*f-np.hypot(X*1.0,(Y-.15)*1.75))*3.2,0,1)*np.clip((1-R_)*6,0,1)*np.clip((.62-Y)*9,0,1); li=np.clip(.62+.20*f-.42*Y,0,1); T["wolke"]=(rampen(li,[(0,'2c4c90'),(.4,'6c98d4'),(.75,'c0e0fc'),(1,'ffffff')]),a)      # Schönwetterwolke
s=np.zeros((n,n)); w=W_*3+np.log(R_+.05)*6; f=rausch2(n,n,64,12,12,4); alpha("wirbel",(np.clip(np.sin(w+.5*f),0,1)**2)*np.clip((1-R_)*3,0,1)*np.clip(R_*4,0,1)*.9)
if __name__=="__main__":
    schreiben(tuple(k for k in M if k in("himmel","see","deckel","schneeland","bruchkante") or k.startswith("fa_blatt")))
    if len(sys.argv)>1:
        z=[]; 
        for k,(rgb,al) in T.items():
            h,w=rgb.shape[:2]; g=180/max(h,w); im=np.clip(rgb if al is None else rgb*al[...,None]+np.array([20,24,40])*(1-al[...,None]),0,255).astype('uint8'); z.append((k,Image.fromarray(im).resize((max(int(w*g),1),max(int(h*g),1)))))
        B=Image.new("RGB",(11*186,((len(z)+10)//11)*200),(30,30,36)); d=ImageDraw.Draw(B)
        for i,(k,im) in enumerate(z): B.paste(im,(i%11*186+3,i//11*200+16)); d.text((i%11*186+3,i//11*200+2),k,fill=(255,255,255))
        B.save(sys.argv[1])
