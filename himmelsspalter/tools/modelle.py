"""Erzeugt alle Modelle und Texturen von „Himmelsspalter“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
from grund import *
from scipy.spatial import cKDTree
def alpha(name,a): T[name]=(np.ones(a.shape+(3,))*255,np.clip(a,0,1))
def rausch2(h,w,seed,sx,sy,okt=5):                                                              # Wolkenrauschen, kachelbar; Mittel 0, Streuung 1
    r=np.random.default_rng(seed); o=0; g=1
    for k in range(okt): a=G(r.normal(size=(h,w)),(sy/2**k,sx/2**k),mode='wrap'); o=o+g*a/a.std(); g*=.55
    return o/o.std()
def beulen(x,z,seed,n,r0,r1,weit=(1,2),per=2.):                                                  # Haufenwolke: Höhe der obersten Kugelkappe an jeder Stelle, in z kachelbar
    g=np.random.default_rng(seed); c=np.c_[g.uniform(-.15,weit[0]+.15,n),g.uniform(-weit[1]/2,weit[1]/2,n)]; r=g.uniform(r0,r1,n); o=np.zeros(x.shape)
    for d in(-per,0,per):
        for (a,b),q in zip(c,r):
            if abs(b+d)>weit[1]/2+q: continue
            k=1-((x-a)**2+(z-b-d)**2)/q**2; o=np.maximum(o,q*np.sqrt(np.clip(k,0,None)))
    return o
def flaeche(F,nu,nv,uvf): v,t,uv=gitter(F,nu,nv); return v,t,uvf(v,uv)

# ---------- Basaltsäulen ----------
def sechseck(cx,cz,r,y0,y1,dr=0.,fase=.10):                                                      # Säule mit gebrochener Oberkante
    w=np.arange(6)/6*2*np.pi+dr; k=lambda q,y:np.stack([cx+q*np.cos(w),np.full(6,y),cz+q*np.sin(w)],-1); v=np.r_[k(r,y0),k(r,y1-fase*r),k(r*(1-fase),y1),[[cx,y1,cz]]]; i=np.arange(6); j=(i+1)%6
    t=np.r_[np.c_[i,i+6,j+6],np.c_[i,j+6,j],np.c_[i+6,i+12,j+12],np.c_[i+6,j+12,j+6],np.c_[i+12,np.full(6,18),j+12]]; return v,t
def saeulen(name,seed,rad,r,hoehe,unten,k=9.):                                                    # hoehe(x,z,zufall) -> Oberkante oder None
    g=np.random.default_rng(seed); P=[]; q=int(rad/r)+2
    for a in range(-q,q+1):
        for b in range(-q,q+1):
            x=r*1.732*(a+b/2); z=r*1.5*b; h=hoehe(x,z,g)
            if h is not None: P.append(sechseck(x,z,r*.985,unten,h,np.pi/6))
    v,t=ver(*P); v=v[t].reshape(-1,3); t=np.arange(len(v)).reshape(-1,3); n=np.cross(v[1::3]-v[::3],v[2::3]-v[::3]); n/=np.linalg.norm(n,axis=1)[:,None]+1e-9; n=np.repeat(n,3,0)
    m=(v*n).sum(1); fl=np.abs(n[:,1])>.6; seite=v[:,0]*n[:,2]-v[:,2]*n[:,0]; uv=np.where(fl[:,None],v[:,[0,2]]/k,np.stack([(seite+m*.7)/k,-v[:,1]/k],-1)); dazu(name,v,t,uv,1)
    AO[name]=np.clip(np.where(fl,1.,.50+.50*np.clip((v[:,1]-unten)/(v[:,1].max()-unten),0,1)),.3,1)
def fels(x,z,g):
    d=np.hypot(x,z*1.0)
    if d<5.6: return g.uniform(-.05,.0) if d>.1 else 0.
    if d<12: return -.9*((d-5)/1.6)**1.25*g.uniform(.6,1.35)-.2
    return -14+g.uniform(-3,5) if d<15 and g.random()<.7 else None
saeulen("fels",3,16,1.15,fels,-34)
def insel(x,z,g):
    d=np.hypot(x,z)
    if d<27: return g.uniform(-.12,.0)
    if d<36: return -.8*((d-26)/2.)**1.3*g.uniform(.5,1.4)-.3
    return None
saeulen("insel",5,37,2.1,insel,-34,14.)
for j,(sd,hh) in enumerate(((7,1.),(8,.7),(9,.85))):                                              # hohe Säulengruppen
    saeulen(f"klippe{j+1}",sd,1.02,.115,lambda x,z,g:(hh*(1.25-1.15*np.hypot(x*1.1+.1*j,z)**1.3)+g.uniform(-.16,.12)) if np.hypot(x,z)<.95 else None,-.6,.62)

# ---------- Schwert: Griff im Ursprung, Klinge nach -Y ----------
LG=5.4; Y0=-.86                                                                                    # Länge der Klinge, Beginn unter der Parierstange
def breite(s): return np.interp(s,[0,.03,.10,.55,.80,.92,1],[.40,.36,.30,.285,.27,.19,.004])
def dicke(u): a=np.abs(u); return np.where(a<.30,.052+.10*np.clip(a/.30,0,1)**3*.35,.088*(1-((a-.30)/.70)**1.25)+.003)
SCHNITT=[(0,0),(.17,.22),(.36,-.30),(.56,.26),(.75,-.24),(1,0)]                                    # Bruchlinien (Ort, Schräge)
def stueck(a,b):
    def F(U,W):                                                                                    # U läuft einmal um den Querschnitt, W von Schnitt a nach b
        p=U*4; u=np.where(p<2,p-1,3-p); vorn=p<2; s=(a[0]+(b[0]-a[0])*W); q=s+(a[1]*(1-W)+b[1]*W)*u*.085; q=np.clip(q,0,1); x=u*breite(q); z=dicke(u)*np.clip(breite(q)/.27,0,1.15)*np.where(vorn,1,-1)*np.where(np.abs(u)>.9999,0,1); return np.stack([x,Y0-LG*q,z],-1)
    v,t,uv=gitter(F,48,24); p=uv[:,0]*4; u=np.where(p<2,p-1,3-p); n=25; r1,r2=np.arange(49)*n,np.arange(49)*n+24; o=[]
    for r in(r1,r2): c=len(v)+len(o); m=v[r].mean(0); o.append(m); t=np.r_[t,np.c_[r[:-1],r[1:],np.full(48,c)]]
    v=np.r_[v,o]; uv=np.stack([np.r_[u,0,0]*.5+.5,-(v[:,1]-Y0)/LG],-1); return v,putz(v,t),uv
for i in range(5): v,t,uv=stueck(SCHNITT[i],SCHNITT[i+1]); dazu(f"klinge{i+1}",v,t,uv)
STUECK=[Y0-LG*(SCHNITT[i][0]+SCHNITT[i+1][0])/2 for i in range(5)]
y=Y0-LG*np.linspace(0,.985,30); v,t=klinge_(y,np.interp(np.linspace(0,1,30),[0,.85,1],[.15,.13,.01]),np.full(30,.040)); dazu("kern",v,t,np.zeros((len(v),2)))
RUNEN=[[(0,0,0,1),(0,.95,.5,.7),(0,.65,.5,.4)],[(0,0,0,1),(0,1,.5,.75),(.5,.75,.5,0)],[(0,0,0,1),(0,.8,.45,.5),(.45,.5,0,.2)],[(0,0,0,1),(0,1,.5,.7),(0,.7,.5,.4),(0,.35,.5,.05)],[(0,0,.5,1),(.5,0,0,1)],[(.25,0,.25,1),(.25,.95,0,.6),(.25,.95,.5,.6)],[(0,0,0,1),(.5,0,.5,1),(0,.62,.5,.38)],[(.25,0,.25,1),(.02,.7,.48,.3)],[(.5,1,.05,.66),(.05,.66,.45,.34),(.45,.34,0,0)],[(0,0,0,1),(0,1,.45,.72),(.45,.72,0,.5),(0,.5,.45,.25),(.45,.25,0,0)],[(0,0,0,1),(.5,0,.5,1),(0,1,.5,.5),(.5,1,0,.5)],[(.25,1,0,.62),(.25,1,.5,.62),(0,.62,.5,.1),(.5,.62,0,.1)]]
for i in range(9):                                                                                 # leuchtende Runen, beide Seiten
    P=[]; k=RUNEN[i]; y=Y0-LG*(.075+.092*i)
    for a,b,c,d in k:
        for s in(-1,1): P.append(stab(((a-.25)*.26*s,y-.15+b*.30,s*.062),((c-.25)*.26*s,y-.15+d*.30,s*.062),.017,.014,.004))
    v,t=ver(*P); dazu(f"rune{i+1}",v,t,np.zeros((len(v),2)))
# Parierstange: gespreizte Adlerschwingen
P=[]
for s in(-1,1):
    for i in range(6):
        w=np.radians(4+15*i); l=1.42-.15*i; q=np.linspace(0,1,14); br=np.interp(q,[0,.25,.8,1],[.05,.105,.085,.004]); v,t=klinge_(q*l,br,np.full(14,.055)*np.interp(q,[0,1],[1,.35])); dr=rz(-(90-np.degrees(w)*.62+6)*s); v=v@dr.T; v[:,1]-=.18*(np.abs(v[:,0])/1.4)**2*0; v=v+[s*.10,-.66-.045*i,0]; P.append((v,aussen(v,t)))
P+=[quader((.30,.15,.17),.05,(0,-.70,0)),quader((.17,.13,.145),.04,(0,-.90,0),None,1.2),dreh([(.001,.60),(.10,.60),(.13,.66),(.10,.72),(.001,.72)],20),dreh([(.001,.72),(.17,.76),(.235,.90),(.20,1.05),(.09,1.12),(.001,1.13)],24),dreh([(.105,-.56),(.135,-.53),(.105,-.49)],20)]
v,t=ver(*P); dazu("beschlag",v,t,np.stack([v[:,0]*.9+v[:,1]*.35,-v[:,1]*.9],-1))
v,t=dreh([(.10,-.56)]+[(.098+.012*np.sin(i*1.9),-.54+i*.04) for i in range(29)]+[(.10,.62)],20); v[:,0]*=.92; dazu("griff",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/6.283*2+v[:,1]*1.6,v[:,1]*2],-1))
v,t,uv=gitter(kugel,16,12); e1=lage((v*[.10,.12,.10],putz(v,t)),None,(0,-.70,.12)); e2=lage(e1,ry(180)); e3=lage((v*[.10,.10,.10],putz(v,t)),None,(0,.91,.17)); e4=lage(e3,ry(180)); v,t=ver(e1,e2,e3,e4); dazu("edelstein",v,t,np.zeros((len(v),2)))
# Riesenklinge aus Licht: Länge 1, Breite 1, Spitze +Y
q=np.r_[np.linspace(0,.8,10),np.linspace(.82,1,12)]; v,t=klinge_(q,.5*np.interp(q,[0,.04,.80,.92,1],[.35,1,.92,.62,.0]),.16*np.interp(q,[0,.8,1],[1,.9,.02])); dazu("lichtklinge",v,t,np.zeros((len(v),2)))
# Schwert aus Licht für den Regen: Spitze -Y im Ursprung, Länge 1
q=np.linspace(0,1,12); kl=klinge_(q*.78,.050*np.interp(q,[0,.16,1],[.02,.85,1]),np.full(12,.018)); P=[kl,dreh([(.001,.80),(.014,.80),(.014,.95),(.001,.95)],8),dreh([(.001,.95),(.026,.97),(.001,1.0)],8)]
for s in(-1,1):
    for i in range(3): qq=np.linspace(0,1,6); v,t=klinge_(qq*(.17-.03*i),np.interp(qq,[0,.4,1],[.014,.020,.001]),np.full(6,.010)); P.append(lage((v,t),rz(-(74-20*i)*s),(0,.785,0)))
v,t=ver(*P); dazu("lichtschwert",v,t,np.zeros((len(v),2)))

# ---------- Wolkendecke: eine Hälfte, x 0..1 (0 = Risskante), z -1..1, unten Beulen, oben Wolkenmeer ----------
def decke(name,seed,nu,nz):
    zz=np.linspace(-1,1,nz+1); g=np.random.default_rng(seed); kante=.035*np.sin(zz*np.pi*3+1)+.022*np.sin(zz*np.pi*7+2)+.012*np.sin(zz*np.pi*17)
    n1,n2,n3=int(nu*.52),int(nu*.16),nu-int(nu*.52)-int(nu*.16); V_=[]; H_=[]
    xs=np.linspace(1,0,n1+1)[:-1]**1.35; X,Z=np.meshgrid(xs,zz,indexing='ij'); h=np.maximum(beulen(X,Z,seed,70,.10,.24),beulen(X,Z,seed+1,420,.035,.085)*1.05); m=np.clip(X/.05,0,1)**.5; V_.append(np.stack([X+kante*(1-X)**4,-.030-h*.78*(.45+.55*m),Z],-1)); H_.append(h/.24)
    w=np.linspace(0,np.pi,n2+1)[:-1]; W_,Z=np.meshgrid(w,zz,indexing='ij'); h=beulen(W_/np.pi*.3,Z,seed+2,260,.05,.12,(.3,2)); r=.030+h*.42; V_.append(np.stack([kante-r*np.sin(W_)*1.5,-r*np.cos(W_)*1.1,Z],-1)); H_.append(h/.12)
    xs=np.linspace(0,1,n3+1)**1.35; X,Z=np.meshgrid(xs,zz,indexing='ij'); h=np.maximum(beulen(X,Z,seed+4,60,.10,.22),beulen(X,Z,seed+5,360,.035,.085)*1.05); m=np.clip(X/.05,0,1)**.5; V_.append(np.stack([X+kante*(1-X)**4,.030+h*.95*(.45+.55*m),Z],-1)); H_.append(h/.22)
    v=np.concatenate(V_); H=np.concatenate(H_); v=np.stack([G(v[...,i],(.45,.45),mode='nearest') for i in range(3)],-1); a,b=v.shape[:2]; ix=np.arange(a*b).reshape(a,b); f=np.stack([ix[:-1,:-1],ix[1:,:-1],ix[1:,1:],ix[:-1,1:]],-1).reshape(-1,4); t=np.r_[f[:,[0,1,2]],f[:,[0,2,3]]]; p=v.reshape(-1,3)
    nn=normalen(p,t); unten=(np.arange(len(p))//b)<n1*.8; t=t if nn[unten][:,1].mean()<0 else t[:,::-1]; L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(v.mean(1),axis=0),axis=1))]
    dazu(name,p,t,np.stack([np.repeat(L,b)*2.2,np.tile(zz,a)*2.2],-1)); AO[name]=np.clip(.40+.66*G(H,(.4,.4)).ravel()**.8,.3,1)
decke("decke",11,86,112)
# einzelne Haufenwolke
def puff(seed,n=26):
    g=np.random.default_rng(seed); c=np.c_[g.normal(0,.42,n),np.abs(g.normal(0,.20,n))-.05,g.normal(0,.26,n)]; r=.40*np.exp(-np.linalg.norm(c*[.8,1.6,1],axis=1)*.9)*g.uniform(.75,1.15,n)
    def f(P): d=np.full(P.shape[:-1],9.); 
    d=lambda P: __import__("functools").reduce(lambda a,b: sm(a,b,.045),[np.linalg.norm(P-q,axis=-1)-s for q,s in zip(c,r)]); f2=lambda P: np.maximum(d(P),-(P[...,1]+.16)*.9)
    return netz(f2,(-1.6,-.35,-1.1),(1.6,1.1,1.1),.036,6500)
for i in(1,2): v,t=puff(i*7); n=normalen(v,t); dazu(f"wolke{i}",v,t,np.stack([v[:,0]*.9+v[:,2]*.6,-v[:,1]*1.1],-1)); AO[f"wolke{i}"]=np.clip(.82+.22*n[:,1]+.20*(v[:,1]),.62,1)

# ---------- Meer: Hälfte x 0..1, z -1..1 (in z kachelbar) ----------
def wellen_(X,Z,k=1.):
    r=np.random.default_rng(4); o=0
    for i in range(22): a=int(r.integers(1,13)); b=r.normal(0,8); p=r.uniform(0,6.28); m=np.hypot(a*np.pi,b); s=np.sin(a*np.pi*Z+b*X+p); o=o+(1-np.abs(s))**1.6*2.0/m**.95
    return (o-o.mean())
def meer(nu,nz):
    X,Z=np.meshgrid(np.linspace(0,1,nu+1)**1.5,np.linspace(-1,1,nz+1),indexing='ij'); h=wellen_(X,Z); h=h/np.abs(h).max(); v=np.stack([X,h*(.0+1.*np.clip(X/.03,0,1)),Z],-1).reshape(-1,3); a,b=X.shape; ix=np.arange(a*b).reshape(a,b); f=np.stack([ix[:-1,:-1],ix[1:,:-1],ix[1:,1:],ix[:-1,1:]],-1).reshape(-1,4); t=np.r_[f[:,[0,2,1]],f[:,[0,3,2]]]
    if normalen(v,t)[:,1].mean()<0: t=t[:,::-1]
    dazu("meer",v,t,np.stack([X.ravel()*7,Z.ravel()*7],-1)); AO["meer"]=np.clip(.60+.45*h.ravel(),.35,1)
meer(84,110)
def kaemme(name,hoch,unter):                                                                        # weiße Schaumkronen auf den höchsten Wellen
    nx,nz=520,1040; X,Z=np.meshgrid(np.linspace(0,1,nx)**1.5,np.linspace(-1,1,nz),indexing='ij'); h=wellen_(X,Z); f0=np.meshgrid(np.linspace(0,1,85)**1.5,np.linspace(-1,1,111),indexing='ij'); top=np.abs(wellen_(*f0)).max(); h=h/top; rs=np.random.default_rng(3); q=G(rs.normal(size=h.shape),(2.2,3.)); q/=q.std(); m=(h+.05*q)>hoch
    from skimage.measure import approximate_polygon; import mapbox_earcut as ec; from scipy.interpolate import RegularGridInterpolator as RI
    H0=wellen_(*f0)/top*(.0+1.*np.clip(f0[0]/.03,0,1)); hf=RI((np.linspace(0,1,85),np.linspace(-1,1,111)),H0,bounds_error=False,fill_value=None); V_,T_,o=[],[],0
    for c in find_contours(np.pad(G(m.astype(float),1.1),1),.5):
        c=approximate_polygon(c-1,.3)[:-1]
        if len(c)<4 or abs(.5*np.sum(c[:,1]*np.roll(c[:,0],-1)-np.roll(c[:,1],-1)*c[:,0]))<unter: continue
        t=ec.triangulate_float64(c.astype(float),np.array([len(c)],dtype=np.uint32)).reshape(-1,3).astype(int); a=np.clip(c[:,0]/(nx-1),0,1); z=np.clip(c[:,1]/(nz-1)*2-1,-1,1); y=hf(np.c_[a,z]); v=np.c_[a**1.5,y+.035,z]; n=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,1]; t=np.where((n<0)[:,None],t[:,::-1],t); u=np.r_[v,v-[0,.05,0]]; V_.append(u); T_.append(np.r_[t,t[:,::-1]+len(v)]+o); o+=len(u)
    v,t=np.concatenate(V_),np.concatenate(T_); print("Kämme",len(t)); t=t[:20000]; dazu(name,v,t,np.zeros((len(v),2)))
kaemme("kamm",.50,14)
def wand(nz):                                                                                       # aufgetürmte Wasserwand: Innenseite bei x=0, Kamm rollt nach innen, z kachelbar
    P=np.array([(.30,-.75),(.16,-.45),(.06,-.12),(.02,.20),(.0,.46),(-.03,.68),(-.10,.85),(-.20,.93),(-.30,.92),(-.35,.85),(-.33,.80),(-.27,.86),(-.18,.99),(-.06,1.05),(.08,1.00),(.22,.80),(.40,.48),(.66,.18),(1.,.0)]); from scipy.interpolate import make_interp_spline
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; q=np.linspace(0,s[-1],64); K=make_interp_spline(s,P,k=3)(q); zz=np.linspace(-1,1,nz+1); a_=lambda *k: sum(g*np.sin(zz*np.pi*f+p) for f,g,p in k)
    hoch=1+a_((3,.07,0),(5,.06,1),(11,.045,2),(23,.03,3)); roll=a_((4,.30,1),(9,.25,2),(17,.22,0)); rn=a_((6,.012,0),(13,.010,1),(29,.008,2)); V_=[]
    for j in range(nz+1): y=K[:,1]*np.where(K[:,1]>0,hoch[j],1); x=K[:,0]+np.where(K[:,0]<0,K[:,0]*roll[j],0)+rn[j]*np.clip(K[:,1]+.5,0,1); V_.append(np.stack([x,y,np.full(len(K),zz[j])],-1))
    v=np.stack(V_,1); a,b=v.shape[:2]; ix=np.arange(a*b).reshape(a,b); f=np.stack([ix[:-1,:-1],ix[1:,:-1],ix[1:,1:],ix[:-1,1:]],-1).reshape(-1,4); t=np.r_[f[:,[0,1,2]],f[:,[0,2,3]]]; p=v.reshape(-1,3); n=normalen(p,t); m=(np.repeat(np.arange(a),b)>6)&(np.repeat(np.arange(a),b)<18)
    t=t if n[m][:,0].mean()<0 else t[:,::-1]; dazu("wand",p,t,np.stack([np.tile(zz,a)*6,np.repeat(q/s[-1],b)],-1)); AO["wand"]=np.clip(.52+.5*np.clip(p[:,1],0,1),.4,1)
    g=np.random.default_rng(6); ku=dreh([(.001,1),(.707,.707),(1,0),(.707,-.707),(.001,-1)],9); Q=[]                                     # Schaum auf dem Kamm
    for _ in range(210): j=int(g.integers(nz)); i=int(np.clip(g.normal(25,6),14,40)); r=g.uniform(.007,.019); Q.append(lage(ku,None,v[i,j]+g.normal(0,.018,3)*[1,1,.3],(r,r*1.2,r*.085)))
    w,t=ver(*Q); dazu("kammschaum",w,t,np.zeros((len(w),2)))
wand(120)
for j,(sd,za) in enumerate(((3,17),(8,23))):                                                        # Wasserfontäne beim Einschlag
    g=np.random.default_rng(sd); n=za*8; w=np.arange(n)/n*2*np.pi; ph=g.uniform(-.25,.25,za); hh=np.where(g.uniform(size=za)<.4,g.uniform(.75,.95,za),g.uniform(.35,.65,za)); za_=np.zeros(n)
    for i in range(za): d_=np.abs((w-(i+.5+ph[i])/za*2*np.pi+np.pi)%(2*np.pi)-np.pi)*za/2; za_=np.maximum(za_,hh[i]*np.clip(1-d_/1.35,0,1)**1.35)
    H=.52+.78*za_; pr=np.linspace(0,1,12); aus=lambda q,h:.60+.07*q+.42*(q*h)**2.2; si=lambda y:y-.13*np.maximum(y-.55,0)*np.maximum(y,0)**3; dk=lambda q:.042*(1-.72*q**1.5)
    vs=np.stack([np.stack([(aus(q,H)+s*dk(q))*np.sin(w),si(q*H),(aus(q,H)+s*dk(q))*np.cos(w)],-1) for s,Q in((1,pr),(-1,pr[::-1])) for q in Q]); k=len(vs); ix=np.arange(k*n).reshape(k,n); A,B_=ix,np.roll(ix,-1,0); f=np.stack([A,B_,np.roll(B_,-1,1),np.roll(A,-1,1)],-1).reshape(-1,4); T1=np.r_[f[:,[0,1,2]],f[:,[0,2,3]]]; v=vs.reshape(-1,3)
    dazu(f"krone{j+1}",v,aussen(v,T1),np.stack([np.tile(w/(2*np.pi)*(5+j),k),1-np.clip(np.repeat(np.r_[pr,pr[::-1]],n)*np.tile(H,k)/1.45,0,1)*.60],-1)); AO[f"krone{j+1}"]=np.clip(.5+.5*v[:,1],0,1)
for i in range(3): r=np.random.default_rng(50+i); huelle(f"stein{i+1}",60+i,16,(1,.8,.9))
v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=3
v,t=quader((.5,.5,.5),.03); dazu("platte",v,t,np.stack([v[:,0]*8,v[:,2]*8],-1)); v,t=dreh([(.001,1.7),(.05,1.25),(.13,.80),(.30,.35),(.42,-.05),(.40,-.40),(.24,-.66),(.001,-.75)],10); dazu("tropfen",v,t,plan_uv(v,1,1))

# ---------- Texturen ----------
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n; f=rausch2(n,n,1,40,40,6); f2=rausch2(n,n,2,5,40,4); b=rampen(np.clip(.46+.13*f+.09*f2,0,1),[(0,'10141c'),(.4,'333c4a'),(.7,'606c7c'),(1,'a4b0ba')]); ri=np.clip(1-np.abs(rausch2(n,n,3,26,26,4))*13,0,1); tex("basalt",mische(b,C('07090e'),ri*.6))
Y,X=(np.mgrid[0:384,0:96]+.5)/[[[384]],[[96]]]; u=np.abs(X*2-1); w=rausch2(384,96,5,10,26,4); dam=np.sin((Y*34+w*.75+u*2.2)*2*np.pi/2.)
s=np.where(u<.30,.34+.05*w+.10*np.clip(u/.3,0,1),.55+.09*dam*(u<.72)+.05*w); s=np.where(u>.74,.80+.05*w,s)+.35*np.exp(-((u-.74)/.018)**2)+.25*np.exp(-((u-.31)/.02)**2)-.25*np.exp(-((u-.27)/.03)**2); tex("klinge",rampen(np.clip(s,0,1),[(0,'121a2c'),(.35,'44587a'),(.62,'93abc8'),(.85,'dbe8f4'),(1,'ffffff')]))
n=128; f=rausch2(n,n,7,18,18,5); tex("gold",rampen(np.clip(.52+.17*f,0,1),[(0,'4a2408'),(.35,'b0701c'),(.65,'f0bc4c'),(1,'fff6c8')])); Y,X=(np.mgrid[0:64,0:64]+.5)/64; tex("leder",rampen(np.clip(.42+.25*np.sin(Y*2*np.pi*4)+.07*rausch2(64,64,8,4,4),0,1),[(0,'150a0a'),(.5,'4e2620'),(1,'a0624a')]))
n=256
def wolkentex(name,st,seed=21): f=rausch2(n,n,seed,34,34,6); f2=rausch2(n,n,seed+1,9,9,4); tex(name,rampen(np.clip(.56+.13*f+.05*f2,0,1),st))
wolkentex("wolke_s",[(0,'1c2636'),(.35,'3a4a60'),(.65,'66788e'),(1,'a8b8c6')]); wolkentex("wolke_g",[(0,'d8848c'),(.35,'ffb48c'),(.6,'ffe0b4'),(1,'ffffff')]); wolkentex("wolke_n",[(0,'2a3a6c'),(.35,'5470ac'),(.65,'9cb8e4'),(1,'f0f8ff')])
Y,X=(np.mgrid[0:n,0:n]+.5)/n; f=rausch2(n,n,31,18,18,5); f2=rausch2(n,n,32,30,8,4); ad=np.clip(1-np.abs(f2+.4*f)*5.5,0,1); s=np.clip(.40+.15*f+.10*f2,0,1)
def wasser(name,st,foam,g=.55): tex(name,mische(rampen(s,st),C(foam),ad**2*g))
wasser("meer_s",[(0,'06283e'),(.4,'0a3c56'),(.7,'14647c'),(1,'3a9aa8')],'a8d8dc',.7); wasser("meer_g",[(0,'06405c'),(.4,'0f7c94'),(.7,'38b8b8'),(1,'ffe0a4')],'fff6dc',.85)
ns=rausch2(n,n,41,4,60,4); ns2=rausch2(n,n,42,9,30,4); s=np.clip(.42+.16*ns+.10*ns2-.25*(Y-.35)*(Y<.35)*0+.35*np.exp(-((Y-.42)/.09)**2),0,1); tex("wand",mische(rampen(s,[(0,'06304a'),(.4,'0f6c88'),(.7,'3cb4bc'),(1,'d8fff4')]),C('ffffff'),np.clip((ns-.9)*1.6,0,1)*.8+np.exp(-((Y-.42)/.05)**2)*np.clip(.5+.5*ns2,0,1)*.8))
f=rausch2(n,n,51,24,60,5); f2=rausch2(n,n,52,14,14,4); tex("grund",rampen(np.clip(.45+.15*f+.08*f2,0,1),[(0,'0a1620'),(.5,'234050'),(1,'7a9490')]))
# Himmel hinter dem Riss: goldener Kosmos
n=320; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); f=rausch2(n,n,61,60,60,6); f2=rausch2(n,n,62,22,22,5); W_=np.arctan2(Y,X); g=np.clip(.80-R_*.78+.17*f+.06*f2+.05*np.sin(W_*9+f*1.5)*R_,0,1); b=rampen(g,[(0,'0a0a34'),(.25,'2c1a70'),(.45,'8c3a92'),(.64,'f0785c'),(.82,'ffc87c'),(1,'fff4d0')]); r=np.random.default_rng(9); st=np.zeros((n,n)); st[r.integers(0,n,900),r.integers(0,n,900)]=r.uniform(.3,1,900)**2; st=np.clip(G(st,.7)*5,0,1); tex("goldhimmel",mische(b,C('ffffff'),st*np.clip(1.4-g,0,1)))
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(Y,X); r=np.random.default_rng(12); st=np.zeros((512,512)); st[r.integers(0,512,1300),r.integers(0,512,1300)]=r.uniform(.15,1,1300)**2.4; st=np.clip(G(st,.75)*6,0,1); band=np.clip(1-np.abs((np.mgrid[0:512,0:512][0]-np.mgrid[0:512,0:512][1]*.5-128)/130),0,1); alpha("sterne",np.clip(st+band**2*np.clip(.20+.12*rausch2(512,512,13,40,40,6),0,1),0,1))
alpha("schein",np.clip(1-R_,0,1)**2.0); alpha("strahlen",(lambda g: np.clip(sum(np.clip(np.cos(W_-a),0,1)**k*v for a,k,v in zip(g.uniform(0,6.28,54),g.uniform(700,4000,54),g.uniform(.4,1,54)))*np.clip(1-R_,0,1)+np.clip(1-R_*4,0,1),0,1))(np.random.default_rng(4)))
alpha("funkel",np.clip(np.clip(.03/(np.abs(X)+.02)*(1-np.abs(Y))**3+.03/(np.abs(Y)+.02)*(1-np.abs(X))**3,0,1)*np.clip(1.05-R_,0,1)*np.clip((.98-R_)*2.5,0,1)+np.clip(1-R_*3,0,1),0,1)); alpha("mond",np.clip((.93-R_)*50,0,1)*np.clip(.86+.10*rausch2(n,n,71,26,26,4),.4,1)); alpha("welle",np.clip(np.exp(-((R_-.86)/.05)**2)+.5*np.clip(R_/.86,0,1)**6*(R_<.86),0,1)*(R_<.99))
alpha("ringwelle",np.clip(np.exp(-((R_-.80)/.10)**2)*(.75+.25*rausch2(n,n,72,20,20,5)),0,1)*np.clip((.99-R_)*20,0,1)); yy=(np.arange(128)+.5)/128; alpha("verlauf",yy[:,None]**1.4*np.ones((1,8))); xx=np.abs((np.arange(64)+.5)/32-1); alpha("aura",np.clip(1-xx,0,1)[None]**1.7*np.interp(yy,[0,.03,.92,1],[0,1,1,0])[:,None]*np.clip(.9+.1*rausch2(128,64,73,8,20),0,1))
q=np.random.default_rng(14); xx=(np.arange(256)+.5)/256; sp=G(q.normal(size=256),5,mode='wrap'); sp=sp/sp.std()+.7*G(q.normal(size=256),1.6,mode='wrap')*1.6; alpha("lichtstrahl",np.clip(.50+.30*sp,0,1)[None]*np.sin(np.pi*xx)[None]**1.1*((1-yy)**.9*np.clip(yy/.05,0,1))[:,None]); alpha("nebel",(np.sin(yy*np.pi)**1.6)[:,None]*np.clip(.70+.22*rausch2(128,256,4,30,8),0,1)*np.clip(np.minimum(np.arange(256),255-np.arange(256))/60,0,1)[None])
f=rausch2(256,256,81,30,30,6); alpha("dunst",np.clip((1-R_*1.02+.16*f)*1.7,0,1)*np.clip(1-R_,0,1)**.55*np.clip(.72+.2*f,0,1))
def ring(name,r1,r2,k,teile,stern,seed):                                                            # Runenkreis
    N=1024; im=Image.new("L",(N,N),0); d=ImageDraw.Draw(im); c=N/2; q=np.random.default_rng(seed)
    kr=lambda r,b:d.ellipse([c-r*c,c-r*c,c+r*c,c+r*c],outline=255,width=b)
    for r,b in((r1,7),(r1+.022,3),(r2,7),(r2-.022,3)): kr(r,b)
    m=(r1+r2)/2; h=(r2-r1)*.56*c
    for i in range(k):
        w=i/k*2*np.pi; e=np.array([np.cos(w),np.sin(w)]); s=np.array([-e[1],e[0]])
        for a,b,cc,dd in RUNEN[int(q.integers(len(RUNEN)))]: p=[c+e*(m*c)+s*(x_-.25)*h*.95+e*(y_-.5)*h for x_,y_ in((a,b),(cc,dd))]; d.line([tuple(p[0]),tuple(p[1])],fill=255,width=8)
    for i in range(teile): w=(i+.5)/teile*2*np.pi; d.line([(c+c*(r1-.05)*np.cos(w),c+c*(r1-.05)*np.sin(w)),(c+c*r1*np.cos(w),c+c*r1*np.sin(w))],fill=255,width=6)
    if stern:
        p=[(c+c*(r1-.05)*np.cos(i/stern*2*np.pi),c+c*(r1-.05)*np.sin(i/stern*2*np.pi)) for i in range(stern)]; s_=stern//2-1 if stern%2==0 else stern//2
        for i in range(stern): d.line([p[i],p[(i+s_)%stern]],fill=220,width=5)
        kr(r1*.42,5); kr(r1*.38,3)
    a=np.asarray(im.resize((384,384),Image.LANCZOS))/255.; alpha(name,np.clip(a+.55*G(a,4)+.25*G(a,12),0,1))
ring("ring1",.80,.97,36,72,0,1); ring("ring2",.66,.86,22,44,9,2); ring("ring3",.60,.90,12,24,6,3)
y,x=(np.mgrid[0:128,0:128]+.5)/64-1; g=np.random.default_rng(3); a=np.zeros((256,256)); im=Image.new("L",(512,512),0); d=ImageDraw.Draw(im)                              # Riss im Fels
for i in range(13):
    w=i/13*6.283+g.uniform(-.2,.2); p=np.array([256.,256.]); b=9
    for k in range(9): w+=g.normal(0,.35); q=p+np.array([np.cos(w),np.sin(w)])*g.uniform(18,34); d.line([tuple(p),tuple(q)],fill=255,width=max(int(b),1)); p=q; b*=.8
alpha("riss",np.clip(np.asarray(im.resize((256,256),Image.LANCZOS))/255.*1.2,0,1))
if __name__=="__main__":
    schreiben(ohne_ao=tuple(k for k in M if k.startswith(("rune","kern","licht","himmel","kammschaum","tropfen","edelstein","stein","platte")))+tuple(AO))
    if len(sys.argv)>1:
        L=[]
        for k,(rgb,al) in T.items(): a=np.asarray(rgb,float)*(1 if al is None else (np.asarray(al)[...,None])); im=Image.fromarray(a.astype('uint8')); im.thumbnail((230,230)); q=Image.new("RGB",(236,250),(40,40,46)); q.paste(im,(3,16)); ImageDraw.Draw(q).text((4,2),k,fill=(255,255,0)); L.append(q)
        s=Image.new("RGB",(236*9,250*((len(L)+8)//9)));  [s.paste(q,(236*(i%9),250*(i//9))) for i,q in enumerate(L)]; s.save(sys.argv[1])
