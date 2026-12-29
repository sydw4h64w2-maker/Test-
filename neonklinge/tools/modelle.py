"""Erzeugt alle Modelle und Texturen von „Neonklinge“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
from grund import *
def alpha(name,a): T[name]=(np.ones(a.shape+(3,))*255,np.clip(a,0,1))
def rausch2(h,w,seed,sx,sy,okt=5):
    r=np.random.default_rng(seed); o=0; g=1
    for k in range(okt): a=G(r.normal(size=(h,w)),(sy/2**k,sx/2**k),mode='wrap'); o=o+g*a/a.std(); g*=.55
    return o/o.std()
def flach(name,v,t,k=16.):                                                                 # harte Kanten, Textur von der Seite aufgelegt
    p=v[t].reshape(-1,3); n=np.cross(p[1::3]-p[0::3],p[2::3]-p[0::3]); a=np.abs(n).argmax(1).repeat(3); uv=np.where((a==0)[:,None],p[:,[2,1]],np.where((a==1)[:,None],p[:,[0,2]],p[:,[0,1]]))/k*[1,-1]; dazu(name,p,np.arange(len(p)).reshape(-1,3),uv,1)
def klotz(x0,x1,y0,y1,z0,z1):                                                               # einfacher Quader aus Grenzen
    p=np.array([(x,y,z) for x in(x0,x1) for y in(y0,y1) for z in(z0,z1)],float); t=np.array([(0,1,3),(0,3,2),(4,6,7),(4,7,5),(0,4,5),(0,5,1),(2,3,7),(2,7,6),(0,2,6),(0,6,4),(1,5,7),(1,7,3)]); return p,aussen(p,t)
SEITEN=[(np.array([0,0,1.]),np.array([1.,0,0])),(np.array([0,0,-1.]),np.array([-1.,0,0])),(np.array([1.,0,0]),np.array([0,0,-1.])),(np.array([-1.,0,0]),np.array([0,0,1.]))]
def platte(m,n,r,b,h):                                                                      # Rechteck: Mitte, Normale, Rechtsrichtung
    o=np.array([0,1.,0]); m=np.array(m,float); p=np.array([m-r*b-o*h,m+r*b-o*h,m+r*b+o*h,m-r*b+o*h]); t=np.array([(0,1,2),(0,2,3)]); f=np.cross(p[1]-p[0],p[2]-p[0])@n; return p,(t if f>0 else t[:,::-1])

# ---------- Hochhäuser: Körper, drei Gruppen Fenster, Kantenlicht, Drahtgitter ----------
HAUS={"haus1":[(18,0,104,17,.25),(14,104,132,13,.0),(6,132,146,6,0)],"haus2":[(20,0,70,20,.0),(16,70,126,16,0),(11,126,170,11,.0),(4,170,196,4,0)],
      "haus3":[(15,0,150,24,.0),(10,150,162,18,0)],"haus4":[(24,0,46,22,0),(24,50,92,16,0),(18,96,120,14,0)],"haus5":[(13,0,186,13,0),(9,186,200,9,0)]}
def hausbau(name,teile,seed,raster=(3.2,4.2),turm=False):
    g=np.random.default_rng(seed); K=[]; F=[[],[],[]]; L=[]; D=[]
    for k,(bx,y0,y1,bz,_) in enumerate(teile):
        K.append(klotz(-bx,bx,y0,y1,-bz,bz)); K.append(klotz(-bx-.7,bx+.7,y1-1.4,y1+.6,-bz-.7,bz+.7))
        for (n,r) in SEITEN:                                                                # Rippen und Fensterreihen
            br=bx if abs(r[0])>.5 else bz; ti=bz if abs(n[2])>.5 else bx; ns=max(int(2*br/raster[0]/ (3 if seed%2 else 4)),1); 
            for i in range(ns+1):
                q=-br+2*br*i/ns; m=n*(ti+.25)+r*q; K.append(klotz(*(sorted((m[0]-.5*abs(r[0])-.35*abs(n[0]),m[0]+.5*abs(r[0])+.35*abs(n[0])))),y0,y1-1,*(sorted((m[2]-.5*abs(r[2])-.35*abs(n[2]),m[2]+.5*abs(r[2])+.35*abs(n[2]))))))
            nx=int(2*br/raster[0]); ny=int((y1-y0-5)/raster[1])
            if y1-y0<16: continue
            for j in range(ny):
                y=y0+4.5+j*raster[1]; reihe=g.random()
                if reihe<.16:                                                               # durchgehendes Lichtband
                    F[int(g.integers(0,3))].append(platte(n*(ti+.12)+r*0+[0,y,0],n,r,br*.94,.55)); continue
                if reihe<.30: continue
                grp=int(g.integers(0,3))
                for i in range(nx):
                    if g.random()<.42: continue
                    q=-br+(i+.5)*2*br/nx; F[grp if g.random()<.75 else int(g.integers(0,3))].append(platte(n*(ti+.12)+r*q+[0,y,0],n,r,2*br/nx*.34,raster[1]*.30))
        for sx in(-1,1):
            for sz in(-1,1): L.append(klotz(sx*(bx+.55)-.28,sx*(bx+.55)+.28,y0+1,y1,sz*(bz+.55)-.28,sz*(bz+.55)+.28))
        for y in np.arange(y0,y1+.1,max((y1-y0)/round((y1-y0)/11),4)):                        # Gitter fürs Digitalbild
            for s in(-1,1): D.append(klotz(-bx,bx,y-.12,y+.12,s*bz-.12,s*bz+.12)); D.append(klotz(s*bx-.12,s*bx+.12,y-.12,y+.12,-bz,bz))
        for i in range(5):
            q=-1+i/2
            for s in(-1,1): D.append(klotz(q*bx-.12,q*bx+.12,y0,y1,s*bz-.12,s*bz+.12)); D.append(klotz(s*bx-.12,s*bx+.12,y0,y1,q*bz-.12,q*bz+.12))
    bx,_,y1,bz,_=teile[-1]
    for i in range(4): a=g.uniform(-.6,.6,2); h=g.uniform(6,26); K.append(klotz(a[0]*bx-.22,a[0]*bx+.22,y1,y1+h,a[1]*bz-.22,a[1]*bz+.22)); L.append(klotz(a[0]*bx-.5,a[0]*bx+.5,y1+h,y1+h+1,a[1]*bz-.5,a[1]*bz+.5))
    for (bx,y0,y1,bz,_) in teile[:-1]:                                                       # Klimakästen auf den Absätzen
        for i in range(3): a=g.uniform(-.8,.8); K.append(klotz(a*bx-1.6,a*bx+1.6,y1+.6,y1+3.4,bz*.72-1.2,bz*.72+1.6))
    flach(name,*ver(*K)); 
    for i in range(3): v,t=ver(*F[i]); dazu(name+"abc"[i],v,t,plan_uv(v,9,9),3)
    v,t=ver(*L); dazu(name+"l",v,t,plan_uv(v,9,9),3); v,t=ver(*D); dazu(name+"d",v,t,plan_uv(v,9,9),3)
for i,(k_,h_) in enumerate(HAUS.items()): hausbau(k_,h_,i+3)

# ---------- Der Turm, der zerschnitten wird: Schnittebene y = 0.62 x + 0 (Ursprung in der Schnittmitte) ----------
def turm(oben):
    g=np.random.default_rng(77); B=27.; H0,H1=(-168.,150.); s=.62; K=[]; F=[[],[],[]]; L=[]; y=lambda x: s*x
    def prisma(x0,x1,z0,z1,ya,yb):                                                            # Säule, unten oder oben schräg begrenzt
        p=np.array([(x,(ya if not oben else y(x)) if q==0 else (yb if oben else y(x)),z) for x in(x0,x1) for q in(0,1) for z in(z0,z1)],float); t=np.array([(0,1,3),(0,3,2),(4,6,7),(4,7,5),(0,4,5),(0,5,1),(2,3,7),(2,7,6),(0,2,6),(0,6,4),(1,5,7),(1,7,3)]); return p,aussen(p,t)
    K.append(prisma(-B,B,-B,B,H0,H1))
    for i in range(8):
        q=-B+2*B*i/7
        for z in(-1,1): K.append(prisma(q-.8,q+.8,z*B-.7,z*B+.7,H0,H1-1))
        for x in(-1,1): K.append(prisma(x*B-.7,x*B+.7,q-.8,q+.8,H0,H1-1))
    if oben:
        K.append(klotz(-B-1.4,B+1.4,H1-2,H1+1.5,-B-1.4,B+1.4)); K.append(klotz(-19,19,H1,H1+20,-19,19)); K.append(klotz(-11,11,H1+20,H1+32,-11,11)); K.append(klotz(-.8,.8,H1+32,H1+84,-.8,.8)); K.append(klotz(-6.5,-5.5,H1+32,H1+58,2,3)); L+=[klotz(-19.6,19.6,H1+18,H1+19.4,-19.6,19.6),klotz(-11.5,11.5,H1+30,H1+31,-11.5,11.5),klotz(-1.6,1.6,H1+82,H1+85,-1.6,1.6)]
    for (n,r) in SEITEN:
        for j in range(int((H1-H0)/4.6)):
            yy=H0+5+j*4.6; grp=int(g.integers(0,3)); band=g.random()
            for i in range(14):
                w=g.random(); q=-B+(i+.5)*2*B/14; m=n*(B+.75)+r*q+[0,yy,0]; gr=y(m[0]) 
                if (yy-1.6>gr+1.4 if oben else yy+1.6<gr-1.4) and yy<H1-4 and (w>.34 or band<.15): F[grp if g.random()<.8 else int(g.integers(0,3))].append(platte(m,n,r,1.9 if band<.15 else 1.25,.75 if band<.15 else 1.45))
    for sx in(-1,1):
        for sz in(-1,1): L.append(prisma(sx*(B+.8)-.45,sx*(B+.8)+.45,sz*(B+.8)-.45,sz*(B+.8)+.45,H0,H1))
    nm="turm_o" if oben else "turm_u"; v,t=ver(*K); v[:,1]=np.where(np.abs(v[:,1])>1e5,0,v[:,1]); flach(nm,v,t)
    for i in range(3): v,t=ver(*F[i]); dazu(nm+"abc"[i],v,t,plan_uv(v,9,9),3)
    v,t=ver(*L); dazu(nm+"l",v,t,plan_uv(v,9,9),3)
turm(False); turm(True)
L=[]; B=27.
def leiste(a,b,w=.5): return stab(a,b,w,w,.05)
for i in range(9): q=-B+2*B*i/8; L.append(leiste((q,.62*q,-B),(q,.62*q,B),.28)); L.append(leiste((-B,-.62*B,q),(B,.62*B,q),.28))
for s in(-1,1): L.append(leiste((-B-1,-.62*(B+1),s*(B+1)),(B+1,.62*(B+1),s*(B+1)),.8)); L.append(leiste((s*(B+1),s*.62*(B+1),-B-1),(s*(B+1),s*.62*(B+1),B+1),.8))
v,t=ver(*L); dazu("schnittglut",v,t,plan_uv(v,9,9),3)

# ---------- Straße ----------
K=[klotz(-27,27,-1,0,-190,110)]
for s in(-1,1): K+= [klotz(*sorted((s*27,s*46)),-1,.55,-190,110)]
v,t=ver(*K); flach("strasse",v,t,20.)
L=[]
for i in range(26): z=104-i*11.6; (abs(z)>19) and L.append(klotz(-.3,.3,.02,.06,z-3,z+3))
for s in(-1,1): L.append(klotz(s*25-.22,s*25+.22,.02,.06,-190,110))
for z in(15,-32):                                                                             # Zebrastreifen
    for i in range(13): L.append(klotz(-24+i*4-1.1,-24+i*4+1.1,.02,.06,z-3.2,z+3.2))
v,t=ver(*L); dazu("streifen",v,t,plan_uv(v,9,9),3)
N=[]                                                                                          # Straßenlaterne
N+= [stab((0,0,0),(0,13,0),.28,.28,.05,.7),stab((0,12.6,0),(4.6,14.2,0),.20,.24,.04),quader((.55,.8,.55),.1,(0,.8,0)),quader((1.5,.16,.5),.05,(4.6,14.1,0))]; flach("laterne",*ver(*N),6.)
v,t=quader((1.25,.07,.36),.02,(4.6,13.92,0)); dazu("laternenlicht",v,t,plan_uv(v,3,3),3)
N=[quader((1.6,2.9,1.2),.12,(0,2.9,0)),quader((1.45,.18,1.3),.05,(0,5.9,0)),quader((.30,.7,.06),.02,(1.1,2.8,1.24))]; flach("automat",*ver(*N),6.)
N=[platte((-.25,3.9,1.23),np.array([0,0,1.]),np.array([1.,0,0]),1.15,1.35),platte((-.25,1.0,1.23),np.array([0,0,1.]),np.array([1.,0,0]),1.0,.28)]+[platte((1.1,4.6-.4*i,1.23),np.array([0,0,1.]),np.array([1.,0,0]),.16,.10) for i in range(4)]; v,t=ver(*N); dazu("automatlicht",v,t,plan_uv(v,9,9),3)
N=[]                                                                                          # Kabelbündel quer über die Straße, Länge 1 in X
for i in range(6): s=np.linspace(-.5,.5,22); q=schlauch(np.stack([s,-.11*(1-(2*s)**2)*(1+.35*np.sin(i*2.1))+.012*i,.006*i+0*s],-1),.0022+.0008*(i%2),5); N.append(q)
v,t=ver(*N); dazu("kabel",v,t,plan_uv(v,1,1),3)
N=[quader((1,1,.16),.06,(0,0,0)),]; v,t=ver(*N); flach("kasten",v,t,2.)
v,t=ver(*[klotz(a,b,c,d,-.1,.1) for a,b,c,d in((-1.06,-.98,-1.03,1.03),(.98,1.06,-1.03,1.03),(-1.06,1.06,.985,1.03),(-1.06,1.06,-1.03,-.985))]); dazu("rahmen",v,t,plan_uv(v,1,1),3)

# ---------- Fluggleiter: Länge 6, Bug bei -Z ----------
def gl(p):
    q=spiegel(p); k=sm(ell(q,(0,.05,.2),(1.25,.42,3.1)),ell(q,(0,.42,.3),(.78,.50,1.35)),.18); k=sm(k,kasten(q,(1.25,-.02,1.5),(.34,.20,1.0),.12),.16); k=sm(k,kasten(q,(1.15,-.08,-1.5),(.26,.14,.62),.1),.14); return k
v,t=netz(gl,(-1.8,-.7,-3.2),(1.8,1.1,3.4),.085,6000); dazu("gleiter",v,t,np.stack([v[:,2]/4,-v[:,1]/2],-1))
N=[klotz(s*1.25-.26,s*1.25+.26,-.10,.10,2.50,2.62) for s in(-1,1)]+[klotz(s*.75-.32,s*.75+.32,-.05,.05,-2.62,-2.36) for s in(-1,1)]+[klotz(s*1.62-.03,s*1.62+.03,-.06,.0,.6,2.4) for s in(-1,1)]; v,t=ver(*N); dazu("gleiterlicht",v,t,plan_uv(v,3,3),3)

# ---------- Koi als Hologramm: Länge ~9, Kopf bei -Z ----------
def koi(U,W):
    a=U*2*np.pi; r=np.interp(W,[0,.05,.16,.32,.55,.8,.94,1],[.01,.42,.78,.98,.80,.38,.18,.06]); return np.stack([np.cos(a)*r*.82,np.sin(a)*r*1.05,(W-.42)*8.2],-1)
v,t,uv=gitter(koi,40,34); N=[(v,putz(v,t))]
def flosse(P,br,n=14):
    P=np.array(P,float); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; from scipy.interpolate import CubicSpline as CS; P=CS(d/d[-1],P)(np.linspace(0,1,n)); w=np.linspace(0,1,n); T_=np.gradient(P,axis=0); T_/=np.linalg.norm(T_,axis=1)[:,None]; q=np.cross(T_,[0,1.,.02]); q/=np.linalg.norm(q,axis=1)[:,None]; b=br*np.sin(np.pi*np.clip(w*.80+.10,0,1))**.7*(1+.12*np.sin(w*30)); h=.05*(1-w)+.01; v=np.concatenate([P-q*b[:,None],P+[0,1,0]*h[:,None],P+q*b[:,None],P-[0,1,0]*h[:,None]]); ix=np.arange(4*n).reshape(4,n); q=np.stack([ix[:,:-1],np.roll(ix,-1,0)[:,:-1],np.roll(ix,-1,0)[:,1:],ix[:,1:]],-1).reshape(-1,4); t=np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]; return v,aussen(v,t)
for s in(-1,1): N.append(flosse([(s*.6,-.35,-1.4),(s*1.6,-.6,-.7),(s*2.3,-.7,.5)],.55)); N.append(flosse([(s*.4,-.5,1.2),(s*1.0,-.8,1.8),(s*1.3,-.9,2.6)],.32)); N.append(flosse([(s*.35,-.1,-3.2),(s*.85,-.35,-3.5),(s*1.05,-.7,-3.3)],.05,8))
f=flosse([(.85,0,-1.3),(1.6,0,0),(1.5,0,1.6)],.45); N.append((f[0][:,[1,0,2]],f[1][:,::-1])); dazu("koi",*ver(*N),plan_uv(ver(*N)[0],1,1))
N=[]
for s in(-1,1): f=flosse([(0,0,4.3),(s*.9,0,5.6),(s*1.9,0,7.4)],.62); N.append((f[0][:,[1,0,2]],f[1][:,::-1]))
v,t=ver(*N); v[:,2]-=4.3; dazu("koischwanz",v,t,plan_uv(v,1,1))

# ---------- Energie-Katana: Griff entlang Y, Klinge nach +Y, Schneide bei -Z ----------
N=[]
for i in range(13): y=-.95+i*.135; N.append(quader((.105,.058,.135),.03,(0,y,0),ry(45*(i%2)*0+(8 if i%2 else -8))))
N+=[quader((.085,.95,.115),.03,(0,-.15,0)),quader((.13,.07,.16),.03,(0,-1.10,0)),quader((.12,.06,.15),.03,(0,.78,0))]; flach("griff",*ver(*N),.5)
N=[quader((.30,.045,.42),.04,(0,.86,0)),quader((.16,.12,.20),.03,(0,.96,0))]+[quader((.05,.08,.09),.02,(sx*.26,.90,sz*.30)) for sx in(-1,1) for sz in(-1,1)]; flach("tsuba",*ver(*N),.5)
N=[quader((.32,.012,.44),.01,(0,.915,0)),quader((.112,.02,.142),.01,(0,-.55,0)),quader((.112,.02,.142),.01,(0,.30,0)),quader((.135,.02,.165),.01,(0,-1.04,0))]; v,t=ver(*N); dazu("tsubalicht",v,t,plan_uv(v,1,1),3)
KN=8; KL=4.7                                                                                  # acht Glieder, leicht gebogen
def bo(y): return .30*(y/KL)**2
def glied(i,edge):
    a,b=KL*i/KN,KL*(i+1)/KN-.045; z=np.linspace(a,b,5); P=[]
    for y in z:
        e=min(1,(KL-y)/.55+.02); m=bo(y); 
        if edge: P+=[(0,1.08+y,m-.175*e-.045),(.030*e,1.08+y,m-.10*e),(-.030*e,1.08+y,m-.10*e)]
        else: P+=[(.034*e,1.08+y,m-.085*e),(-.034*e,1.08+y,m-.085*e),(.050*e,1.08+y,m+.02),(-.050*e,1.08+y,m+.02),(.022,1.08+y,m+.135*e),(-.022,1.08+y,m+.135*e)]
    k=len(P)//5; P=np.array(P); ix=np.arange(5*k).reshape(5,k); od=[0,1,2] if edge else [0,2,4,5,3,1]; t=[]
    for j in range(4):
        for q in range(k): c,d=od[q],od[(q+1)%k]; t+=[(ix[j,c],ix[j,d],ix[j+1,d]),(ix[j,c],ix[j+1,d],ix[j+1,c])]
    for j in(0,4):
        for q in range(1,k-1): t.append((ix[j,od[0]],ix[j,od[q]],ix[j,od[q+1]]))
    return P,aussen(P,np.array(t))
for i in range(KN): flach("klinge%d"%(i+1),*glied(i,False),.6); v,t=glied(i,True); dazu("schneide%d"%(i+1),v,t,plan_uv(v,1,1),3)
y=np.linspace(0,4.95,18); P=np.stack([0*y,y,bo(np.minimum(y,KL))],-1); v,t=schlauch(P,.17,10); v[:,0]*=.62; N=[(v,t),quader((.13,.10,.20),.03,(0,.05,0)),quader((.13,.14,.19),.03,(0,4.95,.31)),quader((.14,.05,.21),.02,(0,1.1,.02))]; flach("scheide",*ver(*N),.8)
N=[quader((.112,.03,.18),.01,(0,q,bo(q))) for q in(.4,1.5,1.7,1.9)]+[stab((s*.108,2.2,bo(2.2)),(s*.108,4.6,bo(4.6)),.012,.03,.004) for s in(-1,1)]; v,t=ver(*N); dazu("scheidenlicht",v,t,plan_uv(v,1,1),3)

# ---------- Oni-Maske aus Würfeln: Gesicht nach +Z, Breite ~2, Mitte des Mauls bei 0 ----------
VX=.045; ax=[np.arange(-1.62,1.62,VX)+VX/2,np.arange(-1.30,2.12,VX)+VX/2,np.arange(-.75,1.05,VX)+VX/2]
P=np.stack(np.meshgrid(*ax,indexing='ij'),-1); q=spiegel(P)
kopf=sm(ell(q,(0,.42,.0),(.98,1.02,.66)),ell(q,(.52,.10,.26),(.40,.36,.34)),.16)                # Schädel, Wangen
kopf=sm(kopf,kegel(q,(.10,.70,.62),(.86,1.06,.40),.17,.12),.10)                                 # Brauenwulst
kopf=sm(kopf,sm(ell(q,(0,.36,.70),(.17,.30,.20)),ell(q,(.17,.22,.66),(.13,.11,.12)),.06),.07)   # Nase
kopf=sm(kopf,kegel(q,(0,.80,.66),(0,1.10,.52),.07,.05),.06)
kopf=sm(kopf,kegel(q,(.26,.02,.62),(.70,-.18,.42),.09,.07),.07)                                 # Lefze
kopf=np.maximum(kopf,-ell(q,(.42,.55,.72),(.27,.115,.34)))                                      # Augenhöhlen
kopf=np.maximum(kopf,-kasten(P,(0,-.62,.45),(1.4,.52,1.2),.02))                                 # unten offen
kopf=np.maximum(kopf,-ell(P,(0,.35,-.42),(.78,.85,.55)))                                        # hohl
horn=np.minimum.reduce([kegel(q,a,b,ra,rb) for a,b,ra,rb in(((.50,1.16,.28),(.84,1.50,.34),.21,.17),((.84,1.50,.34),(1.06,1.84,.24),.17,.10),((1.06,1.84,.24),(1.06,2.08,.08),.10,.03))])
ohr=np.minimum(kegel(q,(.92,.46,.0),(1.42,.86,-.12),.15,.03),kegel(q,(.92,.16,.0),(1.34,.12,-.12),.12,.03))
zahn=np.minimum.reduce([kegel(q,(.47,-.02,.56),(.50,-.44,.66),.085,.025)]+[kegel(q,(x_,-.02,.66-x_*.2),(x_,-.17,.68-x_*.2),.055,.03) for x_ in(.06,.19,.32)])
auge=ell(q,(.42,.55,.40),(.23,.10,.12)); pup=ell(q,(.40,.55,.50),(.06,.09,.08))
linien=np.minimum.reduce([kegel(q,(.16,.88,.80),(.88,1.22,.52),.03,.03),kegel(q,(.70,.28,.62),(.88,-.02,.46),.03,.03),kegel(q,(.58,.30,.68),(.72,.02,.56),.03,.03),kegel(q,(0,1.18,.66),(0,1.42,.42),.045,.03),kegel(q,(.24,1.12,.66),(.34,1.36,.44),.03,.03)])
kief=ell(q,(0,-.42,.10),(.80,.50,.62)); kief=sm(kief,ell(q,(0,-.72,.46),(.30,.20,.24)),.12); kief=np.maximum(kief,kasten(P,(0,-.86,.2),(1.2,.56,1.2),.0)); kief=np.maximum(kief,-ell(P,(0,-.12,.22),(.60,.44,.46)))
kzahn=np.minimum.reduce([kegel(q,(.40,-.36,.60),(.42,-.02,.70),.07,.02)]+[kegel(q,(x_,-.36,.66-x_*.25),(x_,-.24,.68-x_*.25),.05,.03) for x_ in(.07,.2,.31)])
bart=np.minimum.reduce([kegel(q,(x_,-.80,.56-x_*.3),(x_*1.25,-1.24+x_*.3,.62-x_*.3),.075,.02) for x_ in(.0,.16,.32,.48)])
def gitterhaut(fest,name,flachton):                                                             # sichtbare Würfelseiten; Rückgabe je Schicht
    v=[];uv=[]; I=np.argwhere(fest); W=np.pad(fest,1)
    for a in range(3):
        for s in(-1,1):
            d=np.zeros(3,int); d[a]=s; j=I+1+d; frei=I[~W[j[:,0],j[:,1],j[:,2]]]; c=np.stack([ax[k][frei[:,k]] for k in range(3)],-1); b,e=(a+1)%3,(a+2)%3; h=VX/2
            for p_,q_ in((-1,-1),(1,-1),(1,1),(-1,1))[::s]: o=c.copy(); o[:,a]+=s*h; o[:,b]+=p_*h; o[:,e]+=q_*h; v.append((a,s,o))
    Q=[]; 
    for i in range(0,len(v),4): Q.append(np.stack([v[i+k][2] for k in range(4)],1))
    Q=np.concatenate(Q); return Q
def schicht(name,Q,lo,hi,art,ton=None):
    m=Q.mean(1); k=(m[:,1]>=lo)&(m[:,1]<hi); p=Q[k]
    if not len(p): return False
    n=len(p); v=p.reshape(-1,3); t=(np.array([(0,1,2),(0,2,3)])[None]+np.arange(n)[:,None,None]*4).reshape(-1,3)
    c=p.mean(1); hh=np.abs((np.floor(c[:,0]/VX)*12.9898+np.floor(c[:,1]/VX)*78.233+np.floor(c[:,2]/VX)*37.719)%1.0); u=np.clip(.12+.5*(c[:,2]+.6)/1.5+.24*hh+.14*(c[:,1]+.4)/2,.02,.98); uv=np.stack([u.repeat(4),np.full(4*n,.5 if ton is None else ton)],-1)
    dazu(name,v,t,uv,art); return True
rot=(kopf<0)|(ohr<0); gold=(horn<0)&~rot; glut=((zahn<0)|(auge<0)|(linien<0)); rot&=~glut; gold&=~glut
SCH=[-1.4,.02,.29,.56,.83,1.10,1.40,2.3]
QR,QG,QL=[gitterhaut(f_,0,0) for f_ in(rot,gold,glut)]; print("Würfel",rot.sum(),gold.sum(),glut.sum(),len(QR),len(QG),len(QL))
nr=0
for a_,b_ in zip(SCH[:-1],SCH[1:]):
    nr+=1; schicht("maske%d"%nr,QR,a_,b_,1); schicht("horn%d"%nr,QG,a_,b_,1); schicht("glut%d"%nr,QL,a_,b_,3)
kr=(kief<0); kg=((kzahn<0)); kb=(bart<0)&~kr; kr&=~kg
schicht("kiefer",gitterhaut(kr,0,0),-9,9,1); schicht("kieferzahn",gitterhaut(kg|kb,0,0),-9,9,3)

v,t=klotz(-.5,.5,-.5,.5,-.5,.5); dazu("wuerfel",v,t,plan_uv(v,1,1),3)
v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=3
P=np.array([(np.cos(a),np.sin(a),0) for a in np.arange(6)/6*2*np.pi+np.pi/6]); N=[stab(P[i]*.93,P[(i+1)%6]*.93,.03,.03,.005) for i in range(6)]; v,t=ver(*N); dazu("sechseck",v,t,plan_uv(v,1,1),3)

# ---------- Texturen ----------
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n
f=rausch2(n,n,1,20,20,6); r=np.random.default_rng(4); b=rampen(np.clip(.42+.10*f,0,1),[(0,'141624'),(.5,'2c3048'),(1,'525a7c')])
for i in range(8):                                                                             # Platten mit Fugen, Rohren, Schächten
    for j in range(8):
        k=r.uniform(-.10,.12); b[i*32:i*32+32,j*32:j*32+32]*=1+k
        if r.random()<.22:
            for q in range(5,28,4): b[i*32+q:i*32+q+2,j*32+5:j*32+27]*=.55
        elif r.random()<.2: b[i*32+10:i*32+22,j*32+10:j*32+22]=mische(b[i*32+10:i*32+22,j*32+10:j*32+22],C('7c84a8'),np.full((12,12),.4))
fu=np.maximum(np.clip(1-np.abs((X*8)%1-.02)*14,0,1),np.clip(1-np.abs((Y*8)%1-.02)*14,0,1)); b=mische(b,C('0a0a14'),fu*.75); st=np.clip(rausch2(n,n,5,3,60,3)-.6,0,1); tex("fassade",mische(b,C('0c0c16'),st*.35))
f=rausch2(n,n,7,34,34,6); f2=rausch2(n,n,8,2,2,2); nass=np.clip(.5+.7*f,0,1); b=rampen(np.clip(.34+.10*f2+.14*f,0,1),[(0,'07070f'),(.5,'0f0f1e'),(1,'222440')]); b=mische(b,C('1a1440'),nass*.5); ri=np.clip(1-np.abs(rausch2(n,n,9,30,30,4))*30,0,1); tex("asphalt",mische(b,C('06060c'),ri*.6))
y,x=(np.mgrid[0:64,0:64]+.5)/64; tex("maske_t",rampen(x,[(0,'2c0418'),(.25,'7c0828'),(.5,'d01838'),(.75,'ff4858'),(1,'ffa89c')])); tex("horn_t",rampen(x,[(0,'14102c'),(.35,'3c2c6c'),(.6,'7c58c0'),(.85,'c8a4ff'),(1,'ffffff')]))
y,x=(np.mgrid[0:64,0:64]+.5)/64; f=rausch2(64,64,11,1.5,16,3); tex("stahl",rampen(np.clip(.5+.13*f,0,1),[(0,'283048'),(.4,'5c6c94'),(.7,'a4b8e0'),(1,'f0f8ff')])); q=np.abs(((x*4+y*4)%1)-.5)*2; q2=np.abs(((x*4-y*4)%1)-.5)*2; tex("wickel",rampen(np.clip(.15+.5*np.maximum(q,q2),0,1),[(0,'0c0c18'),(.5,'242440'),(1,'5c5c94')])); tex("lack",rampen(np.clip(.4+.10*f,0,1),[(0,'10101c'),(.5,'20203c'),(1,'5060a0')]))
f=rausch2(64,64,12,10,10,3); tex("gleiter_t",rampen(np.clip(.5+.10*f+.3*(((x*3)%1)<.06),0,1),[(0,'1c2038'),(.5,'4c5884'),(1,'c0d0ff')]))
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(Y,X); ALT=.03
alpha("schein",np.clip(1-R_,0,1)**2.2); alpha("funkel",np.clip(np.clip(ALT/(np.abs(X)+.02)*(1-np.abs(Y))**3+ALT/(np.abs(Y)+.02)*(1-np.abs(X))**3,0,1)*np.clip(1.05-R_,0,1)*np.clip((.98-R_)*2.5,0,1)+np.clip(1-R_*3,0,1),0,1))
r=np.random.default_rng(8); s=np.zeros((n,n))
for i in range(60): a=r.uniform(-np.pi,np.pi); s+=np.exp(-(np.angle(np.exp(1j*(W_-a)))/r.uniform(.006,.03))**2)*np.clip(1-R_/r.uniform(.6,1),0,1)*r.uniform(.4,1)
alpha("strahlen",s*np.clip(R_*4,0,1)+np.clip(1-R_*3,0,1)); alpha("ring",np.clip(np.exp(-((R_-.88)/.035)**2)+.25*np.exp(-((R_-.66)/.03)**2),0,1)*(R_<.985)); alpha("scheibe",np.clip((.97-R_)*40,0,1))
h_=.86+.05*rausch2(n,n,90,40,40,6)-.20*np.clip(rausch2(n,n,91,34,34,3)*.8,0,1); rk=np.random.default_rng(5)
for _ in range(46):                                                                         # Mondkrater mit hellem Rand
    a_=rk.uniform(0,6.28); r_=.92*rk.uniform(0,1)**.5; g_=.02+.10*rk.uniform(0,1)**2.4; q_=np.hypot(X-r_*np.cos(a_),Y-r_*np.sin(a_))/g_; h_=h_-.15*np.clip(1-q_,0,1)**.5+.13*np.exp(-((q_-1.05)/.16)**2)
h_=np.clip(h_*(1-.25*np.clip(R_,0,1)**4),.2,1); T["mond"]=(h_[...,None]*np.array([255,255,255.]),np.clip((.97-R_)*50,0,1))
Y1,X1=(np.mgrid[0:128,0:8]+.5)/[[[128]],[[8]]]; alpha("verlauf",np.clip(Y1**1.4,0,1)); Y1,X1=(np.mgrid[0:128,0:64]+.5)/[[[128]],[[64]]]; u=np.abs(X1*2-1); alpha("aura",(np.clip(1-u,0,1)**2.6*.8+np.exp(-(u/.10)**2)*.7)*np.clip(np.minimum(Y1,1-Y1)*9,0,1))
f=rausch2(n,n,33,30,26,6); alpha("dunst",np.clip((.55+.28*f)*np.clip(1.05-R_*1.05,0,1)**.8,0,1)*np.clip((1-R_)*5,0,1))
Y2,X2=(np.mgrid[0:256,0:64]+.5)/[[[256]],[[64]]]; u=np.abs(X2*2-1); f=rausch2(256,64,14,9,2.0,3); alpha("spiegel",np.clip((1-u)**1.5*(.55+.42*f)*np.clip(1-Y2,0,1)**1.1*np.clip(Y2*14,0,1),0,1))   # Spiegelung auf nassem Asphalt
Y2,X2=(np.mgrid[0:128,0:64]+.5)/[[[128]],[[64]]]; b_=.10+.40*Y2; alpha("lichtstrahl",np.clip(1-np.abs(X2-.5)/b_,0,1)**1.2*np.clip(1-Y2,0,1)**1.1*np.clip(Y2*20,0,1)*.7)
alpha("pixel",np.clip(np.minimum(1-np.abs(X),1-np.abs(Y))*14,0,1)*(.75+.25*(np.maximum(np.abs(X),np.abs(Y))>.7)))
g_=np.maximum(np.clip(1-np.abs(((X+1)*4)%1-.5)*2*0-np.minimum((X+1)*4%1,1-(X+1)*4%1)*22,0,1),np.clip(1-np.minimum((Y+1)*4%1,1-(Y+1)*4%1)*22,0,1)); alpha("raster",np.clip(g_*np.clip((1-R_)*2.2,0,1),0,1))
def hexd(x,y): q=np.array([1,1.7320508]); p=np.stack([x,y],-1); a=np.mod(p,q)-q/2; b=np.mod(p-q/2,q)-q/2; c=np.where((a**2).sum(-1,keepdims=True)<(b**2).sum(-1,keepdims=True),a,b); c=np.abs(c); return .5-np.maximum(c@np.array([.5,.8660254]),c[...,0])
h_=hexd(X*7,Y*7); alpha("hexwelle",np.clip(np.clip(1-h_*12,0,1)*np.exp(-((R_-.72)/.20)**2)*1.1+.30*np.exp(-((R_-.90)/.035)**2)*3*(R_<.97),0,1)*(R_<.985))
def bild(b,h,fk,glanz=5,k=2):                                                                   # mit PIL gezeichnet, mit Neonschein
    im=Image.new("L",(b*k,h*k),0); fk(ImageDraw.Draw(im),k); m=np.array(im.resize((b,h),Image.LANCZOS))/255.; return np.clip(m+.75*G(m,glanz)+.4*G(m,glanz*.4),0,1)
def ziel(d,k):
    for sx in(0,1):
        for sy in(0,1): x,y=(14+228*sx)*k,(14+228*sy)*k; dx,dy=(1-2*sx)*56*k,(1-2*sy)*56*k; d.line([(x+dx,y),(x,y),(x,y+dy)],fill=255,width=9*k)
    d.ellipse([88*k,88*k,168*k,168*k],outline=230,width=5*k); [d.line([(128+math.cos(a)*30)*k,(128+math.sin(a)*30)*k,(128+math.cos(a)*62)*k,(128+math.sin(a)*62)*k],fill=255,width=5*k) for a in(0,1.5708,3.1416,4.7124)]; d.polygon([(118*k,206*k),(138*k,206*k),(128*k,192*k)],fill=255)
import math
alpha("ziel",bild(256,256,ziel,3))
def hud(d,k):
    for r_,w in((120,3),(104,7),(78,2)): d.ellipse([(128-r_)*k,(128-r_)*k,(128+r_)*k,(128+r_)*k],outline=170 if w!=7 else 60,width=w*k)
    for a0,a1 in((10,70),(130,165),(200,290)): d.arc([24*k,24*k,232*k,232*k],a0,a1,fill=255,width=7*k)
    for i in range(72): a=i/72*6.2832; l=12 if i%6==0 else 5; d.line([(128+math.cos(a)*(94-l))*k,(128+math.sin(a)*(94-l))*k,(128+math.cos(a)*94)*k,(128+math.sin(a)*94)*k],fill=255,width=2*k)
alpha("hud",bild(256,256,hud,3))
# Neonschrift: erfundene Zeichen aus Röhren
def zeichen(d,k,cx,cy,g,r_,w,voll=255):
    P=[(-.9,-.9),(0,-.9),(.9,-.9),(-.9,-.15),(0,-.15),(.9,-.15),(-.9,.9),(0,.9),(.9,.9),(-.45,.3),(.45,.3)]; pt=lambda i:((cx+P[i][0]*g)*k,(cy+P[i][1]*g)*k)
    muster=[[(0,2),(1,7),(3,5)],[(0,2),(2,6),(4,8)],[(0,6),(0,2),(2,8),(3,5)],[(1,4),(3,5),(5,8),(4,6)],[(0,2),(4,7),(3,5),(6,8)],[(0,3),(3,5),(2,8),(9,10)],[(1,6),(3,5),(4,8)],[(0,2),(3,5),(5,7),(1,4)],[(0,6),(6,8),(1,4),(2,5)],[(0,2),(0,6),(6,8),(2,8),(1,7)],[(3,5),(1,7),(9,6),(10,8)],[(0,3),(2,5),(1,4),(5,7),(7,6)]]
    for a,b in muster[int(r_.integers(0,len(muster)))]: d.line([pt(a),pt(b)],fill=voll,width=int(w*k),joint="curve"); [d.ellipse([q[0]-w*k/2,q[1]-w*k/2,q[0]+w*k/2,q[1]+w*k/2],fill=voll) for q in(pt(a),pt(b))]
def hochschild(seed,n_):
    r_=np.random.default_rng(seed)
    def f(d,k):
        d.rounded_rectangle([5*k,5*k,59*k,251*k],8*k,outline=190,width=3*k)
        for i in range(n_): zeichen(d,k,32,30+(256-28)/n_*(i+.42),(256-30)/n_*.40 if n_>4 else 19,r_,4.4)
    return bild(64,256,f,4,3)
for i,m_ in enumerate((4,5,4,6)): alpha("schild%d"%(i+1),hochschild(20+i*7,m_))
def querschild(seed,art):
    r_=np.random.default_rng(seed)
    def f(d,k):
        d.rounded_rectangle([4*k,4*k,252*k,92*k],10*k,outline=200,width=3*k)
        if art==0:                                                                             # Suppenschale mit Dampf
            d.pieslice([14*k,8*k,84*k,78*k],0,180,outline=255,width=5*k); d.line([(10*k,43*k),(88*k,43*k)],fill=255,width=5*k); [d.arc([(26+18*i)*k,12*k,(38+18*i)*k,38*k],90 if i%2 else -90,270 if i%2 else 90,fill=255,width=4*k) for i in range(3)]; d.line([(66*k,40*k),(92*k,14*k)],fill=255,width=4*k); [zeichen(d,k,122+44*i,48,17,r_,4.6) for i in range(3)]
        elif art==1:                                                                           # Katzenkopf
            d.line([(20*k,74*k),(18*k,20*k),(36*k,34*k),(62*k,34*k),(80*k,20*k),(78*k,74*k),(20*k,74*k)],fill=255,width=5*k,joint="curve"); [d.ellipse([(x_-5)*k,48*k,(x_+5)*k,62*k],fill=255) for x_ in(36,62)]; d.line([(44*k,66*k),(49*k,70*k),(54*k,66*k)],fill=255,width=3*k); [zeichen(d,k,122+44*i,48,17,r_,4.6) for i in range(3)]
        else:                                                                                  # Blitz
            d.line([(54*k,12*k),(26*k,52*k),(48*k,52*k),(36*k,84*k),(74*k,40*k),(50*k,40*k),(54*k,12*k)],fill=255,width=5*k,joint="curve"); [zeichen(d,k,122+44*i,48,17,r_,4.6) for i in range(3)]
    return bild(256,96,f,4,3)
for i in range(3): alpha("tafel%d"%(i+1),querschild(60+i,i))
def auge(d,k):                                                                                  # Leuchtwand: ein Auge, das zuschaut
    d.line([(10*k,70*k),(60*k,28*k),(128*k,14*k),(196*k,28*k),(246*k,70*k)],fill=255,width=9*k,joint="curve"); d.line([(28*k,84*k),(80*k,112*k),(128*k,118*k),(176*k,112*k),(228*k,84*k)],fill=230,width=5*k,joint="curve")
    d.ellipse([84*k,22*k,172*k,110*k],outline=255,width=6*k); d.ellipse([104*k,42*k,152*k,90*k],outline=200,width=5*k); d.ellipse([117*k,55*k,139*k,77*k],fill=255); d.ellipse([140*k,36*k,154*k,50*k],fill=255)
    for i in range(24): a=i/24*6.2832; d.line([(128+math.cos(a)*30)*k,(66+math.sin(a)*30)*k,(128+math.cos(a)*40)*k,(66+math.sin(a)*40)*k],fill=170,width=3*k)
    for i in range(7): x=28+i*33; d.line([(x*k,(58-22*math.sin(i/6*3.14))*k),((x-10+i*3)*k,(40-30*math.sin(i/6*3.14))*k)],fill=255,width=5*k)
m=bild(256,128,auge,4,3); m*=.72+.28*(np.arange(128)[:,None]%4<2); alpha("auge",m)
def code(d,k):
    r_=np.random.default_rng(5)
    for i in range(8):
        h=r_.integers(4,16); y0=r_.integers(0,8)
        for j in range(h): zeichen(d,k,8+16*i,8+16*((y0+j)%16),5.2,r_,1.7,int(90+165*j/h))
alpha("code",bild(128,256,code,1.5,4))
r=np.random.default_rng(6); s=np.zeros((128,64)); 
for i in range(26): y0=r.integers(0,126); h=r.integers(1,7); x0=r.integers(-20,50); s[y0:y0+h,max(x0,0):x0+r.integers(10,64)]=r.uniform(.3,1)
alpha("stoerung",s); 
def hiebbild(): a=np.arctan2(-(Y+.0),X); rr=np.hypot(X,Y*1.0); w=np.clip((a+.25)/(np.pi+.5),0,1)*(Y<.25); aussen_=.95; dicke=.34*np.clip(np.sin(np.pi*np.clip(w,0,1)),0,1)**.8+.004; q=(aussen_-rr)/dicke; return np.where((q>0)&(q<1)&(Y<.24),np.clip(np.clip(1-q,0,1)**1.4*1.1+np.exp(-(q/.07)**2),0,1),0)*np.clip(w*6,0,1)*np.clip((1-w)*6,0,1)
alpha("hieb",G(hiebbild(),.7))
if __name__=="__main__":
    schreiben(tuple(k for k in M if k[:4] in("mask","horn","kief","turm") or k=="strasse"))
    if len(sys.argv)>1:
        B_=[]; 
        for k,(rgb,al) in T.items():
            h,w=rgb.shape[:2]; a=np.ones((h,w)) if al is None else al; im=Image.fromarray(np.clip(rgb*a[...,None],0,255).astype('uint8')); im.thumbnail((180,180)); q=Image.new("RGB",(186,200),(40,40,48)); q.paste(im,(3,16)); ImageDraw.Draw(q).text((3,2),k,fill=(255,255,255)); B_.append(q)
        S=Image.new("RGB",(186*10,200*((len(B_)+9)//10))); [S.paste(b,(i%10*186,i//10*200)) for i,b in enumerate(B_)]; S.save(sys.argv[1])
