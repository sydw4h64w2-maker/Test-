"""Erzeugt alle Modelle und Texturen des Tuschedrachen als Luau-Module (src/daten/). Aufruf: modelle.py [Bogen.png] [Schrift.ttf]"""
from grund import *
from tusche import *
from skimage.morphology import remove_small_holes, remove_small_objects
# ---------- Drachenkopf (Schnauze nach -Z, oben +Y; halbe Breite ~0.9) ----------
def zyl_uv(v,z0,z1,cy=0.): return np.stack([np.clip((v[:,2]-z0)/(z1-z0),.004,.996),np.clip(np.abs(np.arctan2(v[:,0],v[:,1]-cy))/np.pi,.004,.996)],-1)
def kopf_(p):
    q=spiegel(p); d=ell(q,(0,.10,.30),(.60,.52,.72)); d=sm(d,kegel(q,(.10,.02,-.10),(.10,-.01,-1.42),.44,.27),.22); d=sm(d,kegel(q,(0,.30,.1),(0,.16,-1.30),.24,.14),.14)
    d=sm(d,ell(q,(.17,.13,-1.56),(.20,.19,.24)),.12); d=sm(d,kegel(q,(.40,-.16,.25),(.27,-.17,-1.40),.17,.11),.10)                                  # Nüstern, Lefzen
    d=sm(d,kegel(q,(.24,.42,-.52),(.66,.64,.34),.13,.13),.10); d=sm(d,ell(q,(.52,-.12,.18),(.27,.30,.44)),.14); d=sm(d,kegel(q,(.50,.02,.4),(.86,.10,.95),.17,.03),.10)      # Brauen, Wangen, Backendorn
    d=sm(d,kegel(q,(.62,.60,.3),(.86,.86,.86),.12,.015),.06)
    for i in range(5): z=-.35-.21*i; d=sm(d,ell(q,(0,.40-.055*i,z),(.10-.008*i,.10-.01*i,.085)),.05)                                                      # Höcker auf der Nase
    d=-sm(-d,ell(q,(.24,.22,-1.72),(.075,.065,.12)),.04); d=-sm(-d,ell(q,(.56,.27,-.14),(.20,.17,.27)),.05)                                              # Nasenloch, Augenhöhle
    m=-.25+.05*np.sin((p[...,2]+.3)*4.2); d=np.maximum(d,np.where(p[...,2]<.32,m-p[...,1],-9)); return np.maximum(d,-ell(q,(0,-.30,-.55),(.27,.17,.85)))
v,t=netz(kopf_,(-1.1,-.75,-1.95),(1.1,1.05,1.25),.040,17000); dazu("kopf",v,t,zyl_uv(v,-1.9,1.2))
def kiefer_(p):                                                                                     # Drehpunkt hinten, zeigt nach -Z
    q=spiegel(p); d=kegel(q,(.30,0,0),(.15,-.05,-1.55),.15,.12); d=sm(d,kegel(q,(0,-.08,-.1),(0,-.10,-1.5),.24,.15),.12); d=sm(d,ell(q,(0,-.12,-1.62),(.19,.13,.16)),.10); d=sm(d,kegel(q,(.32,-.02,-.1),(.52,-.22,.35),.13,.02),.08)
    return np.maximum(np.maximum(d,p[...,1]-.035-.03*np.sin(p[...,2]*4)),-ell(q,(0,.12,-.85),(.17,.14,.75)))
