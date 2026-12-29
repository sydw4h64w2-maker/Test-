"""Erzeugt alle Modelle und Texturen von „Mitternachtsfeuer“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
from grund import *
import math
def alpha(name,a): T[name]=(np.ones(a.shape+(3,))*255,np.clip(a,0,1))
def rausch2(h,w,seed,sx,sy,okt=5):
    r=np.random.default_rng(seed); o=0; g=1
    for k in range(okt): a=G(r.normal(size=(h,w)),(sy/2**k,sx/2**k),mode='wrap'); o=o+g*a/a.std(); g*=.55
    return o/o.std()
def glatt(name,v,t,k=4.): dazu(name,v,t,plan_uv(v,k,k))
def einfarbig(name,v,t): dazu(name,v,t,plan_uv(v,9,9),3)
def doppelt(v,t,uv,d): n=len(v); return np.r_[v,v-np.array(d,float)],np.r_[t,t[:,::-1]+n],np.r_[uv,uv]
def richt(v,t,ax,s=1):
    f=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,ax].sum(); return v,(t if f*s>0 else t[:,::-1])
def flach(name,v,t,k=16.,ky=None):                                                         # harte Kanten, Textur von der Seite aufgelegt
    ky=ky or k; p=v[t].reshape(-1,3); n=np.cross(p[1::3]-p[0::3],p[2::3]-p[0::3]); a=np.abs(n*[1,.8,1]).argmax(1).repeat(3); uv=np.where((a==0)[:,None],p[:,[2,1]],np.where((a==1)[:,None],p[:,[0,2]],p[:,[0,1]]))/[k,ky]*[1,-1]; dazu(name,p,np.arange(len(p)).reshape(-1,3),uv,1)
wuerfel=lambda c,h,b=.05,R=None: quader(h,b,c,R)
r_=np.random.default_rng
def blatt(P,w,dick,n=(0,0,1)):                                                             # Feder: flache Raute entlang einer Kurve
    P=np.array(P,float); n=np.array(n,float); T_=np.gradient(P,axis=0); T_/=np.linalg.norm(T_,axis=1)[:,None]; s=np.cross(T_,n); s/=np.maximum(np.linalg.norm(s,axis=1),1e-9)[:,None]; w=np.array(w)[:,None]; d=np.broadcast_to(dick,len(P))[:,None]*np.minimum(1,w/w.max()*2.2)
    k=len(P); v=np.stack([P+s*w,P+n*d,P-s*w,P-n*d]).reshape(-1,3); ix=np.arange(4*k).reshape(4,k); q=np.stack([ix[:,:-1],np.roll(ix,-1,0)[:,:-1],np.roll(ix,-1,0)[:,1:],ix[:,1:]],-1).reshape(-1,4); return v,putz(v,np.r_[q[:,[0,1,2]],q[:,[0,2,3]]])
kug=lambda c,g,a=10,b=7: lage((lambda q:(q[0],putz(q[0],q[1])))(gitter(kugel,a,b)),None,c,g)
def nadel(a,b,ra,rb):                                                                      # dreikantiger Funkenstrich, hinten dünn, vorne dick
    a,b=np.array(a,float),np.array(b,float); d=b-a; l=np.linalg.norm(d); d/=l; h=np.array([0,1.,0]) if abs(d[1])<.9 else np.array([1.,0,0]); e=np.cross(d,h); e/=np.linalg.norm(e); f=np.cross(d,e); w=np.arange(3)/3*2*np.pi; R=np.cos(w)[:,None]*e+np.sin(w)[:,None]*f
    v=np.r_[a+R*ra,a+d*l*.86+R*rb,[b]]; return v,np.array([[0,1,4],[0,4,3],[1,2,5],[1,5,4],[2,0,3],[2,3,5],[3,4,6],[4,5,6],[5,3,6],[2,1,0]])
def richtungen(n,seed=0): i=np.arange(n)+.5; p=np.arccos(1-2*i/n); a=np.pi*(1+5**.5)*i; return np.stack([np.sin(p)*np.cos(a),np.cos(p),np.sin(p)*np.sin(a)],-1)

# ---------- Fachwerkhäuser: Front zeigt nach +Z, Boden y=0 ----------
def haus(name,b,h,t,g,stock,nx,seed,stufen=False):
    r=r_(seed); W=[]; H_=[]; D=[]; S=[]; F=[]
    W.append(huelle_(np.array([(x,y,z) for z in(-t,0) for x,y in((-b,0),(b,0),(b,h),(0,h+g),(-b,h))],float)))
    W.append(wuerfel((0,.7,-t/2),(b+.35,.7,t/2+.35),.1))
    B=lambda a,c,w=.32,d=.22,z=.12: H_.append(stab((a[0],a[1],z),(c[0],c[1],z),w,d,.05))
    eb=[1.4+(h-1.4)*i/stock for i in range(stock+1)]
    if stufen:
        for i in range(6): y=h+g*i/6; w=b*(1-i/6); W.append(wuerfel((0,y+.9,.0),(w+.7,1.0,.5),.06)); S.append(wuerfel((0,y+2.05,.0),(w+.78,.24,.62),.2))
    for y in eb: B((-b,y),(b,y),.34,.26)
    for s in(-1,1): B((s*(b-.3),1.4),(s*(b-.3),h),.36,.28)
    if not stufen:
        B((-b,h),(0,h+g),.36,.26); B((b,h),(0,h+g),.36,.26); B((0,h),(0,h+g-.4),.28); B((-b*.45,h),(-b*.45,h+g*.5),.24); B((b*.45,h),(b*.45,h+g*.5),.24)
    dx=2*b/nx
    for i in range(stock):
        y0,y1=eb[i],eb[i+1]; m=(y0+y1)/2+.1
        for j in range(nx):
            x=-b+dx*(j+.5); 
            if j: B((x-dx/2,y0),(x-dx/2,y1),.24)
            if i==0 and j==nx//2:                                                           # Tür
                H_.append(wuerfel((x,1.4+1.9,.16),(1.35,2.1,.12),.05)); F.append(wuerfel((x,1.4+3.1,.30),(.75,.55,.05),.02)); H_.append(wuerfel((x,1.4+4.3,.7),(1.9,.16,.8),.05)); S.append(wuerfel((x,1.4+4.62,.72),(1.95,.22,.85),.18)); H_.append(wuerfel((x,.7,1.2),(1.7,.7,.9),.1)); S.append(wuerfel((x-1.1,1.5,1.2),(.5,.18,.8),.15)); continue
            hell=r.uniform()<.8; w=min(dx*.21,1.05); hh=min((y1-y0)*.30,1.6)
            (F if hell else D).append(wuerfel((x,m,.14),(w,hh,.06),.02))
            for q in(-1,1): H_.append(wuerfel((x+q*w,m,.26),(.13,hh+.13,.13),.03)); H_.append(wuerfel((x,m+q*hh,.26),(w+.13,.13,.13),.03)); H_.append(wuerfel((x+q*(w*1.40+.14),m,.24),(w*.30,hh,.07),.03))
            H_.append(wuerfel((x,m,.24),(.06,hh,.06),.02)); H_.append(wuerfel((x,m+hh*.25,.24),(w,.06,.06),.02)); H_.append(wuerfel((x,m-hh-.24,.42),(w+.35,.10,.34),.03)); S.append(wuerfel((x,m-hh-.04,.45),(w+.32,.15,.32),.12))
            if r.uniform()<.4 and dx>3.6: B((x-dx*.42,y0+.2),(x-dx*.27,y1-.2),.18,.16)
            if r.uniform()<.4 and dx>3.6: B((x+dx*.42,y0+.2),(x+dx*.27,y1-.2),.18,.16)
    F.append(wuerfel((0,h+g*.36,.14 if not stufen else .54),(.85,1.15,.06),.02)); H_.append(wuerfel((0,h+g*.36,.30 if not stufen else .66),(.07,1.15,.06),.02)); H_.append(wuerfel((0,h+g*.36,.30 if not stufen else .66),(.85,.07,.06),.02))
    for s in(-1,1):                                                                         # Fenster auch an den Seiten
        for i in range(stock):
            for z in(-t*.3,-t*.7): m=(eb[i]+eb[i+1])/2; (F if r.uniform()<.7 else D).append(wuerfel((s*b,m,z),(.10,1.2,.9),.02)); H_.append(wuerfel((s*(b+.06),m,z),(.12,1.35,.08),.02)); H_.append(wuerfel((s*(b+.06),m-1.3,z),(.3,.10,1.15),.02))
    a=math.degrees(math.atan2(g+1.0,b+1.0)); l=math.hypot(b+1.6,g+1.6)/2
    for s in(-1,1):
        c=np.array([s*(b+1.0)/2,h+g/2+.25,-t/2]); R=rz(-s*a); v0=.0 if stufen else .9
        D.append(wuerfel(c,(l,.28,t/2+(.0 if stufen else .9)),.05,R)); n=R@np.array([0,1.,0]); S.append(wuerfel(c+n*.72,(l*.985,.55,t/2+(-.05 if stufen else 1.0)),.42,R))
        e=R@np.array([s*1.,0,0])
        for z in np.linspace(-t+.6,.4,int(t/1.6)): S.append(kug(c*[1,1,0]+n*.55+e*l*.95+np.array([0,0,z]),(.75,.55,1.0+r.uniform(-.2,.4)),8,6))
        for z in np.linspace(-t+.4,.6,int(t*.9)): p=c*[1,1,0]+e*l*.99+np.array([0,-.2,z+r.uniform(-.2,.2)]); S.append(nadel(p,p-[0,r.uniform(.6,1.9),0],.16,.10))
    S.append(kug((0,h+g+1.35,-t/2),(.8,.55,t/2+(.0 if stufen else 1.0)),10,8))
    k=(b*.5,h+g*.62,-t*.6); D.append(wuerfel(k,(1.0,3.2,1.0),.06)); D.append(wuerfel((k[0],k[1]+3.2,k[2]),(1.25,.3,1.25),.06)); S.append(kug((k[0],k[1]+3.7,k[2]),(1.25,.5,1.25)))
    flach(name+"_wand",*ver(*W),12); flach(name+"_holz",*ver(*H_),5); flach(name+"_dach",*ver(*D),6); v,t_=ver(*S); dazu(name+"_schnee",v,t_,plan_uv(v,14,14)); einfarbig(name+"_licht",*ver(*F))
haus("haus1",9,20,17,10,3,4,1); haus("haus2",7.5,26,15,9,4,3,2); haus("haus3",10,17,18,9,3,4,5,True)

# ---------- Uhrturm ----------
W=[wuerfel((0,34,0),(9,34,9),.3),wuerfel((0,2,0),(10.2,2,10.2),.3),wuerfel((0,40,0),(9.7,.7,9.7),.2),wuerfel((0,69,0),(10.6,1.2,10.6),.3),wuerfel((0,71,0),(9.8,1.2,9.8),.3)]; S=[wuerfel((0,40.95,0),(9.7,.3,9.7),.25),wuerfel((0,70.5,0),(10.7,.35,10.7),.3)]; F=[]; D=[]; G_=[]
for sx in(-1,1):
    for sz in(-1,1):
        W+=[wuerfel((sx*9,34,sz*9),(1.1,34,1.1),.2),wuerfel((sx*7.6,78,sz*7.6),(1.6,7,1.6),.2),wuerfel((sx*9.4,73.5,sz*9.4),(1.0,2.2,1.0),.15)]; S.append(kug((sx*9.4,76,sz*9.4),(1.2,1.2,1.2))); D.append(lage(dreh([(1.5,0),(1.6,.4),(0.02,6.5)],8),None,(sx*9.4,76,sz*9.4)))
W+=[wuerfel((0,86.3,0),(9.6,1.4,9.6),.3)]; S.append(wuerfel((0,87.9,0),(9.9,.45,9.9),.35)); D+=[lage(dreh([(10.6,0),(9.6,1.6),(6.2,10),(3.6,22),(1.6,35),(.05,46)],8),ry(22.5),(0,87.4,0))]
for i in range(8):
    a=i/8*2*math.pi+math.pi/8; P_=[(math.sin(a)*q*1.02,87.8+y,math.cos(a)*q*1.02) for q,y in((10.4,.2),(9.5,1.8),(6.2,10.2),(3.6,22.2),(1.6,35),(.2,45.5))]; S.append(schlauch(P_,[.6,.7,.6,.5,.35,.12],6))
for i in range(4):
    R=ry(90*i); T_=lambda n: lage(n,R)
    for y in(14,27): F.append(T_(wuerfel((0,y,9.05),(1.1,2.4,.1),.03))); W.append(T_(wuerfel((0,y-2.8,9.4),(1.8,.3,.6),.08))); [W.append(T_(wuerfel((s*1.45,y,9.2),(.3,2.7,.3),.06))) for s in(-1,1)]; W.append(T_(wuerfel((0,y+2.8,9.25),(1.9,.35,.4),.08)))
    W.append(T_(lage(kranz(8.0,9.1,.6,.2,48),None,(0,55,9.3)))); G_.append(T_(lage(kranz(7.7,8.15,.35,.1,48),None,(0,55,9.75)))); S.append(T_(lage(schlauch([(math.sin(a)*8.9,math.cos(a)*8.9,0) for a in np.linspace(-1.1,1.1,16)],np.r_[.2,np.full(14,.55),.2],6),None,(0,55.2,9.5))))
G_+=[lage(dreh([(.4,4.4),(1.4,4.0),(2.0,2.4),(2.5,.8),(3.4,0),(3.2,-.3)],24),None,(0,76.5,0)),kug((0,75.6,0),(.9,.9,.9)),lage(dreh([(.35,0),(.5,1),(1.1,2),(.4,3),(.12,6)],12),None,(0,133,0))]
D+=[wuerfel((0,5,9.1),(3.2,5,.4),.1)]; W+=[lage(kranz(3.2,4.2,.7,.15,40),None,(0,9.6,9.3))]
flach("turm_wand",*ver(*W),13); flach("turm_dach",*ver(*D),8); v,t=ver(*S); dazu("turm_schnee",v,t,plan_uv(v,14,14)); einfarbig("turm_licht",*ver(*F)); v,t=ver(*G_); glatt("turm_gold",v,t,5)
flach("zeiger",*ver(huelle_(np.array([(-.45,-1.6,.12),(.45,-1.6,.12),(-.45,-1.6,-.12),(.45,-1.6,-.12),(-.62,4.4,.12),(.62,4.4,.12),(-.62,4.4,-.12),(.62,4.4,-.12),(0,6.4,0)]))),4)

# ---------- Boden: Platz, Schneeland, Fernstadt ----------
def grund_(U,W): r=900*W**1.9; a=U*2*np.pi; x,z=r*np.sin(a),r*np.cos(a); f=rausch(np.stack([x,0*x,z],-1)/34,5,1.); return np.stack([x,-.25+np.clip((r-80)/120,0,1)*1.2*f-np.clip((r-240)/500,0,1)*6,z],-1)
v,t,uv=gitter(grund_,120,60); v,t=richt(v,putz(v,t),1); dazu("schneeland",v,t,v[:,[0,2]]/40,0)
def scheibe(U,W): a=U*2*np.pi; return np.stack([W*np.sin(a),0*a+.02*(W>.9),W*np.cos(a)],-1)
v,t,uv=gitter(scheibe,72,12); v,t=richt(v,putz(v,t),1); v=np.r_[v,[[0,-.05,0],[.01,-.05,0],[0,-.05,.01]]]; t=np.r_[t,[[len(v)-3,len(v)-2,len(v)-1]]]; dazu("scheibe",v,t,v[:,[0,2]]*.499+.5,1)
r=r_(6); N=[]                                                                               # Schneewehen am Rand des Platzes
for i in range(46): a=i/46*2*math.pi; q=r.uniform(.94,1.04); N.append(kug((math.sin(a)*q,-.004,math.cos(a)*q),(r.uniform(.05,.10),r.uniform(.018,.045),r.uniform(.05,.10)),12,8))
v,t=ver(*N); dazu("wehen",v,t,plan_uv(v,.35,.35))
r=r_(11); W=[]; S=[]; F=[]; n=0
while n<300:
    a=r.uniform(0,2*math.pi); q=115+430*r.uniform()**.8; x,z=math.sin(a)*q,math.cos(a)*q-60
    if abs(x)<34 and z<-90 or abs(x)<74 and z>-215 and z<90 or abs(x*.6+z*.35-175)<22: continue
    b,h,l=r.uniform(5,9),r.uniform(10,20),r.uniform(6,11); g=b*r.uniform(.8,1.2); R=ry(r.choice([0,90])+r.uniform(-14,14)); p=np.array([x,-1-np.clip((q-300)/60,0,5),z]); n+=1
    W.append(lage(huelle_(np.array([(sx*b,y,sz*l) for sx in(-1,1) for sz in(-1,1) for y in(0,h)]+[(0,h+g*.96,sz*l) for sz in(-1,1)],float)),R,p)); S.append(lage(huelle_(np.array([(sx*(b+1),h-1,sz*(l+1)) for sx in(-1,1) for sz in(-1,1)]+[(0,h+g+1.,sz*(l+1)) for sz in(-1,1)],float)),R,p))
    for sz in(-1,1):
        for sx in(-.5,.5):
            for y in(.3,.68):
                if r.uniform()<.62: c=np.array([sx*b,h*y,sz*(l+.12)]); F.append(lage((np.array([(-1.1,-1.5,0),(1.1,-1.5,0),(1.1,1.5,0),(-1.1,1.5,0)])*1.,np.array([[0,1,2],[0,2,3]]) if sz>0 else np.array([[2,1,0],[3,2,0]])),R,p+R@c))
flach("stadt_wand",*ver(*W),20); flach("stadt_schnee",*ver(*S),30); einfarbig("stadt_licht",*ver(*F))

# ---------- Laterne, Lichterketten, Tanne, Schneemann ----------
N=[dreh([(.75,0),(.8,.5),(.45,.9),(.3,1.6),(.2,3),(.17,8.4),(.34,8.7),(.2,9)],14)]+[stab((s*.62*math.cos(a),9.2,s*.62*math.sin(a)),(s*.85*math.cos(a),11.,s*.85*math.sin(a)),.06,.06,.01) for a in(.785,2.356) for s in(-1,1)]+[dreh([(.75,9.0),(.7,9.25)],8),dreh([(1.15,11.),(1.0,11.3),(.3,12.),(.12,12.6)],8)]; v,t=ver(*N); glatt("laterne",v,t,4); einfarbig("laternenlicht",*lage(dreh([(.5,0),(.68,1.5),(.3,1.75)],10),None,(0,9.3,0))); v,t=ver(kug((0,11.75,0),(1.0,.55,1.0)),kug((0,.6,.3),(1.4,.5,1.3))); dazu("laternenschnee",v,t,plan_uv(v,6,6))
N=[]; K=[[],[],[]]                                                                          # Kette über x von -1 bis 1, hängt durch
P_=[(x,-.16*(1-x*x),0) for x in np.linspace(-1,1,33)]; einfarbig("kette",*schlauch(P_,.0022,4))
for i in range(27): x=-0.95+1.9*i/26; K[i%3].append(kug((x,-.16*(1-x*x)-.016,0),(.010,.014,.010),8,6))
for i in range(3): einfarbig(f"kettenlicht{i+1}",*ver(*K[i]))
N=[dreh([(1.2,0),(1.0,4)],10)]; S=[]; K=[[],[],[]]; r=r_(9)
for i in range(8):
    y=3+i*3.1; q=8.6*(1-i/8.8); m=22
    for j in range(m): a=j/m*2*math.pi+i*.4; l=q*r.uniform(.86,1.08); N.append(blatt([(math.sin(a)*l*u,y+3.4*(1-u)**1.2-.5*u,math.cos(a)*l*u) for u in np.linspace(0,1,5)],[.5,1.15*q/8+.4,1.1*q/8+.35,.7*q/8+.2,.06],.35,(0,1,0)))
    for j in range(m//2): a=j/m*4*math.pi+i*.4; l=q*r.uniform(.6,.95); S.append(kug((math.sin(a)*l,y+3.4*(1-l/q)**1.2+.05,math.cos(a)*l),(.7*q/8+.35,.30,.7*q/8+.35),7,5))
for i in range(90): u=i/90; a=u*2*math.pi*9; y=3.4+24*u; q=8.6*(1-u*.92)*.93; K[i%3].append(kug((math.sin(a)*q,y,math.cos(a)*q),(.30,.36,.30),7,5))
v,t=ver(*N); glatt("tanne",v,t,5); v,t=ver(*S); dazu("tannenschnee",v,t,plan_uv(v,6,6)); [einfarbig(f"tannenlicht{i+1}",*ver(*K[i])) for i in range(3)]
def zackstern(n,ri,d): P=np.array([[math.sin(i*math.pi/n)*(1 if i%2==0 else ri),math.cos(i*math.pi/n)*(1 if i%2==0 else ri),0] for i in range(2*n)]); v=np.r_[P,[[0,0,d],[0,0,-d]]]; i=np.arange(2*n); j=(i+1)%(2*n); return v,aussen(v,np.r_[np.c_[i,j,np.full(2*n,2*n)],np.c_[j,i,np.full(2*n,2*n+1)]])
einfarbig("baumstern",*zackstern(5,.42,.28))
v,t=ver(kug((0,1.7,0),(2.1,1.9,2.1),24,16),kug((0,4.3,0),(1.5,1.4,1.5),24,16),kug((0,6.3,0),(1.1,1.05,1.1),24,16)); dazu("schneemann",v,t,plan_uv(v,8,8)); v,t=ver(dreh([(1.25,7.05),(1.3,7.2),(.8,7.28),(.78,8.7),(.7,8.8)],24),*[kug((math.sin(a)*1.0,6.62,math.cos(a)*1.0),(.13,.15,.10)) for a in(-.38,.38)],*[kug((0,y,z),(.16,.16,.12)) for y,z in((5.0,1.36),(4.3,1.48),(3.6,1.36))],*[kug((math.sin(a)*1.02,5.95-.18*math.cos(a*3.2),math.cos(a)*1.02),(.07,.07,.06),6,5) for a in(-.5,-.3,-.1,.1,.3,.5)],schlauch([(-1.3,4.6,0),(-2.4,5.5,.2),(-3.3,6.6,.3)],[.13,.10,.05],6),schlauch([(1.3,4.6,0),(2.4,5.0,.4),(3.2,6.1,.5)],[.13,.10,.05],6)); glatt("schneemannteile",v,t,4); v,t=lage(dreh([(.22,0),(.18,.4),(.02,1.3)],10),rx(90),(0,6.25,1.0)); glatt("moehre",v,t,3); v,t=ver(lage(schlauch([(math.sin(a)*1.12,5.35+.08*math.sin(a*2),math.cos(a)*1.12) for a in np.linspace(0,6.283,24)],.34,8)),stab((.6,5.3,1.15),(.95,3.5,1.55),.34,.14,.05)); glatt("schneemannschal",v,t,3)

# ---------- Die Riesenrakete: steht auf y=0, Gesicht nach +Z ----------
p=[(4.6,0),(5.0,.5),(5.0,26),(4.7,26.5)]; v,t=dreh(p,64); uv=np.stack([np.arctan2(v[:,0],v[:,2])/(2*np.pi)+.5,1-np.clip(v[:,1]/26.5,.01,.99)],-1)
w_=np.arange(65)/64*2*np.pi-np.pi; Y_=np.array([0,.5,9,18,26,26.6]); Q=np.array([4.6,5,5,5,5,4.6]); v=np.stack([Q[:,None]*np.sin(w_),np.repeat(Y_[:,None],65,1),Q[:,None]*np.cos(w_)],-1).reshape(-1,3); ix=np.arange(6*65).reshape(6,65); q=np.stack([ix[:-1,:-1],ix[1:,:-1],ix[1:,1:],ix[:-1,1:]],-1).reshape(-1,4); t=aussen(v,np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]); dazu("r_rumpf",v,t,np.stack([np.tile(w_/(2*np.pi)+.5,6),1-np.repeat(Y_/26.6,65)*.98-.01],-1))
v,t=dreh([(5.0,26.2),(6.2,26.4),(6.3,27),(5.2,29.5),(3.4,34),(1.6,38.5),(.05,42)],64); dazu("r_spitze",v,t,np.stack([(np.arctan2(v[:,0],v[:,2])/(2*np.pi)+.5)*1.,v[:,1]/9],-1)); FL["r_spitze"]=0
N=[lage(kranz(4.95,5.5,.55,.18,64),rx(90),(0,y,0)) for y in(.7,8.4,25.4)]+[kug((0,42.3,0),(.9,.9,.9),16,12),dreh([(3.6,-2.2),(3.9,-2.0),(3.0,0),(2.6,.4)],32)]
for i in range(4): a=i*math.pi/2+math.pi/4; N.append(lage(huelle_(np.array([(4.6,6.5,.35),(4.6,6.5,-.35),(4.6,.6,.35),(4.6,.6,-.35),(9.2,-1.2,.18),(9.2,-1.2,-.18),(8.8,1.8,.18),(8.8,1.8,-.18)])),ry(math.degrees(a))))
v,t=ver(*N); glatt("r_gold",v,t,7); v,t=ver(stab((0,24,-5.9),(0,-34,-5.9),.75,.75,.15),*[lage(kranz(5.05,5.45,.3,.1,48),rx(90),(0,y,0)) for y in(20.8,21.6)]); glatt("r_stab",v,t,6)
N=[]                                                                                        # Seile, mit denen die Gegner festgebunden sind
for k,y in enumerate((12.2,13.2,14.2)): N.append(schlauch([(math.sin(a)*(6.9+.3*math.sin(a*5+k)),y+.35*math.sin(a*3+k*2),math.cos(a)*(6.9+.3*math.sin(a*5+k))) for a in np.linspace(0,2*math.pi,80)],.26,7))
v,t=ver(*N); glatt("r_seil",v,t,3)
N=[dreh([(1.35,0),(1.5,.3),(1.5,6.4),(1.7,6.6),(1.7,7.4),(1.1,7.4),(1.1,5)],24)]; v,t=ver(*N); dazu("moerser",v,t,np.stack([(np.arctan2(v[:,0],v[:,2])/(2*np.pi)+.5)*2,v[:,1]/7],-1))

v,t=schlauch([(9*math.sin(u*7)*(1-u)**.7*min(u*5,1)+.9*(1-u),.22,-2.2-55*u) for u in np.linspace(0,1,150)],.20,7); glatt("lunte",v,t,1.6)

# ---------- Raketenlanze: Griff bei y=0, Spitze nach +Y ----------
w_=np.arange(33)/32*2*np.pi-np.pi; Y_=np.array([.95,1.6,2.6,3.6,4.6,5.4,5.9]); Q=np.array([.62,.52,.40,.29,.18,.09,.03]); v=np.stack([Q[:,None]*np.sin(w_),np.repeat(Y_[:,None],33,1),Q[:,None]*np.cos(w_)],-1).reshape(-1,3); ix=np.arange(7*33).reshape(7,33); q=np.stack([ix[:-1,:-1],ix[1:,:-1],ix[1:,1:],ix[:-1,1:]],-1).reshape(-1,4); t=aussen(v,np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]); dazu("lanze",v,t,np.stack([np.tile(w_/(2*np.pi)+.5,7),-np.repeat(Y_,33)/4.2],-1))
N=[dreh([(.10,-2.9),(.13,-2.8),(.13,.55)],14),dreh([(.16,.45),(.95,.62),(1.02,.72),(.90,.80),(.60,.98),(.55,1.05)],32),lage(kranz(.36,.46,.05,.02,28),rx(90),(0,2.6,0)),lage(kranz(.24,.34,.05,.02,28),rx(90),(0,3.75,0)),lage(kranz(.13,.22,.05,.02,28),rx(90),(0,4.75,0)),kug((0,5.98,0),(.10,.16,.10)),dreh([(.3,-3.0),(.34,-2.9),(.2,-2.6)],16)]
for i in range(8): a=i/8*2*math.pi; N.append(kug((math.sin(a)*.82,.74,math.cos(a)*.82),(.07,.07,.07),8,6))
v,t=ver(*N); glatt("lanze_gold",v,t,2.4)
N=[]; F=[]
for i in range(3):
    a=i/3*2*math.pi; c=(math.sin(a)*.42,0,math.cos(a)*.42); N.append(lage(dreh([(.16,-4.5),(.24,-4.3),(.24,-2.8),(.02,-2.1)],16),None,c)); F.append(lage(dreh([(.24,-4.7),(.27,-4.55),(.15,-4.35)],14),None,c)); N.append(lage(huelle_(np.array([(.42,-3.3,.03),(.42,-3.3,-.03),(.42,-4.3,.03),(.42,-4.3,-.03),(1.0,-4.8,.02),(1.0,-4.8,-.02),(.98,-4.2,.02),(.98,-4.2,-.02)])),ry(math.degrees(a)-90)))
v,t=ver(*N); dazu("lanze_duese",v,t,np.stack([np.arctan2(v[:,0],v[:,2])/(2*np.pi)+.5,-v[:,1]/2.2],-1)); v,t=ver(*F); glatt("lanze_ring",v,t,2)
einfarbig("strahl",*ver(dreh([(.34,0),(.52,-.6),(.42,-1.8),(.22,-3.4),(.02,-5.6)],14))); einfarbig("strahlkern",*ver(dreh([(.2,0),(.30,-.5),(.20,-1.6),(.01,-3.2)],12)))
# Fliegerbrille (Kopfmitte = Ursprung, Gesicht nach -Z) und Schal
N=[lage(kranz(.215,.30,.09,.03,28),None,(s*.285,0,-.66)) for s in(-1,1)]+[stab((-.07,.02,-.70),(.07,.02,-.70),.05,.05,.01)]; v,t=ver(*N); glatt("brille",v,t,1.4); einfarbig("brillenglas",*ver(*[lage(dreh([(.225,-.03),(.20,.05),(.02,.075)],24),rx(-90),(s*.285,0,-.66)) for s in(-1,1)]))
v,t=schlauch([(math.sin(a)*.655,.0,math.cos(a)*.655) for a in np.linspace(-2.65,2.65,40)],.055,6); v=v*[1,2.1,1]; glatt("brillenband",v,t,1.4)
v,t=ver(schlauch([(math.sin(a)*.62,.05*math.sin(a*2),math.cos(a)*.60) for a in np.linspace(0,2*math.pi,30)],.20,8),kug((.30,-.06,.60),(.24,.22,.20))); glatt("schalring",v,t,1.2); flach("schal",*quader((.34,.5,.07),.05),1.2)

# ---------- Feuerwerk: Funkenbilder, Radius 1, einfarbig leuchtend ----------
N=[]
for i,d in enumerate(richtungen(230)): l=1 if i%3 else .72; N+=[nadel(d*l*.34,d*l,.0014,.0072)]
einfarbig("b_kugel",*ver(*N)); N=[]
for d in richtungen(120): a=d*.42; b_=d*.98-np.array([0,.02,0]); N+=[nadel(d*.9,d*1.0,.004,.016)]
einfarbig("b_punkte",*ver(*N)); N=[]
for d in richtungen(96):
    P_=[d*u*.86+np.array([0,-.72*u**3,0]) for u in np.linspace(.1,1,8)]; N.append(schlauch(P_,[.001,.003,.005,.0065,.007,.007,.006,.002],3))
einfarbig("b_weide",*ver(*N)); N=[]
for i in range(11):
    a=i/11*2*math.pi; e=np.array([math.sin(a)*.8,.62+.12*math.sin(i*2.),math.cos(a)*.8]); P_=[e*u+np.array([0,-.55*u*u*u,0]) for u in np.linspace(.04,1,9)]; N.append(schlauch(P_,np.array([.006,.010,.014,.017,.018,.018,.016,.011,.002]),4))
    for u in np.linspace(.35,1,9):
        for s in(-1,1): p=e*u+np.array([0,-.55*u**3,0]); N.append(nadel(p,p+np.array([math.sin(a+s*1.1),-.5,math.cos(a+s*1.1)])*.13,.007,.004))
einfarbig("b_palme",*ver(*N)); N=[]
for i in range(70): a=i/70*2*math.pi; d=np.array([math.sin(a),0,math.cos(a)]); N.append(nadel(d*.8,d,.003,.012))
N+=[nadel(d*.2,d*.52,.002,.008) for d in richtungen(80)]; einfarbig("b_ring",*ver(*N)); N=[]
H2=lambda a: np.array([16*math.sin(a)**3,13*math.cos(a)-5*math.cos(2*a)-2*math.cos(3*a)-math.cos(4*a)+2,0])/16.5
for k,s in((64,1.),(48,.72)): N+=[nadel(H2(i/k*2*math.pi)*s*.88,H2(i/k*2*math.pi)*s,.004,.017) for i in range(k)]
einfarbig("b_herz",*ver(*N)); N=[]
ST=lambda i,m: (lambda k,f: (np.array([math.sin(k*math.pi/5),math.cos(k*math.pi/5),0])*(1 if k%2==0 else .42))*(1-f)+(np.array([math.sin((k+1)*math.pi/5),math.cos((k+1)*math.pi/5),0])*(1 if (k+1)%2==0 else .42))*f)(int(i/m*10),i/m*10%1)
for k,s in((90,1.),(60,.6)): N+=[nadel(ST(i,k)*s*.86,ST(i,k)*s,.004,.016) for i in range(k)]
einfarbig("b_stern",*ver(*N))
r=r_(21); einfarbig("goldregen",*ver(*[(lambda p,l: nadel(p,p-[0,l,0],.0006,.0024))(np.array([r.uniform(-.5,.5),r.uniform(-.5,.5),r.uniform(-.5,.5)]),r.uniform(.02,.07)) for _ in range(700)]))
# Ziffern aus sprühenden Funken, Höhe 1, Mitte = Ursprung
bog=lambda cx,cy,rx_,ry_,a,b_,n=16: [(cx+rx_*math.cos(math.radians(q)),cy+ry_*math.sin(math.radians(q))) for q in np.linspace(a,b_,n)]
ZI={0:[bog(0,0,.30,.5,90,450,34)],1:[[(-.2,.28),(.04,.5),(.04,-.5)],[(-.16,-.5),(.24,-.5)]],2:[bog(0,.22,.29,.28,165,-35,18)+[(-.30,-.5),(.32,-.5)]],3:[bog(0,.245,.27,.255,150,-90,18),bog(0,-.235,.30,.265,90,-150,18)],4:[[(.14,-.5),(.14,.5),(-.32,-.18),(.34,-.18)]],5:[[(.28,.5),(-.22,.5),(-.26,.06)]+bog(0,-.19,.31,.31,125,-145,20)],6:[bog(.16,.0,.46,.5,75,180,14)+[(-.30,-.2)],bog(0,-.2,.30,.30,0,360,26)],7:[[(-.30,.5),(.32,.5),(-.08,-.5)]],8:[bog(0,.255,.25,.245,0,360,24),bog(0,-.235,.31,.265,0,360,26)],9:[bog(0,.2,.30,.30,0,360,26),[(.30,.2)]+bog(-.16,.0,.46,.5,0,-75,14)]}
for z,ST_ in ZI.items():
    r=r_(z); N=[]
    for P_ in ST_:
        P_=np.array(P_); s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P_,axis=0),axis=1))]; m=max(int(s[-1]/.03),3); Q=np.stack([np.interp(np.linspace(0,s[-1],m),s,P_[:,i]) for i in(0,1)]+[np.zeros(m)],-1); N.append(schlauch(Q,.021,5))
        for q in Q:
            for _ in range(4): a=r.uniform(0,2*math.pi); d=np.array([math.cos(a),math.sin(a),r.uniform(-.5,.5)]); N.append(nadel(q,q+d*r.uniform(.05,.13),.008,.003))
    einfarbig(f"ziffer{z}",*ver(*N))

# ---------- Der Feuervogel: aufrecht, Brust nach +Z, Körper etwa 1 hoch; drei Lagen von Rot nach Gelb ----------
def lagen(name,F,G3=None):
    for k,(l,w,d) in enumerate(((1,1,.012),(.74,.62,.022),(.46,.34,.032))):
        N=[]
        for P_,b_ in F: P_=np.array(P_,float); m=int(np.ceil((len(P_)-1)*l))+1; u=np.linspace(0,l,len(P_)); Q=np.stack([np.interp(u*(len(P_)-1),np.arange(len(P_)),P_[:,i]) for i in range(3)],-1); q=np.linspace(0,1,len(P_)); W=b_*w*np.clip(np.sin(np.clip(q*1.02+.06,0,1)**.62*np.pi),.03,1); N.append(blatt(Q,W,d))
        if G3 is not None: N+=G3(k)
        einfarbig(f"{name}{k+1}",*ver(*N))
arm=lambda u: np.array([1.75*u,.62*math.sin(u*2.2)-.10*u,-.10*u])
def schwinge(us,von,bis):
    F=[]
    for i,u in enumerate(us):
        f=(u-von)/(bis-von); a=math.radians(-104+132*u**1.25); l=.62+.62*u; p=arm(u); d=np.array([math.cos(a),math.sin(a),0]); s=np.array([d[1],-d[0],0]); F.append(([p+d*l*q+s*(.16*l*math.sin(q*2.6)*(-1))+np.array([0,0,-.10*q*q]) for q in np.linspace(0,1,9)],.085+.02*u))
    for i,u in enumerate(np.linspace(us[0],us[-1],len(us)+2)): a=math.radians(-96+118*u**1.25); p=arm(u); d=np.array([math.cos(a),math.sin(a),0]); F.append(([p+d*.40*q+np.array([0,0,.03]) for q in np.linspace(0,1,6)],.075))
    for i,u in enumerate(np.linspace(us[0],us[-1],len(us)+4)): a=math.radians(-88+96*u**1.2); p=arm(u); d=np.array([math.cos(a),math.sin(a),0]); F.append(([p+d*.21*q+np.array([0,0,.055]) for q in np.linspace(0,1,5)],.05))
    return F
ruecken=lambda a,b_,sp: (lambda k: [schlauch([arm(u)+[0,0,.02] for u in np.linspace(a,b_,8)],np.linspace(.050,.034,8)*(1,.72,.42)[k]*np.r_[1,1,1,1,1,1,1,sp],8)])
lagen("fl_innen",schwinge(np.linspace(.06,.52,6),0,1),ruecken(0,.56,1)); F=schwinge(np.linspace(.58,1.,7),0,1); F=[([np.array(p)-arm(.55) for p in P_],b_) for P_,b_ in F]
lagen("fl_aussen",F,lambda k:[schlauch([arm(u)-arm(.55)+[0,0,.02] for u in np.linspace(.53,1.03,8)],np.linspace(.036,.010,8)*(1,.72,.42)[k],8)])
F=[]
for i in range(9):                                                                          # Schweif
    s=(i-4)/4; l=1.55-.35*abs(s)+(.25 if i%2 else 0); F.append(([(.10*s+.62*s*q+.10*math.sin(q*4+i),-.42-l*q+.18*math.sin(q*3.1)*abs(s),-.06-.12*math.sin(q*2)) for q in np.linspace(0,1,14)],.075))
for i in range(7): s=(i-3)/3; F.append(([(.05*s+.16*s*q,.72+.34*q*(1-.35*abs(s)),.06-.26*q-.10*q*q) for q in np.linspace(0,1,7)],.034))     # Kopfschmuck
for i in range(9): s=(i-4)/4; F.append(([(.16*s+.06*s*q,.20-.42*q-.05*abs(s),.13-.05*q) for q in np.linspace(0,1,6)],.06))                 # Brustfedern
RAD=lambda y: float(np.interp(y,[-.5,-.36,-.12,.12,.34,.52,.66,.74],[.02,.08,.15,.175,.13,.085,.07,.05]))
def koerper(k):
    g=(1,.74,.46)[k]; Z=[]
    for j,y in enumerate(np.linspace(.50,-.34,9)):                                          # Federreihen rund um den Leib, Spitzen in Gelb
        for i in range(11):
            a=(i+.5*(j%2))/11*2*math.pi; R0=RAD(y)+.012; R1=RAD(y-.17)+.050+.012*k; l=(1,.72,.45)[k]; Z.append(blatt([(math.sin(a)*(R0+(R1-R0)*q*l),y-.19*q*l,math.cos(a)*(R0+(R1-R0)*q*l)+.02) for q in np.linspace(0,1,5)],np.array([.6,1,.9,.6,.05])*.052*(1,.66,.36)[k],.008+.006*k,(math.sin(a),.2,math.cos(a))))
    return Z+[schlauch([(0,-.50,-.05),(0,-.36,-.02),(0,-.12,.02),(0,.12,.04),(0,.34,.02),(0,.52,-.01),(0,.66,.03),(0,.74,.09)],np.array([.02,.08,.15,.175,.13,.085,.07,.05])*g,12),kug((0,.72,.08),np.array([.11,.105,.13])*g,14,10)]
lagen("fl_leib",F,koerper)
einfarbig("fl_schnabel",*ver(schlauch([(0,.73,.17),(0,.725,.26),(0,.69,.33),(0,.63,.36)],[.055,.045,.025,.003],8),schlauch([(0,.685,.17),(0,.665,.24),(0,.64,.28)],[.035,.025,.003],8))); einfarbig("fl_auge",*ver(*[lage(kug((0,0,0),(.022,.034,.034)),None,(s*.092,.755,.135)) for s in(-1,1)]))
r=r_(33); N=[]
for i in range(420): u=r.uniform(-1,1); a=arm(abs(u)); l=r.uniform(0,1.35); p=np.array([np.sign(u)*(a[0]*1.25+.1),a[1]-l*(.4+abs(u)*.3)+r.uniform(-.1,.35),r.uniform(-.12,.12)]); N.append(kug(p,np.full(3,r.uniform(.005,.013)),4,3))
einfarbig("fl_funken",*ver(*N))

# ---------- Wolken, Rauch, Fallschirm ----------
r=r_(41); N=[kug((r.normal()*.34,r.uniform(-.22,.3),r.normal()*.34),np.array([1,.86,1])*r.uniform(.16,.36),14,10) for _ in range(34)]; v,t=ver(*N); dazu("rauch",v,t,plan_uv(v,1.4,1.4))
# Wolkendecke: Höhenfeld aus vielen Quellköpfen, große mit kleinen obendrauf
def wolkenfeld():
    r=r_(47); nu,nv=196,50; a=np.linspace(0,2*np.pi,nu+1); q=.012+.988*np.linspace(0,1,nv+1)**1.55; A,Q=np.meshgrid(a,q,indexing='ij'); X,Z=np.sin(A)*Q,np.cos(A)*Q
    H=np.full(X.shape,-.02)
    def kopf(x,z,b,y):
        nonlocal H
        d2=(X-x)**2+(Z-z)**2; h=y+.80*np.sqrt(np.maximum(b*b-d2,0))-(d2>b*b)*9; k=.006+.05*b; H=np.where(h>-5,np.logaddexp(H/k,np.maximum(h,-1)/k)*k,H)
    P=[]
    for i in range(330):
        g=i*2.39996+r.uniform(-.2,.2); w=((i+.5)/330)**.62; b=(.026+.085*w)*r.uniform(.7,1.35); x,z=math.sin(g)*w,math.cos(g)*w; P.append((x,z,b)); kopf(x,z,b,-.35*b+r.uniform(-.004,.006)+.022*max(w-.35,0)*r.uniform(0,2.2))
    for x,z,b in P:
        for _ in range(5): g=r.uniform(0,6.283); d=b*r.uniform(.25,.8); kopf(x+math.sin(g)*d,z+math.cos(g)*d,b*r.uniform(.22,.42),float(.80*math.sqrt(max(b*b-d*d,0))-.42*b))
    v=np.stack([X,H,Z],-1).reshape(-1,3); i=np.arange(nu)[:,None]*(nv+1)+np.arange(nv)[None]; i=i.ravel(); t=np.concatenate([np.stack([i,i+nv+2,i+nv+1],-1),np.stack([i,i+1,i+nv+2],-1)])
    n=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]); t=np.where((n[:,1]<0)[:,None],t[:,::-1],t); return v,t
v,t=wolkenfeld(); dazu("wolkenbank",v,t,np.stack([v[:,0]*5,v[:,2]*5],-1))
def schirm(U,W): a=U*2*np.pi; b=W*np.pi*.5; r=np.sin(b)*(1-.05*(np.abs(np.sin(a*4))**.5<.35)); return np.stack([r*np.cos(a),np.cos(b)*.72+.05*np.abs(np.sin(a*4))*W**3,r*np.sin(a)],-1)
v,t,uv=gitter(schirm,48,10); t=putz(v,t); n=len(v); v2,t2,uv2=np.r_[v,v*.97-[0,.01,0]],np.r_[t,t[:,::-1]+n],np.r_[uv,uv]; dazu("schirm",v2,t2,uv2)
einfarbig("schirmseile",*ver(*[schlauch([(math.cos(a)*.99,.03,math.sin(a)*.99),(0,-1.5,0)],.010,4) for a in np.arange(8)/8*2*np.pi]))
v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=2
huelle("brocken",3,14,(1,.8,1)); r=r_(51); v,t=ver(*[kug(d*r.uniform(.35,1.)*np.array([1,1.2,1])*(1 if d[1]>-.1 else .4)+[0,.3,0],np.full(3,.012+.055*r.uniform(0,1)**2.2),7,5) for d in richtungen(210)]); dazu("schneespritzer",v,t,plan_uv(v,.6,.6))

# ---------- Texturen ----------
n=256
for nm,st,se in(("putz_a",[(0,'8c6c54'),(.45,'e0c49c'),(1,'fff0d0')],1),("putz_b",[(0,'7c3c3c'),(.5,'d08474'),(1,'f8c8b0')],3),("putz_c",[(0,'7c5420'),(.5,'d8a044'),(1,'ffdc90')],5),("putz_d",[(0,'2c4c64'),(.5,'6c9cb0'),(1,'bce0e4')],7)):
    f,g=rausch2(n,n,se,30,40,5),rausch2(n,n,se+1,3,3,2); tex(nm,rampen(np.clip(.6+.15*f+.05*g,0,1),st))
y,x=np.mgrid[0:n,0:n]/n; tex("holz",rampen(np.clip(.45+.16*rausch2(n,n,11,40,3,5)+.12*np.sin(y*2*np.pi*14+rausch2(n,n,12,50,12,3)),0,1),[(0,'180c08'),(.5,'4c2c1c'),(1,'8c5c38')]))
def ziegel(a,b_,c_,fu,seed,nx,ny,ver_=.5):
    y,x=np.mgrid[0:n,0:n]/n; re=np.floor(y*ny); xx=(x*nx+ver_*(re%2))%nx; fx,fy=xx%1,y*ny%1; w=r_(seed).uniform(0,1,(ny,nx))[re.astype(int)%ny,np.floor(xx).astype(int)%nx]; b=rampen(np.clip(.25+.5*w+.10*rausch2(n,n,seed,8,8,4),0,1),[(0,a),(.5,b_),(1,c_)]); k=np.minimum(np.minimum(fx,1-fx)*n/nx,np.minimum(fy,1-fy)*n/ny); return mische(b,C(fu),np.clip((2.6-k)/2,0,1))
tex("dach_t",ziegel('241418','4c2830','84484c','140a10',13,10,14)); tex("stein",ziegel('4c5470','8088a0','b8c0cc','2c3048',14,5,9)); 
f=rausch2(512,512,15,60,60,6); g=rausch2(512,512,16,2,2,2); b=rampen(np.clip(.62+.16*f+.03*g,0,1),[(0,'7c98d4'),(.45,'b8ccf0'),(1,'ffffff')]); tex("schnee",mische(b,C('ffffff'),np.clip(g-2.1,0,1)))
def platz():
    N_=512; y,x=(np.mgrid[0:N_,0:N_]+.5)/N_*2-1; R=np.hypot(x,y); W=np.arctan2(y,x); k=np.floor(R*26); m=np.maximum(np.round(k*2*np.pi*.62),1); s=(W/(2*np.pi)+.5)*m+k*.37; fx,fr=s%1,(R*26)%1; w=np.sin(np.floor(s)*12.9898+k*78.233)*43758.5453%1; b=rampen(np.clip(.2+.6*w,0,1),[(0,'3c4464'),(.5,'646c90'),(1,'989cb8')]); fu=np.minimum(np.minimum(fx,1-fx)*2.6,np.minimum(fr,1-fr)*2.2); b=mische(b,C('20243c'),np.clip((.42-fu)*4,0,1))
    for r0,r1,c_ in((.30,.335,'d8a850'),(.62,.655,'d8a850'),(.96,1.,'8c90b0')): b=mische(b,C(c_),((R>r0)&(R<r1))*.8*np.clip(fu*3,0,1))
    a=np.abs(((W/(2*np.pi)*8)%1)-.5)*2; z=(.30+.32*(a)**1.0); b=mische(b,C('b04048'),((R<z)&(R<.62)&(R>.335))*.62*np.clip(fu*3,0,1)); q=rausch2(N_,N_,17,44,44,6)+.9*np.clip((R-.55)*2,0,1)*1.6; return mische(b,rampen(np.clip(.7+.12*rausch2(N_,N_,18,9,9,3),0,1),[(0,'98b0e0'),(1,'ffffff')]),np.clip(q*1.7-.75,0,1)*.93)
tex("platz",platz())
f=rausch2(n,n,19,22,22,4); y,x=np.mgrid[0:n,0:n]/n; tex("gold",rampen(np.clip(.50+.13*f+.10*np.sin(x*6.28*2+f*.6),0,1),[(0,'5c3408'),(.35,'b87418'),(.6,'f0b840'),(.85,'ffe48c'),(1,'fff8dc')]))
s=((x*2-y*2)%1)<.5; b=np.where(s[...,None],C('e02c3c'),C('fff4e4')); k=np.abs(((x*2-y*2)*2)%1-.5); b=mische(b,C('e8b040'),np.clip((k-.40)*16,0,1)); tex("streifen",b*(1-.06*np.clip(rausch2(n,n,20,10,10,3),-1,2))[...,None])
tex("blaustern",mische(rampen(np.clip(.5+.2*rausch2(n,n,22,30,30,4),0,1),[(0,'101c64'),(1,'2c50c4')]),C('ffe070'),np.maximum.reduce([np.clip((.085*(1-.45*np.abs(np.sin(2.5*np.arctan2((x-cx+.5)%1-.5,(y-cy+.5)%1-.5))))-np.hypot((x-cx+.5)%1-.5,(y-cy+.5)%1-.5))*70,0,1) for cx,cy in((.2,.2),(.7,.45),(.35,.75),(.9,.9))])))
def raketenbild():
    k=2; w,h=1024,512; im=Image.new("RGB",(w*k,h*k),(196,24,44)); d=ImageDraw.Draw(im); S_=lambda *p: [(a*k,b_*k) for a,b_ in p]; go=(255,208,84)
    for i in range(-2,34): d.polygon(S_((i*32,h),(i*32+16,h),(i*32+16+70,h-90),(i*32+70,h-90)),fill=(255,240,220))
    for y0,y1,f_ in((h-96,h-88,go),(0,26,(24,36,120)),(26,32,go)): d.rectangle([0,y0*k,w*k,y1*k],fill=f_)
    def st(cx,cy,q,f_,m=5,ri=.42,dr=0): d.polygon(S_(*[(cx+q*(1 if j%2==0 else ri)*math.sin(j*math.pi/m+dr),cy-q*(1 if j%2==0 else ri)*math.cos(j*math.pi/m+dr)) for j in range(2*m)]),fill=f_)
    for i in range(16): st(i*64+32,13,9,go)
    r=r_(5)
    for i in range(26):
        x0,y0=r.uniform(0,w),r.uniform(60,h-130)
        if abs(x0-w/2)>190: st(x0,y0,r.uniform(10,24),go if i%2 else (255,240,220),dr=r.uniform(0,1))
    cx,cy=w/2,225; E=lambda x_,y_,a,b_,f_: d.ellipse([(x_-a)*k,(y_-b_)*k,(x_+a)*k,(y_+b_)*k],fill=f_)
    st(cx,cy,205,go,16,.80); st(cx,cy,188,(255,120,40),16,.84,.1); E(cx,cy,142,142,(255,226,120)); E(cx,cy,132,132,(240,60,48))
    for s in(-1,1):
        E(cx+s*54,cy-28,40,34,(255,250,236)); E(cx+s*46,cy-22,17,19,(20,12,28)); E(cx+s*40,cy-29,6,6,(255,255,255)); d.polygon(S_((cx+s*8,cy-34),(cx+s*108,cy-92),(cx+s*112,cy-66),(cx+s*16,cy-18)),fill=(40,12,24)); E(cx+s*92,cy+30,20,15,(255,140,84))
    d.polygon(S_((cx-98,cy+34),(cx+98,cy+34),(cx+74,cy+88),(cx+30,cy+110),(cx-30,cy+110),(cx-74,cy+88)),fill=(36,8,20))
    for i in range(8): x0=cx-88+i*22; d.polygon(S_((x0,cy+34),(x0+22,cy+34),(x0+11,cy+62)),fill=(255,250,236))
    for i in range(6): x0=cx-58+i*19.5; d.polygon(S_((x0,cy+108-abs(i-2.5)*5),(x0+19,cy+108-abs(i-2.5)*5),(x0+10,cy+82)),fill=(255,250,236))
    E(cx,cy+8,13,10,(196,30,40)); a=np.array(im.resize((w,h),Image.LANCZOS)).astype(float); return np.clip(a*(1+.05*rausch2(h,w,23,3,3,3))[...,None],0,255)
tex("rakete_t",raketenbild())
tex("rot_t",rampen(np.clip(.5+.16*rausch2(128,128,24,20,20,4),0,1),[(0,'7c0c20'),(.5,'d02c3c'),(1,'ff6c5c')])); y,x=np.mgrid[0:128,0:128]/128; tex("schal_t",rampen(np.clip(.55+.28*np.sin(x*2*np.pi*16)*np.sin(y*2*np.pi*16)+.1*rausch2(128,128,25,14,14,3),0,1),[(0,'9c1424'),(.6,'ec3c3c'),(1,'ff9070')])); tex("seil_t",rampen(np.clip(.5+.4*np.sin((x+y)*2*np.pi*8),0,1),[(0,'6c4424'),(1,'e8c080')])); tex("leder",rampen(np.clip(.5+.2*rausch2(128,128,26,8,8,4),0,1),[(0,'2c1810'),(1,'8c5c3c')])); tex("dunkel_t",rampen(np.clip(.5+.2*rausch2(64,64,27,8,8,3),0,1),[(0,'101018'),(1,'3c3848')])); tex("moehre_t",rampen(np.clip(.5+.2*rausch2(64,64,28,8,3,3),0,1),[(0,'c44c0c'),(1,'ff9c3c')]))
tex("tanne_t",rampen(np.clip(.45+.2*rausch2(128,128,29,3,12,4),0,1),[(0,'04281c'),(.5,'0c5438'),(1,'3c9464')])); f=rausch2(n,n,30,30,30,5); tex("wolke_t",rampen(np.clip(.62+.14*f,0,1),[(0,'7c84bc'),(.5,'c0c4e8'),(1,'ffffff')])); y,x=np.mgrid[0:64,0:128]/[[[64]],[[128]]]; s=(np.floor(x*8)%2)[...,None]; tex("schirm_t",np.where(s>0,C('f03c48'),C('fff8ec'))*1.)
hb,hh=1024,512; Y,X=(np.mgrid[0:hh,0:hb]+.5)/[[[hh]],[[hb]]]; ho=np.clip((1-Y*2)*1.1,0,1); f=rausch2(hh,hb,31,110,36,6); q=np.clip(.45*f+.1,0,1); b=rampen(ho,[(0,'5c5ca8'),(.07,'443c94'),(.2,'282c78'),(.5,'141c54'),(1,'080e30')]); b=mische(b,rampen(np.clip(ho*1.4,0,1),[(0,'9c74c4'),(.5,'3c4ca4'),(1,'24307c')]),q*np.clip(ho*6,0,1)*.65); r=r_(32); s=np.zeros((hh,hb))
for i in range(1500): a,c=int(r.uniform(0,hb)),int(r.uniform(0,hh*.5)); s[c,a]+=r.uniform(.2,1.)**2
for i in range(80): a,c=int(r.uniform(3,hb-3)),int(r.uniform(3,hh*.42)); s[c,a]=1.; s[c,a-1:a+2]+=.6; s[c-1:c+2,a]+=.6
T["himmel_t"]=(mische(b,C('fff8e8'),np.clip(s*np.clip(ho*8-.6,0,1),0,1)),None)
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(Y,X); ALT=.03
alpha("schein",np.clip(1-R_,0,1)**2.2); alpha("funkel",np.clip(np.clip(ALT/(np.abs(X)+.02)*(1-np.abs(Y))**3+ALT/(np.abs(Y)+.02)*(1-np.abs(X))**3,0,1)*np.clip(1.05-R_,0,1)*np.clip((.98-R_)*2.5,0,1)+np.clip(1-R_*3,0,1),0,1))
r=np.random.default_rng(8); s=np.zeros((n,n))
for i in range(60): a=r.uniform(-np.pi,np.pi); s+=np.exp(-(np.angle(np.exp(1j*(W_-a)))/r.uniform(.006,.03))**2)*np.clip(1-R_/r.uniform(.6,1),0,1)*r.uniform(.4,1)
alpha("strahlen",s*np.clip(R_*4,0,1)+np.clip(1-R_*3,0,1)); alpha("ring",np.clip(np.exp(-((R_-.88)/.035)**2)+.25*np.exp(-((R_-.66)/.03)**2),0,1)*(R_<.985)); alpha("sonne",np.clip(np.clip((.52-R_)*30,0,1)+np.clip(1-(R_-.5)/.5,0,1)**2.5*.6,0,1)*(R_<.99))
f=rausch2(n,n,33,30,26,6); alpha("dunst",np.clip((.55+.28*f)*np.clip(1.05-R_*1.05,0,1)**.8,0,1)*np.clip((1-R_)*5,0,1)); f=rausch2(n,n,34,22,22,6); alpha("gischt",np.clip((.98+.24*f-R_*1.35)*2.4,0,1)*np.clip((1-R_)*6,0,1))
f=rausch2(n,n,35,34,20,5); alpha("wolke",np.clip((.95+.34*f-np.hypot(X*1.05,Y*1.7))*2.2,0,1)*np.clip((1-np.abs(X))*5,0,1)*np.clip((1-np.abs(Y))*5,0,1))
Y1,X1=(np.mgrid[0:128,0:64]+.5)/[[[128]],[[64]]]; u=np.abs(X1*2-1); alpha("aura",(np.clip(1-u,0,1)**2.6*.8+np.exp(-(u/.10)**2)*.7)*np.clip(np.minimum(Y1,1-Y1)*9,0,1)); alpha("lichtschacht",np.clip(1-u,0,1)**1.3*np.clip(1-Y1,0,1)**.9*np.clip(Y1*12,0,1)*(.8+.2*rausch2(128,64,48,3,60,3).clip(-1,1)))
f=rausch2(n,n,35,34,20,5); r=r_(52); fl=np.zeros((n,n))
for i in range(6): a=i*math.pi/3; e=X*math.cos(a)+Y*math.sin(a); g=-X*math.sin(a)+Y*math.cos(a); fl=np.maximum(fl,np.clip((.055-np.abs(g))*30,0,1)*(e>0)*(e<.9)); [fl:=np.maximum(fl,np.clip((.045-np.abs(np.abs(g)-(e-q)*.9))*30,0,1)*(e>q)*(e<q+.24)) for q in(.35,.6)]
alpha("flocke",np.maximum(fl,np.clip(1-R_*1.4,0,1)*.35))
alpha("mond",np.clip(np.clip((.50-R_)*40,0,1)*(.86+.09*rausch2(n,n,53,24,24,4).clip(-2,1))+np.clip(1-(R_-.48)/.5,0,1)**3*.35*(R_<.99),0,1))
def ziffernblatt():
    N_=512; k=2; im=Image.new("RGB",(N_*k,)*2,(255,226,150)); d=ImageDraw.Draw(im); c=N_*k/2; fo=ImageFont.truetype(FONT+"dejavu/DejaVuSerif-Bold.ttf",92)
    d.ellipse([c*.10,c*.10,c*1.9,c*1.9],outline=(84,44,24),width=14); d.ellipse([c*.42,c*.42,c*1.58,c*1.58],outline=(150,90,40),width=7)
    for i in range(60): a=i/60*2*math.pi; q=.86 if i%5 else .82; d.line([(c+c*q*math.sin(a),c-c*q*math.cos(a)),(c+c*.90*math.sin(a),c-c*.90*math.cos(a))],fill=(84,44,24),width=6 if i%5 else 14)
    for i,z in enumerate(("XII","I","II","III","IV","V","VI","VII","VIII","IX","X","XI")): a=i/12*2*math.pi; d.text((c+c*.70*math.sin(a),c-c*.70*math.cos(a)),z,font=fo,fill=(70,30,20),anchor="mm")
    for i in range(12): a=i/12*2*math.pi; d.polygon([(c+c*.40*math.sin(a),c-c*.40*math.cos(a)),(c+c*.12*math.sin(a+.26),c-c*.12*math.cos(a+.26)),(c+c*.12*math.sin(a-.26),c-c*.12*math.cos(a-.26))],fill=(224,150,60) if i%2 else (200,84,50))
    a=np.array(im.resize((N_,N_),Image.LANCZOS)).astype(float); y,x=(np.mgrid[0:N_,0:N_]+.5)/N_*2-1; R=np.hypot(x,y); return mische(a,C('ff9c3c'),np.clip((R-.55)*.8,0,1)*.6),np.clip((.985-R)*60,0,1)
T["ziffernblatt"]=ziffernblatt()

if __name__=="__main__":
    schreiben(tuple(k for k in M if FL[k]==3 or k in("schneeland","himmel","scheibe","wolkenbank","rauch","schirm","tannenschnee","stadt_schnee","schneespritzer","wehen")))
    if len(sys.argv)>1:
        B_=[]
        for k,(rgb_,al) in T.items():
            h,w=rgb_.shape[:2]; a=np.ones((h,w)) if al is None else al; im=Image.fromarray(np.clip(rgb_*a[...,None],0,255).astype('uint8')); im.thumbnail((180,240)); q=Image.new("RGB",(186,262),(40,40,48)); q.paste(im,(3,16)); ImageDraw.Draw(q).text((3,2),k,fill=(255,255,255)); B_.append(q)
        S=Image.new("RGB",(186*11,262*((len(B_)+10)//11))); [S.paste(b,(i%11*186,i//11*262)) for i,b in enumerate(B_)]; S.save(sys.argv[1])
