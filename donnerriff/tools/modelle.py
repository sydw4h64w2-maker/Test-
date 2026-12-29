"""Erzeugt alle Modelle und Texturen von „Donnerriff“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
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

# ---------- Die Gitarre: Hals entlang +Y, Korpusmitte im Ursprung, Decke nach -Z ----------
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
UM=[(-.22,.95),(.22,.95),(.52,.55),(1.02,1.02),(1.52,.92),(1.05,.18),(1.42,-.35),(1.95,-1.75),(1.15,-1.35),(.42,-.78),(0,-.92),(-.42,-.78),(-.85,-1.25),(-1.45,-1.55),(-1.12,-.35),(-.86,.18),(-1.42,.98),(-.92,1.02),(-.52,.55)]
kiste("gitarre",*platte_(UM,.15),1/2.4); glatt("gitarre_brett",*platte_([(x*.46,y*.50-.12) for x,y in UM],.03,-.17),2)
glatt("gitarre_hals",*ver(quader((.125,1.75,.06),.03,(0,2.2,-.10)),platte_([(-.17,3.85),(.17,3.85),(.62,4.55),(.16,4.45),(-.08,5.05),(-.30,4.40)],.07,-.08)),1)
N=[quader((.30,.09,.05),.02,(0,.32,-.24)),quader((.30,.09,.05),.02,(0,-.02,-.24)),quader((.34,.07,.07),.02,(0,-.42,-.25))]+[quader((.13,.018,.02),.008,(0,.75+.26*i,-.17)) for i in range(12)]+[rolle((.58,-.42-.26*i,-.16),(.62,-.45-.26*i,-.30),.10,.09,12) for i in range(2)]+[rolle((s*.22,4.02+.17*i,-.08),(s*.42,4.05+.17*i,-.08),.05,.05,8) for s in(-1,1) for i in range(3)]+[schlauch([(.22,-.40,-.32),(.42,-.52,-.40),(.60,-.72,-.42)],.028,6),schlauch([(-.9,.95,0),(-.95,1.1,0)],.07,8)]; glatt("gitarre_metall",*ver(*N),1)
einfarbig("gitarre_licht",*ver(*[quader((.009,2.15,.009),.003,(-.085+.034*i,1.78,-.215)) for i in range(6)],*[quader((.05,.03,.02),.01,(0,1.14+.52*i,-.165)) for i in range(5)]))
g_=np.array(UM)*1.0; einfarbig("gitarre_rand",*ver(*[schlauch([(*g_[i],-.10),(*g_[(i+1)%len(g_)],-.10)],.035,5) for i in range(len(g_))]))
glatt("plektrum",*platte_([(0,-.34),(.30,.12),(.22,.30),(-.22,.30),(-.30,.12)],.04),1)
glatt("brille",*ver(*[lage(platte_([(-.30,.16),(.30,.16),(.24,-.12),(.08,-.19),(-.10,-.19),(-.26,-.10)],.035),ry(-6*s),(s*.31,.05,-.64),(s,1,1)) for s in(-1,1)],Q_((0,.16,-.65),(.14,.035,.03),.01),*[Q_((s*.625,.15,-.28),(.03,.04,.38),.01) for s in(-1,1)]),1)
einfarbig("brille_glanz",*ver(*[lage(quader((.035,.10,.01),.004),rz(-28),(s*.31-.10,.05,-.69)) for s in(-1,1)],*[lage(quader((.015,.08,.01),.004),rz(-28),(s*.31-.01,.05,-.69)) for s in(-1,1)]))

# ---------- Die Schädelbühne: Kinn y=0, Blick nach -Z, etwa 60 hoch ----------
def schaedel(p):
    q=spiegel(p); k=ell(q,(0,40,5),(22,20,23)); k=sm(k,ell(q,(13.5,27,-9),(7.5,5.5,8)),4); k=sm(k,ell(q,(0,23.5,-10),(12.5,8,10.5)),4); k=sm(k,KG(q,(3,43.5,-17.5),(17,46.0,-9.5),3.0,3.0),2.2)
    k=np.maximum(k,-(ell(q,(9.4,35.6,-19),(7.0,6.4,10.5)))); k=np.maximum(k,-KG(q,(1.2,29.8,-24),(2.6,24.6,-23),1.4,2.2)); k=sm(k,np.maximum(ell(q,(18.5,34,2),(5,9,8)),-ell(q,(24,34,0),(5,6,6))),2)
    ri=np.abs(np.sin((p[...,0]*.35+np.sin(p[...,2]*.23)*1.4)+p[...,1]*.02)); k=np.maximum(k,-(99+0*ri)); return np.maximum(k,16.5-p[...,1])
v,t=netz(schaedel,(-26,16,-27),(26,62,30),.92,17000); kiste("schaedel",v,t,1/26)
N=[]
for i in range(8): a=math.radians(-61+122*i/7); N.append(lage(quader((1.75 if abs(i-3.5)<2 else 1.45,3.3,1.3),.55),ry(math.degrees(-a)),(12.2*math.sin(a),16.2,-9.5-10.6*math.cos(a))))
glatt("zaehne_oben",*ver(*N),9)
def kiefer(p): q=spiegel(p); k=sm(KG(q,(15.5,21,2),(14.5,8,-3),3.2,3.6),KG(q,(14.5,8,-3),(9,3.8,-15),3.6,3.6),2); k=sm(k,KG(q,(9,3.8,-15),(0,3.2,-19),3.6,3.9),2); return sm(k,ell(q,(0,1.6,-20),(5,2.6,3)),1.5)
v,t=netz(kiefer,(-20,-2,-25),(20,26,7),.72,9000); kiste("kiefer",v,t,1/26)
N=[]
for i in range(8): a=math.radians(-58+116*i/7); N.append(lage(quader((1.6 if abs(i-3.5)<2 else 1.35,2.7,1.15),.5),ry(math.degrees(-a)),(11.6*math.sin(a),8.6,-8.6-10.2*math.cos(a))))
glatt("zaehne_unten",*ver(*N),9)
def horn_(p):
    q=spiegel(p); P=[(16,50,4,6.0),(27,54,4,5.4),(36,61,1,4.4),(41,71,-4,3.2),(41,81,-9,1.9),(38,88,-13,.6)]; k=99+0*p[...,0]
    for a,b in zip(P,P[1:]): k=np.minimum(k,KG(q,a[:3],b[:3],a[3],b[3]))
    return k+.45*np.abs(np.sin(np.hypot(q[...,0]-14,q[...,1]-48)*.8))
v,t=netz(horn_,(-49,42,-17),(49,90,13),.95,9000); kiste("hoerner",v,t,1/18)
N=[]
for i in range(9): u=i/8; a=math.radians(-46+128*u); y,z=40+20*math.cos(a),5+23*math.sin(a); h=11+9*math.sin(math.pi*(u*.85+.08)); d=np.array([0,math.cos(a),math.sin(a)]); N.append(huelle_(np.array([(x,y+d[1]*l+zz*-d[2],z+d[2]*l+zz*d[1]) for x in(-1.3,1.3) for zz in(-3.4,3.4) for l in(-2.5,)]+[(0,y+d[1]*h+d[2]*-3,z+d[2]*h+d[1]*3)]+[(x,y+d[1]*h*.45+zz*-d[2],z+d[2]*h*.45+zz*d[1]) for x in(-.9,.9) for zz in(-2.0,3.6)])))
einfarbig("irokese",*ver(*N))
v,t=dreh([(.01,-.30),(.22,-.30),(.30,-.22),(.36,-.26),(.84,.02),(.90,.10),(.98,.10),(1.0,.0),(1.0,-.25),(.01,-.45)],36); kiste("membran",*lage((v,t),rx(-90)),1/2); einfarbig("membran_licht",*lage(kranz(.90,1.06,.10,.04,36),None,(0,0,-.08)))
# Boxen, Gerüst, Bildwand, Schlagzeug
glatt("box",*ver(Q_((0,4.5,.5),(6,4.45,4),.35),Q_((0,8.55,-3.7),(6,.4,.5),.15),Q_((0,.45,-3.7),(6,.4,.5),.15),*[Q_((s*5.6,4.5,-3.7),(.4,4.4,.5),.15) for s in(-1,1)]),6); einfarbig("box_ecken",*ver(*[Q_((s*5.75,y,-3.95),(.5,.5,.5),.1) for s in(-1,1) for y in(.5,8.5)]))
def traeger(L,b=1.5):
    N=[rolle((x,0,z),(x,L,z),.28,.28,6) for x in(-b,b) for z in(-b,b)]; n_=int(L/(2*b)); h=L/n_
    for i in range(n_):
        for z in(-b,b): N.append(schlauch([(-b if i%2 else b,i*h,z),(b if i%2 else -b,(i+1)*h,z)],.17,5))
        for x in(-b,b): N.append(schlauch([(x,i*h,-b if i%2 else b),(x,(i+1)*h,b if i%2 else -b)],.17,5))
    return ver(*N)
g=traeger(84); w=traeger(124); kiste("geruest",*ver(lage(g,None,(-62,-9,28)),lage(g,None,(62,-9,28)),lage(w,rz(-90),(-62,76,28))),1/8)
glatt("strahler",*ver(rolle((0,-.9,0),(0,1.4,0),1.3,1.0,14),Q_((0,.3,0),(1.8,.25,.35),.1)),3)
glatt("leinwand_rahmen",*ver(*[Q_((0,s*11.4,0),(18.8,.6,.9),.2) for s in(-1,1)],*[Q_((s*18.4,0,0),(.6,11.2,.9),.2) for s in(-1,1)]),6)
v,t=quader((18,11,.3),.05); dazu("leinwand",v,t,np.stack([.5-v[:,0]/36,.5-v[:,1]/22],-1),2)
tr=lambda r,h: dreh([(.01,0),(r,0),(r,h),(.01,h)],22)
N=[lage(tr(2.4,2.6),rx(-90),(0,2.5,0)),lage(tr(1.1,1.3),rx(-14),(-1.3,4.9,-.6)),lage(tr(1.1,1.3),rx(-14),(1.3,4.9,-.6)),lage(tr(1.5,1.6),None,(3.4,1.6,.8)),lage(tr(1.2,.9),rx(-8),(-3.1,2.6,1.0))]; kiste("trommeln",*ver(*N),1/3)
N=[lage(dreh([(.01,.16),(.3,.14),(1.7,0),(1.7,-.05),(.3,.08),(.01,.10)],22),rx(-14)@rz(z),(x,y,0)) for x,y,z in((-3.6,6.4,10),(3.6,6.6,-10),(-4.6,4.2,4))]+[rolle((x,0,.3),(x,y,0),.10,.10,6) for x,y in((-3.6,6.4),(3.6,6.6),(-4.6,4.2))]+[lage(kranz(r-.04,r+.09,.12,.03,22),rx(90) if ax else None,c) for r,c,ax in((2.4,(0,2.5,-2.6),0),(1.5,(3.4,3.1,.8),1),(1.2,(-3.1,3.4,.9),1))]; glatt("becken",*ver(*N),2)
# Bühne: Hauptbühne, Laufsteg, runde Vorbühne; Oberkante y=0
N=[Q_((0,-4.6,13),(52,4.5,27),.4),Q_((0,-4.6,-30),(5.2,4.45,18),.4),dreh([(.01,-9),(21.5,-9),(22,-8.6),(22,-.4),(21.6,0),(.01,0)],48)]; N[2]=lage(N[2],None,(0,0,-62)); kiste("buehne",*ver(*N),1/16)
N=[Q_((0,-1.0,-14.2),(52,.35,.25),.1)]+[Q_((s*5.35,-1.0,-29),(.25,.35,14),.1) for s in(-1,1)]+[lage(kranz(21.9,22.4,.7,.1,60),rx(90),(0,-1.0,-62))]+[Q_((0,-5.0,-14.2),(52,.2,.2),.08)]+[Q_((s*5.35,-5,-29),(.2,.2,14),.08) for s in(-1,1)]+[lage(kranz(21.9,22.3,.4,.1,60),rx(90),(0,-5.0,-62))]; einfarbig("buehne_licht",*ver(*N))
glatt("podest",*ver(dreh([(.01,-1.4),(3.2,-1.4),(5.0,-.6),(5.2,0),(.01,0)],36)),4); einfarbig("podest_licht",*lage(kranz(5.1,5.45,.45,.1,40),rx(90),(0,-.45,0))); glatt("stempel",*rolle((0,0,0),(0,-1,0),2.0,2.0,20),3)
# Stadion
prof=[(150,-9),(150,-2),(186,8),(222,24),(222,34),(262,56),(300,84),(300,98),(318,98),(318,-9)]
v,t=dreh([(r,y) for r,y in prof],72); a=np.arctan2(v[:,0],v[:,2])/(2*np.pi); ku=np.r_[0,np.cumsum(np.hypot(*np.diff(np.array(prof,float),axis=0).T))]
def stad(U,W): L=W*ku[-1]; r,y=np.interp(L,ku,[p[0] for p in prof]),np.interp(L,ku,[p[1] for p in prof]); w=U*2*np.pi; return np.stack([r*np.sin(w),y,r*np.cos(w)],-1)
v,t,uv=gitter(stad,96,60); t=putz(v,t); f=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]); m_=(np.hypot(v[t][...,0],v[t][...,2]).mean(1)<230)&(np.abs(f[:,1])>1e-6); t=t if f[m_][:,1].sum()>0 else t[:,::-1]; dazu("stadion",v,t,np.stack([uv[:,0]*9,uv[:,1]*2],-1),2)
einfarbig("stadion_licht",*ver(*[schlauch([(r*math.sin(a),y,r*math.cos(a)) for a in np.linspace(0,2*np.pi,73)],d,6) for r,y,d in((219.6,29,1.5),(298,92,2.2),(149,-3.5,.8))]))
def bod(x,z,r): return -9+0*x+np.clip(r-330,0,9e9)*.03+14*rausch(np.stack([x/300,0*x,z/300],-1),23,2.2,20)*np.clip((r-330)/200,0,1)
v,t=ringnetz(.5,1300,40,96,bod,1.6); glatt("boden",v,t,60)
# Publikum: 16 Fans je Block, Farbe steckt in der Textur, Leuchtstäbe getrennt
def fanblock(seed):
    r=np.random.default_rng(seed); N=[]; U=[]; L=[]
    def teil(m,farbe): N.append(m); U.append(np.tile([(farbe%8+.5)/8,(farbe//8+.5)/4],(len(m[0]),1)))
    for i in range(16):
        x=-8.2+5.5*(i%4)+r.uniform(-.9,.9); z=-8.2+5.5*(i//4)+r.uniform(-.9,.9); h=r.uniform(4.2,5.4); f=int(r.integers(0,16)); ha=int(r.integers(16,24)); w=r.uniform(-14,14); y0=0.; k=16+8
        teil(lage(kegelstumpf((0,0,0),(0,h*.70,0),.95,.80),None,(x,y0,z)),f); teil(lage(quader((.62,.62,.62),.28),ry(w),(x,y0+h*.70+.72,z)),24+i%4); teil(lage(quader((.70,.36,.70),.22),ry(w),(x,y0+h*.70+1.22,z+.08)),ha)
        for s in(-1,1):
            q=r.uniform(-24,24); d=np.array([math.sin(math.radians(q+s*14)),1.,-.25]); a=np.array([x+s*1.0,y0+h*.64,z]); b=a+d*2.6; teil(kegelstumpf(a,b,.27,.22),f if i%3 else 24+i%4)
            if s==1 or i%4==0: L.append(rolle(tuple(b),tuple(b+d*1.7),.17,.17,6))
    v,t=ver(*N); return v,t,np.concatenate(U),ver(*L)
def kegelstumpf(a,b,ra,rb): return rolle(a,b,ra,rb,7)
for i in range(3): v,t,uv,l=fanblock(50+i); dazu(f"fans{i+1}",v,t,uv,1); einfarbig(f"staebe{i+1}",*l)
# Notenbahn: zwölf breit, aus dem Himmel herunter, dieselbe Kurve wie im Skript
def bahn(U,W): u=W; x=(U-.5)*15; return np.stack([x+60*np.sin(u*2.6)*u,5.0+120*u**1.7,-13-330*u],-1)
v,t,uv=gitter(bahn,6,70); v,t=richt(v,t,1); v2=v.copy(); v2[:,1]-=.5; dazu("bahn",np.concatenate([v,v2]),np.concatenate([t,t[:,::-1]+len(v)]),np.concatenate([np.stack([uv[:,0],uv[:,1]*14],-1)]*2),2)
einfarbig("bahn_licht",*ver(*[schlauch([tuple(bahn(np.array(.1+.2*i),np.array(u))+np.array([0,.25,0])) for u in np.linspace(0,1,50)],.13,5) for i in range(5)],*[schlauch([tuple(bahn(np.array(float(s)),np.array(u))+np.array([0,.2,0])) for u in np.linspace(0,1,50)],.32,5) for s in(0,1)]))
glatt("note",*dreh([(.01,-.2),(1.45,-.2),(1.6,.0),(1.6,.35),(1.3,.6),(.01,.7)],28),1.6); einfarbig("note_ring",*lage(kranz(1.45,1.72,.20,.06,30),rx(90),(0,.10,0))); einfarbig("zielring",*lage(kranz(1.25,1.60,.14,.05,30),rx(90)))
# Schall und Blitz
einfarbig("schallring",*kranz(.93,1.0,.03,.012,60))
def blitz_(seed,n=13,b=.035):
    r=np.random.default_rng(seed); P=[np.array([0,i/(n-1),0])+(np.array([r.uniform(-1,1),0,r.uniform(-1,1)])*.075*math.sin(math.pi*i/(n-1))) for i in range(n)]; N=[schlauch([tuple(p) for p in P],b*.5,5)]
    for _ in range(4): i=int(r.integers(2,n-3)); d=np.array([r.uniform(-1,1),r.uniform(-.8,-.2),r.uniform(-1,1)])*.12; q=P[i]; N.append(schlauch([tuple(q),tuple(q+d*.5+np.array([.02,0,-.02])),tuple(q+d*1.2)],b*.22,4))
    return ver(*N)
for i in range(2): einfarbig(f"blitz{i+1}",*blitz_(7+i,13,.022))
einfarbig("lichtkegel",*dreh([(.01,0),(.006,0),(.075,1.),(.01,1.)],18)); glatt("balken",*quader((.5,.5,.5),.05,(0,.5,0)),1)
N=[(np.array([0,0,0]),1)]; r=np.random.default_rng(4)
def flam(p):
    k=sm(KG(p,(0,0,0),(.01,.26,0),.10,.19),KG(p,(.01,.26,0),(.07,.58,.02),.19,.10),.04); k=sm(k,KG(p,(.07,.58,.02),(-.03,.99,0),.10,.006),.03)
    for x,z_,h,q in((-.15,.05,.56,-.21),(.16,-.06,.48,.24),(.02,.15,.62,-.06)): k=sm(k,KG(p,(x*.6,.2,z_),(x,h*.75,z_),.10,.055),.04); k=sm(k,KG(p,(x,h*.75,z_),(q,h,z_),.055,.006),.03)
    return k
v,t=netz(flam,(-.35,-.25,-.35),(.35,1.05,.35),.045,3000); einfarbig("flamme",v,t)
# Die Hand mit dem Rockergruß, Handgelenk y=0, Handfläche nach -Z
def hand(p):
    k=sm(ell(p,(0,9,0),(5.2,5.4,2.7)),KG(p,(0,-6,.4),(0,6,.2),3.2,3.4),1.6)
    for x,dx in((-3.7,-1.6),(3.8,1.9)): k=sm(k,sm(KG(p,(x,12.5,0),(x+dx*.5,18,.1),1.55,1.45),KG(p,(x+dx*.5,18,.1),(x+dx,23.4,-.2),1.45,1.2),.4),.7)
    for x in(-1.25,1.3): k=np.minimum(k,sm(KG(p,(x,13,-.2),(x,15.2,-2.6),1.5,1.45),KG(p,(x,15.2,-2.6),(x*.9,10.6,-3.6),1.45,1.3),.4))
    return np.minimum(k,sm(KG(p,(-4.6,7,-1.2),(-3.4,10,-4.2),1.7,1.5),KG(p,(-3.4,10,-4.2),(1.6,11.6,-5.2),1.5,1.25),.5))
v,t=netz(hand,(-9,-9,-8),(9,26,5),.52,10000); kiste("hand",v,t,1/20); glatt("hand_gold",*ver(*[reif((0,y,.3),3.75,.5,'y',30) for y in(-4,-1.6)],*[lage(huelle_(np.array([(-.8,0,-.8),(.8,0,-.8),(-.8,0,.8),(.8,0,.8),(0,2.6,0)])),ry(45*i)@rx(-90),tuple(np.array([0,-2.8,.3])+3.9*np.array([math.sin(math.radians(45*i)),0,-math.cos(math.radians(45*i))])*np.array([-1,1,1]))) for i in range(8)]),5)
# ---------- Fanstand und Wackelköpfe ----------
kiste("stand",*ver(Q_((0,2.0,0),(13,2.0,2.6),.2),Q_((0,4.15,-.3),(13.6,.25,3.2),.1),*[rolle((s*12.6,0,2.2),(s*12.6,16.6,2.2),.35,.35,10) for s in(-1,1)],Q_((0,10.2,3.0),(13,6.3,.3),.1)),1/8)
def mark(U,W): x=(U-.5)*28.; return np.stack([x,17.2-3.0*W-.45*np.abs(np.sin(U*np.pi*7))*(W>.98),2.6-6.4*W],-1)
v,t,uv=gitter(mark,56,10); v,t=richt(v,t,1); v2=v.copy(); v2[:,1]-=.18; dazu("markise",np.concatenate([v,v2]),np.concatenate([t,t[:,::-1]+len(v)]),np.concatenate([uv,uv]),2)
v,t=quader((9.4,1.9,.22),.08); dazu("schild",v,t,np.stack([.5-v[:,0]/18.8,.5-v[:,1]/3.8],-1),2)
v,t=quader((1.35,.8,.08),.04); dazu("preis",v,t,np.stack([.5-v[:,0]/2.7,.5-v[:,1]/1.6],-1),2)
kiste("wackel",*ver(dreh([(.01,0),(1.15,0),(1.15,.25),(1.0,.4),(.01,.4)],24),*[Q_((s*.34,.95,0),(.30,.60,.30),.08) for s in(-1,1)],Q_((0,1.95,0),(.66,.52,.34),.10),*[lage(quader((.20,.55,.22),.08),rz(s*24),(s*.98,2.0,-.05)) for s in(-1,1)]),1/3); kiste("wackelkopf",*Q_((0,.95,0),(1.05,.95,.95),.34),1/3)
glatt("feder",*schlauch([(.16*math.cos(a),a/40.,.16*math.sin(a)) for a in np.linspace(0,18.8,44)],.045,5),1)
N=[lage(kranz(.62,.76,.18,.03,32),rx(90),(0,2.0,0))]+[lage(huelle_(np.array([(-.24,2.0,-.76),(.24,2.0,-.76),(-.24,2.0,-.66),(.24,2.0,-.66),(0,2.75,-.80)])),ry(60*i)) for i in range(6)]; glatt("krone",*ver(*N),1.4)
def spirale(s): return schlauch([(s*.42+.27*a/15*math.cos(a),1.10+.27*a/15*math.sin(a),-.99) for a in np.linspace(.5,15,40)],.035,5)
einfarbig("wackel_auge",*ver(spirale(-1),spirale(1),schlauch([(-.4,.42,-.97),(-.2,.52,-.99),(0,.42,-1.0),(.2,.52,-.99),(.4,.42,-.97)],.045,6)))
# ---------- Die Maus, 3,4 hoch, Blick nach -Z ----------
def maus(p):
    q=spiegel(p); k=sm(ell(q,(0,.95,.05),(.78,.92,.70)),ell(q,(0,1.35,0),(.55,.7,.5)),.2); k=sm(k,ell(q,(0,2.25,-.12),(.78,.66,.70)),.10); k=sm(k,KG(q,(0,2.10,-.55),(0,2.02,-1.02),.36,.16),.14); k=np.minimum(k,sm(ell(q,(.70,2.98,.10),(.56,.56,.13)),KG(q,(.4,2.6,.1),(.6,2.8,.1),.18,.14),.1)); return sm(k,ell(q,(.38,.12,-.28),(.26,.14,.48)),.08)
glatt("maus",*netz(maus,(-1.45,-.1,-1.4),(1.45,3.7,1.0),.062,11000),1.6)
einfarbig("maus_rosa",*ver(kugeln([((s*.70,2.98,.0),(.38,.38,.08)) for s in(-1,1)]+[((0,2.05,-1.18),(.13,.11,.11))],14,8),schlauch([(0,.35,.65),(.2,.25,1.2),(.7,.35,1.6),(1.0,.8,1.7),(1.0,1.3,1.5)],.07,7)))
einfarbig("maus_auge",*ver(kugeln([((s*.33,2.38,-.74),(.13,.17,.09),ry(-22*s)) for s in(-1,1)],12,8),*[schlauch([(s*.22,2.03,-1.0),(s*.8,2.03+.12*k,-1.0)],.014,4) for s in(-1,1) for k in(-1,0,1)]))
einfarbig("maus_glanz",*ver(kugeln([((s*.36,2.44,-.82),(.045,.05,.03)) for s in(-1,1)],8,6),*[Q_((s*.08,1.86,-1.02),(.06,.10,.03),.01) for s in(-1,1)]))
glatt("maus_arm",*ver(rolle((0,0,0),(0,-.62,0),.13,.11,10),kugeln([((0,-.68,0),(.16,.16,.16))],10,8)),1)
glatt("triangel",*ver(schlauch([(.10,-.62,0),(.72,-.62,0),(.72,-.62,0),(0,.62,0),(0,.62,0),(-.72,-.62,0),(-.72,-.62,0),(-.12,-.62,0)],.06,7),schlauch([(0,.62,0),(0,1.0,0)],.02,5)),1); glatt("stab",*rolle((0,-.2,0),(0,1.0,0),.045,.045,7),1)
# Kleine Kiste als Podium
kiste("flightcase",*Q_((0,1.0,0),(2.2,1.0,1.5),.12),1/3); glatt("flightcase_metall",*ver(*[Q_((0,y,z),(2.28,.1,.1),.04) for y in(.06,1.94) for z in(-1.46,1.46)],*[Q_((x,1.0,z),(.1,.98,.1),.04) for x in(-2.18,2.18) for z in(-1.46,1.46)],*[Q_((x,y,0),(.1,.1,1.5),.04) for x in(-2.18,2.18) for y in(.06,1.94)],Q_((0,1.2,-1.52),(.35,.25,.08),.04)),2)
glatt("mikro",*ver(rolle((0,0,0),(0,4.6,0),.08,.08,8),dreh([(.01,0),(1.0,0),(1.0,.12),(.2,.22),(.01,.25)],24),lage(rolle((0,-.5,0),(0,.35,0),.10,.16,10),rx(-50),(0,4.75,-.1)),lage(kugeln([((0,.5,0),(.24,.26,.24))],12,8),rx(-50),(0,4.75,-.1))),1.5)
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

f=rausch2(n,n,21,12,12,5); g=rausch2(n,n,22,3,3,3); k_=rausch2(n,n,24,2,26,4)
tex("schaedel_t",adern(31,[(0,'5c4c74'),(.35,'b4a4c0'),(.65,'ece4e4'),(1,'ffffff')],'443058',1.)); tex("zahn_t",rampen(np.clip(1.1-Y*.6+.06*f,0,1),[(0,'c08c28'),(.45,'f0c450'),(1,'fff8d0')]))
tex("horn_t",rampen(np.clip(.45+.18*f+.2*np.sin(Y*2*np.pi*6),0,1),[(0,'140a20'),(.5,'3c2454'),(1,'8c64ac')])); tex("chrom_t",rampen(np.clip(.55+.16*k_+.1*f,0,1),[(0,'5c5878'),(.5,'c4c4dc'),(1,'ffffff')])); tex("gold_t",rampen(np.clip(.5+.18*f+.10*g,0,1),[(0,'9c6414'),(.5,'ecb040'),(1,'fff4b4')]))
b=rampen(np.clip(.5+.2*f,0,1),[(0,'0c0a14'),(.5,'1c1828'),(1,'342c48')]); gi=np.minimum(X*20%1,Y*20%1); tex("box_t",b); tex("membran_t",mische(b*.8,C('6c6088'),np.clip(np.sin(np.hypot(X-.5,Y-.5)*90),0,1)*.25))
b=rampen(np.clip(.5+.14*f,0,1),[(0,'181424'),(.5,'2a2438'),(1,'463c5c')]); q=np.minimum(np.minimum(X*2%1,1-X*2%1),np.minimum(Y*2%1,1-Y*2%1)); b=mische(b,C('0c0a14'),np.clip((.02-q)*90,0,1)); b=mische(b,C('6c5c8c'),np.clip((.03-np.hypot((X*2%1)-.06,(Y*2%1)-.06))*90,0,1)); tex("buehne_t",b)
b=rampen(np.clip(.5+.16*f+.2*np.sin(X*9+g),0,1),[(0,'8c0820'),(.5,'e41c38'),(1,'ff6c58')]); z=((X+Y*.6)*3)%1; b=mische(b,C('fff4d8'),np.clip((.5-np.abs(z-.5)-.36)*40,0,1)); tex("gitarre_t",b); tex("schwarz_t",rampen(np.clip(.4+.16*f,0,1),[(0,'08060e'),(.6,'201a2c'),(1,'605478')])); tex("holz_t",rampen(np.clip(.5+.2*k_,0,1),[(0,'3c1810'),(.5,'7c3c20'),(1,'c87c48')]))
tex("trommel_t",mische(rampen(np.clip(.5+.2*f+.2*np.sin(X*20),0,1),[(0,'5c0c8c'),(.5,'a424d8'),(1,'f07cff')]),C('fff4ec'),(Y<.0)*1.)); tex("rot_t",rampen(np.clip(.5+.18*f,0,1),[(0,'5c0c18'),(.5,'a41c2c'),(1,'e85c54')])); tex("maus_t",rampen(np.clip(.55+.16*f+.08*k_,0,1),[(0,'6c6478'),(.5,'a89cb0'),(1,'ece0e8')])); tex("koffer_t",mische(rampen(np.clip(.5+.1*f,0,1),[(0,'1c1c34'),(1,'44446c')]),C('e41c38'),(np.abs(X-.5)<.12)*.9))
# Fans: Farbfelder 8 x 4
FA=['e41c58','2c48c8','f0a020','20a870','8c34c8','e8e0d8','20243c','d85c20','38b0d8','c82040','505878','f06c94','6cb038','44307c','f4d040','a4a8c0']+['1c1420','6c3c20','e8c060','d43c20','2c1c18','a45830','f4f0e8','7c2cb0']+['f4c49c','d89868','a4643c','6c4028']+['ffffff']*4
b=np.zeros((64,128,3)); 
for i,c in enumerate(FA): b[(i//8)*16:(i//8)*16+16,(i%8)*16:(i%8)*16+16]=C(c)
T["fans_t"]=(b,None)
r=np.random.default_rng(12); hs,bs=512,512; b=np.ones((hs,bs,3))*C('140c24')                       # Ränge: Köpfe in Reihen, dazwischen Handylichter
for y in range(0,hs,13):
    b[y:y+3]=C('241838')
    for x in range(0,bs,9): c=C(FA[int(r.integers(0,16))])*.80; yy=y+5+int(r.integers(0,3)); xx=(x+int(r.integers(0,4)))%(bs-6); b[yy+3:yy+8,xx:xx+6]=c; b[yy-1:yy+3,xx+1:xx+5]=C(FA[24+int(r.integers(0,4))])*.85
for _ in range(620): x,y=int(r.integers(1,bs-3)),int(r.integers(1,hs-3)); b[y:y+3,x:x+2]=C(['ffffff','ff70e0','fff080','a0ff60','c080ff'][int(r.integers(0,5))])
T["raenge_t"]=(b,None); tex("boden_t",rampen(np.clip(.45+.18*f+.1*g,0,1),[(0,'0a0814'),(.5,'181028'),(1,'34244c')]))
b=np.ones((n,n,3))*C('120c20'); b=mische(b,C('241a40'),((X*5%1)<.5)*.6); b=mische(b,C('c8ff40'),np.clip((.025-np.minimum(Y%1,1-Y%1))*200,0,1)*.9); b=mische(b,C('6440a0'),np.clip((.012-np.abs(Y-.5))*300,0,1)*.8); T["bahn_t"]=(b,None)
im=Image.new('RGB',(640,400),'#1a0830'); d=ImageDraw.Draw(im)
for i in range(24): a=i*math.pi/12; d.polygon([(320,200)]+[(320+520*math.cos(a+k*.066),200+520*math.sin(a+k*.066)) for k in(-1,1)],fill='#3c1068' if i%2 else '#5c1c98')
d.polygon([(372,20),(214,222),(306,222),(262,384),(436,168),(338,168)],fill='#d8ff3c',outline='#0c0818'); d.line([(372,20),(214,222),(306,222),(262,384),(436,168),(338,168),(372,20)],fill='#0c0818',width=9)
T["leinwand_t"]=(np.asarray(im).astype(float),None)
def tafel(name,s,w,h,g_,farbe,rand,gr):
    im=Image.new('RGB',(w,h),g_); d=ImageDraw.Draw(im); d.rectangle((6,6,w-7,h-7),outline=rand,width=7); fo=ImageFont.truetype(FONT,gr); l=d.textbbox((0,0),s,font=fo,stroke_width=5); d.text(((w-l[2]-l[0])/2,(h-l[3]-l[1])/2),s,font=fo,fill=farbe,stroke_width=5,stroke_fill='#1a0830'); T[name]=(np.asarray(im).astype(float),None)
tafel("schild_t","FAN-ARTIKEL",640,130,'#5c1c98','#d8ff3c','#d8ff3c',74); tafel("preis1_t","5 €",192,114,'#fff4d8','#ff3878','#1a0830',68); tafel("preis2_t","2 für 1",192,114,'#d8ff3c','#ffffff','#1a0830',36)
T["markise_t"]=(np.where((np.floor(np.linspace(0,14,256,endpoint=False))%2)[None,:,None]>0,C('ff3878')[None,None],C('fff4e4')[None,None])*np.linspace(1,.85,32)[:,None,None],None)
hb,hh=1024,512; Yh,Xh=(np.mgrid[0:hh,0:hb]+.5)/[[[hh]],[[hb]]]; ho=np.clip(1-Yh*2,0,1); f2=rausch2(hh,hb,71,60,12,5); b=rampen(np.clip(ho,0,1),[(0,'f8745c'),(.05,'d03878'),(.12,'781c80'),(.24,'381068'),(.45,'180840'),(.75,'0a0424'),(1,'040212')]); b=mische(b,C('40186c'),(Yh>.5)*1.)
b=mische(b,C('9c48b0'),np.clip((f2-.5)*1.1,0,1)*np.clip((ho-.02)*10,0,1)*np.clip((.62-ho)*3,0,1)*.55); b=mische(b,C('180a40'),np.clip((-f2-.7)*1.4,0,1)*np.clip((ho-.05)*8,0,1)*.7); r=np.random.default_rng(3)
for _ in range(1500):
    x,y=r.integers(2,hb-2),int(r.uniform(.0,.42)*hh)+1; k=np.clip((.46-y/hh)*4,0,1)*r.uniform(.3,1.); b[y,x]=b[y,x]*(1-k)+C('ffffff')*k
T["himmel_t"]=(b,None)
def wort(name,s,farbe,rand,w=640,h=200):                                                      # Schlagwort wie im Manga: schräg, dicker Rand
    q=170; fo=ImageFont.truetype(FONT,q); dd=ImageDraw.Draw(Image.new('L',(9,9)))
    while (lambda l:l[2]-l[0])(dd.textbbox((0,0),s,font=fo,stroke_width=14))>w*.84: q-=3; fo=ImageFont.truetype(FONT,q)
    def lagen(st,dx,dy):
        im=Image.new('L',(w,h),0); d=ImageDraw.Draw(im); l=d.textbbox((0,0),s,font=fo); d.text(((w-l[2]+l[0])/2-l[0]+dx,(h-l[3]-l[1])/2+dy),s,font=fo,fill=255,stroke_width=st); return np.asarray(im.transform((w,h),Image.AFFINE,(1,.16,-.16*h/2,0,1,0),Image.BICUBIC))/255.
    a,b,c=lagen(0,0,0),lagen(9,0,0),lagen(9,7,8); y=np.mgrid[0:h,0:w][0]/h; f=rampen(np.clip(y*1.5-.25,0,1),farbe); rgb=mische(np.ones((h,w,3))*C(rand),C('08100f'),b); rgb=mische(rgb,f,a); T[name]=(rgb,np.clip(np.maximum(b,c),0,1))

for i,(s,a,b_,c) in enumerate((("GUT!",'e8ffb0','a0f030','2c8c10'),("SUPER!",'d8fff8','40e8e0','0c6c9c'),("KRASS!",'fff8c0','ffc020','c05c08'),("WAHNSINN!",'ffd8f0','ff48a8','8c0c6c'),("PERFEKT!",'ffffff','e0a0ff','7c20d8'),("ROCK!",'ffffff','ffe860','ff3878'),("ZUGABE!",'ffffff','d8ff3c','48b010'),("MAUS! MAUS!",'ffffff','ffb0d8','ff3c94'))): wort(f"wort{i+1}",s,[(0,a),(.5,b_),(1,c)],'fff8ec' if i<5 else '5c1c98')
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
nx=np.hypot((X+.28)*1.0,(Y-.52)*1.35)-.30; no=np.minimum(nx,np.maximum(np.abs(X-.02)-.055,np.maximum(Y-.52,-.78-Y))); no=np.minimum(no,np.maximum(np.maximum(np.abs(X-.24)-.24,np.abs(Y+.62-(X-.02)*.8)-.15),0*X-1)); alpha("notenzeichen",np.clip(-no*40,0,1))
for i in range(2): T[f"rauch{i+1}"]=puff(80+i,[(0,'2c1448'),(.35,'6c3c9c'),(.65,'d08ce0'),(1,'fff0f8')])
if __name__=="__main__":
    schreiben(tuple(k for k in M if k in("himmel","boden")))
    if len(sys.argv)>1:
        z=[]; 
        for k,(rgb,al) in T.items():
            h,w=rgb.shape[:2]; g=180/max(h,w); im=np.clip(rgb if al is None else rgb*al[...,None]+np.array([20,24,40])*(1-al[...,None]),0,255).astype('uint8'); z.append((k,Image.fromarray(im).resize((max(int(w*g),1),max(int(h*g),1)))))
        B=Image.new("RGB",(11*186,((len(z)+10)//11)*200),(30,30,36)); d=ImageDraw.Draw(B)
        for i,(k,im) in enumerate(z): B.paste(im,(i%11*186+3,i//11*200+16)); d.text((i%11*186+3,i//11*200+2),k,fill=(255,255,255))
        B.save(sys.argv[1])