v,t=netz(kiefer_,(-.75,-.45,-1.9),(.75,.3,.5),.040,9000); dazu("kiefer",v,t,np.stack([zyl_uv(v,-1.9,1.2)[:,0],.62+.36*np.clip(-(v[:,1]-.05)/.3,0,1)],-1))
def zahn(p,l,r,n=(0,-1,0),k=(0,0,.25)): p,n=np.array(p,float),np.array(n,float); return schlauch([p+n*l*q+np.array(k)*l*q*q for q in np.linspace(-.15,1,6)],r*np.array([1,1,.86,.62,.34,.03]),7)
Z=[]
for i in range(8): z=-1.44+.215*i; x=.21+.022*i+.012*i*(i<4); Z.append(zahn((x,-.20-.02*np.sin(z*4),z),(.34 if i in(0,1) else .15+.03*(i%2)),.055 if i<2 else .042))
Z.append(zahn((.07,-.22,-1.60),.14,.035)); v,t=beide(ver(*Z)); dazu("zaehne_o",v,t,plan_uv(v,1,1))
Z=[zahn((.13+.026*i,.00,-1.60+.21*i),(.30 if i==1 else .13+.03*(i%2)),.05 if i==1 else .038,(0,1,0)) for i in range(7)]; v,t=beide(ver(*Z)); dazu("zaehne_u",v,t,plan_uv(v,1,1))
v,t=lage(schlauch([(0,-.02+.05*np.sin(q*4),-.1-1.35*q) for q in np.linspace(0,1,12)],np.interp(np.linspace(0,1,12),[0,.6,1],[.13,.12,.02]),8),None,(0,0,0),(1.2,.45,1)); dazu("zunge",v,t,plan_uv(v,1,1))
def geweih():                                                                                       # Hörner wie ein Hirschgeweih
    k=lambda P,r0,r1,n=14: schlauch(P,np.linspace(r0,r1,len(P)),8)
    H=lambda q:np.array([.34+.42*q+.18*np.sin(q*3),.56+1.02*q-.22*q*q,.38+1.55*q+.25*np.sin(q*2.6)])
    a=k([H(q) for q in np.linspace(0,1,16)],.125,.02); g=[]
    for q0,ri,l in((.34,(.25,1,-.35),.52),(.62,(.45,.9,.1),.40),(.16,(.5,.6,-.6),.26)): b=H(q0); ri=np.array(ri)/np.linalg.norm(ri); g.append(k([b+ri*l*q+np.array([0,0,.22])*l*q*q for q in np.linspace(0,1,8)],.075*(1-q0*.5),.012))
    return beide(ver(a,*g))
v,t=geweih(); dazu("geweih",v,t,plan_uv(v,1,1.))
def flamme(b,ri,ob,l,br,s=1.,k=12,di=.30):                                                          # geschwungene Haarsträhne: Wurzel, Richtung, Schwung nach
    b,ri,ob=[np.array(q,float) for q in(b,ri,ob)]; ri/=np.linalg.norm(ri); q=np.linspace(0,1,k)[:,None]; P=b+ri*l*q+ob*l*(.42*q*q+.13*np.sin(q*6.0)); T_v=np.gradient(P,axis=0); T_v/=np.linalg.norm(T_v,axis=1)[:,None]
    x=np.cross(T_v,ob+[.01,.02,.03]); x/=np.linalg.norm(x,axis=1)[:,None]; y=np.cross(x,T_v); r=br*np.interp(q[:,0],[0,.18,.5,1],[.55,1,.72,.015]); w=np.arange(6)/6*6.283
    v=np.concatenate([P[i]+r[i]*(np.cos(w)[:,None]*y[i]+di*np.sin(w)[:,None]*x[i]) for i in range(k)]); ix=np.arange(6*k).reshape(k,6); a,c=ix[:-1],ix[1:]; f=np.stack([a,c,np.roll(c,-1,1),np.roll(a,-1,1)],-1).reshape(-1,4); t=np.r_[f[:,[0,1,2]],f[:,[0,2,3]]]; return (v,aussen(v-v.mean(0),t)),np.stack([np.repeat(q[:,0],6),np.tile(np.arange(6)/6,k)],-1)
def buesch(L): n=[a for a,_ in L]; v,t=ver(*n); return v,t,np.concatenate([u for _,u in L])
r=np.random.default_rng(5); L=[]
for i in range(46):                                                                                  # Mähne: rundum, oben länger
    a=(i*.618034%1)*2*np.pi; ob=.5+.5*np.cos(a); x,y=np.sin(a),np.cos(a); z=.42+.42*r.uniform(); L.append(flamme((x*.46,y*.42+.08,z),(x*.62,y*.62,1.0+.4*ob),(x*.25,y*.30+.28*ob,.05),r.uniform(1.1,1.7)*(.62+.62*ob),r.uniform(.13,.21)))
