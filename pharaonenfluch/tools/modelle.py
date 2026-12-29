"""Erzeugt alle Modelle und Texturen von „Pharaonenfluch“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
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
def flach(name,v,t,k=16.,ky=None):                                                         # harte Kanten, Textur von der Seite aufgelegt
    ky=ky or k; p=v[t].reshape(-1,3); n=np.cross(p[1::3]-p[0::3],p[2::3]-p[0::3]); a=np.abs(n*[1,.8,1]).argmax(1).repeat(3); uv=np.where((a==0)[:,None],p[:,[2,1]],np.where((a==1)[:,None],p[:,[0,2]],p[:,[0,1]]))/[k,ky]*[1,-1]; dazu(name,p,np.arange(len(p)).reshape(-1,3),uv,1)
wuerfel=lambda c,h,b=.05,R=None: quader(h,b,c,R)
tri=lambda name,v,t,k: kiste(name,v,t,4*2*np.pi/18/k) if False else dazu_tri(name,v,t,k)
def dazu_tri(name,v,t,k):                                                                   # Textur von drei Seiten
    n=np.abs(normalen(v,t)[t].mean(1)); ax=n.argmax(1); vs,ts,uv,o=[],[],[],0
    for a in range(3):
        q=t[ax==a]
        if len(q): ix,inv=np.unique(q,return_inverse=True); p=v[ix]; vs.append(p); ts.append(inv.reshape(-1,3)+o); o+=len(ix); uv.append(p[:,[(2,1),(0,2),(0,1)][a]]/k*[1,-1])
    dazu(name,np.concatenate(vs),np.concatenate(ts),np.concatenate(uv))


KG=lambda p,a,b,ra,rb: kegel(p,a,b,ra,rb)
# ---------- Dünenmeer: Mitte der Bühne bei x=0, z=-62 (Grube), rundherum Dünen ----------
def duene(x,z):                                                                              # Höhe der Wüste in Weltkoordinaten der Szene (Ursprung = Grube)
    r=np.hypot(x,z); f=rausch(np.stack([x/90,z/90,0*x],-1),3,1.); s=(x*.8+z*.35)/46+1.3*f; s=s-np.floor(s); kamm=np.where(s<.72,(s/.72)**1.5,((1-s)/.28)**1.1); g=rausch(np.stack([x/170,z/170,0*x+3],-1),5,1.)
    h=(kamm*15*(1+.4*g)+14*np.clip(g,-.4,2))*np.clip((r-105)/130,0,1)**1.2; weg=np.exp(-(x/46)**2)*np.clip((z+20)/40,0,1); pyr=np.exp(-(np.maximum(np.maximum(np.abs(x),np.abs(z+358))-150,0)/40)**2); return h*(1-weg)*(1-.92*pyr)
def feld(U,W): a=U*2*np.pi; r=27+(620-27)*W**1.75; x,z=r*np.sin(a),r*np.cos(a); return np.stack([x,duene(x,z),z],-1)
v,t,uv=gitter(feld,170,56); v,t=richt(v,putz(v,t),1); dazu("duenen",v,t,v[:,[0,2]]/46)
def scheibe(U,W): a=U*2*np.pi; return np.stack([W*27.3*np.sin(a),0*a,W*27.3*np.cos(a)],-1)
v,t,uv=gitter(scheibe,60,6); v,t=richt(v,putz(v,t),1); v[:,1]+=.02*(v[:,0]>27); dazu("deckel",v,t,v[:,[0,2]]/46)
def trichter(U,W): a=U*2*np.pi; r=27.4*W; w=a+2.4*(1-W); h=-20*(1-W**1.5)+.9*np.sin(a*5+W*16)*W*(1-W)*2; return np.stack([r*np.sin(a),h,r*np.cos(a)],-1)
v,t,uv=gitter(trichter,72,26); v,t=richt(v,putz(v,t),1); dazu("trichter",v,t,np.stack([uv[:,0]*6+uv[:,1]*2.2,uv[:,1]*1.3],-1))

# ---------- Stufenpyramide mit Prozessionstreppe (Neigung 45 Grad), goldene Spitze ----------
N=[]; r=np.random.default_rng(4); S_=24; H_=138; B0=150.
for i in range(S_):
    h=H_/S_; y=h*(i+.5); b=B0-y+h*.62; N.append(quader((b,h/2,b),.5,(0,y,0)))
    for _ in range(3):
        if i<S_-2: s=r.choice([-1,1]); q=r.uniform(-.8,.8)*b; w=r.uniform(1.6,3.2); N.append(quader((w,w*.6,w*.8),.3,(q,y+h/2+w*.55,s*(b-h*.3)) if r.uniform()<.5 else (s*(b-h*.3),y+h/2+w*.55,q)))
flach("pyramide",*ver(*N),40)
N=[]
for i in range(46): y=H_*(i+.5)/46; N.append(quader((13,H_/92+.02,2.6),.12,(0,y+.9,B0-y+.2)))
flach("treppe",*ver(*N),26)
N=[lage(quader((1.5,1.5,H_*.7071+1),.3),rx(45),(s*14.6,H_/2+1.6,B0-H_/2+1.2)) for s in(-1,1)]
v,t=huelle_(np.array([(x*12.4,H_-.2,z*12.4) for x in(-1,1) for z in(-1,1)]+[(0,H_+12.4,0)])); N.append((v,t)); N.append(quader((13.4,.9,13.4),.3,(0,H_+.2,0))); N+=[quader((2.0,5,2.0),.4,(s*17.5,4,B0+2)) for s in(-1,1)]+[lage(huelle_(np.array([(x*2.0,9,B0+2+z*2.0) for x in(-1,1) for z in(-1,1)]+[(0,12.5,B0+2)])),None,(s*17.5,0,0)) for s in(-1,1)]
flach("pyr_gold",*ver(*N),22)

# ---------- Sphinx, Blick nach +Z, Länge 60, Pfoten vorne ----------
def sphinx_(p):
    q=spiegel(p); x,y,z=q[...,0],q[...,1],q[...,2]; k=ell(q,(0,10,-12),(11,10,21)); k=sm(k,ell(q,(8.5,8,-24),(6.5,8.5,9)),3); k=sm(k,ell(q,(0,14,7),(10,13,10)),4); k=np.minimum(k,kasten(q,(7.4,2.9,20),(3.1,2.8,14),1.6)); k=np.minimum(k,ell(q,(7.4,3.2,33),(3.6,3.4,3.6)))
    k=sm(k,KG(q,(0,20,7),(0,27,8),7,6),2); g=ell(q,(0,32.5,9.5),(6.6,8.2,7.2)); g=sm(g,ell(q,(0,27.6,13.2),(3.4,2.6,3.6)),1.2)                                      # Kopf
    tuch=np.maximum(ell(q,(0,33.5,6.5),(9.6,10.4,8.2)),-(y-26)+0*y); tuch=np.minimum(tuch,np.maximum(kasten(q,(8.6,28,6.5),(3.4,8.5,3.0),1.4),x-12.2)); lapp=KG(q,(8.4,24,8.5),(6.4,13.5,12.5),2.6,2.2); rille=.35*np.abs(np.sin(y*1.9)); k=np.minimum(k,np.minimum(tuch,lapp)+rille)
    k=np.minimum(k,np.maximum(g,z-17.2)); k=np.maximum(k,-ell(q,(2.8,34.0,17.0),(2.3,1.5,2.6))); k=sm(k,KG(q,(.9,35.9,16.6),(5.0,36.3,14.4),.75,.5),.25); k=np.minimum(k,ell(q,(2.8,34.0,15.0),(1.7,1.0,1.1))); k=sm(k,ell(q,(0,28.9,16.2),(2.1,.75,1.1)),.3); k=np.maximum(k,-kasten(q,(0,28.9,17.3),(1.7,.10,.8),.05)); return k+.10*rausch(p/2.4,4,1.)
v,t=netz(sphinx_,(-17,-1,-36),(17,46,38),1.0,19400); dazu_tri("sphinx",v,t,30)
v,t=netz(lambda p: np.maximum(sm(ell(p,(0,31.0,16.9),(1.5,1.3,1.7)),KG(p,(0,34.4,16.0),(0,31.4,17.6),.65,1.0),.5),14.6-p[...,2]),(-2.4,29,14),(2.4,36,20),.22,2500); dazu_tri("sphinxnase",v,t,30)
N=[lage(kranz(9.2,10.2,1.0,.2,40),rx(90),(0,37.2,6.6)),schlauch([(0,37,16.4),(0,39,17.6),(0,41.2,16.6),(0,42.6,17.8)],[.9,1.2,1.3,.3],8),lage(dreh([(.01,-.3),(1.7,0),(1.4,1.6),(.01,2.2)],12),rx(80),(0,41.0,16.4))]+[lage(dreh([(.01,0),(r0,0),(r1,1.1),(.01,1.1)],14),rx(-6),(0,26.2-1.15*(i+1),16.6+.12*i),(1,1,.8)) for i,(r0,r1) in enumerate([(1.35,1.15),(1.5,1.3),(1.65,1.45),(1.8,1.6),(1.95,1.75),(2.05,1.9)])]; v,t=ver(*N); v[:,2]=np.where(np.abs(v[:,1]-37.2)<1.2,(v[:,2]-6.6)*.92+6.6,v[:,2]); glatt("sphinxgold",v,t,9)

einfarbig("sphinxauge",*ver(*[lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,12,8)),None,(s*2.75,33.9,15.75),(.75,.8,.6)) for s in(-1,1)],lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,16,8)),None,(0,28.85,16.95),(2.0,.26,.55)))); einfarbig("sphinxweiss",*ver(*[lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,14,10)),None,(s*2.8,34.0,15.1),(1.75,1.05,1.0)) for s in(-1,1)]))

# ---------- Obelisk, Palme, Säulen ----------
N=[quader((5.4,1.6,5.4),.4,(0,1.6,0)),quader((4.4,1.2,4.4),.3,(0,4.2,0))]; v,t=ver(*N); a=np.array([(x*3.0,5.2,z*3.0) for x in(-1,1) for z in(-1,1)]+[(x*2.1,44,z*2.1) for x in(-1,1) for z in(-1,1)]); v,t=ver((v,t),huelle_(a)); p=v[t].reshape(-1,3); n_=np.cross(p[1::3]-p[0::3],p[2::3]-p[0::3]).repeat(3,0); hx=np.abs(n_[:,0])>np.abs(n_[:,2]); u=np.where(hx,p[:,2],p[:,0])/6.2+.5; dazu("obelisk",p,np.arange(len(p)).reshape(-1,3),np.stack([np.clip(u,0,1),-p[:,1]/12.4],-1),1)
flach("obeliskspitze",*ver(huelle_(np.array([(x*2.3,44,z*2.3) for x in(-1,1) for z in(-1,1)]+[(0,50,0)])),quader((2.5,.4,2.5),.1,(0,44,0))),9)
P_=np.stack([3.4*np.linspace(0,1,14)**2,np.linspace(0,22,14),.8*np.sin(np.linspace(0,3,14))],-1); glatt("palmstamm",*schlauch(P_,1.05*(1-.35*np.linspace(0,1,14))*np.where(np.arange(14)%2==0,1.12,.92),9),5)
N=[]; r=np.random.default_rng(6)
for i in range(11):
    a=i*2*np.pi/11+r.uniform(-.2,.2); l=r.uniform(8.5,11.5); hoch=r.uniform(.1,.75); u=np.linspace(0,1,13); m=np.stack([l*u,hoch*9*u*(1-u)*1.4-4.6*u**2.2+0*u,0*u],-1); b_=1.75*np.sin(np.pi*np.clip(u*.92+.06,0,1))**.7*np.where(np.arange(13)%2==0,1.15,.72)
    for s in(-1,1): v=np.concatenate([m,m+np.stack([.0*u,-.42*b_,s*b_],-1)]); j=np.arange(12); t=np.r_[np.c_[j,j+1,j+14],np.c_[j,j+14,j+13]]; v=np.r_[v,v-[0,.10,0]]; t=np.r_[t,t[:,::-1]+26]; N.append(lage((v,t if s>0 else t[:,::-1]),ry(math.degrees(a)),(3.4,21.8,.1)))
v,t=ver(*N); glatt("palmblatt",v,t,4); N=[lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,9,6)),None,(3.4+1.1*math.sin(i*2.1),20.9-.3*(i%2),1.1*math.cos(i*2.1)),(.75,.85,.75)) for i in range(5)]; glatt("datteln",*ver(*N),2)
v,t=dreh([(4.6,0),(4.8,.6),(4.6,1.6),(3.3,2.0),(3.0,3.4),(3.4,7),(3.2,24),(2.9,26),(3.3,26.6),(3.0,27.4),(3.7,29.5),(5.6,33),(5.4,33.8),(3.6,34),(3.6,36.4),(.01,36.4)],36,tiefe=lambda w:1+.05*np.cos(w*9)); dazu("saeule",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/(2*np.pi)*3,-v[:,1]/36.4],-1))
v,t=dreh([(4.6,0),(4.8,.6),(4.6,1.6),(3.3,2.0),(3.0,3.4),(3.4,7),(3.3,14)],36,tiefe=lambda w:1+.05*np.cos(w*9)); v[:,1]+=np.where(v[:,1]>13,1.6*np.sin(np.arctan2(v[:,0],v[:,2])*3+1)+1.2*np.sin(np.arctan2(v[:,0],v[:,2])*7),0); dazu("saeule_kaputt",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/(2*np.pi)*3,-v[:,1]/36.4],-1))

# ---------- Der goldene Riesenskarabäus, Blick nach -Z, in Studs, steht auf y=0 ----------
def k_leib_(p):
    q=spiegel(p); x,y,z=q[...,0],q[...,1],q[...,2]; k=np.maximum(ell(q,(0,7,6),(9.4,5.4,11.6)),y-8.2); k=np.minimum(k,ell(q,(0,6.6,5),(8.8,5.4,10.8))); k=sm(k,ell(q,(0,8.0,-7),(9.0,5.8,5.6)),.7); k=k+.16*np.abs(np.sin(z*1.25))*(z>-1)*(y<8); k=sm(k,ell(q,(0,7.2,-13),(5.4,3.6,3.6)),.6); return k
v,t=netz(k_leib_,(-11,0,-18),(11,15,19),.55,12000); dazu_tri("k_leib",v,t,14)
def decke(s):
    def f(p):
        q=p*np.array([s,1,1.]); x,y,z=q[...,0],q[...,1],q[...,2]; a=ell(q,(0,7,6.6),(10.6,8.2,12.6)); i=ell(q,(0,6.4,6.6),(9.5,7.0,11.4)); return np.maximum(np.maximum(np.maximum(a+.22*np.abs(np.sin(x*1.35))**3*(x>1.4)*1.2,-i),.16-x),np.maximum(-1.0-z,5.0-y))
    return f
for n_,s in(("k_decke_r",1),("k_decke_l",-1)): v,t=netz(decke(s),(-11.5,3.5,-2),(11.5,16.5,20.5),.50,9000); dazu_tri(n_,v,t,12)
def kopf_k(p):
    q=spiegel(p); x,y,z=q[...,0],q[...,1],q[...,2]; w=np.arctan2(x,-(z+13.5)); R=np.hypot(x,z+13.5); zacke=5.6+1.5*np.abs(np.cos(w*3.0))**.7; pl=np.maximum(np.maximum(R-zacke,np.abs(y-6.2-.10*(-(z+13.5)))-(.95-.10*R)),(z+13.0)); return np.maximum(pl,-9e9)
v,t=netz(kopf_k,(-8,2,-22),(8,10,-12),.32,7000); N=[(v,t)]
for s in(-1,1): N+=[schlauch([(s*x,y,z) for x,y,z in((3.6,7.2,-14.6),(6.0,8.6,-17),(7.6,10.6,-18.6))],[.42,.34,.30],8),lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,14,8)),rx(30),(s*8.0,11.4,-19.0),(1.5,1.0,.6))]
N+=[lage(kranz(4.6,5.8,.35,.12,40),rx(90)@np.eye(3),(0,13.6,-7.2))]; dazu_tri("k_kopf",*ver(*N),12)
einfarbig("k_auge",*ver(*[lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,16,10)),None,(s*4.4,8.6,-13.4),(1.5,1.4,1.5)) for s in(-1,1)]))
v,t=dreh([(.01,13.2),(4.5,13.3),(4.1,14.0),(2.2,14.7),(.01,14.9)],36); einfarbig("k_sonne",*lage((v,t),None,(0,0,-7.2)))
N=[]                                                                                          # goldene Säume der Flügeldecken
for s in(-1,1): u=np.linspace(0,1,26); N.append(schlauch(np.stack([s*(.45+0*u),7+8.3*np.sin(np.pi*(.52-.50*u)),6.6-12.7*np.cos(np.pi*(.52-.50*u)*1.0)*-1-0],-1),.32,6))
glatt("k_saum",*ver(*N),6)
def schenkel(l,r0,r1,dorn):                                                                    # Bein von 0 nach +Y mit Dornen
    N=[schlauch([(0,0,0),(0,l*.3,.5),(0,l*.7,.4),(0,l,0)],[r0*.8,r0*1.15,r1*1.05,r1],10)]
    for i in range(dorn): y=l*(.35+.5*i/max(dorn-1,1)); N.append(viele([((0,y,.3),(0,y+1.1,2.3),.42,6)]))
    return ver(*N)
glatt("k_bein1",*schenkel(8,1.25,.85,0),6); v,t=schenkel(9.5,.95,.5,4); N=[(v,t)]+[viele([((s*.3,9.3,0),(s*1.3,10.8,-.8),.34,6)]) for s in(-1,1)]; glatt("k_bein2",*ver(*N),6)
def fluegelhaut(U,W):                                                                         # aufgespannter Flügel nach +X, Fläche etwa in x-z, leicht gewölbt
    x=34*U; tief=(5+15*np.sin(np.pi*np.clip(U*.86+.10,0,1))**.8)*(1+.10*np.abs(np.sin(U*np.pi*7))*(W>.95)); return np.stack([x,3.2*np.sin(U*np.pi*.8)-1.4*W*W,-3.2*np.sin(U*2.4)+tief*W],-1)
v,t,uv=gitter(fluegelhaut,42,10); v2=v-[0,.22,0]; k=len(v)
for n_,s in(("k_fluegel_r",1),("k_fluegel_l",-1)): vv=np.r_[v,v2]*[s,1,1]; tt=np.r_[t,t[:,::-1]+k]; dazu(n_,vv,tt[:,::-1] if s>0 else tt,np.r_[uv,uv],2)

# ---------- Sandkugel und die neue Sonne (Radius 1) ----------
def klumpen(U,W): k=kugel(U,W); return k*(1+.045*rausch(k*5,8,1.)+.035*np.abs(rausch(k*9,9,1.)))[...,None]
v,t,uv=gitter(klumpen,60,34); dazu("ball",v,putz(v,t),uv*[3,2])

# ---------- Sonnenstab: Griffmitte im Ursprung, Scheibe bei y=3.1 ----------
glatt("st_gold",*ver(dreh([(.01,-2.75),(.10,-2.7),(.14,-2.5),(.085,-2.35),(.075,-1.2),(.075,1.9),(.13,2.05),(.16,2.2),(.10,2.3),(.01,2.32)],16),lage(kranz(.58,.74,.07,.025,40),None,(0,3.05,0)),*[lage(kranz(.078,.115,.05,.015,14),rx(90),(0,y,0)) for y in(-2.1,-1.5,-.62,.62,1.3,1.75)],
  *[schlauch([(s*x,y,z) for x,y,z in((.08,1.7,0),(.34,1.9,.05),(.44,2.2,0),(.30,2.42,-.05),(.52,2.62,0),(.86,2.80,0),(.98,3.12,0),(.92,3.42,-.02),(1.06,3.60,-.02)) ],[.05,.075,.085,.08,.085,.09,.12,.10,.02],8) for s in(-1,1)],lage(dreh([(.01,3.80),(.12,3.86),(.07,4.05),(.005,4.30)],10),None,(0,0,0))),.9)
glatt("st_lapis",*ver(*[dreh([(.08,a),(.10,a+.03),(.10,b-.03),(.08,b)],14) for a,b in((-2.0,-1.55),(-.55,.55),(1.35,1.70))]),.8)
einfarbig("st_sonne",*lage(dreh([(.01,-.09),(.44,-.08),(.57,0),(.44,.08),(.01,.09)],32),rx(90),(0,3.05,0)))
N=[]                                                                                          # kleine Flügel unter der Scheibe
for s in(-1,1):
    for i in range(5): a=math.radians(18+15*i); l=1.45-.17*i; d=np.array([s*math.cos(a),math.sin(a)]); o=np.array([s*.16,2.12]); q=np.array([-d[1],d[0]])*.085; e=o+d*l; m_=o+d*l*.7; N.append(huelle_(np.array([(x,y,z) for (x,y) in (o+q*.6,o-q*.6,m_+q*1.4,m_-q*1.4,e) for z in(-.03+.012*i,.012*i)])))
flach("st_fluegel",*ver(*N),.7)

# ---------- Kopftuch und Halskragen des Pharao, Kopfmitte im Ursprung, Gesicht nach -Z ----------
def nemes_(p):
    q=spiegel(p); x,y,z=q[...,0],q[...,1],q[...,2]; k=np.maximum(ell(q,(0,.20,.04),(.80,.72,.80)),-(y-.10)); s=kasten(q-np.stack([.16*np.clip(.1-y,0,1),0*y,0*y],-1),(.76,-.18,.18),(.14,.52,.42),.10); k=sm(k,s,.12); k=np.minimum(k,kasten(q,(.62,-.92,-.52),(.20,.44,.10),.06)); k=sm(k,kasten(q,(.70,-.52,-.28),(.18,.22,.30),.10),.10); k=sm(k,KG(q,(0,-.10,.66),(0,-1.25,.86),.30,.16),.18); k=np.maximum(k,-kasten(q,(0,-.35,-.50),(.62,.72,.62),.05)); return k+.012*np.sin(y*46)
v,t=netz(nemes_,(-1.2,-1.6,-1.),(1.2,1.1,1.2),.042,14000); uv=np.stack([v[:,0]*.5,-v[:,1]*1.55],-1); dazu("nemes",v,t,uv)
N=[lage(kranz(.80,.87,.09,.02,40),rx(90),(0,.18,.04)),schlauch([(0,.14,-.84),(0,.34,-.98),(0,.52,-.88),(0,.66,-1.02),(0,.68,-1.16)],[.06,.10,.10,.09,.02],8),lage(dreh([(.01,-.03),(.17,0),(.13,.16),(.01,.22)],12),rx(80),(0,.50,-.90))]; glatt("nemes_gold",*ver(*N),.8)
v,t=dreh([(.50,-.60),(.56,-.58),(1.12,-.92),(1.18,-1.02),(1.08,-1.04),(.52,-.70)],48); a=np.arctan2(v[:,0],v[:,2]); v[:,2]*=.78; dazu("kragen",v,t,np.stack([a/(2*np.pi)*12,(np.hypot(v[:,0],v[:,2]/.78)-.5)/.7],-1))

# ---------- Sarkophag und Mumie, Blick nach +Z, Füße bei y=0 ----------
def sform(p,g=0.): x,y=np.abs(p[...,0]),p[...,1]; b=np.interp(y,[0,.6,3.5,6.2,7.0,7.8,8.8,9.4,9.8],[1.35,1.55,1.95,2.45,2.2,1.45,1.45,1.1,.4]); return x-b+g
def sa_unten_(p): z=p[...,2]; a=np.maximum(np.maximum(sform(p),np.maximum(-p[...,1],p[...,1]-9.8)),np.abs(z+.75)-.85); i=np.maximum(np.maximum(sform(p,.30),np.maximum(.35-p[...,1],p[...,1]-9.4)),-1.2-z); return np.maximum(a,-i)*.8
v,t=netz(sa_unten_,(-2.8,-.2,-1.9),(2.8,10.2,.4),.12,8000); dazu("sa_unten",v,t,np.stack([v[:,0]/6+.5,1-v[:,1]/10],-1))
def sa_deckel_(p):
    q=spiegel(p); z=p[...,2]; a=np.maximum(np.maximum(sform(p),np.maximum(-p[...,1],p[...,1]-9.8)),np.abs(z-.35)-.25)*.8; k=sm(a,ell(q,(0,4.4,.1),(1.75,4.6,1.15)),.3); k=sm(k,ell(q,(0,8.0,.7),(.95,1.15,.95)),.2); k=sm(k,KG(q,(1.7,5.9,.9),(.3,5.0,1.45),.34,.28),.12); k=np.minimum(k,ell(q,(0,7.85,1.6),(.16,.28,.24))); return np.maximum(k,.1-z)
v,t=netz(sa_deckel_,(-2.8,-.2,0),(2.8,10.2,2.2),.115,10000); dazu("sa_deckel",v,t,np.stack([v[:,0]/6+.5,1-v[:,1]/10],-1))
def mumie_(p):
    q=spiegel(p); k=ell(q,(0,4.75,0),(.74,.86,.74)); k=sm(k,ell(q,(0,3.05,0),(.92,1.25,.62)),.15); k=sm(k,KG(q,(.42,1.9,0),(.44,.35,0),.46,.36),.12); k=np.minimum(k,ell(q,(.44,.28,.18),(.36,.28,.52))); k=sm(k,KG(q,(.90,3.75,0),(.72,3.55,1.6),.30,.26),.08); k=np.minimum(k,ell(q,(.70,3.55,1.75),(.26,.24,.30))); return k+.028*np.sin(p[...,1]*13+p[...,0]*4+1.5*np.sin(p[...,2]*3))
v,t=netz(mumie_,(-1.5,-.1,-1.),(1.5,5.8,2.2),.085,9000); N=[(v,t)]; dazu_tri("mumie",*ver(*N),2.2)
einfarbig("mu_auge",*ver(*[lage((lambda a:(a[0],putz(a[0],a[1])))(gitter(kugel,12,8)),None,(s*.27,4.86,.66),(.17,.20,.12)) for s in(-1,1)])); einfarbig("mu_schlitz",*quader((.60,.24,.08),.06,(0,4.86,.66)))
P_=[(.55+.10*math.sin(i*.9),4.3-.10*i,-.45-.22*i) for i in range(12)]; glatt("mu_binde",*schlauch(P_,[.12,.10,.12,.10,.12,.10,.12,.10,.11,.09,.07,.02],5),1.)
N=[dreh([(.60,5.22),(.70,5.22),(.70,5.40),(.60,5.40)],24)]+[lage(quader((.11,.17,.04),.01,tap=.1),ry(a),(math.sin(math.radians(a))*.665,5.54,math.cos(math.radians(a))*.665)) for a in range(0,360,45)]; glatt("mu_krone",*ver(*N),.5)

# ---------- Glas: zu Kristall erstarrte Sandwelle ----------
N=[]; r=np.random.default_rng(9)
for i in range(44):
    a=i/44*2*np.pi+r.uniform(-.05,.05); l=r.uniform(9,26)*(1.25 if i%4==0 else 1); w=r.uniform(1.5,3.0); d=np.array([math.sin(a),0,math.cos(a)]); s_=np.array([d[2],0,-d[0]]); f=r.uniform(.45,.95); o=d*27.5; m=o+d*l*.35*f+[0,l*.62,0]; e=o+d*l*.95*f+[0,l,0]; P_=[o+s_*w-[0,3,0],o-s_*w-[0,3,0],o+d*w*1.1-[0,3,0],o-d*w*.7-[0,3,0],m+s_*w*.62,m-s_*w*.62,m+d*w*.7,m-d*w*.4,e]; N.append(huelle_(np.array(P_)))
flach("glaskrone",*ver(*N),14)
def schale(U,W): a=U*2*np.pi; r=28.2*W; h=-9*(1-W**2)+.35*np.sin(a*9+W*9)*W; return np.stack([r*np.sin(a),h,r*np.cos(a)],-1)
v,t,uv=gitter(schale,72,18); v,t=richt(v,putz(v,t),1); dazu("glasschale",v,t,v[:,[0,2]]/20)
for i in range(3): huelle("brocken%d"%(i+1),31+i,16,np.array([1,.85,1.]))
v,t=lage(huelle_(np.array([(0,0,1.),(0,0,-1.),(.07,0,.25),(-.07,0,.25),(0,.07,.25),(0,-.07,.25)])),None); einfarbig("funke",v,t)
i=np.arange(130)+.5; ph=np.arccos(1-2*i/130*.86); a=np.pi*(1+5**.5)*i; r=np.random.default_rng(4); N=[]
for p_,a_ in zip(ph,a):
    e=np.array([math.sin(p_)*math.cos(a_),math.cos(p_),math.sin(p_)*math.sin(a_)]); l=r.uniform(.72,1.); f=np.cross(e,[.3,.9,.2]); f/=np.linalg.norm(f); g_=np.cross(e,f); w=.010*r.uniform(.7,1.5); N.append(huelle_(np.array([e*l*.45,e*l]+[e*l*.88+(f*c+g_*s_)*w for c,s_ in((1,0),(-.5,.87),(-.5,-.87))])))
einfarbig("funkenkranz",*ver(*N))
v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=2
v,t=lage(dreh([(1,0),(1,1)],10),rx(90)); einfarbig("strahl",v,t)

# ---------- Texturen ----------
f=rausch2(256,256,76,22,22,4); y,x=np.mgrid[0:256,0:256]/256.; tex("gold",rampen(np.clip(.50+.13*f+.10*np.sin(x*6.28*2+f*.6),0,1),[(0,'5c2c08'),(.35,'b86c18'),(.6,'f0a840'),(.85,'ffdc8c'),(1,'fff8dc')]))
y,x=np.mgrid[0:512,0:512]/512.; f=rausch2(512,512,11,40,40,5); f2=rausch2(512,512,12,1.2,1.2,2); w=np.sin((y*22+.55*f+.5*np.sin(x*2*np.pi*2))*2*np.pi)
tex("sand_t",rampen(np.clip(.60+.10*f+.035*f2+.13*np.maximum(w,-.4)*np.clip(.7+.5*rausch2(512,512,13,60,60,3),0,1),0,1),[(0,'b06c34'),(.35,'d89850'),(.62,'f2c478'),(.85,'ffe0a0'),(1,'fff2cc')]))
z=kachel(256,256,14,3,3); tex("ballsand_t",rampen(np.clip(.52+.13*z+.10*kachel(256,256,15,9,9,60)+.05*kachel(256,256,16,24,24,80),0,1),[(0,'8c5024'),(.35,'c4803c'),(.65,'e8b064'),(1,'ffe0a0')]))
def bloecke_t(n,rh,st,seed,fuge=.05):
    r=np.random.default_rng(seed); Y,X=np.mgrid[0:n,0:n]/n; zi=np.floor(Y*rh).astype(int); vs=r.uniform(0,1,rh)[zi]; br=r.integers(3,6,rh)[zi]; u=(X*br+vs)%br; k=np.floor(u); a=np.minimum(np.minimum(u-k,1-(u-k))/br*rh,np.minimum((Y*rh)%1,1-(Y*rh)%1)); h=r.uniform(-.12,.12,(rh,8))[zi,k.astype(int)%8]; f=rausch2(n,n,seed+1,24,24,5); f2=rausch2(n,n,seed+2,3,3,2); b=rampen(np.clip(.56+h+.10*f+.05*f2+.10*np.clip(1-((Y*rh)%1)*5,0,1),0,1),st); return mische(b,C('7a4824'),np.clip(1-a/fuge,0,1)*.85)
tex("block_t",bloecke_t(512,9,[(0,'a86c38'),(.35,'d09c58'),(.62,'ecc484'),(.85,'fce4b0'),(1,'fff6dc')],21))
f=rausch2(512,512,24,36,36,6); y=np.mgrid[0:512,0:512][0]/512.; ri=np.abs(rausch2(512,512,25,60,60,4)); b=rampen(np.clip(.56+.13*f+.07*np.sin(y*2*np.pi*9+f*1.3)+.04*rausch2(512,512,26,3,3,2),0,1),[(0,'98602f'),(.35,'c89050'),(.62,'e6bc7c'),(.85,'f8dca8'),(1,'fff2d4')]); tex("stein_t",mische(b,C('7a4824'),np.clip(1-ri*18,0,1)*.7))
# erfundene Bildzeichen: Auge, Welle, Vogel, Sonne, Käfer, Schlange, Hand, Boot
def zeichen(d,i,cx,cy,g,f,w):
    w=max(int(w),1); P=lambda *q:[(cx+a*g,cy+b*g) for a,b in q]; L=lambda *q: d.line(P(*q),fill=f,width=w,joint="curve"); E=lambda x0,y0,x1,y1,voll=False: d.ellipse([cx+x0*g,cy+y0*g,cx+x1*g,cy+y1*g],outline=f,width=w,fill=f if voll else None)
    if i==0: L((-1,-.05),(-.4,-.45),(.3,-.45),(1,.05),(.3,.35),(-.4,.35),(-1,-.05)); E(-.25,-.30,.30,.25,True); L((.1,.4),(.25,.9)); L((-.2,.4),(-.7,.8),(-.9,.6)); L((-.9,-.6),(.0,-.85),(.9,-.5))
    if i==1:
        for q in(-.5,0,.5): L(*[(-1+j*.25,q+(.16 if j%2 else -.16)) for j in range(9)])
    if i==2: E(-.15,-.95,.35,-.45); L((-.15,-.7),(-.5,-.6)); L((.1,-.45),(-.35,.1),(-.1,.55),(.5,.5),(1.,.9)); L((.3,-.5),(.55,.1),(.5,.5)); L((0,.55),(0,.95),(-.3,.95)); L((.3,.55),(.3,.95),(.05,.95))
    if i==3:
        E(-.38,-.38,.38,.38,True); [L((math.cos(a)*.6,math.sin(a)*.6),(math.cos(a)*.98,math.sin(a)*.98)) for a in np.arange(8)*np.pi/4]
    if i==4: E(-.5,-.35,.5,.75); L((0,-.3),(0,.7)); E(-.32,-.75,.32,-.25,True); [L((s*.5,q),(s*.85,q-.2),(s*.95,q+.15)) for s in(-1,1) for q in(-.1,.2,.5)]
    if i==5: L((-.9,.7),(.3,.7),(.7,.4),(.2,.1),(-.2,-.2),(.1,-.7),(.5,-.8)); E(.2,-1.,.75,-.6,True)
    if i==6: L((-.6,.9),(-.6,.1),(.6,.1),(.6,.9),(-.6,.9)); [L((q,.1),(q,-.8+abs(q)*.4)) for q in(-.5,-.17,.17,.5)]; L((-.6,.5),(-.95,.1))
    if i==7: L((-1,.0),(-.6,.55),(.6,.55),(1,.0)); L((-1,0),(-.8,-.5)); L((1,0),(.85,-.5)); L((0,.55),(0,-.8)); E(-.3,-.95,.3,-.35,True)
def hieroband(w,h,sp,zl,grund,farbe,seed,rahmen=True):
    im=Image.new("L",(w*2,h*2),0); d=ImageDraw.Draw(im); r=np.random.default_rng(seed); cw,ch=w*2/sp,h*2/zl
    for a in range(sp):
        for b in range(zl): zeichen(d,int(r.integers(0,8)),cw*(a+.5),ch*(b+.5),min(cw,ch)*.33,255,min(cw,ch)*.055)
        if rahmen: d.line([(cw*a+3,0),(cw*a+3,h*2)],fill=255,width=5); d.line([(cw*(a+1)-4,0),(cw*(a+1)-4,h*2)],fill=255,width=5)
    m=np.array(im.resize((w,h),Image.LANCZOS))/255.; li=np.clip(np.roll(m,(-2,-2),(0,1))-m,0,1); b=mische(grund,C(farbe),m*.92); return mische(b,C('fff4d0'),li*.5)
g_=rampen(np.clip(.58+.11*rausch2(512,256,31,30,30,5),0,1),[(0,'a86c38'),(.4,'dcac68'),(.7,'f4d498'),(1,'fff2d0')]); tex("hiero_t",hieroband(256,512,2,4,g_,'5c3418',32))
g_=rampen(np.clip(.58+.10*rausch2(512,512,33,30,30,5),0,1),[(0,'a86c38'),(.4,'dcac68'),(.7,'f4d498'),(1,'fff2d0')]); Y=np.mgrid[0:512,0:512][0]/512.; b=hieroband(512,512,3,9,g_,'7a4824',34,False)
for a0,a1,c in((.0,.035,'d8a030'),(.035,.075,'1c5cb0'),(.075,.10,'d8a030'),(.10,.21,'18a094'),(.21,.235,'d8a030'),(.235,.28,'c43c24'),(.28,.30,'d8a030'),(.86,.88,'d8a030'),(.88,.93,'1c5cb0'),(.93,.95,'d8a030')): b=mische(b,C(c),((Y>=a0)&(Y<a1))*(.86+.10*rausch2(512,512,35,20,20,4).clip(-1.4,1.2)))
tex("saeule_t",b)
f=rausch2(256,256,41,24,24,5); ri=np.abs(rausch2(256,256,42,30,30,4)); r=np.random.default_rng(43); s=np.zeros((256,256)); s[r.integers(0,256,260),r.integers(0,256,260)]=1; s=np.clip(G(s,.7,mode='wrap')*4,0,1); tex("lapis_t",mische(mische(rampen(np.clip(.5+.17*f,0,1),[(0,'06164c'),(.4,'1440a0'),(.7,'2c74dc'),(1,'8cc8ff')]),C('ffd870'),np.clip(1-ri*22,0,1)*.6),C('ffe898'),s))
f=rausch2(256,256,44,30,30,5); tex("obsidian_t",rampen(np.clip(.44+.17*f,0,1),[(0,'14101c'),(.35,'2c2440'),(.6,'54406c'),(.85,'a07c94'),(1,'f0d0b0')]))
def federn(h,w):                                                                              # u nach außen (Zeile), v in die Tiefe: drei Federreihen in Schmuckfarben
    y,x=(np.mgrid[0:h,0:w]+.5)/[[[h]],[[w]]]; b=np.zeros((h,w,3))+C('d8a030'); rei=[(0,.16,'d89c28','ffe090',30),(.16,.44,'1450b0','58a8f4',22),(.44,.72,'0c9088','6cf0d0',18),(.72,1.01,'c03820','ff9c5c',14)]
    for a,e,c0,c1,n in rei:
        q=(y>=a)&(y<e); u=(x*n+.5*(n%4==2))%1; t=(y-a)/(e-a); bog=np.hypot((u-.5)*1.7,np.clip(t-.55,0,1)*1.9); col=mische(np.zeros((h,w,3))+C(c0),C(c1),np.clip(.15+.75*(1-np.abs(u-.5)*2)*(1-t*.55),0,1)); col=mische(col,C('ffe49c'),np.exp(-((u-.5)/.05)**2)*.8); col=mische(col,C('2c1408'),np.clip((np.abs(u-.5)-.42)*14,0,1)*.9); col=mische(col,C('ffd060'),((bog>.78)&(bog<.98))*.95); col=mische(col,C('2c1408'),(bog>=.98)*.85); b=np.where(q[...,None],col,b)
    return b
tex("fluegel_t",federn(256,512))
y,x=(np.mgrid[0:256,0:128]+.5)/[[[256]],[[128]]]; f=rausch2(256,128,45,12,12,4); s=np.sin(y*2*np.pi*5); tex("nemes_t",mische(rampen(np.clip(.55+.14*f+.18*np.cos(y*2*np.pi*10),0,1),[(0,'9c5c10'),(.4,'e49c28'),(.7,'ffd060'),(1,'fff4c0')]),rampen(np.clip(.5+.14*f+.2*np.abs(s),0,1),[(0,'08184c'),(.5,'1c50b4'),(1,'5ca0f4')]),np.clip(s*9,0,1)))
y,x=(np.mgrid[0:128,0:64]+.5)/[[[128]],[[64]]]; b=np.zeros((128,64,3))+C('e0a434')
for a0,a1,c in((.10,.26,'1c50b4'),(.30,.46,'18a898'),(.50,.66,'d0402c'),(.70,.86,'1c50b4')): u=np.abs((x*2)%1-.5); b=mische(b,C(c),((y>a0)&(y<a1))*np.clip((.42-u)*20,0,1)); b=mische(b,C('ffffff'),((y>a0)&(y<a0+.05))*np.clip((.25-u)*20,0,1)*.4)
tex("kragen_t",b)
f=rausch2(256,256,51,40,3,4); y,x=np.mgrid[0:256,0:256]/256.; q=(y*9+.5*np.sin(x*2*np.pi)+.25*np.sin(x*4*np.pi+1))%1; b=rampen(np.clip(.62+.10*f+.16*q,0,1),[(0,'7c6448'),(.4,'c0a47c'),(.7,'e8d4ac'),(1,'fff8e4')]); tex("bandage_t",mische(b,C('5c4430'),np.clip(1-np.minimum(q,1-q)*13,0,1)*.8))
def sarko():
    n=512; im=Image.new("RGB",(n,n),(222,164,52)); d=ImageDraw.Draw(im); X=lambda x:(x/6+.5)*n; Y=lambda y:(1-y/10)*n; BL,GR,RO,GO,SW,HA=(28,80,180),(24,168,152),(208,64,44),(255,210,96),(24,14,16),(214,140,84)
    for i in range(22): y=9.9-.28*i; d.line([(0,Y(y)),(n,Y(y))],fill=BL,width=9)                                     # Kopftuch gestreift
    d.ellipse([X(-.92),Y(9.0),X(.92),Y(6.9)],fill=HA)
    for s in(-1,1): d.ellipse([X(s*.42)-20,Y(8.12)-10,X(s*.42)+20,Y(8.12)+10],fill=(255,250,240)); d.ellipse([X(s*.42)-8,Y(8.12)-9,X(s*.42)+8,Y(8.12)+9],fill=SW); d.line([(X(s*.12),Y(8.18)),(X(s*.42),Y(8.38)),(X(s*.86),Y(8.10))],fill=SW,width=7); d.line([(X(s*.16),Y(8.62)),(X(s*.75),Y(8.64))],fill=SW,width=8)
    d.line([(X(-.24),Y(7.35)),(X(0),Y(7.28)),(X(.24),Y(7.35))],fill=(150,50,40),width=9); d.rectangle([X(-.16),Y(7.0),X(.16),Y(6.1)],fill=BL)
    for i,c in enumerate((BL,GO,GR,GO,RO,GO,BL)): d.arc([X(-2.6),Y(8.9-.02*i)+i*0,X(2.6),Y(5.9-.24*i)],20,160,fill=c,width=16)
    d.rectangle([0,Y(4.6),n,Y(4.35)],fill=GR); d.rectangle([0,Y(4.35),n,Y(4.2)],fill=GO)
    for s in(-1,1):
        for i in range(8): d.polygon([(X(s*.1),Y(4.1-.30*i)),(X(s*2.4),Y(3.7-.34*i)),(X(s*2.4),Y(3.45-.34*i)),(X(s*.1),Y(3.9-.30*i))],fill=(BL,RO,GR)[i%3])
    d.rectangle([X(-.55),Y(4.1),X(.55),Y(.3)],fill=(250,226,160))
    for i in range(5): zeichen(d,i+3 if i<5 else i,X(0),Y(3.7-.78*i),19,SW,5)
    d.rectangle([0,Y(.55),n,Y(.25)],fill=BL); a=np.array(im).astype(float); f=rausch2(n,n,53,30,30,5); return np.clip(a*(1+.07*f[...,None]),0,255)
tex("sarko_t",sarko())
f=rausch2(256,256,61,26,26,5); ri=np.abs(rausch2(256,256,62,34,34,3)); tex("glas_t",mische(rampen(np.clip(.58+.17*f,0,1),[(0,'1c9ca4'),(.35,'5cdcd4'),(.65,'b4fcec'),(1,'ffffff')]),C('ffffff'),np.clip(1-ri*9,0,1)*.8))
f=kachel(256,256,114,5,5); ri=np.abs(kachel(256,256,115,4,4,34)); tex("glut_t",rampen(np.clip(1-ri*2.6+.12*f,0,1),[(0,'a8440c'),(.35,'e8780c'),(.6,'ffac24'),(.80,'ffd850'),(.93,'fff0a0'),(1,'ffffff')]))
f=rausch2(128,128,71,4,30,4); tex("stamm_t",rampen(np.clip(.5+.2*f,0,1),[(0,'5c3418'),(.5,'a06c38'),(1,'dcac68')])); f=rausch2(128,128,72,3,20,4); tex("blatt_t",rampen(np.clip(.5+.2*f,0,1),[(0,'145c34'),(.45,'2c9c44'),(.75,'78cc50'),(1,'d8f488')])); tex("dattel_t",rampen(np.clip(.5+.2*rausch2(64,64,73,9,9,3),0,1),[(0,'7c2410'),(.5,'c85c1c'),(1,'ffb858')]))
hb,hh=1024,512; Y,X=(np.mgrid[0:hh,0:hb]+.5)/[[[hh]],[[hb]]]; ho=np.clip((1-Y*2),0,1); b=rampen(ho,[(0,'ffeec4'),(.05,'ffe4b0'),(.14,'c8ecec'),(.30,'64ccf0'),(.60,'2090e0'),(1,'1058b8')]); b=mische(b,rampen(np.clip((Y-.5)*2,0,1),[(0,'ffeec4'),(.2,'e8bc78'),(1,'c08848')]),(Y>.5)*1.)
f=rausch2(hh,hb,91,70,9,6); zi=np.clip(f*.8-.55,0,1)*np.clip((ho-.10)*7,0,1)*np.clip((.75-ho)*3,0,1); T["himmel_t"]=(mische(b,C('ffffff'),zi*.85),None)
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(Y,X); ALT=.03
alpha("schein",np.clip(1-R_,0,1)**2.2); alpha("funkel",np.clip(np.clip(ALT/(np.abs(X)+.02)*(1-np.abs(Y))**3+ALT/(np.abs(Y)+.02)*(1-np.abs(X))**3,0,1)*np.clip(1.05-R_,0,1)*np.clip((.98-R_)*2.5,0,1)+np.clip(1-R_*3,0,1),0,1))
r=np.random.default_rng(8); s=np.zeros((n,n))
for i in range(60): a=r.uniform(-np.pi,np.pi); s+=np.exp(-(np.angle(np.exp(1j*(W_-a)))/r.uniform(.006,.03))**2)*np.clip(1-R_/r.uniform(.6,1),0,1)*r.uniform(.4,1)
alpha("strahlen",s*np.clip(R_*4,0,1)+np.clip(1-R_*3,0,1)); alpha("ring",np.clip(np.exp(-((R_-.88)/.035)**2)+.25*np.exp(-((R_-.66)/.03)**2),0,1)*(R_<.985))
f=rausch2(n,n,33,30,26,6); alpha("dunst",np.clip((.55+.28*f)*np.clip(1.05-R_*1.05,0,1)**.8,0,1)*np.clip((1-R_)*5,0,1)); f=rausch2(n,n,34,22,22,6); alpha("gischt",np.clip((.98+.24*f-R_*1.35)*2.4,0,1)*np.clip((1-R_)*6,0,1))
f=rausch2(n,n,35,34,26,6); a=np.clip((1.02+.42*f-np.hypot(X*1.0,(Y-.15)*1.75))*3.2,0,1)*np.clip((1-R_)*6,0,1)*np.clip((.62-Y)*9,0,1); li=np.clip(.62+.20*f-.42*Y,0,1); T["wolke"]=(rampen(li,[(0,'8cb0dc'),(.4,'c8dcf0'),(.7,'ffffff'),(1,'ffffff')]),a)      # Schönwetterwolke
s=np.zeros((n,n)); w=W_*5+np.log(R_+.05)*7.5; alpha("strudel",(np.clip(np.sin(w)*.5+.5,0,1)**2.5*.8+.25*np.clip(np.sin(w*2+1),0,1)**4)*np.clip((1-R_)*4,0,1)*np.clip(R_*5,0,1))
Y1,X1=(np.mgrid[0:256,0:128]+.5)/[[[256]],[[128]]]; f=rausch2(256,128,37,3,50,5); u=np.abs(X1*2-1); T["sandfall"]=(rampen(np.clip(.6+.22*f,0,1),[(0,'c4803c'),(.5,'f0c074'),(1,'fff0c8')]),np.clip((1-u+.12*f-.08)*3.4,0,1))
u=np.abs(X1*2-1); alpha("lichtschacht",(np.clip(1-u,0,1)**1.3*.8+.4*np.exp(-(u/.12)**2)).clip(0,1))
for i in range(8): im=Image.new("L",(256,256),0); zeichen(ImageDraw.Draw(im),i,128,128,84,255,20); a=np.array(im.resize((128,128),Image.LANCZOS))/255.; alpha("glyphe%d"%(i+1),np.clip(a+G(a,4)*1.0+G(a,9)*.5,0,1))
def siegel(d,k):
    c=256*k
    for r_,w in((.98,.014),(.93,.007),(.66,.014),(.30,.012)): d.ellipse([c-r_*c,c-r_*c,c+r_*c,c+r_*c],outline=255,width=int(w*c))
    for i in range(16): a=i/16*2*math.pi; zeichen(d,(i*3)%8,c+c*.80*math.sin(a),c-c*.80*math.cos(a),c*.085,255,.018*c)
    for i in range(16): a=(i+.5)/16*2*math.pi; q=.10; d.polygon([(c+c*.34*math.sin(a-q),c-c*.34*math.cos(a-q)),(c+c*.62*math.sin(a),c-c*.62*math.cos(a)),(c+c*.34*math.sin(a+q),c-c*.34*math.cos(a+q))],outline=255 if i%2 else None,fill=None if i%2 else 255)
    zeichen(d,0,c,c,c*.22,255,.03*c)
im=Image.new("L",(1024,1024),0); siegel(ImageDraw.Draw(im),2); a=np.array(im.resize((512,512),Image.LANCZOS))/255.; alpha("siegel",np.maximum(a,G(a,2)*1.4))

if __name__=="__main__":
    schreiben(tuple(k for k in M if k in("himmel","duenen","deckel","trichter")))
    if len(sys.argv)>1:
        B_=[]
        for k,(rgb_,al) in T.items():
            h,w=rgb_.shape[:2]; a=np.ones((h,w)) if al is None else al; im=Image.fromarray(np.clip(rgb_*a[...,None],0,255).astype('uint8')); im.thumbnail((180,240)); q=Image.new("RGB",(186,262),(40,40,48)); q.paste(im,(3,16)); ImageDraw.Draw(q).text((3,2),k,fill=(255,255,255)); B_.append(q)
        S=Image.new("RGB",(186*11,262*((len(B_)+10)//11))); [S.paste(b,(i%11*186,i//11*262)) for i,b in enumerate(B_)]; S.save(sys.argv[1])
