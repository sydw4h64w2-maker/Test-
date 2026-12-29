"""Erzeugt alle Modelle und Texturen von „Bluetenzorn“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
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

def oben(v,t,k): dazu_=np.stack([v[:,0]/k,v[:,2]/k],-1); return dazu_
def ringnetz(r0,r1,nr,nw,hoehe,exp_=1.6):
    def f(U,W): a=U*2*np.pi; r=r0+(r1-r0)*W**exp_; x,z=np.sin(a)*r,np.cos(a)*r; return np.stack([x,hoehe(x,z,r),z],-1)
    v,t,_=gitter(f,nw,nr); return richt(v,t,1)
def saug(f,P,N,weit=1.):                                                                      # Punkte entlang N auf die Fläche schieben
    s=np.linspace(-weit,weit,160); q=P[:,None]+N[:,None]*s[None,::-1,None]; w=f(q); i=(w<0).argmax(1); return q[np.arange(len(P)),np.maximum(i-1,0)]
KL=(lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,6,4))

Q_=lambda c,h,r=.12: quader(h,r,c)
def rolle(a,b,ra,rb=None,n=20):                                                               # Zylinder von a nach b
    a,b=np.array(a,float),np.array(b,float); rb=ra if rb is None else rb; d=b-a; l=np.linalg.norm(d); d/=l; h=np.array([1.,0,0]) if abs(d[0])<.8 else np.array([0,0,1.]); u=np.cross(h,d); u/=np.linalg.norm(u); w=np.cross(d,u); k=min(.12*ra,.3)
    v,t=dreh([(.01,0),(max(ra-k,.01),0),(ra,k),(rb,l-k),(max(rb-k,.01),l),(.01,l)],n); return v@np.stack([u,d,w]) + a,t
def reif(c,R,r,ax='z',n=28):                                                                  # Ring um eine Achse
    v,t=schlauch([(R*math.cos(a),R*math.sin(a),0) for a in np.linspace(0,2*np.pi,n+1)],r,8); return lage((v,t),{'z':None,'y':rx(90),'x':ry(90)}[ax],c)


def prof_sdf(P):
    P=np.array(P,float); y,r=P[:,1],P[:,0]; o=np.argsort(y,kind='stable'); y=y[o]+np.arange(len(y))*1e-6; r=r[o]; return lambda p: (np.hypot(p[...,0],p[...,2])-np.interp(p[...,1],y,r,left=-1,right=-1))*.75

def platte_(P,d,z=0.):                                                                        # flache Form aus einem Umriss, mit Fase
    import mapbox_earcut as ec
    P=np.array(P,float); n=len(P); m_=P.mean(0); I=m_+(P-m_)*.94; t=ec.triangulate_float64(P,np.array([n],np.uint32)).reshape(-1,3).astype(int)
    V=np.concatenate([np.c_[I,np.full(n,z-d)],np.c_[P,np.full(n,z-d*.55)],np.c_[P,np.full(n,z+d*.55)],np.c_[I,np.full(n,z+d)]]); F=[t[:,::-1],t+3*n]
    k=np.arange(n); l=(k+1)%n
    for a in range(3): F+=[np.c_[k+a*n,l+a*n,l+(a+1)*n],np.c_[k+a*n,l+(a+1)*n,k+(a+1)*n]]
    def nz(f,s): z_=np.cross(V[f[:,1]]-V[f[:,0]],V[f[:,2]]-V[f[:,0]])[:,2]; f=f.copy(); m=z_*s<0; f[m]=f[m][:,::-1]; return f
    A=np.sum(P[:,0]*np.roll(P[:,1],-1)-np.roll(P[:,0],-1)*P[:,1]); R=np.concatenate(F[2:]); R=R if A>0 else R[:,::-1]                # Umriss gegen den Uhrzeigersinn: Seiten zeigen nach außen
    return V,np.concatenate([nz(F[0],-1),nz(F[1],1),R])
def ausrichten(V,F):                                                                          # geschlossenes Netz nach außen drehen (Volumen)
    v=np.einsum('ij,ij->i',V[F[:,0]],np.cross(V[F[:,1]],V[F[:,2]])).sum(); return V,(F if v>0 else F[:,::-1])

# ---------- Blätter: Stiel im Ursprung, Spitze +Y, Vorderseite -Z; uv: quer, längs ----------
def blattf(L,B,bieg=.5,kiel=.15,dick=.06,nu=6,nv=12,spitz=.85,voll=.75):
    def f(U,W): p=np.sin(np.pi*np.clip(W,0,1)**spitz)**voll; p=np.where(W<=0,.06,p); a=bieg*W; x=(U-.5)*B*p; return np.stack([x,L*np.sin(a)/bieg,L*(1-np.cos(a))/bieg-kiel*np.abs(U-.5)*2*B*p],-1)
    v,t,uv=gitter(f,nu,nv); v,t=richt(v,t,2,-1); v2=v+[0,0,dick]; uv=np.stack([uv[:,0]*.96+.02,.98-.96*uv[:,1]],-1); return np.concatenate([v,v2]),np.concatenate([t,t[:,::-1]+len(v)]),np.concatenate([uv,uv])
def lu(m,R=None,p=(0,0,0),s=1.): v,t=lage(m[:2],R,p,s); return v,t,m[2]
def veru(*L): v,t=ver(*[m[:2] for m in L]); return v,t,np.concatenate([m[2] for m in L])
def ein(m,uv): return m[0],m[1],np.tile(np.array(uv,float),(len(m[0]),1))                    # ganzes Teil auf einen Farbpunkt
def laengs(pts,r,n=8,k=1.,quer=1.):                                                           # Rohr mit Längsmuster
    v,t=schlauch(pts,r,n); m=len(pts); return v,t,np.concatenate([np.stack([np.tile(np.arange(n)/n*quer,m),np.repeat(np.arange(m)/m*k,n)],-1),[[0,0],[0,k]]])
helix=lambda R,H,w,n,ph=0.,eng=0.: [((R*(1-eng*u))*math.cos(ph+w*2*math.pi*u),H*u,(R*(1-eng*u))*math.sin(ph+w*2*math.pi*u)) for u in np.linspace(0,1,n)]
# ---------- Die Fliegenfalle: Kopf, Maul nach -Z, Scharnier bei z=+9 ----------
def fo(p):
    q=spiegel(p); k=np.maximum(ell(q,(0,0,0),(10,8.2,12)),-ell(q,(0,0,0),(9.0,7.2,11))); k=np.maximum(k,-p[...,1]); k=sm(k,ell(q,(4.3,7.4,-2.4),(3.2,3.2,3.2)),1.0); k=sm(k,KG(q,(1.4,9.0,-6.2),(7.4,11.6,-3.6),.95,.55),.6)
    for z_,h,r in((3.6,12.4,1.3),(6.4,10.6,1.3),(9.2,7.6,1.1)): k=sm(k,KG(q,(0,h-5.0,z_),(0,h,z_+2.2),r,.12),.7)
    return k+.12*np.sin(q[...,0]*1.1)*np.sin(p[...,2]*.9)
v,t=netz(fo,(-12,-.6,-13.5),(12,14,14),.42,15000); kiste("fa_oben",v,t,1/11)
def fu(p): q=spiegel(p); k=np.maximum(ell(q,(0,0,0),(9.7,5.2,11.6)),-ell(q,(0,0,0),(8.8,4.3,10.7))); k=np.maximum(k,p[...,1]); return sm(k,KG(q,(0,-4.9,-6),(0,-6.6,-9.4),1.3,.2),.8)
v,t=netz(fu,(-11,-8,-13),(11,.6,13),.40,12000); kiste("fa_unten",v,t,1/11)
def halb(a,b,c,s):
    def f(U,W): u=U*2*np.pi; w=W*np.pi/2; return np.stack([a*np.sin(w)*np.sin(u),s*b*np.cos(w),c*np.sin(w)*np.cos(u)],-1)
    v,t,uv=gitter(f,36,10); return v,putz(v,t)
v,t=halb(8.95,7.15,10.95,1); n_=normalen(v,t); t=t if (n_*v).sum()<0 else t[:,::-1]; glatt("fa_gaumen_o",v,t,9); v,t=halb(8.75,4.25,10.65,-1); n_=normalen(v,t); t=t if (n_*v).sum()<0 else t[:,::-1]; glatt("fa_gaumen_u",v,t,9)
rand_=lambda a,k=1.,y=0.: np.array([10*k*math.sin(a),y,-12*k*math.cos(a)])
glatt("fa_lippe",*schlauch([tuple(rand_(a,.95)) for a in np.linspace(0,2*np.pi,60)],[.80+.12*math.sin(8*a) for a in np.linspace(0,2*np.pi,60)],9),4)
for nam,s_,n0,l0 in(("fa_zahn_o",-1,12,3.9),("fa_zahn_u",1,11,3.2)):
    N=[]
    for i in range(n0): a=math.radians(-128+256*(i+.0)/(n0-1)); l=l0*(.55+.45*abs(math.cos(a*.62)))*(1.15 if i%2 else .82); p=rand_(a,.93); q=rand_(a,.86,s_*l); N.append((p,q,.95 if i%2 else .75,9))
    glatt(nam,*viele(N),5)
glatt("fa_zunge",*netz(lambda p:(lambda q: sm(KG(q,(0,-2.6,6),(0,-2.3,-3),1.7,1.6),KG(q,(0,-2.3,-3),(0,-1.2,-9.6),1.6,1.1),1.))(p*np.array([.55,1,1])),(-5,-5,-12),(5,1,9),.42,5000),4)
einfarbig("fa_auge",*kugeln([((s*4.4,8.0,-4.1),(2.55,2.55,2.4)) for s in(-1,1)],20,12)); einfarbig("fa_pupille",*kugeln([((s*3.9,7.9,-6.1),(.62,1.55,.55)) for s in(-1,1)],12,8)); einfarbig("fa_glanz",*kugeln([((s*3.9+.55,8.8,-6.35),(.42,.50,.22)) for s in(-1,1)],10,6))
B_=blattf(11,6.5,.9,.10,.35); dazu("fa_kragen",*veru(*[lu(B_,rz(40*i)@rx(28),tuple(np.array([-math.sin(math.radians(40*i))*5.0,math.cos(math.radians(40*i))*4.6,8.5]))) for i in range(9)]))
def gl(U,W): a=U*2*np.pi; r=1+.10*np.sin(W*np.pi)**2; return np.stack([r*np.sin(a),W*1.12-.06,r*np.cos(a)],-1)
v,t,uv=gitter(gl,20,6); dazu("glied",v,putz(v,t),np.stack([uv[:,0]*3,uv[:,1]],-1)); dazu("grossblatt",*blattf(18,9.5,1.0,.10,.40,8,16))
# ---------- Die Sonnenblume: Gesicht nach -Z, Scheibe 10 breit ----------
v,t=lage(dreh([(.01,2.0),(4,1.8),(7.5,1.1),(9.4,.2),(10.2,-.9),(9.0,-2.0),(.01,-2.6)],56),rx(-90)); dazu("sb_scheibe",v,t,np.stack([.5+v[:,0]/21,.5-v[:,1]/21],-1)); dazu("sb_blatt",*blattf(13.5,6.2,.45,.10,.30,6,12,.95))
einfarbig("sb_auge",*ver(*kugeln_ if False else [kugeln([((s*3.4,1.9,-2.0),(1.0,1.75,.55)) for s in(-1,1)],16,10),*[lage(quader((1.55,.30,.25),.1),rz(s*20),(s*3.5,4.75,-1.75)) for s in(-1,1)]])); einfarbig("sb_glanz",*kugeln([((s*3.4+.35,2.7,-2.45),(.38,.5,.2)) for s in(-1,1)],10,6)); einfarbig("sb_wange",*kugeln([((s*5.9,-1.0,-1.75),(1.2,.8,.3)) for s in(-1,1)],14,8))
P_=[(2.6*math.cos(a),1.0+2.9*math.sin(a)) for a in np.linspace(math.pi,2*math.pi,18)]; einfarbig("sb_mund",*platte_(P_,.22,0)); P_=[(1.6*math.cos(a),-1.15+.85*math.sin(a)*(1 if math.sin(a)<0 else .6)) for a in np.linspace(0,2*math.pi,16,endpoint=False)]; einfarbig("sb_zunge",*platte_(P_,.10,-.22))
glatt("sb_kelch",*lage(dreh([(.01,-6),(2.2,-5.2),(5.5,-3.6),(9.0,-1.6),(8.4,-.6),(.01,-.4)],30),rx(-90)),6)
# ---------- Bohnenranke, Ranken, Samen, Keim ----------
B_=blattf(8,5.2,.8,.10,.22); H_=60
dazu("bohne",*veru(laengs(helix(1.5,H_,5,150),np.linspace(1.75,1.15,150),9,18),laengs(helix(1.5,H_,5,150,math.pi),np.linspace(1.75,1.15,150),9,18)))
dazu("bohne_blatt",*veru(*[lu(B_,ry(137.5*i)@rx(58),tuple(ry(137.5*i)@np.array([0,0,2.0])+np.array([0,5+3.7*i,0]))) for i in range(14)]))
def bett(U,W): a=U*2*np.pi; r=8.4*W*(1-.28*np.exp(-(((a-np.pi+np.pi)%(2*np.pi)-np.pi)/.30)**2)*W); return np.stack([r*np.sin(a),.9*W**3+.12*np.sin(a*9)*W**2,r*np.cos(a)],-1)
v,t,uv=gitter(bett,60,10); v,t=richt(v,t,1); t=t[np.linalg.norm(np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]),axis=1)>1e-9]; uv=np.stack([.5+v[:,0]/17.4,.5+v[:,2]/17.4],-1); dazu("blattbett",np.concatenate([v,v-[0,.35,0]]),np.concatenate([t,t[:,::-1]+len(v)]),np.concatenate([uv,uv]))
B_=blattf(1.9,1.3,.8,.10,.06,4,7); P_=helix(2.0,6.8,3.2,70,0,.25); dazu("ranke",*veru(laengs(P_,np.linspace(.42,.10,70),7,9),*[lu(B_,ry(70*i)@rx(40),P_[6+7*i]) for i in range(9)]))
P_=[(0,0,0),(.6,4,0),(.2,8,.4),(-1.4,12,.6),(-1.2,15.4,.2),(1.2,16.8,-.2),(2.6,15.0,-.2),(1.8,13.6,0),(.9,14.4,0)]; u=np.linspace(0,len(P_)-1,60); from scipy.interpolate import CubicSpline; Q=CubicSpline(range(len(P_)),np.array(P_,float))(u); N=[laengs([tuple(q) for q in Q],np.linspace(1.15,.16,60),9,10)]
for i in range(11): q=Q[4+4*i]; a=i*2.4; d=np.array([math.sin(a),.25,math.cos(a)]); r_=np.linspace(1.15,.16,60)[4+4*i]; v,t=viele([(q+d*r_*.6,q+d*(r_+1.0),.28,6)]); N.append((v,t,np.tile([.5,.05],(len(v),1))))
dazu("dornranke",*veru(*N))
glatt("samen",*kugeln([((0,0,0),(.42,.60,.36))],16,10),1); B_=blattf(1.5,1.1,.9,.12,.07); dazu("keim",*veru(laengs([(0,0,0),(.05,.5,0),(0,1.1,0)],[.13,.10,.08],7),lu(B_,rz(-52),(0,1.05,0)),lu(B_,rz(52),(0,1.05,0))))
# ---------- Gießkanne und Strohhut; Griff der Kanne im Ursprung ----------
N=[lage(dreh([(.01,-.62),(.66,-.62),(.70,-.55),(.62,.42),(.55,.50),(.50,.50),(.46,.36),(.01,.36)],30),None,(0,-.95,0)),schlauch([(0,-1.32,-.55),(0,-1.18,-1.0),(0,-.80,-1.45),(0,-.42,-1.85)],[.19,.16,.12,.11],10),lage(dreh([(.01,0),(.11,0),(.34,.34),(.36,.42),(.01,.50)],22),rx(-58),(0,-.42,-1.82))]; kiste("kanne",*ver(*N),1/2)
glatt("kanne_gold",*ver(schlauch([(0,-.52,-.50),(0,-.10,-.42),(0,.0,0),(0,-.10,.42),(0,-.52,.50)],.085,8),schlauch([(0,-.60,.60),(0,-.62,1.02),(0,-1.0,1.10),(0,-1.36,.72)],.075,8),lage(kranz(.60,.72,.05,.02,30),rx(90),(0,-1.50,0)),lage(kranz(.52,.62,.05,.02,30),rx(90),(0,-.48,0)),schlauch([(0,-.62,-.54),(0,-.62,-1.60)],.045,6)),1)
def krempe(U,W): a=U*2*np.pi; r=.60+.95*W; return np.stack([r*np.sin(a),.08*np.sin(a*3+1)*W-.14*W*W,r*np.cos(a)],-1)
v,t,uv=gitter(krempe,40,5); v,t=richt(v,t,1); N=(np.concatenate([v,v-[0,.06,0]]),np.concatenate([t,t[:,::-1]+len(v)])); glatt("hut",*ver(N,dreh([(.66,-.02),(.66,.20),(.58,.52),(.40,.66),(.01,.70)],34)),1); einfarbig("hut_band",*lage(kranz(.63,.70,.09,.02,34),rx(90),(0,.10,0)))
# ---------- Gartenzwerg ----------
kiste("zw_koerper",*ver(dreh([(.01,.35),(1.05,.35),(1.15,.8),(1.0,1.6),(.75,2.35),(.01,2.5)],28),*[lage(KL,None,(s*.48,.25,-.25),(.48,.32,.72)) for s in(-1,1)],*[rolle((s*.85,2.0,0),(s*1.15,1.25,-.55),.30,.27,10) for s in(-1,1)]),1/3)
glatt("zw_gold",*ver(lage(kranz(1.04,1.18,.13,.04,30),rx(90),(0,1.15,0)),Q_((0,1.15,-1.14),(.24,.20,.08),.04)),1); glatt("zw_haut",*ver(kugeln([((0,2.72,0),(.72,.66,.68)),((0,2.62,-.76),(.26,.24,.26)),((1.18,1.1,-.62),(.26,.26,.26)),((-1.18,1.1,-.62),(.26,.26,.26))],16,10)),2)
def bart(p): q=spiegel(p); k=sm(KG(q,(0,2.35,-.45),(0,1.25,-.95),.72,.16),ell(q,(.42,2.42,-.50),(.42,.40,.34)),.2); return sm(k,KG(q,(.12,2.42,-.86),(.62,2.34,-.72),.18,.06),.05)+.04*np.sin(q[...,0]*14)
glatt("zw_bart",*netz(bart,(-1.2,.9,-1.6),(1.2,3.2,.5),.075,5000),1.2)
def mutz(p): k=sm(KG(p,(0,3.05,0),(.05,4.3,.15),.82,.42),KG(p,(.05,4.3,.15),(.55,5.3,.35),.42,.07),.2); return np.maximum(k,3.0-p[...,1])
glatt("zw_hut",*netz(mutz,(-1.2,2.8,-1.2),(1.4,5.6,1.3),.09,4000),2)
def spirale(s): return schlauch([(s*.28+.17*a/15*math.cos(a),2.86+.17*a/15*math.sin(a),-.70) for a in np.linspace(.5,15,34)],.03,5)
einfarbig("zw_auge",*ver(spirale(-1),spirale(1)))
glatt("harke",*ver(rolle((0,0,0),(0,4.4,0),.07,.07,7),Q_((0,4.4,0),(.62,.07,.07),.02),*[rolle((x,4.4,0),(x,4.9,-.08),.05,.03,6) for x in(-.55,-.28,0,.28,.55)]),1)
# ---------- Maulwurf und Schild ----------
def mw(p): q=spiegel(p); k=sm(ell(q,(0,1.25,0),(1.15,1.75,1.0)),KG(q,(0,1.95,-.6),(0,1.85,-1.45),.55,.20),.25); return k
glatt("mw_koerper",*netz(mw,(-1.4,-.6,-1.9),(1.4,3.2,1.2),.085,6000),1.5)
glatt("mw_pfote",*ver(rolle((0,0,0),(0,-.55,-.1),.22,.20,10),kugeln([((0,-.78,-.14),(.34,.34,.20))]+[((x,-1.10+abs(x)*.25,-.16),(.09,.20,.09)) for x in(-.26,-.09,.09,.26)],12,8)),1); einfarbig("mw_nase",*kugeln([((0,1.90,-1.62),(.22,.19,.18))],14,8))
einfarbig("mw_auge",*ver(kugeln([((s*.36,2.32,-.90),(.12,.15,.08)) for s in(-1,1)],10,7),*[schlauch([(s*.2,1.75,-1.35),(s*.85,1.78+.12*k,-1.25)],.016,4) for s in(-1,1) for k in(-1,0,1)]))
glatt("mw_brille",*ver(*[lage(kranz(.22,.29,.05,.02,22),None,(s*.36,2.32,-.99)) for s in(-1,1)],rolle((-.08,2.34,-1.0),(.08,2.34,-1.0),.03,.03,6)),1)
einfarbig("mw_zahn",*Q_((0,1.50,-1.18),(.15,.16,.05),.02)); glatt("mw_helm",*ver(dreh([(1.12,-.02),(1.12,.08),(.86,.10),(.80,.42),(.52,.72),(.01,.80)],30),rolle((0,.32,-.72),(0,.34,-1.0),.24,.24,14)),1); einfarbig("mw_lampe",*lage(dreh([(.01,0),(.19,0),(.17,.06),(.01,.08)],16),rx(-90),(0,.34,-1.0)))
v,t=quader((2.6,1.35,.10),.05); dazu("verbot",v,t,np.stack([.5-v[:,0]/5.2,.5-v[:,1]/2.7],-1),2); glatt("verbot_stiel",*Q_((0,-2.4,.14),(.12,2.7,.10),.03),1)
def huegel(x,z,r): return 1.15*np.exp(-(r/1.5)**2)*(1+.25*np.sin(x*4+1)*np.sin(z*5))+.10*np.sin(x*7)*np.cos(z*6)*np.exp(-(r/2.2)**2)-.08
v,t=ringnetz(.02,3.0,18,34,huegel,1.0); dazu("erdhuegel",v,t,oben(v,t,2.4))
# ---------- Wiese: Atlas mit Farbfeldern (quer) und Verlauf (längs) ----------
z=lambda i,m: (m[0],m[1],np.stack([np.full(len(m[2]),(i+.5)/8),m[2][:,1]],-1)); zf=lambda i,w,m: ein(m,((i+.5)/8,w))
def blume(art):
    st_=[z(0,(lambda a:(a[0],a[1],np.stack([a[2][:,0],.9-a[2][:,1]*.6],-1)))(laengs([(0,0,0),(.08,1.1,0),(0,2.2,0),(0,2.9,-.05)],.075,6))),z(0,lu(blattf(1.5,.5,.8,.1,.04,2,6),ry(40)@rx(38),(0,.3,0))),z(0,lu(blattf(1.3,.45,.8,.1,.04,2,6),ry(220)@rx(40),(0,.6,0)))]; o=np.array([0,2.9,-.05])
    if art==0: N=[z(1,lu(blattf(1.05,.42,.35,.1,.04,2,5,.95),rx(-42)@ry(360/13*i)@rx(66),o)) for i in range(13)]+[zf(2,.35,lage(KL,rx(-42),o+[0,.06,-.06],(.36,.22,.36)))]
    if art==1: N=[z(3,lu(blattf(1.35,1.05,-.55,.16,.05,3,7,.9),ry(60*i)@rx(16 if i%2 else 6),o-[0,.1,0])) for i in range(6)]
    if art==2: N=[z(4,lu(blattf(1.0,.95,.5,.1,.04,3,6,1.),rx(-38)@ry(72*i)@rx(52),o)) for i in range(5)]+[zf(2,.3,lage(KL,rx(-38),o+[0,.10,-.08],(.22,.22,.22)))]
    if art==3: N=[z(5 if k else 6,lu(blattf(1.2-.35*k,1.25-.3*k,-.5,.1,.04,3,6,.95),ry(72*i+36*k)@rx(46-22*k),o)) for k in(0,1) for i in range(5)]+[zf(7,.5,lage(KL,None,o+[0,.18,0],(.20,.30,.20)))]
    return veru(*st_,*N)
for i in range(4): dazu(f"blume{i+1}",*blume(i),2)
r=np.random.default_rng(6); N=[]
for i in range(34): a,d=r.uniform(0,6.283),2.9*r.uniform()**.5; N.append(lu(blattf(r.uniform(1.0,2.3),.34,r.uniform(.4,1.3),.1,.02,1,4,.45,.6),ry(r.uniform(0,360)),(d*math.sin(a),-.1,d*math.cos(a))))
dazu("gras",*veru(*N),2)
def kr_(p): return sm(sm(sm(ell(p,(0,13,0),(7.5,6.5,7.5)),ell(p,(5,10,2),(5,4.5,5)),1.5),ell(p,(-5,10.4,-1),(5.2,4.6,5)),1.5),sm(ell(p,(1,10,-5),(5,4.5,4.6)),ell(p,(-1,17.5,1),(4.6,4,4.6)),1.5),1.5)+.55*rausch(p,5,1.1,16)
v,t=netz(kr_,(-12,4,-12),(12,23,12),.75,6000); kiste("baumkrone",v,t,1/9); glatt("stamm",*ver(rolle((0,-1,0),(0,9,0),1.5,1.0,12),rolle((0,5,0),(3.4,9,.8),.7,.4,8),rolle((0,5.6,0),(-3.2,9.4,-.4),.7,.4,8)),4)
glatt("zaun",*ver(*[Q_((0,y,.12),(6.1,.16,.08),.03) for y in(1.0,2.4)],*[lage(huelle_(np.array([(x,y,zz) for x in(-.42,.42) for y in(0,3.0) for zz in(-.08,.08)]+[(0,3.55,zz) for zz in(-.08,.08)])),None,(-5.4+1.2*i,0,0)) for i in range(10)]),3)
kiste("haus",*ver(Q_((0,6,0),(10,6,7.5),.2),Q_((6.2,17.5,2.5),(1.2,4.5,1.2),.15)),1/9)
D_=lambda s: lage(quader((11.8,.5,7.2),.15),rx(s*42),(0,15.6,s*4.9)); kiste("haus_dach",*ver(D_(1),D_(-1),lage(huelle_(np.array([(x,y,zz) for x in(-9.9,9.9) for y,zz in((11.5,-7.4),(11.5,7.4),(19.5,0))])),None)),1/6)
kiste("haus_holz",*ver(Q_((0,3.2,-7.6),(1.9,3.2,.25),.1),*[Q_((s*5.8,y,-7.6),(2.3,.22,.25),.06) for s in(-1,1) for y in(4.9,9.1)],*[Q_((s*5.8+q,7,-7.6),(.22,2.2,.25),.06) for s in(-1,1) for q in(-2.1,0,2.1)],*[Q_((s*5.8,4.2,-8.1),(2.5,.5,.6),.1) for s in(-1,1)]),1/4); einfarbig("haus_fenster",*ver(*[Q_((s*5.8,7,-7.5),(2.1,2.1,.1),.03) for s in(-1,1)]))
P_=[(0,0),(.25,.9),(1.0,1.45),(1.65,1.25),(1.55,.55),(1.0,.15),(1.35,-.35),(1.05,-1.05),(.45,-1.0),(.10,-.35)]; v,t=platte_(P_,.03); dazu("falter",v,t,np.stack([v[:,0]/1.7,.5-v[:,1]/3],-1),2); einfarbig("falter_k",*ver(rolle((0,-.6,0),(0,.6,0),.09,.07,7),schlauch([(0,.6,0),(.25,1.05,-.05)],.02,4),schlauch([(0,.6,0),(-.25,1.05,-.05)],.02,4)))
def bod(x,zz,r_): return 26*np.clip((r_-150)/420,0,1)**1.3*(1+.8*rausch(np.stack([x/300,0*x,zz/300],-1),23,3.0,20))
v,t=ringnetz(.5,1300,44,110,bod,1.7); dazu("boden",v,t,oben(v,t,34))
dazu("bblatt",*blattf(1.,.72,.9,.12,.03,2,4),2); dazu("beet",*(lambda v,t:(v,t,oben(v,t,4)))(*Q_((0,.25,0),(12.5,.5,3.4),.25)))
glatt("beet_holz",*ver(*[Q_((0,.35,s*3.5),(12.9,.55,.22),.08) for s in(-1,1)],*[Q_((s*12.7,.35,0),(.22,.55,3.5),.08) for s in(-1,1)]),4)
for i in range(3): huelle(f"splitter{i+1}",81+i,12,np.array([(.5,1.2,.4),(.8,.8,.5),(.4,.7,.9)][i]))
v,t=viele([(np.array([0,0,-.5]),np.array([0,0,.5]),.10,5)]); einfarbig("funke",v,t)
r=np.random.default_rng(11); N=[]
for i in range(54): a=r.uniform(0,6.283); e=r.uniform(-.15,.75); d=np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)]); r0=r.uniform(.45,.75); N.append((d*r0,d*r.uniform(.85,1.05),r.uniform(.006,.016),4))
einfarbig("funkenkranz",*viele(N)); einfarbig("strahl",*rolle((0,0,-.5),(0,0,.5),1.,1.,14))
v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=2

# ---------- Texturen ----------
from PIL import Image, ImageDraw, ImageFont
FONT='/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf'
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n; m=512; Ym,Xm=(np.mgrid[0:m,0:m]+.5)/m
def adern(seed,st,ader,k=1.,N_=512):
    f=kachel(N_,N_,seed,3,3); g=kachel(N_,N_,seed+1,7,7); h=kachel(N_,N_,seed+2,2,2); b=rampen(np.clip(.58+.13*f+.06*g,0,1),st); z=np.abs(np.sin(h*2.1+.55*g)); z2=np.abs(np.sin(f*1.7+.4*g+2)); b=mische(b,C(ader),np.clip(1-z*14,0,1)*.85*k); return mische(b,C(ader),np.clip(1-z2*22,0,1)*.5*k)


f=rausch2(n,n,21,12,12,5); g=rausch2(n,n,22,3,3,3); k_=rausch2(n,n,24,2,26,4); q_=np.abs(X-.5)*2
fl=lambda sd,k: np.clip(rausch2(n,n,sd,k,k,3),-3,3)
def flecken(sd,anz,r0,r1): 
    r=np.random.default_rng(sd); a=np.zeros((n,n))
    for _ in range(anz): x,y,q=r.uniform(),r.uniform(),r.uniform(r0,r1); dx=np.abs(X-x); dx=np.minimum(dx,1-dx); dy=np.abs(Y-y); dy=np.minimum(dy,1-dy); a=np.maximum(a,np.clip((q-np.hypot(dx,dy))*130,0,1))
    return a
b=rampen(np.clip(.5+.16*f+.08*g,0,1),[(0,'2c8c34'),(.5,'58bc3c'),(1,'a0e058')]); b=mische(b,C('b8ec68'),np.clip(k_-1.2,0,1)*.5); r=np.random.default_rng(5)
for _ in range(46): x,y=r.integers(2,n-3,2); c=C(['ffffff','ffe458','ff88c0','b088ff'][int(r.integers(0,4))]); b[y:y+2,x-1:x+3]=c; b[y-1:y+3,x:x+2]=c
tex("wiese_t",b); tex("gras_t",rampen(np.clip(1-Y+.05*f,0,1),[(0,'2a7c30'),(.45,'56b83a'),(1,'c0f068')]))
z_=np.abs(((Y*7+q_*2.2)%1)-.5)*2; b=rampen(np.clip(.5+.10*f-.18*q_+.1*(1-Y),0,1),[(0,'1f7430'),(.5,'40a838'),(1,'8cdc50')]); b=mische(b,C('b4ee78'),np.clip((.13-z_)*9,0,1)*.6); b=mische(b,C('d0f890'),np.clip((.055-q_)*40,0,1)); tex("blatt_t",b)
z_=np.sin(np.hypot(X-.5,Y-.5)*3+np.arctan2(X-.5,Y-.5)*11); b=rampen(np.clip(.5+.10*f,0,1),[(0,'2c8c38'),(.5,'50b83c'),(1,'94e058')]); b=mische(b,C('c8f488'),np.clip(z_*8-7.2,0,1)*.8); tex("bett_t",b)
tex("stiel_t",rampen(np.clip(.5+.10*f+.22*np.sin(X*2*np.pi*3)+.08*np.sin(Y*2*np.pi*4),0,1),[(0,'247030'),(.5,'4cac3c'),(1,'a4e460')]))
b=rampen(np.clip(.5+.17*f,0,1),[(0,'186c48'),(.5,'2cac54'),(1,'78e070')]); b=mische(b,C('ffe85c'),flecken(4,26,.018,.05)); b=mische(b,C('d83c94'),flecken(8,14,.012,.026)); tex("falle_t",b)
b=rampen(np.clip(.5+.16*f+.1*g,0,1),[(0,'a01460'),(.5,'e8408c'),(1,'ff94b8')]); b=mische(b,C('8c0c54'),np.clip(1-np.abs(np.sin(f*2.4))*9,0,1)*.7); tex("gaumen_t",b); tex("lippe_t",rampen(np.clip(.5+.2*f,0,1),[(0,'8c1470'),(.5,'c42c9c'),(1,'f47cd0')])); tex("zunge_t",rampen(np.clip(.6+.15*f,0,1),[(0,'c43848'),(.5,'ff6c6c'),(1,'ffb4a0')]))
tex("zahn_t",rampen(np.clip(.7+.10*f,0,1),[(0,'e0c890'),(.5,'fff4d0'),(1,'ffffff')]))
i_=np.arange(1500); a=i_*2.39996; d=.485*np.sqrt(i_/1500); b=np.ones((n,n,3))*C('4c2410')                 # Sonnenblumenkerne in Spiralen
for a_,d_ in zip(a,d): x,y=.5+d_*math.cos(a_),.5+d_*math.sin(a_); ix,iy=int(x*n),int(y*n); c=mische(C('6c3414')[None],C('f0a83c'),np.array([np.clip(1.15-d_*2.3,.18,1)]))[0]; b[max(iy-2,0):iy+2,max(ix-2,0):ix+2]=c; b[max(iy-2,0):iy-1,max(ix-2,0):ix+1]=np.clip(c*1.35,0,255)
tex("scheibe_t",b); tex("sbblatt_t",mische(rampen(np.clip(1-Y+.06*f,0,1),[(0,'e86c0c'),(.3,'ffb418'),(.75,'ffdc30'),(1,'fff490')]),C('f08c10'),np.clip(np.sin(X*2*np.pi*5)*3-2,0,1)*.5))
tex("kanne_t",mische(rampen(np.clip(.6+.10*f,0,1),[(0,'1c94a0'),(.5,'48d0c8'),(1,'b0fff0')]),C('ffffff'),flecken(12,7,.05,.07))); tex("gold_t",rampen(np.clip(.5+.18*f+.10*g,0,1),[(0,'9c6414'),(.5,'ecb040'),(1,'fff4b4')])); tex("stroh_t",rampen(np.clip(.5+.16*k_+.18*np.sin(Y*2*np.pi*16)*np.sin(X*2*np.pi*16),0,1),[(0,'b87c28'),(.5,'f0c858'),(1,'fff0a4')]))
tex("rot_t",rampen(np.clip(.55+.16*f,0,1),[(0,'a01420'),(.5,'e8303c'),(1,'ff8474')])); tex("blau_t",rampen(np.clip(.5+.16*f,0,1),[(0,'1c3c9c'),(.5,'3c74dc'),(1,'8cc0ff')])); tex("haut_t",rampen(np.clip(.55+.12*f,0,1),[(0,'d88c60'),(.5,'ffc498'),(1,'ffe4c8')])); tex("bart_t",rampen(np.clip(.6+.16*k_,0,1),[(0,'b8bcd0'),(.5,'f0f0f8'),(1,'ffffff')]))
tex("maulwurf_t",rampen(np.clip(.5+.14*f+.12*k_,0,1),[(0,'382c54'),(.5,'5c4c84'),(1,'9484bc')])); tex("rosa_t",rampen(np.clip(.6+.12*f,0,1),[(0,'e07890'),(.5,'ffa4b0'),(1,'ffd4d8')])); tex("gelb_t",rampen(np.clip(.6+.12*f,0,1),[(0,'e09010'),(.5,'ffc824'),(1,'fff088')]))
tex("erde_t",rampen(np.clip(.5+.16*f+.14*g,0,1),[(0,'3c2014'),(.5,'744424'),(1,'b47c48')])); tex("holz_t",rampen(np.clip(.5+.2*k_,0,1),[(0,'6c3c20'),(.5,'a8683c'),(1,'dca468')])); tex("rinde_t",rampen(np.clip(.5+.2*k_+.1*f,0,1),[(0,'4c2c1c'),(.5,'805034'),(1,'b88058')])); tex("zaun_t",rampen(np.clip(.7+.10*k_,0,1),[(0,'c4ccd8'),(.5,'f4f4f0'),(1,'ffffff')]))
b=rampen(np.clip(.5+.22*f+.14*g,0,1),[(0,'1c6c3c'),(.5,'3ca048'),(1,'90d85c')]); tex("krone_t",mische(b,C('ff9cc4'),flecken(30,20,.012,.03)*.9)); tex("putz_t",mische(rampen(np.clip(.6+.10*f+.05*g,0,1),[(0,'e8c898'),(.5,'fff0cc'),(1,'ffffff')]),C('94582c'),np.clip((.035-np.minimum(X*2%1,1-X*2%1))*80,0,1)*.9))
yy=Y*8; xx=X*6+.5*(np.floor(yy)%2); tex("dach_t",mische(rampen(np.clip(.55+.14*f+.25*(1-(yy%1))-.12,0,1),[(0,'a83420'),(.5,'e8643c'),(1,'ffac74')]),C('6c1c18'),np.clip((.10-np.minimum(xx%1,1-xx%1))*12+((yy%1)>.86)*1.,0,1)*.7))
fa=[('2c7c30','60bc40','a8ec68'),('c888b0','e0c4d8','ece0e4'),('f09010','ffcc28','fff49c'),('d02068','ff5c9c','ffb4d0'),('5c34c4','9468f4','d4b8ff'),('f05c10','ff9c2c','ffd878'),('b81c28','f44438','ff9c78'),('2c1c44','4c3870','8c74b8')]; b=np.zeros((64,128,3)); w_=np.linspace(1,0,64)
for i,c in enumerate(fa): b[:,i*16:i*16+16]=rampen(w_,[(0,c[0]),(.5,c[1]),(1,c[2])])[:,None]
T["blumen_t"]=(b,None)
for i,c in enumerate(fa[1:7]): tex(f"bb{i+1}_t",rampen(np.clip(1-Y+.05*f,0,1),[(0,c[0]),(.5,c[1]),(1,c[2])]))
def fal(name,a,b_,r_): b=rampen(np.clip(1.1-X*1.1,0,1),[(0,a),(1,b_)]); b=mische(b,C(r_),np.clip((X-.80)*12,0,1)); b=mische(b,C('ffffff'),np.clip((.075-np.hypot(X-.66,(Y-.28)))*60,0,1)+np.clip((.055-np.hypot(X-.60,(Y-.72)))*60,0,1)); tex(name,b)
fal("falter1_t",'ff8c1c','ffe05c','3c1c2c'); fal("falter2_t",'2c80ff','a0ecff','1c1c54'); fal("falter3_t",'e83ca0','ffc4e0','4c1444')
im=Image.new('RGB',(640,332),'#fff4d8'); d=ImageDraw.Draw(im); d.rectangle((8,8,631,323),outline='#e8303c',width=16)
for s_,y_,g_,c_ in(("RASEN",34,78,'#2a5c30'),("BETRETEN",118,78,'#2a5c30'),("VERBOTEN!",206,84,'#e8303c')): fo=ImageFont.truetype(FONT,g_); l=d.textbbox((0,0),s_,font=fo); d.text(((640-l[2]-l[0])/2,y_-8),s_,font=fo,fill=c_)
T["verbot_t"]=(np.asarray(im).astype(float),None)
hb,hh=1024,512; Yh,Xh=(np.mgrid[0:hh,0:hb]+.5)/[[[hh]],[[hb]]]; ho=np.clip(1-Yh*2,0,1); b=rampen(np.clip(ho,0,1),[(0,'fff4d0'),(.05,'d8f8f0'),(.16,'94e4f8'),(.40,'44b4f4'),(.75,'2484e4'),(1,'1c6cd0')]); b=mische(b,C('78c060'),(Yh>.5)*1.)
r=np.random.default_rng(8)                                                                    # Haufenwolken aus Ballen, oben hell, unten bläulich
for _ in range(20):
    cx,cy,gr=r.uniform(0,hb),hh*r.uniform(.20,.45),r.uniform(26,62)*(1.0)
    B_=[(cx+r.uniform(-1.7,1.7)*gr,cy-r.uniform(0,.55)*gr*np.exp(-(i/9)),gr*r.uniform(.32,.62)) for i in range(15)]
    for x,y,q in sorted(B_,key=lambda e:-e[1]*0+e[2]): 
        dx=(Xh*hb-x+hb/2)%hb-hb/2; dy=(Yh*hh-y); m_=np.clip((1-np.hypot(dx,dy*1.15)/q)*6,0,1)*np.clip((cy+gr*.22-Yh*hh)/5,0,1); l_=np.clip(.62-.45*dy/q-.12*dx/q,0,1); b=mische(b,rampen(l_,[(0,'a4c8ec'),(.45,'e4f4ff'),(1,'ffffff')]),m_) if False else b*(1-m_[...,None])+rampen(l_,[(0,'a4c8ec'),(.45,'e4f4ff'),(1,'ffffff')])*m_[...,None]
T["himmel_t"]=(b,None)
def wort(name,s,farbe,rand,w=640,h=200):                                                      # Schlagwort wie im Manga: schräg, dicker Rand
    q=170; fo=ImageFont.truetype(FONT,q); dd=ImageDraw.Draw(Image.new('L',(9,9)))
    while (lambda l:l[2]-l[0])(dd.textbbox((0,0),s,font=fo,stroke_width=14))>w*.84: q-=3; fo=ImageFont.truetype(FONT,q)
    def lagen(st,dx,dy):
        im=Image.new('L',(w,h),0); d=ImageDraw.Draw(im); l=d.textbbox((0,0),s,font=fo); d.text(((w-l[2]+l[0])/2-l[0]+dx,(h-l[3]-l[1])/2+dy),s,font=fo,fill=255,stroke_width=st); return np.asarray(im.transform((w,h),Image.AFFINE,(1,.16,-.16*h/2,0,1,0),Image.BICUBIC))/255.
    a,b,c=lagen(0,0,0),lagen(9,0,0),lagen(9,7,8); y=np.mgrid[0:h,0:w][0]/h; f=rampen(np.clip(y*1.5-.25,0,1),farbe); rgb=mische(np.ones((h,w,3))*C(rand),C('08100f'),b); rgb=mische(rgb,f,a); T[name]=(rgb,np.clip(np.maximum(b,c),0,1))


for i,(s,a,b_,c) in enumerate((("WACHS!",'ffffff','c8f860','2c9c30'),("SCHNAPP!",'ffffff','ff9cd0','c4287c'),("MAMPF!",'ffffe0','b8f050','28843c'),("BLÜH AUF!",'ffffff','ffe860','ff7c1c'),("RÜLPS!",'f8ffc0','a4e83c','387c18'),("HAPS!",'ffffff','ff9cd0','c4287c'))): wort(f"wort{i+1}",s,[(0,a),(.5,b_),(1,c)],'fff8ec' if i not in(3,) else 'c4287c')
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(X,-Y)
alpha("schein",np.clip(np.exp(-R_**2*4.2)-.015,0,1)**1.1); alpha("ring",np.exp(-((R_-.86)/.035)**2)+.35*np.exp(-((R_-.70)/.05)**2))
r=np.random.default_rng(9); s=np.zeros((n,n))
for _ in range(64): a=r.uniform(-np.pi,np.pi); l=r.uniform(.5,1); d_=np.abs((W_-a+np.pi)%(2*np.pi)-np.pi)*R_; s=np.maximum(s,np.exp(-(d_/(.006+.012*R_*(1-R_)))**2)*np.clip(1-R_/l,0,1)**.8)
alpha("strahlen",s+np.exp(-R_**2*40)); alpha("funkel",np.clip(np.exp(-np.abs(X)*26-np.abs(Y)*3.2)+np.exp(-np.abs(Y)*26-np.abs(X)*3.2)+np.exp(-R_**2*60),0,1)*np.clip((1-R_)*4,0,1))
f=rausch2(n,n,33,30,26,6); alpha("dunst",np.clip((.55+.28*f)*np.clip(1.05-R_*1.05,0,1)**.8,0,1)*np.clip((1-R_)*5,0,1))
def puff(seed,rampe_):                                                                        # Qualm- und Feuerballen
    r=np.random.default_rng(seed); a=np.zeros((n,n)); li=np.zeros((n,n))
    for _ in range(26): w=r.uniform(0,6.283); d0=r.uniform(0,.52); x,y,q=d0*np.cos(w),d0*np.sin(w)*.9,r.uniform(.20,.36); d=np.hypot(X-x,Y-y)/q; m_=np.clip((1-d)*7,0,1); l_=np.clip(.58-.42*(Y-y)/q-.24*(X-x)/q+.05*np.cos(d*9),0,1); li=li*(1-m_)+l_*m_; a=np.maximum(a,m_)
    return rampen(np.clip(G(li,1.6)+.07*rausch2(n,n,seed+9,12,12,4),0,1),rampe_),np.clip(a*np.clip((.97-R_)*8,0,1),0,1)

xh,yh=X*1.32,-Y*1.32+.14; alpha("herz",np.clip(-((xh**2+yh**2-1)**3-xh**2*yh**3)*260,0,1))

yt=Y+.12; alpha("tropf",np.clip((.52-np.hypot(X,np.where(yt>0,yt,yt*.62)*(1.0))*np.where(yt<0,1+.9*np.abs(yt)*(np.abs(X)>0)*1.,1))*14,0,1))
for i in range(2): T[f"rauch{i+1}"]=puff(80+i,[(0,'6c4830'),(.35,'b08858'),(.65,'e4c890'),(1,'fff8e0')])
T["gift1"]=puff(91,[(0,'2c7020'),(.35,'68b82c'),(.65,'b8ec50'),(1,'f8ffb0')])
if __name__=="__main__":
    schreiben(tuple(k for k in M if k in("himmel","boden","gras","blume1","blume2","blume3","blume4")))
    if len(sys.argv)>1:
        z=[]; 
        for k,(rgb,al) in T.items():
            h,w=rgb.shape[:2]; g=180/max(h,w); im=np.clip(rgb if al is None else rgb*al[...,None]+np.array([20,24,40])*(1-al[...,None]),0,255).astype('uint8'); z.append((k,Image.fromarray(im).resize((max(int(w*g),1),max(int(h*g),1)))))
        B=Image.new("RGB",(11*186,((len(z)+10)//11)*200),(30,30,36)); d=ImageDraw.Draw(B)
        for i,(k,im) in enumerate(z): B.paste(im,(i%11*186+3,i//11*200+16)); d.text((i%11*186+3,i//11*200+2),k,fill=(255,255,255))
        B.save(sys.argv[1])