v,t,uv=buesch(L); dazu("maehne",v,t,uv)
L=[flamme((s*.05*q,-.18,-1.45+.12*q),(s*(.10+.05*q),-1,.30+.16*q),(s*.05,.1,.55),.62-.06*q,.075) for q in range(5) for s in(-1,1)]+[flamme((0,-.2,-1.62),(0,-1,.1),(0,.1,.5),.85,.09)]
v,t,uv=buesch(L); dazu("bart",v,t,uv)
L=[flamme((.62,.58+.05*i,.0+.13*i),(.55,.85,.30+.2*i),(.3,.2,.5),.62-.07*i,.095) for i in range(4)]; v,t,uv=buesch(L); (v,t),uv=beide((v,t)),np.r_[uv,uv]; dazu("braue",v,t,uv)
# ---------- Leib: ein Stück Rohr, Radius 1, Länge 1 (z -.5 .. .5), Bauchplatten unten ----------
n,k=40,7; w=np.linspace(0,1,n+1)*2*np.pi-np.pi; z=np.linspace(-.62,.62,k); W,Zz=np.meshgrid(w,z); rr=1+.030*np.cos(Zz/.62*np.pi/2)-.03; fl=np.where(np.cos(W)<-.72,.90,1.); v=np.stack([np.sin(W)*rr*.94,np.cos(W)*rr*fl,Zz],-1).reshape(-1,3); uv=np.stack([np.abs(W)/np.pi,Zz+.5],-1).reshape(-1,2)
i=(np.arange(k-1)[:,None]*(n+1)+np.arange(n)).ravel(); t=np.r_[np.c_[i,i+1,i+n+2],np.c_[i,i+n+2,i+n+1]]; c=v[t].mean(1); g=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]); t=t if (g[:,:2]*c[:,:2]).sum()>0 else t[:,::-1]; dazu("leib",v,t,uv)
L=[flamme((0,.80,-.42+.42*q),(0,.62,1.0),(0,.55,.0),1.45-.18*q,.36,k=9,di=.26) for q in range(3)]; v,t,uv=buesch(L); dazu("kamm",v,t,uv)
L=[flamme((.10*np.sin(q*2.4),.10*np.cos(q*2.4),0),(.34*np.sin(q*2.4),.34*np.cos(q*2.4),1),(.2*np.sin(q*2.4+1),.25*np.cos(q*2.4+1),0),r.uniform(1.6,3.2),.27) for q in range(13)]; v,t,uv=buesch(L); dazu("quaste",v,t,uv)
def bein_(p):                                                                                       # rechtes Bein, Schulter bei 0, Länge ~2.6
    d=ell(p,(.05,-.05,0),(.42,.58,.62)); d=sm(d,kegel(p,(.10,-.2,.05),(.52,-1.0,.55),.38,.22),.18); d=sm(d,kegel(p,(.52,-1.0,.55),(.62,-1.95,-.10),.22,.15),.10); d=sm(d,ell(p,(.62,-2.08,-.26),(.27,.17,.33)),.10)
    for x,zz in((-.30,-1.0),(0,-1.12),(.30,-1.0)): d=sm(d,sm(kegel(p,(.62+x*.4,-2.08,-.45),(.62+x,-1.98,-.45+zz*.45),.12,.105),kegel(p,(.62+x,-1.98,-.45+zz*.45),(.62+x*1.15,-2.16,-.45+zz*.72),.105,.08),.04),.06)
    return sm(d,sm(kegel(p,(.62,-2.05,-.1),(.60,-1.98,.28),.12,.10),kegel(p,(.60,-1.98,.28),(.60,-2.16,.48),.10,.07),.04),.05)
