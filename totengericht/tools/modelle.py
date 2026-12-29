"""Erzeugt alle Modelle und Texturen von „Totengericht“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
from grund import *
import math
def alpha(name,a): T[name]=(np.ones(a.shape+(3,))*255,np.clip(a,0,1))
def rausch2(h,w,seed,sx,sy,okt=5):
    r=np.random.default_rng(seed); o=0; g=1
    for k in range(okt): a=G(r.normal(size=(h,w)),(sy/2**k,sx/2**k),mode='wrap'); o=o+g*a/a.std(); g*=.55
    return o/o.std()
def flach(name,v,t,k=16.,ky=None):                                                         # harte Kanten, Textur von der Seite aufgelegt
    ky=ky or k; p=v[t].reshape(-1,3); n=np.cross(p[1::3]-p[0::3],p[2::3]-p[0::3]); a=np.abs(n*[1,.8,1]).argmax(1).repeat(3); uv=np.where((a==0)[:,None],p[:,[2,1]],np.where((a==1)[:,None],p[:,[0,2]],p[:,[0,1]]))/[k,ky]*[1,-1]; dazu(name,p,np.arange(len(p)).reshape(-1,3),uv,1)
def glatt(name,v,t,k=4.): dazu(name,v,t,plan_uv(v,k,k))
def einfarbig(name,v,t): dazu(name,v,t,plan_uv(v,9,9),3)
def doppelt(v,t,uv,d): n=len(v); return np.r_[v,v-np.array(d,float)],np.r_[t,t[:,::-1]+n],np.r_[uv,uv]
def richt(v,t,ax,s=1):                                                                     # Fläche so drehen, dass sie nach ax zeigt
    f=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,ax].sum(); return v,(t if f*s>0 else t[:,::-1])
def stumpf(r0,y0,r1,y1): return huelle_(np.array([(sx*r,y,sz*r) for r,y in((r0,y0),(r1,y1)) for sx in(-1,1) for sz in(-1,1)],float))

# ---------- Anubis, Blick nach +Z. Kopf: Nullpunkt in der Schädelmitte, Ohrspitzen bei y=1.1 ----------
def fang(p):
    q=spiegel(p); k=sm(ell(q,(0,0,-.08),(.36,.37,.44)),kegel(q,(0,-.06,.22),(0,-.15,1.00),.245,.115),.16); k=sm(k,ell(q,(0,-.10,1.06),(.10,.085,.09)),.05); k=sm(k,ell(q,(.17,.13,.22),(.12,.07,.20)),.07); k=sm(k,ell(q,(.21,-.14,.05),(.15,.18,.22)),.10); k=sm(k,kegel(q,(0,.06,.30),(0,-.03,.95),.09,.06),.08)
    o=kegel(q,(.19,.24,-.14),(.31,1.10,-.16),.185,.022); o=np.maximum(o,np.abs(q[...,2]+.15)-.105); o=sm(o,ell(q,(.20,.30,-.14),(.16,.18,.13)),.06); k=sm(k,o,.07); k=np.maximum(k,-ell(q,(.265,.62,.02),(.085,.36,.115))); k=np.maximum(k,-ell(q,(.045,-.075,1.15),(.028,.022,.05)))
    k=np.maximum(k,-ell(q,(.235,.055,.36),(.075,.052,.12))); return sm(k,kegel(q,(0,-.12,-.16),(0,-.95,-.20),.27,.36),.10)
schnitt=lambda p: p[...,1]+.165+.075*np.clip(p[...,2],0,2)                                   # Maulspalte
def oberk(p): u=np.maximum(-schnitt(p),.16-p[...,2]); return np.maximum(fang(p),u)
def unterk(p): u=np.maximum(schnitt(p)+.012,.16-p[...,2]); return np.maximum(sm(fang(p),kegel(spiegel(p),(.12,-.24,.20),(.05,-.26,.92),.09,.075),.05),u)
fell=lambda v: np.stack([(v[:,0]+v[:,2]*.6)/1.4,-v[:,1]/1.4],-1)
v,t=netz(lambda p:np.maximum(fang(p),-np.maximum(schnitt(p),.16-p[...,2])),(-.6,-1.1,-.65),(.6,1.2,1.25),.030,15000); dazu("a_kopf",v,t,fell(v))
v,t=netz(unterk,(-.5,-.55,.05),(.5,.05,1.25),.026,5000); dazu("a_kiefer",v,t,fell(v))
def zaehne(s):
    N=[]
    for sx in(-1,1):
        for i in range(8): z=.40+.078*i; w=.215-.115*(z-.22)/.78; l=(.055 if i not in(6,3) else .11)*(.9 if s<0 else 1); y=-.165-.075*z; q=dreh([(.001,0),(.022,l*.95),(.024,l)],7); N.append(lage(q,rx(180) if s<0 else None,(sx*w*.86,y-s*l*.92,z)))
        y=-.24; 
    return ver(*N)
glatt("a_zahn_o",*zaehne(1),1.); glatt("a_zahn_u",*zaehne(-1),1.)
v,t,_=gitter(kugel,18,12); einfarbig("a_auge",*ver(*[lage((v,putz(v,t)),ry(s*32),(s*.225,.052,.335),(.062,.040,.050)) for s in(-1,1)])); einfarbig("a_rachen",v*[.15,.10,.42]+[0,-.21,.52],putz(v,t))
N=[]                                                                                           # goldene Lidstriche und Stirnband
for s in(-1,1): N+=[schlauch([(s*.135,.02,.47),(s*.20,.115,.44),(s*.29,.10,.33),(s*.345,.03,.16),(s*.385,-.02,.0)],.017,7),schlauch([(s*.15,.015,.47),(s*.23,-.03,.42),(s*.30,-.01,.30)],.013,7),schlauch([(s*.31,1.05,-.05),(s*.40,.62,-.045),(s*.365,.32,-.03)],.018,7),schlauch([(s*.30,1.05,-.05),(s*.175,.62,-.045),(s*.12,.34,-.02)],.018,7),lage(kranz(.055,.085,.012,.005,20),ry(90),(s*.40,.36,-.12))]
glatt("a_gold",*ver(*N),.6)
def tuch(p):
    q=spiegel(p); a=ell(q,(0,.03,-.16),(.47,.46,.50)); a=np.maximum(a,-ell(q,(0,-.10,.42),(.33,.60,.62))); a=np.maximum(a,-ell(q,(.22,.55,-.10),(.17,.45,.115)))
    s=kasten(q,(.42,-.42,-.10),(.11,.46,.20),.07); s=np.maximum(s,-.18-.0*q[...,0]+q[...,0]-.40); l=sm(kegel(q,(.40,-.25,.02),(.34,-.95,.30),.13,.15),kegel(q,(.34,-.95,.30),(.31,-1.30,.37),.15,.12),.05); h=ell(q,(0,-.45,-.42),(.42,.62,.20)); return sm(sm(a,l,.10),h,.12)
v,t=netz(tuch,(-.7,-1.55,-.75),(.7,.6,.6),.040,9000); dazu("a_tuch",v,t,np.stack([v[:,0]*.5+v[:,2]*.3,(-v[:,1]+.55*np.abs(v[:,0]))/.32],-1))
def rumpf(p):
    q=spiegel(p); k=sm(ell(q,(0,0,0),(.98,.72,.52)),kegel(q,(0,-.45,0),(0,-1.75,0),.55,.50),.28); k=sm(k,ell(q,(.98,.36,0),(.40,.38,.38)),.18); k=sm(k,ell(q,(.42,.12,.34),(.46,.34,.24)),.07); k=sm(k,kegel(q,(.30,.70,-.10),(.80,.52,-.06),.20,.22),.15)
    for i in range(4): k=sm(k,ell(q,(.17,-.42-.27*i,.46-.02*i),(.17,.135,.12)),.03)
    k=np.maximum(k,-(kegel(q,(0,.30,.62),(0,-1.4,.60),.03,.03))); return sm(k,ell(q,(.60,-.35,.10),(.22,.50,.32)),.14)
v,t=netz(rumpf,(-1.5,-1.9,-.8),(1.5,1.1,.9),.060,12000); dazu("a_rumpf",v,t,fell(v))
def kr(U,W): a=U*2*np.pi; r=.40+.86*W; return np.stack([r*np.sin(a),.80-.10*W-.50*W**2.2+.03*np.sin(W*np.pi*3),(r*.74+.03)*np.cos(a)-.04*(1-W)],-1)
v,t,uv=gitter(kr,72,9); v,t=richt(v,t,1); dazu("a_kragen",*doppelt(v,t,uv*[18,1],(0,.05,0)))
sp=[(.50,-.80),(.62,-.98),(.70,-1.2),(.80,-1.6),(.92,-2.2),(.98,-2.6),(.90,-2.62),(.3,-2.62)]
def F_(U,W): a=U*2*np.pi; j=np.clip((W*(len(sp)-1)).round().astype(int),0,len(sp)-1); P_=np.array(sp); r=P_[j,0]*(1+.035*np.sin(a*36)*(P_[j,1]<-1)); return np.stack([r*np.sin(a),P_[j,1],r*.80*np.cos(a)],-1)
v,t,uv=gitter(F_,144,len(sp)-1); dazu("a_schurz",v,putz(v,t),np.stack([uv[:,0]*18,-v[:,1]/1.8],-1))
N=[lage(kranz(.60,.70,.075,.03,48),rx(90),(0,-.98,0),(1,1,.82))]+[lage(kranz(.10,.17,.03,.015,24),None,(0,-.98,.56))]+[quader((.13-.008*i,.10,.03),.02,(0,-1.18-.21*i,.60+.055*i),rx(-9)) for i in range(6)]; glatt("a_guertel",*ver(*N),.8)
def oarm(p): return sm(sm(kegel(p,(0,0,0),(0,1,0),.30,.20),ell(p,(0,.42,.10),(.22,.34,.20)),.10),ell(p,(0,.45,-.12),(.20,.36,.17)),.10)
def uarm(p): return sm(kegel(p,(0,0,0),(0,1,0),.21,.135),ell(p,(.03,.28,0),(.22,.32,.20)),.10)
for n_,f_ in(("a_oberarm",oarm),("a_unterarm",uarm)): v,t=netz(f_,(-.5,-.4,-.5),(.5,1.3,.5),.045,3500); dazu(n_,v,t,fell(v))
glatt("a_reif",*ver(lage(dreh([(.235,.56),(.27,.58),(.285,.66),(.27,.74),(.235,.76)],28)),lage(kranz(.255,.300,.018,.008,28),rx(90),(0,.60,0)),lage(kranz(.255,.300,.018,.008,28),rx(90),(0,.72,0))),.8); glatt("a_spange",*dreh([(.15,.60),(.205,.60),(.225,.66),(.20,.72),(.205,.86),(.185,.92),(.215,.96),(.15,.98)],28),.8)
def pranke(p):                                                                               # offene Hand: Finger +Y, Handfläche +Z, Daumen +X
    k=kasten(p,(0,.10,0),(.21,.22,.085),.075); k=sm(k,kegel(p,(0,-.22,0),(0,0,0),.135,.15),.08)
    for x,l,r in((-.165,.40,.050),(-.055,.50,.056),(.055,.52,.056),(.165,.46,.053)): k=sm(k,sm(kegel(p,(x,.28,0),(x*1.12,.28+l*.52,.05),r+.012,r),kegel(p,(x*1.12,.28+l*.52,.05),(x*1.16,.28+l*.92,.17),r,r*.72),.03),.035)
    return sm(k,sm(kegel(p,(.17,.0,.03),(.34,.18,.09),.075,.06),kegel(p,(.34,.18,.09),(.38,.38,.16),.06,.042),.03),.05)
def faust(p):                                                                                # geballt um eine Stange entlang X
    k=kasten(p,(0,.14,-.02),(.22,.17,.12),.08); k=sm(k,kegel(p,(0,-.22,0),(0,0,0),.135,.15),.08)
    for i in range(4): x=-.168+.112*i; k=sm(k,sm(kegel(p,(x,.30,-.03),(x,.28,.17),.066,.062),kegel(p,(x,.28,.17),(x,.09,.19),.062,.058),.02),.022)
    return sm(k,sm(kegel(p,(.20,.02,.06),(.20,.12,.22),.07,.06),kegel(p,(.20,.12,.22),(.02,.16,.27),.06,.05),.02),.03)
for n_,f_ in(("a_pranke",pranke),("a_faust",faust)): v,t=netz(f_,(-.45,-.45,-.3),(.55,.95,.5),.028,6000); dazu(n_,v,t,fell(v))
N=[]
for x,l in((-.165,.40),(-.055,.50),(.055,.52),(.165,.46)): N.append(lage(dreh([(.002,.13),(.03,.03),(.036,-.02),(.01,-.03)],8),rx(50),(x*1.17,.28+l*.95,.18)))
glatt("a_krallen",*ver(*N),.4)

# ---------- Waage ----------
N=[schlauch([(-1,.05,0),(-.93,.10,0),(-.8,.03,0),(-.4,.00,0),(0,.05,0),(.4,.00,0),(.8,.03,0),(.93,.10,0),(1,.05,0)],[.012,.022,.026,.034,.045,.034,.026,.022,.012],10),lage(kranz(.050,.085,.022,.01,28),None,(0,.17,0)),lage(dreh([(.002,-.34),(.022,-.28),(.012,-.20),(.03,-.10),(.055,-.02),(.055,.06),(.03,.10)],16))]+[lage(kranz(.020,.036,.010,.004,18),ry(90),(s*.985,-.0,0)) for s in(-1,1)]
for s in(-1,1):
    for i in range(5): N.append(lage(quader((.052-.007*i,.007,.012),.003),rz(s*(18+16*i)),(s*(.10+.035*i),.085+.028*i,0)))                      # kleine Flügel am Drehpunkt
glatt("balken",*ver(*N),.5)
glatt("schale",*dreh([(.002,-.30),(.30,-.27),(.62,-.17),(.88,-.03),(.98,.05),(1.05,.06),(1.05,.10),(.98,.10),(.86,.02),(.60,-.10),(.30,-.18),(.002,-.20)],56),1.2)
N=[]
for i in range(12): N.append(lage(kranz(.022,.040,.008,.004,12),ry(90*(i%2)),(0,(i+.5)/12,0),(1,1.35,1)))
glatt("kette",*ver(*N),.4)
def fed(U,W): b=(.02+.17*np.sin(np.pi*np.clip(W*.86+.10,0,1))**.65)*(1-.10*(np.sin(W*np.pi*17)>.9)*(np.abs(U-.5)>.40)*(W>.15)); x=(U*2-1)*b; return np.stack([x+.10*W*W,W,.16*W*W+.06*(U*2-1)**2-.02*np.sin(W*30)*np.abs(U-.5)],-1)
v,t,uv=gitter(fed,14,60); v,t=richt(v,t,2,-1); dazu("feder",*doppelt(v,t,uv,(0,0,-.012))); w=np.linspace(-.18,.97,24); glatt("federkiel",*schlauch(np.c_[.10*np.clip(w,0,1)**2,w,.16*np.clip(w,0,1)**2-.012],np.linspace(.014,.004,24),7),.5)

# ---------- Skarabäus (Kopf +Z, Rücken +Y) ----------
def kaefer(p): q=spiegel(p); k=ell(q,(.13,.02,-.18),(.30,.26,.50)); k=np.maximum(k,-(.012-np.abs(p[...,0]))*1.); k=sm(k,ell(q,(0,.02,.34),(.38,.22,.22)),.03); k=sm(k,ell(q,(0,-.02,.60),(.24,.14,.16)),.03); return np.maximum(sm(k,kegel(q,(.10,-.02,.70),(.17,-.02,.84),.05,.03),.03),-.13-p[...,1])
v,t=netz(kaefer,(-.6,-.3,-.8),(.6,.4,1.),.05,1100); N=[]
for s in(-1,1):
    for z,a in((.40,40),(.05,0),(-.35,-38)): d=np.array([math.cos(math.radians(a))*s,0,math.sin(math.radians(a))]); p=np.array([s*.25,-.08,z]); N.append(schlauch([p,p+d*.28+[0,.10,0],p+d*.52-[0,.10,0],p+d*.62-[0,.12,0]],[.045,.035,.025,.012],5))
glatt("skarabaeus",*ver((v,t),*N),.9)

# ---------- Pyramide aus vier Scheiben, Halbkante 1, Höhe 1.27 ----------
HP=1.27; KANTE=lambda y: 1-y/HP
def scheibe(y0,y1,n):
    N=[]
    for i in range(n):
        a,b=y0+(y1-y0)*i/n,y0+(y1-y0)*(i+1)/n; d=.012 if i%3==0 else .004; N.append(stumpf(KANTE(a)+d,a,KANTE(b)+d*.6,b-.004))
    return ver(*N)
PYR=((0,.40,7),(.40,.78,6),(.78,1.04,5),(1.04,1.27,1))
for i,(a,b,n) in enumerate(PYR[:3]): flach("pyramide%d"%(i+1),*scheibe(a,b,n),.34)
glatt("pyramide4",*stumpf(KANTE(1.04)+.02,1.04,.002,1.29),.3)
for k,(a,b,n) in enumerate(PYR):                                                               # leuchtende Bahnen auf den Seiten und Unterseiten
    N=[]; r=np.random.default_rng(20+k)
    def auf(x,y,s): h=KANTE(y)+.020; return ry(90*s)@np.array([x,y,h])
    def bahn(p,q,s,w=.006): N.append(schlauch([auf(*p,s),auf(*q,s)],w,4))
    for s in range(4):
        m=.045; la,lb=KANTE(a)-m,KANTE(b)-m
        if k<3:
            u0,u1=a+.03,b-.03; bahn((-la+.02,u0),(la-.02,u0),s); bahn((-lb,u1),(lb,u1),s); bahn((-la+.02,u0),(-lb,u1),s); bahn((la-.02,u0),(lb,u1),s)
            for j in range(3-k+1): x=la*(j+.5)/(3-k+1)*.86; h=u0+(u1-u0)*r.uniform(.35,.75); [bahn((q*x,u0),(q*x,h),s,.005) or bahn((q*x,h),(q*(x-.05),h+.05),s,.005) for q in(-1,1)]
        else: bahn((-la*.6,a+.03),(la*.6,a+.03),s,.005)
        if k<3:
            c=(a+b)/2; rr=.10*(1.1-.25*k); P=[(rr*math.cos(w)*1.5,c+rr*.62*math.sin(w)) for w in np.linspace(0,2*np.pi,15)]; [bahn(P[j],P[j+1],s) for j in range(14)]
    for f_ in(.80,.45):
        e=KANTE(a)*f_; q=[(e,e),(-e,e),(-e,-e),(e,-e)]
        for j in range(4): N.append(schlauch([(q[j][0],a-.006,q[j][1]),(q[(j+1)%4][0],a-.006,q[(j+1)%4][1])],.008,4))
    einfarbig("bahnen%d"%(k+1),*ver(*N))

# ---------- Tempel: Säule, Obelisk, Tor, Sphinx, Feuerschale, Boden ----------
def wand(prof,n,ku,kv):
    P=np.array(prof,float); s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]
    def F(U,W): a=U*2*np.pi; j=np.clip((W*(len(P)-1)).round().astype(int),0,len(P)-1); r=P[j,0]; return np.stack([r*np.sin(a),P[j,1],r*np.cos(a)],-1)
    v,t,uv=gitter(F,n,len(P)-1); return v,putz(v,t),np.stack([uv[:,0]*ku,-v[:,1]/kv],-1)
sp=[(1.55,0),(1.55,.45),(1.35,.6),(1.05,.7),(1.14,1.6),(1.15,3),(1.10,6),(1.0,8.6),(.98,9.0),(1.10,9.05),(1.10,9.25),(1.0,9.3),(1.0,9.5),(1.12,9.55),(1.12,9.75),(1.02,9.8),(1.10,10.1),(1.30,10.8),(1.70,11.4),(1.95,11.65),(1.9,11.8),(.9,11.85)]; v,t,uv=wand(sp,28,2,5.2); dazu("saeule",v,t,uv); v,t=quader((1.1,.55,1.1),.08,(0,12.35,0)); flach("abakus",v,t,2.5)
flach("obelisk",*ver(stumpf(1.,.9,.72,11.),stumpf(1.5,0,1.35,.9)),2.1,5.2); glatt("obeliskspitze",*stumpf(.74,11.,.005,12.7),1.)
def turm(x0,x1,h,d,s): p=np.array([(x+(-1 if x==x0 else 1)*(0 if y else 1)*.10*(x1-x0),y*h,z*(1 if y else 1.28)*d) for x in(x0,x1) for y in(0,1) for z in(-1,1)],float); return huelle_(p)
N=[turm(-3.6,-1.1,4.6,.62,1),turm(1.1,3.6,4.6,.62,1),quader((1.35,.42,.60),.03,(0,3.0,0))]; flach("tor",*ver(*N),1.05,2.6)
N=[quader((1.32,.09,.74),.04,(s*2.35,4.68,0)) for s in(-1,1)]+[quader((1.4,.08,.70),.03,(0,3.46,0)),lage(dreh([(.001,-.05),(.26,-.05),(.30,0),(.26,.05),(.001,.05)],24),rx(90),(0,3.0,.66))]
for s in(-1,1):
    for i in range(5): N.append(quader((.26-.03*i,.030,.03),.012,(s*(.50+.10*i),3.10-.055*i+.05,.64),rz(s*(8-3*i))))                     # geflügelte Sonnenscheibe
    N+=[lage(schlauch([(0,0,0),(0,3.2,0)],.045,6),None,(s*(2.0+.7*j),2.2,.80)) for j in range(2)]
glatt("torgold",*ver(*N),1.)
def sphinx(p):
    q=spiegel(p); k=kegel(q,(0,.62,-1.5),(0,.72,.2),.50,.50); k=sm(k,ell(q,(.42,.48,-1.45),(.30,.50,.55)),.15); k=sm(k,kegel(q,(.36,.18,.2),(.36,.17,1.75),.19,.17),.10); k=sm(k,kegel(q,(.52,.14,-1.3),(.52,.13,-.55),.15,.14),.08); k=sm(k,ell(q,(0,.95,.30),(.42,.50,.34)),.15)
    h=ell(q,(0,1.62,.42),(.27,.33,.29)); t_=np.maximum(ell(q,(0,1.62,.28),(.52,.46,.36)),-(q[...,1]-1.18-.0)); t_=sm(t_,kasten(q,(.36,1.22,.40),(.13,.30,.10),.05),.08); k=sm(k,h,.06); k=np.minimum(k,np.maximum(t_,-ell(q,(0,1.60,.66),(.25,.33,.30)))); k=sm(k,ell(q,(0,1.56,.72),(.045,.08,.05)),.04); k=np.maximum(k,-ell(q,(.11,1.66,.70),(.055,.03,.05))); k=sm(k,kegel(q,(0,1.35,.62),(0,1.05,.70),.05,.06),.02)
    return np.maximum(k,.0-p[...,1])
v,t=netz(sphinx,(-1.,-.1,-2.2),(1.,2.2,2.),.060,11000); n_=normalen(v,t); a_=np.abs(n_).argmax(1); flach("sphinx",v,t,.9); flach("sockel",*ver(quader((.95,.28,2.25),.04,(0,-.28,-.12)),quader((1.05,.08,2.36),.03,(0,-.56,-.12))),1.,.62)
N=[dreh([(.02,1.30),(.55,1.34),(.80,1.52),(.92,1.70),(1.0,1.72),(.98,1.60),(.80,1.36),(.50,1.16),(.12,1.12),(.10,1.0),(.02,1.0)],28)]
for i in range(3): R=ry(120*i); N.append(lage(schlauch([(.10,1.06,0),(.36,.86,0),(.42,.42,0),(.62,.03,0),(.74,.02,0)],[.06,.06,.05,.05,.03],7),R))
glatt("feuerschale",*ver(*N),1.)
g=np.random.default_rng(7); wx=[(g.normal(size=2)*.022,g.uniform(0,6.28),g.uniform(.5,1)) for _ in range(9)]
def hoehe(x,z):
    r=np.hypot(x,z+30); d=np.clip((r-110)/170,0,1); h=0
    for (a,b),p,k in wx: h=h+k*np.sin(a*x+b*z+p+.6*np.sin(b*x*.7+p))
    kamm=(1-np.abs(np.sin(.016*x+.010*z+.9*np.sin(.011*z))))**2; return d**1.4*(4.0*h+24*kamm+4)+.35*np.sin(.09*x+.05*z)*np.sin(.07*z)*np.clip((r-30)/40,0,1)
def boden(U,W): a=U*2*np.pi; r=760*W**1.7+.01; x,z=r*np.sin(a),-30+r*np.cos(a); return np.stack([x,hoehe(x,z)-.4*(np.hypot(x,z+30)<1),z],-1)
v,t,uv=gitter(boden,120,64); v,t=richt(v,putz(v,t),1); dazu("sand",v,t,v[:,[0,2]]/34,0)
def weg(U,W): x=(U*2-1)*21; z=44-160*W; r=np.sin(z*.31)*1.3+np.sin(z*.13+1)*1.8; k=np.clip((np.abs(x)-15-r*.8)/4,0,1); return np.stack([x,.16-.9*k**2,z],-1)
v,t,uv=gitter(weg,26,100); v,t=richt(v,t,1); dazu("weg",v,t,v[:,[0,2]]/14,0)

# ---------- Sarkophag, Vorderseite +Z, Höhe 2.3 ----------
def sarg(p):
    q=spiegel(p); y=p[...,1]; b=np.interp(y,[-1.15,-.9,-.3,.25,.55,.72,.95,1.15],[.30,.34,.40,.50,.46,.27,.27,.16]); d=np.interp(y,[-1.15,-.95,-.2,.3,.6,.9,1.15],[.22,.21,.25,.30,.25,.27,.16]); k=(np.sqrt((q[...,0]/b)**2+(p[...,2]/d)**2+1e-9)-1)*np.minimum(b,d); k=np.maximum(k,np.abs(y)-1.13); k=sm(k,ell(q,(0,.86,.10),(.19,.24,.22)),.05); k=sm(k,sm(ell(q,(0,.88,.0),(.33,.30,.24)),kasten(q,(.27,.55,.12),(.09,.24,.09),.05),.08),.03); k=sm(k,kasten(q,(0,-1.05,.12),(.28,.09,.30),.06),.06); k=sm(k,kegel(q,(.40,.18,.22),(.02,.32,.33),.085,.075),.04)
    return sm(k,ell(q,(0,.80,.33),(.035,.05,.05)),.03)
v,t=netz(sarg,(-.7,-1.3,-.5),(.7,1.3,.6),.036,9000); vorn=v[:,2]>-.05; dazu("sarkophag",v,t,np.stack([np.where(vorn,v[:,0]/1.12+.5,.5+.03*v[:,0]),np.clip(.5-v[:,1]/2.36,0,1)],-1))
N=[schlauch([(-.10,.30,.40),(.22,.72,.36),(.30,.80,.36),(.36,.72,.36)],.022,7),schlauch([(.10,.30,.41),(-.24,.72,.37)],.022,7)]+[schlauch([(-.24,.72,.37),(-.34-.05*i,.50-.02*i,.40)],.014,6) for i in range(3)]+[lage(kranz(.44,.475,.03,.01,40),rx(90),(0,y,0),(b,1,b*.62)) for y,b in((-.35,.93),(-.75,.84))]; glatt("sarggold",*ver(*N),.5)

# ---------- Kopftuch des Pharaos und Zepter (Länge 6, Griff bei y=0, Spitze +Y) ----------
def nemes(p):
    q=spiegel(p); y=p[...,1]; a=ell(q,(0,.18,.06),(.80,.62,.80)); a=np.maximum(a,-ell(q,(0,-.12,-.10),(.70,.66,.72))); fl=kasten(q,(.78,-.34,.10),(.15,.52,.36),.10); fl=np.maximum(fl,(q[...,0]-.94-.22*np.clip(-y,0,1)*0)-.0); a=sm(a,fl,.14); a=np.maximum(a,-kasten(q,(0,-.42,-.62),(.56,.62,.42),.05)); a=np.maximum(a,-kasten(q,(0,-.5,0),(.63,.62,.63),.03)); l=kasten(q,(.60,-1.02,-.52),(.19,.40,.055),.05); a=sm(a,l,.10); return sm(a,ell(q,(0,-.55,.62),(.40,.62,.16)),.12)
v,t=netz(nemes,(-1.2,-1.6,-1.),(1.2,1.,1.),.055,9000); dazu("nemes",v,t,np.stack([v[:,0]*.4+v[:,2]*.2,(-v[:,1]+.50*np.abs(v[:,0]))/.52],-1))
N=[lage(quader((.655,.085,.04),.03),None,(0,.36,-.66)),schlauch([(0,.36,-.70),(0,.50,-.80),(0,.66,-.76),(0,.76,-.84),(0,.90,-.92),(0,.92,-1.02)],[.05,.06,.07,.10,.065,.03],8),lage(dreh([(.001,-.02),(.11,-.02),(.13,0),(.11,.02),(.001,.02)],20),rx(90),(0,1.06,-.88))]+[lage(quader((.045,.09,.64),.02),None,(s*.645,.36,-.02)) for s in(-1,1)]; glatt("stirnreif",*ver(*N),.8)
N=[dreh([(.02,-3.05),(.13,-3.0),(.09,-2.8),(.065,-2.7),(.065,1.95),(.10,2.0),(.10,2.08),(.065,2.12),(.065,2.2)],14)]+[dreh([(.065,y),(.105,y+.04),(.105,y+.10),(.065,y+.14)],14) for y in(-1.6,-.6,.5,1.4)]
N+=[lage(kranz(.20,.32,.07,.03,36),None,(0,3.02,0),(.85,1.25,1)),stab((-.50,2.52,0),(.50,2.52,0),.09,.07,.03),stab((0,2.1,0),(0,2.62,0),.09,.07,.03)]
for s in(-1,1):
    for i in range(6): a=62-15*i; L_=1.15-.10*i; c=np.array([s*(.20+.02*i),2.42-.05*i,0]); d=np.array([s*math.sin(math.radians(a+18)),math.cos(math.radians(a+18)),0]); N.append(lage(quader((.075,L_/2,.022),.02,tap=.55),rz(-s*(a+18)),c+d*L_/2))
glatt("zepter",*ver(*N),1.); v,t=huelle_(np.array([(math.sin(a)*r,y,math.cos(a)*r*.7) for r,y in((.02,.26),(.15,.06),(.15,-.06),(.02,-.26)) for a in np.arange(8)/8*2*np.pi])); einfarbig("zepterstein",v+[0,3.02,0],t)
N=[dreh([(.070,y),(.082,y+.02),(.082,y+.30),(.070,y+.32)],12) for y in(-2.3,-1.2,-.1,.95,1.62)]; einfarbig("zepterband",*ver(*N))
v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=2

# ---------- Texturen ----------
y,x=(np.mgrid[0:64,0:64]+.5)/64; f=rausch2(64,64,11,9,9,4)
tex("gold",rampen(np.clip(.50+.13*f+.10*np.sin(x*6.28*2+f*.6),0,1),[(0,'5c3408'),(.35,'b87418'),(.6,'f0b840'),(.85,'ffe48c'),(1,'fff8dc')]))
tex("spitze",rampen(np.clip(.50+.13*f+.10*np.sin(x*6.28*2+f*.6),0,1),[(0,'5c3408'),(.35,'b87418'),(.6,'f0b840'),(.85,'ffe48c'),(1,'fff8dc')]))
tex("elfenbein",rampen(np.clip(.7+.12*f,0,1),[(0,'a08868'),(.6,'f0e4cc'),(1,'fffcf0')])); s=np.abs((y*2)%1-.5); tex("streifen",mische(rampen(np.clip(.55+.1*f,0,1),[(0,'c07c18'),(.6,'f8c450'),(1,'fff0b0')]),rampen(np.clip(.45+.12*f,0,1),[(0,'081c5c'),(.6,'1c4cb4'),(1,'4c90f0')]),np.clip((s-.26)*30,0,1)))
s=.5+.5*np.sin(x*2*np.pi*4); b=rampen(np.clip(.25+.6*s+.05*f,0,1),[(0,'8c7c64'),(.5,'e4d8c0'),(1,'fffaf0')]); b=mische(b,C('f0b440'),((y%.5)<.07)*1.); tex('falten',mische(b,C('1c4cb4'),(((y%.5)>.09)&((y%.5)<.15))*1.)); sk=rampen(np.clip(.45+.25*(1-y)+.12*f,0,1),[(0,'06343c'),(.4,'0c8c8c'),(.7,'38d8c0'),(1,'e0fff0')]); tex("skarab",mische(sk,C('f8c040'),np.clip((.03-np.abs(x-.5))*60,0,1)))
n=256; y,x=(np.mgrid[0:n,0:n]+.5)/n; f=rausch2(n,n,21,22,22,6); f2=rausch2(n,n,22,3,3,3)
b=rampen(np.clip(.42+.13*f+.04*f2,0,1),[(0,'0c1024'),(.35,'1c2648'),(.65,'34487c'),(1,'7c98d0')]); ad=np.clip(1-np.abs(rausch2(n,n,23,30,34,5))*26,0,1); b=mische(b,C('f0b448'),ad*.75); tex("obsidian",b)
b=rampen(np.clip(.5+.08*f+.05*f2+.16*np.sin((y*13+.55*np.sin(x*6.28)+.25*np.sin(x*12.56+1))*2*np.pi),0,1),[(0,'9c6c3c'),(.4,'d8a464'),(.7,'f4cc8c'),(1,'fff0c4')]); tex("sand_t",b)
def steine(n,nx,ny,seed,st,fu,breit=.05,ver_=.5):
    y,x=(np.mgrid[0:n,0:n]+.5)/n; r=np.random.default_rng(seed); j=np.floor(y*ny).astype(int); u=x*nx+(j%2)*ver_; i=np.floor(u).astype(int)%nx; h=r.uniform(-.14,.14,(ny,nx))[j,i]; a=np.minimum(np.minimum(u%1,1-u%1)/nx*ny,np.minimum(y*ny%1,1-y*ny%1)); b=rampen(np.clip(.5+h+.12*rausch2(n,n,seed+1,14,14,5)+.05*rausch2(n,n,seed+2,2,2,2),0,1),st); return mische(b,C(fu),np.clip((breit-a)/breit*1.6,0,1)*.85)
KALK=[(0,'8c6438'),(.35,'c09458'),(.65,'e8c488'),(1,'fff0c8')]; tex("block",steine(256,4,6,31,KALK,'5c3c20')); tex("platten",steine(256,3,3,41,[(0,'7c6048'),(.35,'b09070'),(.65,'d8bc94'),(1,'f8e4c0')],'584030',.035,.33)); tex("fels",rampen(np.clip(.5+.16*f+.06*f2+.10*np.sin(y*40+f*2),0,1),KALK))
# Hieroglyphen
def zeichen(d,k,cx,cy,g,f):
    P=lambda L:[(cx+a*g,cy+b*g) for a,b in L]; w=max(int(g*.16),2); li=lambda L,w_=w:d.line(P(L),fill=f,width=w_,joint="curve"); el=lambda a,b,r,s,voll=True:d.ellipse([cx+(a-r)*g,cy+(b-s)*g,cx+(a+r)*g,cy+(b+s)*g],fill=f if voll else None,outline=f,width=w)
    k%=14
    if k==0: el(0,-.45,.28,.38,False); li([(0,-.05),(0,.9)]); li([(-.5,.05),(.5,.05)])                                      # Ankh
    elif k==1: li([(-.8,0),(-.3,-.35),(.3,-.35),(.8,0),(.3,.25),(-.3,.25),(-.8,0)]); el(0,-.05,.2,.24); li([(-.1,.25),(-.2,.75)]); li([(.2,.25),(.5,.65),(.75,.5)])      # Auge
    elif k==2: [li([(-.8+.32*i,q+(.14 if i%2 else -.14)) for i in range(6)]) for q in(-.35,.05,.45)]                          # Wasser
    elif k==3: d.polygon(P([(-.75,.1),(-.35,-.35),(-.2,-.8),(.1,-.75),(.3,-.55),(.1,-.4),(.3,.0),(.75,.55),(.1,.35),(-.3,.3)]),fill=f); li([(0,.3),(0,.85),(.25,.85)])       # Vogel
    elif k==4: el(0,0,.5,.5,False); el(0,0,.16,.16)                                                                           # Sonne
    elif k==5: d.polygon(P([(-.1,.85),(.05,.85),(.12,.2),(.40,-.4),(.10,-.9),(-.28,-.5),(-.2,.2)]),fill=f)                    # Feder
    elif k==6: li([(-.8,.4),(-.4,.1),(0,.4),(.4,.1),(.7,-.2),(.6,-.55),(.35,-.5)])                                           # Schlange
    elif k==7: li([(-.7,-.6),(.7,-.6),(.7,.6),(-.7,.6),(-.7,.1),(.2,.1)])                                                    # Haus
    elif k==8: li([(-.25,.85),(-.25,-.5)]); li([(.25,.85),(.25,-.5)]); d.polygon(P([(-.5,-.5),(-.25,-.95),(0,-.5)]),fill=f); d.polygon(P([(0,-.5),(.25,-.95),(.5,-.5)]),fill=f)   # Schilf
    elif k==9: d.pieslice([cx-.7*g,cy-.5*g,cx+.7*g,cy+.7*g],180,360,fill=f)                                                  # Brot
    elif k==10: li([(0,.9),(0,-.6),(.45,-.75),(.3,-.45)]); li([(-.25,.9),(.25,.9)])                                          # Zepter
    elif k==11: el(0,-.1,.38,.5); li([(-.7,-.3),(-.4,.0),(-.7,.45)]); li([(.7,-.3),(.4,.0),(.7,.45)]); el(0,-.72,.2,.15)      # Käfer
    elif k==12: [li([(-.7,q),(.7,q)]) for q in(-.45,0,.45)]
    else: li([(-.6,.7),(-.6,-.2),(0,-.8),(.6,-.2),(.6,.7)]); li([(-.6,.7),(.6,.7)])
def schriftwand(b_,h_,sp,ze,seed,st,farben,rand_=True):
    k=3; im=Image.new("RGB",(b_*k,h_*k)); d=ImageDraw.Draw(im); r=np.random.default_rng(seed); g=np.clip(.55+.10*rausch2(h_,b_,seed+1,18,18,5)+.05*rausch2(h_,b_,seed+2,2,2,2),0,1); grund=rampen(g,st); m=Image.new("L",(b_*k,h_*k),0); dm=ImageDraw.Draw(m); farb=np.zeros((h_,b_,3)); L=[Image.new("L",(b_*k,h_*k),0) for _ in farben]; D_=[ImageDraw.Draw(l) for l in L]
    sb,zh=b_*k/sp,h_*k/ze
    for i in range(sp):
        dm.line([(i*sb,0),(i*sb,h_*k)],fill=255,width=k*2)
        for j in range(ze): c=int(r.integers(len(farben))); zeichen(D_[c],int(r.integers(14)),(i+.5)*sb,(j+.5)*zh,min(sb,zh)*.38,255)
    klein=lambda q:np.array(q.resize((b_,h_),Image.LANCZOS))/255.; b=mische(grund,grund*.45,klein(m)*.8)
    for l,fa in zip(L,farben): a=klein(l); s=np.roll(np.roll(a,1,0),1,1); b=mische(b,b*.35,np.clip(s-a,0,1)); b=mische(b,C(fa),a*.92)
    return b
tex("glyphen",schriftwand(256,256,5,7,51,KALK,('1c4cb4','b83c24','14887c','7c4c1c'))); LAPIS=[(0,'061440'),(.5,'123484'),(1,'3468d0')]; b=schriftwand(256,256,6,3,61,LAPIS,('f8c040','ffe490','38d8c0')); yy=np.mgrid[0:256,0:256][0]/256.; b=mische(b,C('f0b440'),((yy%.3333)<.045)*1.); tex("lapis",b)
tex("obelisk_t",schriftwand(128,256,2,5,71,[(0,'5c2c24'),(.35,'8c4c3c'),(.7,'c07c60'),(1,'f0b898')],('f8c850','fff0b0')))
n=128; y,x=(np.mgrid[0:n,0:n]+.5)/n; fk=[('f0b440',.0),('1c4cb4',.12),('38d8c0',.30),('f0b440',.44),('c83c24',.56),('1c4cb4',.70),('f0b440',.84),('fff0b0',.94)]; b=np.zeros((n,n,3))
for c,a in fk: b=np.where((y>=a)[...,None],C(c),b)
pe=np.hypot(((x*4)%1-.5)*1.0,((y*8)%1-.5)); b=b*(.62+.55*np.clip(1-pe*1.8,0,1))[...,None]; b=mische(b,C('5c3408'),np.clip((.07-np.minimum((y*8)%1,1-(y*8)%1))*20,0,1)*.7); tex("kragen_t",b)
yy,xx=(np.mgrid[0:256,0:64]+.5)/[[[256]],[[64]]]; s=np.abs(xx-.5)*2; stre=.5+.5*np.sin((yy*46+s*9)*2*np.pi); b=rampen(np.clip(.62+.22*stre*s+.25*(1-yy)-.18*s,0,1),[(0,'2c9ca8'),(.4,'7ce4e0'),(.75,'e8fff8'),(1,'ffffff')]); b=mische(b,C('f8c850'),np.clip((.10-yy)*30,0,1)*0+np.clip((yy-.90)*16,0,1)); tex("feder_t",b)
# Sarkophag
def sargbild():
    k=3; B,H=256,512; im=Image.new("RGB",(B*k,H*k),(232,172,56)); d=ImageDraw.Draw(im); P=lambda L:[(a*k,b*k) for a,b in L]; la,go,tu,ro,sw=(20,56,150),(250,200,90),(48,200,180),(184,52,36),(24,14,20)
    for i in range(0,40): y=i*7; d.rectangle([0,y*k,B*k,(y+3)*k],fill=la if y<215 else (232,172,56))
    d.ellipse([(128-42)*k,42*k,(128+42)*k,150*k],fill=(246,196,110),outline=sw,width=2*k); d.rectangle([84*k,46*k,172*k,62*k],fill=go,outline=sw,width=k)
    for s in(-1,1):
        c=128+s*19; d.polygon(P([(c-14,94),(c,86),(c+14,94),(c,101)]),fill=(255,250,240),outline=sw); d.ellipse([(c-5)*k,88*k,(c+5)*k,100*k],fill=sw); d.line(P([(c-15*s,82),(c+15*s,79)]),fill=la,width=4*k); d.line(P([(c+12*s,95),(c+26*s,99)]),fill=la,width=3*k)
    d.polygon(P([(116,124),(128,120),(140,124),(128,132)]),fill=ro,outline=sw); d.line(P([(128,140),(128,176)]),fill=la,width=11*k)
    for i,c in enumerate((go,tu,la,ro,go,tu)): r=108-14*i; d.arc([(128-r)*k,(150-r*.62)*k,(128+r)*k,(150+r*.95)*k],10,170,fill=c,width=11*k)
    d.rectangle([20*k,262*k,236*k,H*k],fill=la)
    for i in range(6): d.rectangle([20*k,(262+42*i)*k,236*k,(268+42*i)*k],fill=go)
    r=np.random.default_rng(5)
    for j in range(6):
        for i in range(5): zeichen(d,int(r.integers(14)),(44+42*i)*k,(287+42*j)*k,13*k,(250,214,120) if (i+j)%2 else (90,230,210))
    for s in(-1,1): d.polygon(P([(128,300),(128+s*104,268),(128+s*92,300),(128+s*74,322),(128+s*50,334),(128,330)]),fill=tu,outline=go); d.line(P([(128,312),(128+s*96,282)]),fill=go,width=2*k)
    d.ellipse([116*k,296*k,140*k,320*k],fill=ro,outline=go,width=2*k); return np.array(im.resize((B,H),Image.LANCZOS)).astype(float)
b=sargbild(); tex("sarg_t",np.clip(b*(1+.07*rausch2(512,256,81,10,10,4))[...,None],0,255))
# Himmel: tiefe Wüstennacht mit Milchstraße, unten warm
hb,hh=1024,512; Y,X=(np.mgrid[0:hh,0:hb]+.5)/[[[hh]],[[hb]]]; ho=1-Y*2; b=rampen(np.clip(ho*1.15,0,1),[(0,'c85c50'),(.05,'94406c'),(.14,'4c2c74'),(.32,'1c1c58'),(.65,'0c1038'),(1,'080a28')]); f=rausch2(hh,hb,91,50,26,6); band=np.exp(-(((ho-.52)-.26*np.sin(X*2*np.pi+1.2))/.16)**2)*np.clip(.55+.32*f,0,1.2); b=mische(b,C('6cb4e4'),band*.42); b=mische(b,C('ffd8f0'),np.clip(band-.62,0,1)*.9); r=np.random.default_rng(9)
s=np.zeros((hh,hb)); ix=r.integers(0,hb,1100); iy=(r.uniform(0,1,1100)**1.2*hh*.44).astype(int); s[iy,ix]=r.uniform(.1,.8,1100)**2; b=mische(b,C('ffffff'),np.clip(s,0,1)); T["himmel_t"]=(b,None)
b=rampen(np.clip(ho*1.15,0,1),[(0,'ffd890'),(.05,'ffb46c'),(.14,'f08c7c'),(.32,'9c78b8'),(.65,'4c6cbc'),(1,'2c4ca4')]); b=mische(b,C('ffe8c0'),np.clip(rausch2(hh,hb,92,70,10,5)*.5-.35,0,1)*np.clip(1-np.abs(ho-.2)*4,0,1)*.8); tex("himmel_m",b); 
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(Y,X); ALT=.03
alpha("schein",np.clip(1-R_,0,1)**2.2); alpha("funkel",np.clip(np.clip(ALT/(np.abs(X)+.02)*(1-np.abs(Y))**3+ALT/(np.abs(Y)+.02)*(1-np.abs(X))**3,0,1)*np.clip(1.05-R_,0,1)*np.clip((.98-R_)*2.5,0,1)+np.clip(1-R_*3,0,1),0,1))
r=np.random.default_rng(8); s=np.zeros((n,n))
for i in range(60): a=r.uniform(-np.pi,np.pi); s+=np.exp(-(np.angle(np.exp(1j*(W_-a)))/r.uniform(.006,.03))**2)*np.clip(1-R_/r.uniform(.6,1),0,1)*r.uniform(.4,1)
alpha("strahlen",s*np.clip(R_*4,0,1)+np.clip(1-R_*3,0,1)); alpha("ring",np.clip(np.exp(-((R_-.88)/.035)**2)+.25*np.exp(-((R_-.66)/.03)**2),0,1)*(R_<.985))
alpha("sonne",np.clip(np.clip((.52-R_)*30,0,1)+np.clip(1-(R_-.5)/.5,0,1)**2.5*.6,0,1)*(R_<.99)); alpha("mond",np.clip((.97-R_)*40,0,1)*np.clip(.78+.10*rausch2(n,n,44,30,30,5),0,1))
Y1,X1=(np.mgrid[0:128,0:64]+.5)/[[[128]],[[64]]]; u=np.abs(X1*2-1); alpha("aura",(np.clip(1-u,0,1)**2.6*.8+np.exp(-(u/.10)**2)*.7)*np.clip(np.minimum(Y1,1-Y1)*9,0,1)); f=rausch2(128,64,47,3,30,4); alpha("strahl",np.clip((np.clip(1-u,0,1)**1.4)*(.75+.22*f)+np.exp(-(u/.25)**2)*.7,0,1)*np.clip(np.minimum(Y1,1-Y1)*14,0,1))
f=rausch2(n,n,33,30,26,6); alpha("dunst",np.clip((.55+.28*f)*np.clip(1.05-R_*1.05,0,1)**.8,0,1)*np.clip((1-R_)*5,0,1)); f=rausch2(n,n,36,7,46,4); alpha("sandfall",np.clip((.5+.35*f)*np.clip(1-np.abs(X)*1.05,0,1)**.7,0,1)*np.clip((1-np.abs(Y))*3,0,1))
f=rausch2(n,n,38,16,30,4); q=np.hypot(X/(.46*(1-.75*np.clip(-Y,0,1)**1.2)+.02),np.where(Y>.2,(Y-.2)/.62,(Y-.2)/1.10))+.13*f*np.clip(.6-Y,0,1.4); alpha("flamme",np.clip((1-q)*3.2,0,1)*np.clip((1-R_)*6,0,1)); alpha("glut",np.clip((.62-q)*3.2,0,1)*np.clip((1-R_)*6,0,1))
def bild(b,h,fk,glanz=0,k=3):
    im=Image.new("L",(b*k,h*k),0); fk(ImageDraw.Draw(im),k); a=np.array(im.resize((b,h),Image.LANCZOS))/255.; return np.clip(np.maximum(a,G(a,glanz)*1.5 if glanz else a),0,1)
def horus(d,k):                                                                             # Auge des Horus
    n=512*k; P=lambda L:[(n/2+a*n/2,n*.40+b*n/2) for a,b in L]; t=np.linspace(0,1,40)
    ob=[(-.86+1.62*u,-.34*math.sin(u*math.pi)**.8+.05*u) for u in t]; un=[(-.86+1.62*u,.24*math.sin(u*math.pi)**.9+.05*u) for u in t]; W=int(.062*n/2)
    d.line(P(ob),fill=255,width=int(W*1.5),joint="curve"); d.line(P(un),fill=255,width=W,joint="curve"); d.line(P([(.72,.04),(.98,.09)]),fill=255,width=W); d.line(P([(-.90+1.80*u,-.26-.32*math.sin(u*math.pi*.92+.12)) for u in t]),fill=255,width=int(W*1.7),joint="curve")
    c=(n/2-.05*n/2,n*.40-.03*n/2); r=.225*n/2; d.ellipse([c[0]-r,c[1]-r,c[0]+r,c[1]+r],fill=255); r*=.62; d.ellipse([c[0]-r,c[1]-r,c[0]+r,c[1]+r],fill=0); r*=.55; d.ellipse([c[0]-r,c[1]-r,c[0]+r,c[1]+r],fill=255)
    d.polygon(P([(-.18,.22),(-.02,.24),(-.10,.86),(-.22,.62)]),fill=255); sp=[(.12+.62*u+0*u,.24+.62*u) for u in np.linspace(0,1,14)]; w=np.linspace(0,4.6*math.pi/1.35,50); s=[(.62-.02+ .19*(1-u/14)*math.cos(1.0-u),.80-.02+ .19*(1-u/14)*math.sin(1.0-u)-.05) for u in w]; d.line(P([(.10,.23),(.30,.55),(.52,.86)]+s[2:]),fill=255,width=W,joint="curve")
alpha("horus",bild(512,512,horus,3,2))
def siegel(d,k):
    n=512*k; c=n/2
    for r,w in((.985,.012),(.80,.010),(.77,.005),(.50,.010),(.30,.008)): d.ellipse([c-r*c,c-r*c,c+r*c,c+r*c],outline=255,width=int(w*c))
    g=np.random.default_rng(13)
    for i in range(28): a=i/28*2*np.pi; zeichen(d,int(g.integers(14)),c+.892*c*math.cos(a),c+.892*c*math.sin(a),.062*c,255)
    for i in range(16): a=i/16*2*np.pi; e=.75 if i%2 else .66; d.polygon([(c+.52*c*math.cos(a-.09),c+.52*c*math.sin(a-.09)),(c+e*c*math.cos(a),c+e*c*math.sin(a)),(c+.52*c*math.cos(a+.09),c+.52*c*math.sin(a+.09))],fill=255)
    for i in range(3): a=i/3*2*np.pi-np.pi/2; b=(i+1)/3*2*np.pi-np.pi/2; d.line([(c+.49*c*math.cos(a),c+.49*c*math.sin(a)),(c+.49*c*math.cos(b),c+.49*c*math.sin(b))],fill=255,width=int(.012*c))
    zeichen(d,1,c,c,.24*c,255)
alpha("siegel",bild(512,512,siegel,2,2)*(np.hypot(*(np.mgrid[0:512,0:512]/256.-1))<.99))
for i in range(6): alpha("rune%d"%i,bild(96,96,lambda d,k,i=i:zeichen(d,(0,1,3,4,6,11)[i],48*k,48*k,38*k,255),2))
yy,xx=(np.mgrid[0:64,0:128]+.5)/[[[64]],[[128]]]; q=np.hypot((xx-.5)/.48,(yy-.5)/.42); ad=np.clip(1-np.abs(((np.arctan2(yy-.5,xx-.02)*9)%1)-.5)*5,0,1); alpha("kaeferfluegel",np.clip((1-q)*6,0,1)*(.45+.55*ad)*.9)
if __name__=="__main__":
    for k in("a_kopf","a_kiefer","a_rumpf"): AO[k]=schatten(*M[k][:2])**.7
    schreiben(("a_kopf","a_kiefer","a_rumpf")+tuple(k for k in M if k in("sand","weg","pyramide1","pyramide2","pyramide3","pyramide4","tor","feder","himmel","obelisk","abakus")))
    if len(sys.argv)>1:
        B_=[]
        for k,(rgb_,al) in T.items():
            h,w=rgb_.shape[:2]; a=np.ones((h,w)) if al is None else al; im=Image.fromarray(np.clip(rgb_*a[...,None],0,255).astype('uint8')); im.thumbnail((180,240)); q=Image.new("RGB",(186,262),(40,40,48)); q.paste(im,(3,16)); ImageDraw.Draw(q).text((3,2),k,fill=(255,255,255)); B_.append(q)
        S=Image.new("RGB",(186*11,262*((len(B_)+10)//11))); [S.paste(b,(i%11*186,i//11*262)) for i,b in enumerate(B_)]; S.save(sys.argv[1])