v,t=netz(bein_,(-.6,-2.5,-1.6),(1.4,.75,1.3),.055,11000); dazu("bein",v,t,np.stack([np.clip((v[:,2]+1.4)/2.6,0,.70)*.9,-v[:,1]*1.0],-1)); dazu("bein_l",*(lambda a:(a[0],a[1]))(lage((v,t),None,(0,0,0),(-1,1,1))),np.stack([np.clip((v[:,2]+1.4)/2.6,0,.70)*.9,-v[:,1]*1.0],-1))
K=[zahn((.62+x*1.15,-2.15,-.45+zz*.72),.42,.085,(x*.2,-.55,-.8),(0,-.5,.2)) for x,zz in((-.30,-1.0),(0,-1.12),(.30,-1.0))]+[zahn((.60,-2.14,.46),.34,.07,(0,-.6,.8),(0,-.4,-.2))]; v,t=ver(*K); dazu("krallen",v,t,plan_uv(v,1,1)); v,t=lage((v,t),None,(0,0,0),(-1,1,1)); dazu("krallen_l",v,t,plan_uv(v,1,1))
L=[flamme((.55,-1.0+.12*q,.62),(.12,.25+.2*q,1),(.05,.45,0),.95-.12*q,.15) for q in range(4)]; v,t,uv=buesch(L); dazu("beinhaar",v,t,uv); v,t=lage((v,t),None,(0,0,0),(-1,1,1)); dazu("beinhaar_l",v,t,uv)
# ---------- Enso: Kreis aus einem Pinselzug, in 40 Stücken, die nacheinander erscheinen ----------
n=1100; y,x=(np.mgrid[0:n,0:n]+.5)/n*2-1; r_=np.hypot(x,y); a=(np.arctan2(x,y)/(2*np.pi)+.42)%1                    # a: Fortschritt des Strichs
st=rauschen2(1400,256,3,1.6,60,3); st2=rauschen2(1400,256,4,5,160,3); mr=.80+.022*np.sin(a*9)+.035*a; br=np.interp(a,[0,.015,.10,.5,.93,.985,1],[.06,.115,.125,.105,.075,.03,0]); q=(r_-mr)/br
s=map_coordinates(st,[a*1390,np.clip(q*.5+.5,0,1)*250],order=1)*.6+map_coordinates(st2,[a*1390,np.clip(q*.5+.5,0,1)*250],order=1)*.5; trocken=np.interp(a,[0,.25,.6,1],[-2.6,-1.5,-.35,.55]); m=(np.abs(q)<1+.05*s)&(s>trocken)&(a>.004)
m=remove_small_holes(remove_small_objects(m,60),50); STUECK=40
for i in range(STUECK): papierschnitt(f"enso{i+1}",m&(a>=i/STUECK)&(a<(i+1)/STUECK+.0012),2.,.02,.8) if (m&(a>=i/STUECK)&(a<(i+1)/STUECK)).sum()>40 else None
# ---------- Pinsel (Spitze nach -Y), Tropfen, Spritzkrone ----------
v,t=ver(dreh([(.001,-1.0),(.085,-1.0),(.095,-.9),(.075,.4),(.075,2.6),(.10,2.7),(.06,2.86),(.001,2.9)],20)); dazu("stiel",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/6.283,v[:,1]*.5],-1))
v,t=ver(dreh([(.12,-1.32),(.155,-1.25),(.15,-1.02),(.115,-.92),(.115,-1.3)],24),dreh([(.078,2.40),(.105,2.44),(.105,2.52),(.078,2.56)],16),dreh([(.078,.55),(.098,.58),(.098,.66),(.078,.69)],16)); dazu("zwinge",v,t,plan_uv(v,.5,.5))
def borst(w): return 1+.05*np.sin(w*11)+.03*np.sin(w*23+1)
v,t=dreh([(.001,-2.55),(.035,-2.40),(.10,-2.12),(.165,-1.80),(.178,-1.55),(.15,-1.30),(.10,-1.22),(.001,-1.2)],36,'y',borst); dazu("borsten",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/6.283,(v[:,1]+2.55)/1.4],-1))
v,t=dreh([(.001,1.7),(.05,1.25),(.13,.80),(.30,.35),(.42,-.05),(.40,-.40),(.24,-.66),(.001,-.75)],20); dazu("tropfen",v,t,plan_uv(v,1,1))
for j,(sd,za) in enumerate(((3,17),(8,23))):                                                         # Spritzkrone wie auf alten Holzschnitten: geschwungene Wand, lange Zacken, dazu ein Kranz aus Schaumperlen
    g=np.random.default_rng(sd); n=za*10; w=np.arange(n)/n*2*np.pi; ph=g.uniform(-.25,.25,za); hh=np.where(g.uniform(size=za)<.4,g.uniform(.75,.95,za),g.uniform(.35,.65,za)); za_=np.zeros(n)
    for i in range(za): d_=np.abs((w-(i+.5+ph[i])/za*2*np.pi+np.pi)%(2*np.pi)-np.pi)*za/2; za_=np.maximum(za_,hh[i]*np.clip(1-d_/1.35,0,1)**1.35)
    H=.52+.78*za_+.03*np.sin(w*7+sd); pr=np.linspace(0,1,12); aus=lambda q,h:.60+.07*q+.42*(q*h)**2.2; sinkt=lambda y:y-.13*np.maximum(y-.55,0)**1.0*np.maximum(y,0)**3; dk=lambda q:.042*(1-.72*q**1.5)
    vs=np.stack([np.stack([(aus(q,H)+s_*dk(q))*np.sin(w+.10*(q*H)**2),sinkt(q*H),(aus(q,H)+s_*dk(q))*np.cos(w+.10*(q*H)**2)],-1) for s_,Q in((1,pr),(-1,pr[::-1])) for q in Q]); k=len(vs); ix=np.arange(k*n).reshape(k,n); A,B_=ix,np.roll(ix,-1,0); f=np.stack([A,B_,np.roll(B_,-1,1),np.roll(A,-1,1)],-1).reshape(-1,4); T1=np.r_[f[:,[0,1,2]],f[:,[0,2,3]]]; v=vs.reshape(-1,3)
    dazu(f"krone{j+1}",v,aussen(v,T1),np.stack([np.tile(w/(2*np.pi)*(5+j),k)+.10*v[:,1],np.clip(np.repeat(np.r_[pr,pr[::-1]],n)*np.tile(H,k)/1.45,0,1)],-1)); AO[f"krone{j+1}"]=np.clip(.42+.58*(v[:,1]/1.2)**.7,0,1)*np.where(np.repeat(np.arange(k),n)>=len(pr),.72,1)
    ku=dreh([(.001,1),(.5,.866),(.866,.5),(1,0),(.866,-.5),(.5,-.866),(.001,-1)],9); P=[]
    for q in range(n):
        for _ in range(int(g.random()<.22+.45*za_[q])):
            h=H[q]*g.uniform(.93,1.04); r=g.uniform(.012,.026)*(1+.25*za_[q]); o=aus(min(h/H[q],1.02),H[q])+g.normal(0,.022); a_=w[q]+.10*h**2; P.append(lage(ku,None,(o*np.sin(a_),sinkt(h),o*np.cos(a_)),(r,r*1.1,r)))
    for i in range(za*2): q=int(g.integers(n)); h=H[q]*g.uniform(1.05,1.35)+.05; r=g.uniform(.010,.030); o=aus(1.05,H[q])+g.uniform(0,.16); a_=w[q]+.10*h**2; P.append(lage(ku,None,(o*np.sin(a_),sinkt(h),o*np.cos(a_)),(r,r*1.35,r)))      # frei fliegende Perlen
    v,t=ver(*P); dazu(f"schaum{j+1}",v,t,np.zeros((len(v),2)))
v,t=quader((.5,.5,.5),.04); dazu("quader",v,t,np.zeros((len(v),2))); v,t=dreh([(.001,-.5),(.5,-.5),(.5,.5),(.001,.5)],24); dazu("walze",v,t,plan_uv(v,1,1))
v,t=dreh([(.001,1.12),(.30,1.10),(.36,.96),(.30,.84),(.22,.80),(.22,.5),(.001,.5)],24); dazu("knauf",v,t,plan_uv(v,1,1))
v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=3                    # nach innen gewendet
nx=2; v=np.array([[-.5,.5,0],[.5,.5,0],[.5,-.5,0],[-.5,-.5,0],[-.5,.5,-.02],[.5,.5,-.02],[.5,-.5,-.02],[-.5,-.5,-.02]],float); t=np.array([[0,3,2],[0,2,1],[4,6,7],[4,5,6]]); dazu("tafel",v,t,np.array([[.002,.002],[.998,.002],[.998,.998],[.002,.998]]*2),1)
# ---------- Haut des Drachen: einmal Tusche, einmal Farbe ----------
def schuppen(h,w,nx_,ny_,bereich):                                                                   # versetzte Halbkreise; liefert Kante, Fläche, Nummer
    Y,X=(np.mgrid[0:h,0:w]+.5); X=X/w*nx_; Y=Y/h*ny_; best=np.full((h,w),-1.); fl=np.zeros((h,w)); nr=np.zeros((h,w))
    for dy in range(-1,3):                                                                            # weiter vorn liegende decken
        j=np.floor(Y)-1+dy; x=X+.5*(j%2); i=np.floor(x); u=x-i-.5; vv=Y-j-.25; d=np.hypot(u,np.maximum(vv,0)*.62)*2; m=(d<1.10)&(vv<1.6)&(vv>0-.6); neu=m&(best<-j+99); best=np.where(neu,-j+99,best); fl=np.where(neu,d,fl); nr=np.where(neu,(i%nx_)*7.3+(j%ny_)*3.7,nr)
    return fl,np.sin(nr*12.9898)*43758.5453%1
h,w=256,384; Y,X=(np.mgrid[0:h,0:w]+.5)/[[[h]],[[w]]]; fl,nr=schuppen(h,w,9,6,0); k1=rauschen2(h,w,2,3,14,3); k2=rauschen2(h,w,5,20,20,3); bauch=np.clip((X-.70)*40,0,1); pl=np.abs(((Y*5)%1)-.5)*2; rand_=np.clip((fl-.80)*7,0,1)
s=np.clip(.30+.52*(1-fl**1.6)*(.6+.5*nr)+.10*k1,0,1)*(1-.45*np.clip(1-X/.16,0,1)); tu=rampen(np.clip(s,0,1),[(0,'08080c'),(.35,'1e1e26'),(.65,'5a5a62'),(1,'c4c0b4')]); tu=mische(tu,C('0a0a0e'),rand_*.9); bp=rampen(np.clip(1-pl**5*.8+.06*k1-.15*np.clip((X-.70)/.06,0,1)*np.clip((.76-X)/.06,0,1),0,1),[(0,'16161c'),(.6,'9a968c'),(1,'ece6d6')]); tex("leib_t",np.clip(tu*(1-bauch[...,None])+bp*bauch[...,None],0,255))
s=np.clip(.26+.70*(1-fl**1.8)*(.62+.45*nr)+.05*k1+.05*k2,0,1); fa=rampen(s,[(0,'032c34'),(.3,'08686c'),(.6,'12a896'),(.85,'62e0b4'),(1,'d8ffd8')]); fa=mische(fa,C('ffcf5a'),np.clip((fl-.86)*9,0,1)*np.clip((fl<1.08)*1.,0,1)*.85*np.clip(X*4,.25,1)); fa=mische(fa,C('0a3f7a'),np.clip(1-X/.24,0,1)*.62); bp=rampen(np.clip(1-pl**5*.85+.05*k1,0,1),[(0,'8a3a10'),(.5,'f0a83c'),(1,'fff0b0')]); tex("leib_f",np.clip(fa*(1-bauch[...,None])+bp*bauch[...,None],0,255))
fl,nr=schuppen(h,w,14,7,0); hint=np.clip((X-.55)*5,0,1)*np.clip((.62-Y)*8,0,1); fal=np.sin((X*46+3*np.sin(Y*9))*2)*np.clip((.55-X)*6,0,1); lip=np.clip(1-np.abs(Y-.60)/.035,0,1)
s=np.clip(.40+.30*k2*.4+.10*k1+.10*fal+hint*.45*(.5-fl*.6)-.30*np.clip(1-Y/.2,0,1)+.55*np.clip((Y-.52)*3.2,0,1),0,1); tu=rampen(s,[(0,'08080c'),(.35,'24242c'),(.62,'74726e'),(1,'ece6d6')]); tu=mische(tu,C('0a0a0e'),np.clip((fl-.84)*8,0,1)*hint*.9); tu=mische(tu,C('0a0a0e'),lip*.7); tex("kopf_t",np.clip(tu,0,255))
fa=rampen(np.clip(s*.95+.06,0,1),[(0,'043a4c'),(.32,'0a807e'),(.55,'22b89c'),(.74,'9ae8a8'),(1,'fff0b4')]); fa=mische(fa,C('ffcf5a'),np.clip((fl-.86)*9,0,1)*hint*.85); fa=mische(fa,C('f0a83c'),lip*.85); tex("kopf_f",np.clip(fa,0,255))
y,x=(np.mgrid[0:96,0:192]+.5)/[[[96]],[[192]]]; stn=rauschen2(96,192,7,60,2,3); tex("haar_t",rampen(np.clip(.28+.30*x+.20*stn,0,1),[(0,'060609'),(.5,'2c2c34'),(1,'d8d4c8')])); tex("haar_f",rampen(np.clip(.15+.75*x+.10*stn,0,1),[(0,'7a0a20'),(.35,'e02c30'),(.7,'ff8a2c'),(1,'ffe88a')]))
f=rauschen2(128,128,3,3,24,3); tex("horn_t",rampen(np.clip(.6+.2*f,0,1),[(0,'1a1a20'),(.6,'a8a498'),(1,'f4eee0')])); tex("horn_f",rampen(np.clip(.58+.16*f,0,1),[(0,'7a3a08'),(.45,'e8a030'),(1,'fff2b8')])); tex("zahn",rampen(np.clip(.7+.1*f,0,1),[(0,'c8bc98'),(1,'fffcf0')]))
tex("fleisch",rampen(np.clip(.5+.16*f,0,1),[(0,'6a0c1c'),(1,'e8506a')])); tex("fleisch_t",rampen(np.clip(.5+.16*f,0,1),[(0,'141418'),(1,'6a6664')]))
f=rauschen2(192,192,13,3,40,3); f2=rauschen2(192,192,14,14,14,2); tex("lack",rampen(np.clip(.42+.10*f+.10*f2,0,1),[(0,'1c0306'),(.5,'7c101c'),(1,'e04838')])); tex("gold",rampen(np.clip(.55+.10*f2+.03*f,0,1),[(0,'6a3206'),(.35,'c47c1a'),(.62,'ffca54'),(1,'fff6d0')])); tex("borste",rampen(np.clip((1-(np.mgrid[0:128,0:128][0]+.5)/128)*1.5-.10+.10*rauschen2(128,128,3,1.2,40,2),0,1),[(0,'f0e8d4'),(.45,'8c8478'),(.75,'16161c'),(1,'08080c')])[::-1])
for i,(a_,b_,c_) in enumerate((('0b3a5a','12a0ae','bff4ea'),('7a1040','ff6090','ffe4ea'),('9a4a08','ffb838','fff4cc'),('0a1650','2450c8','c8e4ff'),('0a5a48','58d09c','e8fff0'))):      # gestreifte Wellen wie auf Holzschnitten
    y,x=(np.mgrid[0:128,0:128]+.5)/128; n1=rauschen2(128,128,40+i,9,16,3)*.030; st=np.sin((x+n1)*2*np.pi*4)*.6+np.sin((x+n1*1.4)*2*np.pi*9+1)*.4; h=np.clip(.30+.26*np.tanh(st*2.6)+.42*y**1.2,0,1)
    fa=rampen(h,[(0,a_),(.5,b_),(1,c_)]); fa=mische(fa,C('fffaf0'),np.clip((st-.62)*7,0,1)*(.35+.5*y)); tex(f"welle{i+1}",np.clip(fa,0,255))
f=rauschen2(192,192,23,10,10,3); b=Image.new("L",(768,768),0); d=ImageDraw.Draw(b)                    # Brokat: Wellenmuster in Gold auf Rot
for j in range(-1,14):
    for i in range(-1,8):
        for q in(58,42,26,10): X_,Y_=i*110+55*(j%2),j*55+40; d.ellipse([X_-q,Y_-q,X_+q,Y_+q],fill=255 if q in(58,26) else 0); d.ellipse([X_-q+4,Y_-q+4,X_+q-4,Y_+q-4],fill=0)
b=np.asarray(b.resize((192,192),Image.LANCZOS))/255.; tex("brokat",np.clip(mische(rampen(np.clip(.5+.12*f,0,1),[(0,'3a0612'),(1,'8e1626')]),C('e8b04a'),b*.75),0,255))
g_=Path(__file__).parent/"gemaelde.png"; tex("gemaelde",np.asarray(Image.open(g_).convert("RGB")).astype(float) if g_.exists() else np.ones((64,44,3))*200.)      # Bild auf der Schriftrolle: ein Standbild der Animation
if __name__=="__main__":
    schreiben(ohne_ao=tuple(k for k in M if k.startswith(("enso","krone","schaum")))+("kugel","stern","linse","himmel","tafel","quader","walze","leib","tropfen","knauf"))
    if len(sys.argv)>1 and sys.argv[1]!="-": blatt_ansehen(sys.argv[1])
