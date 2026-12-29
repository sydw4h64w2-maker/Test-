"""Erzeugt alle Modelle und Texturen von „Weltenbogen“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
from grund import *
def alpha(name,a): T[name]=(np.ones(a.shape+(3,))*255,np.clip(a,0,1))
def rausch2(h,w,seed,sx,sy,okt=5):
    r=np.random.default_rng(seed); o=0; g=1
    for k in range(okt): a=G(r.normal(size=(h,w)),(sy/2**k,sx/2**k),mode='wrap'); o=o+g*a/a.std(); g*=.55
    return o/o.std()
def flaeche(F,nu,nv,uvf=None): v,t,uv=gitter(F,nu,nv); t=putz(v,t); return v,t,(uv if uvf is None else uvf(v,uv))
def oben(v,t): return t if np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,1].sum()>0 else t[:,::-1]   # Flächen zeigen nach oben
def kurve(P,n): P=np.array(P,float); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; from scipy.interpolate import CubicSpline as CS; return CS(d/d[-1],P)(np.linspace(0,1,n))

# ---------- Blätter: gebogene Rauten, beidseitig ----------
def blaetter(pos,nor,lg,br,seed,knick=.18,dreh=1.):                                                  # pos, nor (n,3): Ansatz und Richtung der Blattfläche
    g=np.random.default_rng(seed); n=len(pos); nor=nor/np.linalg.norm(nor,axis=1)[:,None]; a=g.normal(size=(n,3)); a[:,1]-=.55*dreh; y=a-nor*(a*nor).sum(1)[:,None]; y/=np.linalg.norm(y,axis=1)[:,None]; y=y+nor*g.uniform(.05,.6,(n,1)); y/=np.linalg.norm(y,axis=1)[:,None]; x=np.cross(y,nor); x/=np.linalg.norm(x,axis=1)[:,None]; z=np.cross(x,y); l=(lg*g.uniform(.65,1.25,n))[:,None]; b=l*br
    v=np.stack([pos,pos+y*l*.45-x*b-z*l*knick*.3,pos+y*l*.45+x*b-z*l*knick*.3,pos+y*l-z*l*knick,pos+y*l*.45+z*l*.05],1); q=np.array([[0,1,4],[0,4,2],[1,3,4],[4,3,2]]); q=np.r_[q,q[:,::-1]]
    f=g.uniform(0,1,(n,1)); u=np.concatenate([f*0+.05,f*0+.4,f*0+.4,f*0+.95,f*0+.45],1); uv=np.stack([np.repeat(f,5,1),u],-1)
    return v.reshape(-1,3),(q[None]+np.arange(n)[:,None,None]*5).reshape(-1,3),uv.reshape(-1,2)
def laub(name,seed,n,lg,ballen):                                                                      # Laubballen: Blätter auf Kugelhaufen, innen ein dunkler Kern
    g=np.random.default_rng(seed); c=np.array([b[:3] for b in ballen],float); r=np.array([b[3] for b in ballen],float); w=r**2/sum(r**2); k=g.choice(len(r),n,p=w); d=g.normal(size=(n,3)); d/=np.linalg.norm(d,axis=1)[:,None]; p=c[k]+d*(r[k]*g.uniform(.86,1.04,n))[:,None]*[1,.8,1]
    drin=np.zeros(n,bool)
    for a,q in zip(c,r): drin|=np.linalg.norm((p-a)/[1,.8,1],axis=1)<q*.84
    p,d=p[~drin],d[~drin]; v,t,uv=blaetter(p,d,lg,.30,seed); V_,T_,U_=[v],[t],[uv]; o=len(v)
    for a,q in zip(c,r):
        kv,kt,_=gitter(kugel,14,9); kt=putz(kv,kt); V_.append(kv*q*.90*[1,.8,1]+a); T_.append(kt+o); U_.append(np.full((len(kv),2),.02)); o+=len(kv)
    v=np.concatenate(V_); dazu(name,v,np.concatenate(T_),np.concatenate(U_)); h=(v[:,1]-v[:,1].min())/np.ptp(v[:,1]); AO[name]=np.clip(.42+.62*h,.3,1)
laub("laub1",1,2300,.34,[(0,0,0,.72),(.62,-.08,.1,.5),(-.6,-.12,.15,.52),(.1,.32,-.3,.5),(-.15,.05,.62,.48),(.25,-.1,-.62,.46)])
laub("laub2",2,2000,.36,[(0,0,0,.66),(.75,.02,-.1,.46),(-.7,.08,-.15,.44),(0,.38,.1,.46),(.3,-.1,.55,.42)])

# ---------- Riesige Waldbäume ----------
def stamm(name,seed,hoehe,ast):
    g=np.random.default_rng(seed); n=7; ph=g.uniform(0,6.28,4); wz=np.sort(g.uniform(0,2*np.pi,n)); kr=g.uniform(-1,1,(2,2))
    def F(U,W):
        a=U*2*np.pi; y=W**1.35*hoehe; r=1.0*(1-.42*W)+.20*np.exp(-y*.9)
        wu=sum(np.exp(-(np.angle(np.exp(1j*(a-w-.12*np.sin(y))))/.24)**2)*(.7+.5*np.sin(i*2.3)) for i,w in enumerate(wz)); r=r+wu*(1.5*np.exp(-y*1.25)+.10*np.exp(-y*.12))+.05*np.sin(9*a+3*np.sin(y*.7)+ph[0])+.04*np.sin(4*a+y*.6)
        return np.stack([r*np.cos(a)+kr[0,0]*W**2*1.6,y-.25*(wu>.4)*np.exp(-y*2),r*np.sin(a)+kr[0,1]*W**2*1.6],-1)
    v,t,uv=flaeche(F,84,46,lambda v,uv:np.stack([uv[:,0]*3,-v[:,1]/5],-1)); N=[(v,t)]; U_=[uv]
    for i in range(ast):
        y=hoehe*(.5+.42*i/ast); w=i*2.4+ph[1]; W=(y/hoehe)**(1/1.35); m=np.array([kr[0,0]*W**2*1.6,y,kr[0,1]*W**2*1.6]); d=np.array([np.cos(w),.35,np.sin(w)]); P=kurve([m,m+d*2.0,m+d*3.6+[0,.7,0],m+d*5+[0,.3,0]],12); q=schlauch(P,np.linspace(.40,.10,12)*(1-.3*i/ast),7); N.append(q); U_.append(np.stack([np.arange(len(q[0]))%7/7,-np.arange(len(q[0]))//7*.12],-1))
    v,t=ver(*N); dazu(name,v,t,np.concatenate(U_)); return
stamm("baum1",3,17,5); stamm("baum2",8,20,6)

# ---------- Boden, Steine, Pflanzen ----------
def boden(U,W):
    a=U*2*np.pi; r=260*W**1.7; x,z=r*np.cos(a),r*np.sin(a); q=np.clip((r-86)/120,0,1); h=.10*np.sin(x*.21+z*.13)*np.sin(z*.17)*np.clip((r-9)/20,0,1)+q**1.3*26*(1+.4*np.sin(a*3+1)+.25*np.sin(a*7))
    return np.stack([x,h,z],-1)
v,t,uv=flaeche(boden,96,46,lambda v,uv:v[:,[0,2]]/31); dazu("wiese",v,oben(v,t),uv)
def platten(name,ringe,seed,h=.30):                                                                    # Steinplatten in Ringen
    g=np.random.default_rng(seed); N=[]
    for ri,ro,n in ringe:
        for i in range(n):
            a0,a1=(i+.04)/n*2*np.pi,(i+.96)/n*2*np.pi; k=max(int(24/n)+2,3); w=np.linspace(a0,a1,k); y=g.uniform(-.06,.05); P=[]
            for rr,hh,f in((ro,-h,0),(ro,y-.07,0),(ro-.07,y,.02),(ri+.07,y,.02),(ri,y-.07,0),(ri,-h,0)): P.append(np.stack([rr*np.cos(w),np.full(k,hh),rr*np.sin(w)],-1))
            N.append(huelle_(np.concatenate(P)))
    v,t=ver(*N); hart_=v[t].reshape(-1,3); dazu(name,hart_,np.arange(len(hart_)).reshape(-1,3),np.stack([(hart_[:,0]+hart_[:,1]*.7)/4,(hart_[:,2]+hart_[:,1]*.7)/4],-1),1)
platten("steinkreis",[(.01,1.6,1),(1.7,3.6,8),(3.7,5.4,14),(5.5,7.4,18)],4); platten("steinplatz",[(.01,4,1),(4.1,8.2,10),(8.3,12.6,16),(12.7,17,22),(17.1,21.5,28)],5)
g=np.random.default_rng(6); N=[]                                                                        # Torbogen aus alten Steinen
for i in range(15): a=np.pi*(i/14); q=quader((.72,.62,.8),.08,R=rz(np.degrees(a))@rx(g.uniform(-4,4)),c=(5*np.cos(a),7+5*np.sin(a),g.uniform(-.1,.1))); N.append(q)
for s in(-1,1):
    for j in range(5): N.append(quader((.9+.06*g.random(),.70,.95),.09,c=(s*5+g.uniform(-.08,.08),.7+1.42*j,g.uniform(-.1,.1)),R=ry(g.uniform(-6,6))))
v,t=ver(*N); q=v[t].reshape(-1,3); dazu("tor",q,np.arange(len(q)).reshape(-1,3),np.stack([(q[:,0]+q[:,2]*.6)/4,-q[:,1]/4],-1),1)
def halme(name,seed,n,h,b,weit,neig):
    g=np.random.default_rng(seed); V_,T_,U_,o=[],[],[],0
    for i in range(n):
        a=g.uniform(0,6.28); r=weit*np.sqrt(g.random()); l=h*g.uniform(.55,1.1); s=np.linspace(0,1,6); d=np.array([np.cos(a),0,np.sin(a)]); q=np.array([-d[2],0,d[0]]); m=np.stack([r*d[0]+d[0]*neig*l*s**2,l*s*(1-.25*s*neig),r*d[2]+d[2]*neig*l*s**2],-1); w=b*(1-s**1.6)*(.4+.6*np.minimum(s*4,1)); v=np.concatenate([m-q*w[:,None],m+q*w[:,None],m+np.array([0,.0,0])-d*w[:,None]*.35]); k=np.arange(5); t=np.r_[np.c_[k,k+1,k+13],np.c_[k,k+13,k+12],np.c_[k+12,k+13,k+7],np.c_[k+12,k+7,k+6]]; t=np.r_[t,t[:,::-1]]; f=g.random(); V_.append(v); T_.append(t+o); U_.append(np.stack([np.full(18,f),np.tile(.08+.85*s,3)],-1)); o+=18
    v=np.concatenate(V_); dazu(name,v,np.concatenate(T_),np.concatenate(U_)); AO[name]=np.clip(.35+.75*v[:,1]/v[:,1].max(),.3,1)
halme("gras",7,60,1.5,.085,1.0,.55); halme("farn",8,26,2.6,.22,.35,1.2)
def bluete_(n,r,h,seed,lagen=2):                                                                       # Blüte aus gewölbten Blättern
    N=[];U_=[]
    for l in range(lagen):
        for i in range(n):
            a=(i+.5*l)/n*2*np.pi*1.; k=1-.32*l
            def F(U,W): x=(U-.5)*2; b=.34*np.sin(np.pi*np.clip(W*.92+.06,0,1))**.7*(1-.18*(W>.9)); y=W; return np.stack([x*b*r*k*1.15,(h*(.35+l*.35)*np.sin(W*1.7)+.10*x**2*r)*1.,y*r*k],-1)
            v,t,uv=gitter(F,4,6); t=np.r_[t,t[:,::-1]]; v=v@ry(np.degrees(a)).T; N.append((v,t)); U_.append(np.stack([uv[:,0]*0+.5+.4*(l%2),.42+.56*uv[:,1]],-1))
    kv,kt=dreh([(.001,.12),(.10,.11),(.16,.03),(.12,-.04),(.001,-.05)],12); N.append((kv*r*1.3,kt)); U_.append(np.full((len(kv),2),.03)); v,t=ver(*N); return v,t,np.concatenate(U_)
v,t,uv=bluete_(5,1.,.32,1); dazu("bluete",v,t,uv)
v,t,uv=blaetter(np.zeros((1,3)),np.array([[0,0,1.]]),1.,.36,3,.3,0); v=v-v.mean(0); dazu("blatt",v,t,uv)
N=[]; g=np.random.default_rng(9)
for i in range(6):
    a=i*2.4; r=.25+.11*i; s=g.uniform(.45,1.1); p=(r*np.cos(a),0,r*np.sin(a)); N.append(lage(dreh([(.10,0),(.075,.5),(.07,.95),(.001,1.)],10),None,p,s)); N.append(lage(dreh([(.001,1.32),(.20,1.26),(.38,1.08),(.43,.92),(.36,.88),(.08,.95),(.001,.96)],16),rz(g.uniform(-9,9)),p,s))
v,t=ver(*N); dazu("pilz",v,t,plan_uv(v,1,1))

# ---------- Der Bogen: Griff im Ursprung, Sehne liegt bei +Z, Pfeil fliegt nach -Z ----------
AST=[(0,0,0),(0,.75,-.18),(0,1.55,-.16),(0,2.35,.22),(0,3.05,.86),(0,3.60,1.30),(0,4.02,1.16),(0,4.22,.82)]
KB=kurve(AST,91); TK=np.gradient(KB,axis=0); TK/=np.linalg.norm(TK,axis=1)[:,None]; NK=np.stack([0*TK[:,0],-TK[:,2],TK[:,1]],-1); SPITZE=KB[-1]; print("Bogenspitze",SPITZE)
def strang(ph,ab,r,win=9.):
    s=np.linspace(0,1,91); a=s*win+ph; d=ab*np.sin(np.pi*np.clip(s*.92+.08,0,1))**.5; return KB+NK*(np.cos(a)*d)[:,None]+np.array([1,0,0])*(np.sin(a)*d)[:,None],r*(1-.72*s**1.4)
for i in range(6):
    a,b=i*15,min(i*15+16,91); N=[]; N2=[]
    for k,(ph,ab,r) in enumerate(((0,.085,.125),(2.09,.085,.115),(4.18,.085,.11))): P,R_=strang(ph,ab,r); N.append(schlauch(P[a:b],R_[a:b],8))
    v,t=ver(*N); dazu(f"bogen{i+1}",v,t,np.stack([(v[:,0]+v[:,2])*1.2,-v[:,1]*.8],-1))
    for j,(q,l,sd) in enumerate(((a+3,.72,1),(a+8,.95,-1),(a+12,.66,1))):                               # Kristallblätter an der Außenseite
        if q>86: continue
        l*=1.0-.05*i; w=np.linspace(0,1,9); ri=-NK[q]*.75+TK[q]*.85; ri/=np.linalg.norm(ri); y=np.stack([w*l],-1); br=.15*l*np.sin(np.pi*w**.75)**.9+.002; bl=klinge_(w*l,br,.045*np.sin(np.pi*w**.75)+.002); X=np.array([1.,0,0]); Z=np.cross(X,ri); m=np.stack([X,ri,Z],1); N2.append(lage(bl,m@ry(28*sd),KB[q]-NK[q]*.06))
    v,t=ver(*N2); dazu(f"kristall{i+1}",v,t,plan_uv(v,1,1))
N=[dreh([(.001,.5),(.13,.5),(.17,.44),(.14,.38),(.155,.1),(.16,0),(.155,-.1),(.14,-.38),(.17,-.44),(.13,-.5),(.001,-.5)],20)]; v,t=ver(*N); dazu("bogengriff",v,t,np.stack([np.arctan2(v[:,0],v[:,2]),-v[:,1]*2],-1))
v,t=huelle_(np.array([[0,.34,0],[0,-.34,0],[.2,0,.0],[-.2,0,0],[0,0,.2],[0,0,-.2],[.13,.12,.13],[-.13,.12,.13],[.13,-.12,-.13],[-.13,-.12,-.13]])); hart("juwel",v,t)
# Pfeil: Spitze bei -Z (z=-3.6), Nocke bei z=0
v,t=schlauch([(0,0,0),(0,0,-3.2)],[.045,.04],8); dazu("schaft",v,t,plan_uv(v,1,1))
v,t=klinge_(np.array([0,.12,.30,.62,1.]),np.array([.05,.20,.13,.09,.002]),np.array([.05,.09,.08,.05,.002])); v,t=ver((v,t),lage((v,t),ry(90),(0,0,0),.86)); dazu("spitze",*lage((v,t),rx(-90),(0,0,-3.05)),np.zeros((len(v),2)))
N=[]
for k in range(3):
    w=np.linspace(0,1,8); bl=klinge_(w*.85,.16*np.sin(np.pi*w**.6)**.8+.002,.015*np.ones(8)); N.append(lage(bl,rz(120*k)@rx(-62)@rz(90)@ry(90),(0,0,-.55)))
v,t=ver(*N); dazu("federn",v,t,plan_uv(v,.5,.5))

# ---------- Rankentor ----------
N=[];U_=[]
for k in range(4):
    w=np.linspace(0,2*np.pi,121); q=9*w+k*np.pi/2; r=1+.055*np.cos(q); P=np.stack([r*np.cos(w),r*np.sin(w),.055*np.sin(q)],-1); N.append(schlauch(P,.030+.012*np.sin(w*5+k),7))
v,t=ver(*N); U0=np.stack([np.arctan2(v[:,1],v[:,0])*4,v[:,2]*8],-1); g=np.random.default_rng(12); w=g.uniform(0,6.28,190); p=np.stack([np.cos(w)*g.uniform(.94,1.08,190),np.sin(w)*g.uniform(.94,1.08,190),g.uniform(-.07,.07,190)],-1); d=p*[1,1,0]*np.where(g.random((190,1))<.7,1,-1)+g.normal(size=(190,3))*.5
dazu("ranke",v,t,U0); lv,lt,lu=blaetter(p,d,.20,.34,13); dazu("rankenblatt",lv,lt,lu)

# ---------- Vier Welten ----------
def zacken(name,seed,n,uvk=3.):                                                                          # Felsnadeln
    g=np.random.default_rng(seed); N=[]
    for i in range(n):
        h=g.uniform(.45,1.25)*(1 if i else 1.5); r=g.uniform(.16,.30); m=7; P=[]
        for f,rr in((0,1.25),(.35,.95),(.7,.6),(.93,.25),(1.,.04)): w=np.arange(m)/m*6.28+g.uniform(0,1); q=rr*r*g.uniform(.75,1.2,m); P.append(np.stack([q*np.cos(w)+f*g.uniform(-.1,.1),np.full(m,f*h)+g.uniform(-.02,.02,m),q*np.sin(w)],-1))
        N.append(lage(huelle_(np.concatenate(P)),rz(g.uniform(-14,14))@rx(g.uniform(-10,10)),(g.uniform(-.55,.55)*(i>0),-.1,g.uniform(-.7,.7)*(i>0))))
    v,t=ver(*N); q=v[t].reshape(-1,3); dazu(name,q,np.arange(len(q)).reshape(-1,3),np.stack([(q[:,0]+q[:,2])*uvk/3,-q[:,1]*uvk/3],-1),1)
zacken("nadel1",21,11); zacken("nadel2",22,9)
def vulkan(U,W): a=U*2*np.pi; r=.16+.84*W**1.7; y=1-W*1.; k=1+.07*np.sin(a*9+4*np.sin(W*5))+.05*np.sin(a*17); y=np.where(W<.04,.88,y); return np.stack([r*k*np.cos(a),y,r*k*np.sin(a)],-1)
v,t,uv=flaeche(vulkan,90,30,lambda v,uv:np.stack([uv[:,0]*3,uv[:,1]],-1)); dazu("vulkan",v,t,uv)
def spritz(U,W): a=U*2*np.pi; n=np.floor(U*13.999); f=(U*13)%1; z=np.abs(f-.5)*2; h=.25+.75*(.55+.45*np.sin(n*5.1)); y=W*np.where(1,h*(1-z**1.5*.8),0); r=.13+.5*y**1.6*(.7+.3*np.sin(n*3)); return np.stack([r*np.cos(a),y,r*np.sin(a)],-1)
v,t,uv=gitter(spritz,156,12); t=putz(v,t); dazu("fontaene",v,np.r_[t,t[:,::-1]],uv)
# Wal
def wal(U,W):
    a=U*2*np.pi; s=W; r=np.interp(s,[0,.03,.12,.28,.45,.65,.82,.93,1],[.01,.42,.86,1.12,1.08,.74,.36,.17,.05]); y=np.sin(a); x=np.cos(a); fl=np.where(y<0,1+.10*np.sin(np.pi*np.clip(s/.6,0,1)),1-.12*np.clip(.3-s,0,1)*2); rill=np.where((y<-.15)&(s>.03)&(s<.52),.025*np.sin(a*34),0)
    return np.stack([x*r*(1.05-.1*s),y*r*fl*.92-.05+rill*0+.25*np.sin(s*2.2)*s,(s-.45)*8.4],-1)*np.stack([1+rill,1+rill,1+0*rill],-1)
v,t,uv=flaeche(wal,120,64,lambda v,uv:np.stack([uv[:,0],uv[:,1]],-1)); N=[(v,t)]; U_=[uv]
def flosse(P,br,d,n=16):                                                                                 # flache Flosse entlang einer Kurve in XZ
    P=kurve(P,n); w=np.linspace(0,1,n); T_=np.gradient(P,axis=0); T_/=np.linalg.norm(T_,axis=1)[:,None]; q=np.cross(T_,[0,1.,0]); q/=np.linalg.norm(q,axis=1)[:,None]; b=br*np.sin(np.pi*np.clip(w*.86+.14,0,1))**.7+.01; h=d*(1-w)+.01; v=np.concatenate([P-q*b[:,None],P+[0,1,0]*h[:,None],P+q*b[:,None],P-[0,1,0]*h[:,None]]); ix=np.arange(4*n).reshape(4,n); q=np.stack([ix[:,:-1],np.roll(ix,-1,0)[:,:-1],np.roll(ix,-1,0)[:,1:],ix[:,1:]],-1).reshape(-1,4); t=np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]; return v,aussen(v,t)
for s in(-1,1):
    f=flosse([(0,0,4.35),(1.0*s,.10,4.6),(1.9*s,.22,5.2),(2.3*s,.30,5.9)],.46,.10); N.append((f[0]+[0,.38,0],f[1])); U_.append(np.full((len(f[0]),2),(.25,.8)))
f=flosse([(.55,0,1.55),(.98,0,1.95),(1.14,0,2.55)],.36,.10); f=(f[0][:,[1,0,2]],f[1][:,::-1]); N.append(f); U_.append(np.full((len(f[0]),2),(.25,.7)))
v,t=ver(*N); dazu("wal",v,t,np.concatenate(U_))
f=flosse([(0,0,0),(1.1,-.22,.5),(2.1,-.3,1.3),(2.7,-.25,2.2)],.42,.12,20); dazu("brustflosse",*f,np.stack([.25+0*f[0][:,0],f[0][:,0]/3],-1))
N=[]; k=lambda c,r: lage((lambda q:(q[0],putz(q[0],q[1])))(gitter(kugel,20,12)),None,c,r)
for s in(-1,1): N.append(k((1.01*s,.02,-2.55),(.07,.10,.12)))
v,t=ver(*N); dazu("walauge",v,t,plan_uv(v,1,1))
def fisch(U,W): a=U*2*np.pi; r=np.interp(W,[0,.1,.35,.7,.86,1],[.01,.12,.22,.10,.05,.17]); return np.stack([np.cos(a)*r*.42*np.where(W>.86,.12,1),np.sin(a)*r,(W-.45)*1.3],-1)
v,t,uv=flaeche(fisch,12,14); dazu("fisch",v,t,uv)
def koralle(name,seed,n):
    g=np.random.default_rng(seed); N=[]
    def ast(p,d,l,r,tief):
        q=p+d*l; m=(p+q)/2+g.normal(size=3)*l*.10; N.append(schlauch(kurve([p,m,q],6),np.linspace(r,r*.72,6),7)); N.append(lage((lambda z:(z[0],putz(z[0],z[1])))(gitter(kugel,7,5)),None,q,r*.8))
        if tief: 
            for _ in range(g.integers(2,4)): e=d+g.normal(size=3)*.55; e[1]=abs(e[1])+.2; e/=np.linalg.norm(e); ast(q,e,l*g.uniform(.65,.85),r*.70,tief-1)
    for i in range(n): a=i/n*6.28; ast(np.array([.12*np.cos(a),0,.12*np.sin(a)]),np.array([.35*np.cos(a),.9,.35*np.sin(a)]),.34,.075,3)
    v,t=ver(*N); print(name,len(t)); t=t[:19990]; dazu(name,v,t,np.stack([np.arctan2(v[:,0],v[:,2]),-v[:,1]],-1))
koralle("koralle1",31,4); koralle("koralle2",32,3)
def tang(U,W): x=(U-.5)*2; b=.10*np.sin(np.pi*np.clip(W*.94+.05,0,1))**.5*(1+.25*np.sin(W*40)); return np.stack([x*b+.12*np.sin(W*7),W*1.0,.10*np.cos(W*6)+.03*x**2],-1)
N=[]
for i in range(7): v,t,uv=gitter(tang,2,26); N.append(lage((v,np.r_[t,t[:,::-1]]),ry(i*51),(.25*np.cos(i*2.4),0,.25*np.sin(i*2.4)),(1,.6+.4*((i*37)%10)/10,1)))
v,t=ver(*N); dazu("tang",v,t,np.stack([v[:,0],1-v[:,1]],-1)); AO["tang"]=np.clip(.35+.7*v[:,1],.3,1)
def prismen(name,seed,n,schlank,weit):                                                                    # Eiskristalle
    g=np.random.default_rng(seed); N=[]
    for i in range(n):
        h=g.uniform(.4,1.)*(1 if i else 1.35); r=h*schlank*g.uniform(.7,1.3); w=np.arange(6)/6*6.28+g.uniform(0,1); q=g.uniform(.85,1.1,6)*r; P=np.r_[np.stack([q*np.cos(w)*.8,0*w-.1,q*np.sin(w)*.8],-1),np.stack([q*np.cos(w),0*w+h*(.72+.06*np.cos(w)),q*np.sin(w)],-1),[[r*.12,h,0]]]; a=g.uniform(0,6.28); k=g.uniform(.1,1)*weit*(i>0); N.append(lage(huelle_(P),rz(-np.degrees(k)*np.cos(a))@rx(np.degrees(k)*np.sin(a)),(k*.25*np.cos(a),0,k*.25*np.sin(a))))
    v,t=ver(*N); q=v[t].reshape(-1,3); r=np.random.default_rng(1); f=np.repeat(r.uniform(0,1,len(t)),3); dazu(name,q,np.arange(len(q)).reshape(-1,3),np.stack([f,1-q[:,1]*.9],-1),1)
prismen("eis1",41,16,.13,.9); prismen("eis2",42,12,.10,.65); prismen("eisspitze",43,1,.16,0)
# Wüste
def duene(U,W): x,z=(U-.5)*2,(W-.5)*2; f=(x*1.9+.35*np.sin(z*5.)+.2*np.sin(z*11+x*3))%1; h=np.where(f<.68,(f/.68)**1.4,((1-f)/.32)**1.1); return np.stack([x,h*(.35+.65*np.clip(np.abs(x)*2.6-.12,0,1)),z],-1)
v,t,uv=flaeche(duene,120,70,lambda v,uv:np.stack([v[:,0]*8,v[:,2]*8],-1)); dazu("duene",v,oben(v,t),uv); AO["duene"]=np.clip(.72+.28*v[:,1],.3,1)
N=[quader((1-i*.092,.05,1-i*.092),.008,c=(0,.05+.1*i,0)) for i in range(10)]; v,t=ver(*N); q=v[t].reshape(-1,3); n=np.repeat(np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]),3,0); dazu("pyramide",q,np.arange(len(q)).reshape(-1,3),np.stack([np.where(np.abs(n[:,0])>np.abs(n[:,2]),q[:,2],q[:,0])*5,-q[:,1]*5],-1),1)
v,t=dreh([(.001,.24),(.17,0),(.001,-.001)],4); hart("goldspitze",v@ry(45).T,t)
N=[quader((.10,.42,.10),.01,c=(0,.52,0),tap=.72),quader((.15,.05,.15),.012,c=(0,.05,0))]; v,t=ver(*N); q=v[t].reshape(-1,3); dazu("obelisk",q,np.arange(len(q)).reshape(-1,3),np.stack([(q[:,0]+q[:,2])*4+.5,-q[:,1]*2.4],-1),1)
w=np.linspace(-.12,np.pi+.12,130); P=np.stack([np.cos(w),np.sin(w)*1.15,.18*np.sin(w*2)],-1); r=.155*(1+.10*np.abs(np.sin(np.linspace(0,1,130)*np.pi*21)))*np.interp(np.linspace(0,1,130),[0,.7,.93,1],[1.,1,.9,1.05]); v,t=schlauch(P,r,26); u=np.arange(len(v)); dazu("wurm",v,t,np.stack([(u%26)/26*3,(u//26)/130*21],-1))
e=P[-1]; d=P[-1]-P[-4]; d/=np.linalg.norm(d); N=[]
for ring,(rr,l,n) in enumerate(((.150,.12,18),(.105,.10,13),(.06,.07,8))):
    h=np.cross(d,[0,0,1.]); h/=np.linalg.norm(h); k_=np.cross(d,h)
    for i in range(n): a=i/n*6.28+ring; x=h*np.cos(a)+k_*np.sin(a); N.append((e+x*rr-d*.01*ring,e+x*rr*.62+d*l*(1.0-.2*ring),.020,6))
v,t=viele(N); dazu("wurmzahn",v,t,plan_uv(v,.1,.1))

# ---------- Elementvogel: fliegt nach -Z ----------
def v_(p):
    q=spiegel(p); k=sm(ell(q,(0,0,.2),(.62,.55,1.6)),kegel(q,(0,.1,-1.0),(0,.75,-2.1),.42,.26),.35); k=sm(k,ell(q,(0,.86,-2.35),(.30,.28,.42)),.16); k=sm(k,kegel(q,(0,.84,-2.7),(0,.66,-3.25),.15,.02),.06); return sm(k,kegel(q,(0,-.05,1.4),(0,.05,2.4),.4,.16),.3)
v,t=netz(v_,(-.9,-.8,-3.5),(.9,1.4,2.8),.075,9000); dazu("vogel",v,t,np.stack([v[:,0]*.8+.5,(v[:,2]+3.4)/6.4],-1))
N=[k((.235,.93,-2.52),(.045,.07,.09)),k((-.235,.93,-2.52),(.045,.07,.09))]; v,t=ver(*N); dazu("vogelauge",v,t,plan_uv(v,1,1))
def feder(l,b,n=9): w=np.linspace(0,1,n); return klinge_(w*l,b*(np.sin(np.pi*np.clip(w*.80+.12,0,1))**.6)*np.where(w>=1,.05,1),np.full(n,.025))
def fluegel(name,innen,n0,l0,l1,a0,a1,y,br):                                                             # Schwungfedern von innen nach außen aufgefächert; +X ist außen
    N=[];U_=[]
    for i in range(n0):
        x=i/(n0-1); p=np.array([innen[0]+(innen[1]-innen[0])*x,y+.16*np.sin(x*2.2),-.75*np.sin(x*2.3)*1.0+.35*x*x*1.2]); f=feder(l0+(l1-l0)*np.sin(np.pi*min(x*.75+.12,1)),br*(1-.25*x)); w=a0+(a1-a0)*x**1.35; R_=ry(w)@rx(90); q=lage(f,R_@ry(9),p+[0,.012*i,0]); N.append(q); s=np.tile(np.linspace(0,1,9),4); U_.append(np.stack([.06+.88*x+0*s,.05+.9*s],-1))
    v,t=ver(*N); dazu(name,v,t,np.concatenate(U_))
fluegel("schwinge1",(.5,5.0),19,3.0,4.6,4,86,-.03,.36); fluegel("schwinge2",(.4,4.3),16,1.7,2.4,4,80,.10,.30); fluegel("schwinge3",(.3,3.8),14,.9,1.3,4,74,.22,.26)
P=kurve([(.2,.1,-.2),(1.4,.26,-.85),(2.7,.34,-.98),(4.0,.28,-.62),(5.0,.2,-.02)],24); v,t=schlauch(P,np.linspace(.30,.08,24),10); dazu("armschwinge",v,t,np.stack([v[:,0]/5,0*v[:,0]+.03],-1))
N=[];U_=[]
for i in range(9): x=(i-4)/4; f=feder(3.4-1.0*abs(x),.24); N.append(lage(f,ry(-24*x)@rx(90-6*np.cos(x))@ry(12*x),(.16*x,.05-.05*abs(x),2.0))); s=np.tile(np.linspace(0,1,9),4); U_.append(np.stack([.5+.42*x+0*s,.05+.9*s],-1))
v,t=ver(*N); dazu("schweif",v,t,np.concatenate(U_))

# ---------- Weltenbaum: Höhe 1 (= 100 Studs) ----------
g=np.random.default_rng(51); N=[];U_=[]
for i in range(9):
    s=np.linspace(0,1,56); a=i/9*6.28+s*3.6+.25*np.sin(s*9+i); r=.115*np.exp(-s*4.2)+.043*(1-.35*s)+.030*np.clip(s-.72,0,1)*3; y=s*.80; P=np.stack([r*np.cos(a),y,r*np.sin(a)],-1); q=schlauch(P,.040*(1-.55*s)+.004*np.sin(s*30+i),9); N.append(q); u=np.arange(len(q[0])); U_.append(np.stack([(u%9)/9*1.5,u//9/8],-1))
for i in range(11):                                                                                       # Wurzeln
    a=i/11*6.28+.2; l=g.uniform(.16,.27); P=kurve([(.05*np.cos(a),.09,.05*np.sin(a)),(.11*np.cos(a+.1),.035,.11*np.sin(a+.1)),(l*.75*np.cos(a+.3),.014,l*.75*np.sin(a+.3)),(l*np.cos(a+.2),-.012,l*np.sin(a+.2))],14); q=schlauch(P,np.linspace(.036,.007,14),8); N.append(q); u=np.arange(len(q[0])); U_.append(np.stack([(u%8)/8,u//8/6],-1))
v,t=ver(*N); dazu("wbaum",v,t,np.concatenate(U_))
N=[];U_=[]; ENDEN=[]
for i in range(13):
    a=i*2.39996; h=.60+.018*i; l=.34*(1-.035*i); P=kurve([(.03*np.cos(a),h,.03*np.sin(a)),(l*.35*np.cos(a+.15),h+.07,l*.35*np.sin(a+.15)),(l*.75*np.cos(a+.05),h+.095+.004*i,l*.75*np.sin(a+.05)),(l*np.cos(a-.1),h+.15+.006*i,l*np.sin(a-.1))],16); q=schlauch(P,np.linspace(.030,.007,16)*(1-.03*i),8); N.append(q); u=np.arange(len(q[0])); U_.append(np.stack([(u%8)/8,u//8/6],-1)); ENDEN.append(P[-1]); ENDEN.append(P[9])
v,t=ver(*N); dazu("waeste",v,t,np.concatenate(U_)); print("Astenden","{"+", ".join("V(%.3f, %.3f, %.3f)"%tuple(p) for p in ENDEN)+"}")
v,t,uv=gitter(kugel,28,16); dazu("himmel",v,putz(v,t)[:,::-1],uv); FL["himmel"]=3
v,t=dreh([(.001,1.7),(.05,1.25),(.13,.80),(.30,.35),(.42,-.05),(.40,-.40),(.24,-.66),(.001,-.75)],10); dazu("tropfen",v,t,plan_uv(v,1,1))
huelle("brocken",61,16,(.6,.5,.6))

# ---------- Texturen ----------
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n
f=rausch2(n,n,1,22,22,6); f2=rausch2(n,n,2,3,3,3); b=rampen(np.clip(.50+.09*f+.08*f2,0,1),[(0,'1c4a26'),(.35,'3a8038'),(.65,'7cba48'),(1,'d4ec84')]); r=np.random.default_rng(3)
for i in range(150):
    x,y=r.uniform(0,n,2); d=np.hypot((X*n-x+n/2)%n-n/2,(Y*n-y+n/2)%n-n/2); b=mische(b,C(['fff6e0','ffb8dc','ffe26a','c8b4ff'][i%4]),np.clip(2.4-d,0,1)*.95)
tex("gras",b)
f=rausch2(n,n,5,5,40,5); f2=rausch2(n,n,6,30,30,5); ri=np.clip(1-np.abs(rausch2(n,n,7,7,46,4))*4,0,1); b=mische(rampen(np.clip(.5+.17*f,0,1),[(0,'2c1c1a'),(.4,'5e4030'),(.7,'8e6a48'),(1,'c8a470')]),C('1c1012'),ri*.75); b=mische(b,rampen(np.clip(.5+.2*f,0,1),[(0,'2e5c24'),(1,'a0cc50')]),np.clip((f2-.35)*2.4,0,1)*.9); tex("rinde",b)
f=rausch2(n,n,8,24,24,6); ri=np.clip(1-np.abs(rausch2(n,n,9,24,24,4))*14,0,1); f2=rausch2(n,n,10,26,26,5); b=mische(rampen(np.clip(.55+.12*f,0,1),[(0,'6c7468'),(.5,'a8ac98'),(1,'e8e4cc')]),C('444c44'),ri*.6); tex("stein",mische(b,C('74a04c'),np.clip((f2-.7)*2.5,0,1)*.8))
def blattbild(name,st):                                                                                    # x: Farbe des Blattes, y: Ansatz bis Spitze
    y,x=(np.mgrid[0:64,0:64]+.5)/64; tex(name,rampen(np.clip(.08+.62*y+.34*(x-.5)*np.clip(y*3,0,1),0,1),st))
blattbild("laub_g",[(0,'0e3420'),(.25,'1e6a34'),(.55,'5cb43c'),(.8,'b4e250'),(1,'f6ffa4')]); blattbild("laub_p",[(0,'7c2460'),(.25,'d8508c'),(.55,'ff94bc'),(.8,'ffcce0'),(1,'ffffff')]); blattbild("laub_a",[(0,'0c3c48'),(.25,'148078'),(.55,'34c49c'),(.8,'98f0b4'),(1,'f0ffd4')])
y,x=(np.mgrid[0:128,0:128]+.5)/128; f=rausch2(128,128,12,5,26,4); tex("holz",rampen(np.clip(.56+.15*f,0,1),[(0,'6a3c1c'),(.35,'b8803c'),(.65,'f2cc7c'),(1,'fff8dc')]))
f=rausch2(n,n,14,20,20,5); ri=np.abs(rausch2(n,n,15,24,24,4)); b=rampen(np.clip(.4+.13*f,0,1),[(0,'0c080c'),(.5,'2c2026'),(1,'604848')]); b=mische(b,rampen(np.clip(1-ri*7,0,1),[(0,'7a1408'),(.4,'ff4a10'),(.75,'ffb030'),(1,'fff4b0')]),np.clip(1.25-ri*9,0,1)*np.clip(.9+f*.5,0,1)); tex("lavafels",b)
f=rausch2(n,n,16,22,30,5); ri=np.abs(rausch2(n,n,17,20,34,4)); tex("lava",rampen(np.clip(.30+.62*np.exp(-ri*3.2)+.14*f,0,1),[(0,'3c0808'),(.25,'9c1c08'),(.5,'ff5410'),(.75,'ffb432'),(1,'fffad0')]))
y,x=(np.mgrid[0:256,0:256]+.5)/256; f=rausch2(256,256,18,10,30,5); ri=np.abs(rausch2(256,256,19,14,60,4)); b=rampen(np.clip(.40+.14*f,0,1),[(0,'120a10'),(.5,'38262c'),(1,'74524c')]); tex("vulkan_t",mische(b,rampen(np.clip(1-y,0,1),[(0,'e03008'),(.5,'ff7c18'),(1,'ffe880')]),np.clip(1.3-ri*6-y*.75,0,1)))
y,x=(np.mgrid[0:256,0:256]+.5)/256; f=rausch2(256,256,20,12,12,5); a=x*2*np.pi; bauch=np.clip(-np.sin(a)*3-.35,0,1)*np.clip((.62-y)*6,0,1); b=rampen(np.clip(.42+.10*f,0,1),[(0,'12244c'),(.5,'2c5890'),(1,'7cb4dc')]); b=mische(b,C('e4f0f4'),bauch*.95); b=mische(b,C('6c90b0'),bauch*np.clip(np.sin(x*256*1.02)*1.5,0,1)*np.clip((.52-y)*9,0,1)*.6)
r=np.random.default_rng(4)
for i in range(70): x0,y0=r.uniform(0,.5),r.uniform(.05,.95); b=mische(b,C('c0e8f8'),np.clip((r.uniform(.006,.012)-np.hypot(x-x0,(y-y0)*2.2))*300,0,1)*.8)
tex("wal_t",b)
y,x=(np.mgrid[0:64,0:64]+.5)/64; tex("fisch_t",rampen(np.clip(.5+.42*np.sin((y*5+.2*np.sin(x*6.28))*6.28)*.5+.2*np.sin(x*6.28),0,1),[(0,'1a4cc0'),(.4,'30b0e8'),(.6,'ffd04c'),(1,'fff8d0')])); f=rausch2(64,64,22,6,6,3); tex("koralle_t",rampen(np.clip(.5+.2*f,0,1),[(0,'b02868'),(.5,'ff6c7c'),(1,'ffd0a8')]))
f=rausch2(n,n,23,30,14,5); wl=np.sin((Y*14+.5*f)*2*np.pi); tex("sand",rampen(np.clip(.58+.10*wl+.08*f,0,1),[(0,'a85c28'),(.4,'e09a48'),(.7,'ffc878'),(1,'ffeebc')])); f=rausch2(n,n,24,18,18,5); fu=np.maximum(np.clip(1-np.abs((Y*8)%1-.02)*22,0,1),np.clip(1-np.abs((X*4+.5*(np.floor(Y*8)%2))%1-.02)*24,0,1)); hi=np.zeros((n,n)); r=np.random.default_rng(6)
for i in range(16): # Hieroglyphen
    cx,cy=(i%4+.5)*n/4,(i//4+.5)*n/4; k=i%5; dx,dy=X*n-cx,Y*n-cy; d=np.hypot(dx,dy); hi=np.maximum(hi,[np.clip(2-np.abs(d-11),0,1),np.clip(2-np.abs(np.abs(dx)+np.abs(dy)-13),0,1),np.clip(2-np.minimum(np.abs(dx),np.abs(dy)),0,1)*(d<14),np.clip(2-np.abs(dy-5*np.sin(dx*.4)),0,1)*(np.abs(dx)<14),np.clip(2-np.abs(np.maximum(np.abs(dx)*.6,np.abs(dy))-9),0,1)][k])
b=rampen(np.clip(.56+.13*f,0,1),[(0,'9c6234'),(.5,'dca45c'),(1,'ffe2a4')]); tex("sandstein",mische(b,C('7c4824'),fu*.6)); tex("hiero",mische(mische(b,C('7c4824'),fu*.35),C('5c2c14'),hi*.85))
f=rausch2(n,n,27,30,14,5); wl=np.sin((Y*12+.5*f)*2*np.pi); ca=np.clip(1-np.abs(rausch2(n,n,28,16,16,3))*3.2,0,1); tex("meergrund",mische(rampen(np.clip(.5+.09*wl+.10*f,0,1),[(0,'0c3c5c'),(.5,'2c7c94'),(1,'8cd0c0')]),C('d8fff0'),ca*.55))
y,x=(np.mgrid[0:128,0:128]+.5)/128; f=rausch2(128,128,26,10,10,4); q=np.abs(((y*1)%1)-.5)*2; tex("wurm_t",rampen(np.clip(.30+.45*q+.12*f,0,1),[(0,'4c1c28'),(.35,'9c4440'),(.7,'dc9068'),(1,'ffd8a0')]))
y,x=(np.mgrid[0:128,0:64]+.5)/[[[128]],[[64]]]; k=rampen(np.clip(1-y+.25*(np.floor(x*8)*.37%1)-.1,0,1),[(0,'1a4ca8'),(.35,'48a4e4'),(.7,'b0ecfc'),(1,'ffffff')]); tex("eis_t",k)
y,x=(np.mgrid[0:128,0:128]+.5)/128; b1=rampen(y,[(0,'fff4c0'),(.35,'ffb434'),(.7,'ff5420'),(1,'b8143c')]); b2=rampen(y,[(0,'fff8dc'),(.35,'ffd84c'),(.7,'60d4a0'),(1,'1c8cb8')]); b3=rampen(y,[(0,'ffffff'),(.35,'a8f0ff'),(.7,'40a4f0'),(1,'3c40c0')]); w=x*2; b=np.where((w<1)[...,None],b1+(b2-b1)*np.clip(w,0,1)[...,None],b2+(b3-b2)*np.clip(w-1,0,1)[...,None]); tex("gefieder",mische(b,b*.6,np.clip(1-np.abs((y*9+np.abs(x*8%1-.5)*1.2)%1-.5)*7,0,1)*.4))
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(Y,X); ALT=.03
alpha("schein",np.clip(1-R_,0,1)**2.2); alpha("funkel",np.clip(np.clip(ALT/(np.abs(X)+.02)*(1-np.abs(Y))**3+ALT/(np.abs(Y)+.02)*(1-np.abs(X))**3,0,1)*np.clip(1.05-R_,0,1)*np.clip((.98-R_)*2.5,0,1)+np.clip(1-R_*3,0,1),0,1))
r=np.random.default_rng(8); s=np.zeros((n,n))
for i in range(60): a=r.uniform(-np.pi,np.pi); s+=np.exp(-(np.angle(np.exp(1j*(W_-a)))/r.uniform(.006,.03))**2)*np.clip(1-R_/r.uniform(.6,1),0,1)*r.uniform(.4,1)
alpha("strahlen",s*np.clip(R_*4,0,1)+np.clip(1-R_*3,0,1)); alpha("welle",np.clip(np.exp(-((R_-.86)/.05)**2)+.35*np.clip(R_/.86,0,1)**6*(R_<.86),0,1)*(R_<.99))
f=rausch2(n,n,30,16,16,5); alpha("ringwelle",np.clip(np.exp(-((R_-.80+.02*f)/.085)**2)*(1+.35*f),0,1)*np.clip((.99-R_)*12,0,1)); alpha("scheibe",np.clip((.97-R_)*40,0,1)); 
sp=np.sin(W_*3+np.log(R_+.03)*7+.5*f); alpha("strudel",np.clip((.55+.45*sp)*np.clip((.98-R_)*5,0,1)*(.45+.55*np.clip(1-R_,0,1))+np.clip(1-R_*2.6,0,1),0,1))
Y1,X1=(np.mgrid[0:128,0:8]+.5)/[[[128]],[[8]]]; alpha("verlauf",np.clip(Y1**1.4,0,1)); Y1,X1=(np.mgrid[0:128,0:64]+.5)/[[[128]],[[64]]]; u=np.abs(X1*2-1); alpha("aura",(np.clip(1-u,0,1)**2.6*.8+np.exp(-(u/.10)**2)*.7)*np.clip(np.minimum(Y1,1-Y1)*9,0,1))
h=np.random.default_rng(9); q=sum(np.exp(-((X1*0+(np.mgrid[0:128,0:64][1]+.5)/64-c)/w)**2)*g_ for c,w,g_ in zip(h.uniform(.1,.9,14),h.uniform(.01,.06,14),h.uniform(.3,1,14))); alpha("lichtstrahl",np.clip(q*.7,0,1)*np.clip((1-u)*4,0,1)*np.clip(1-Y1,0,1)**.8*np.clip(Y1*12,0,1))
f=rausch2(n,n,33,30,26,6); alpha("dunst",np.clip((.55+.28*f)*np.clip(1.05-R_*1.05,0,1)**.8,0,1)*np.clip((1-R_)*5,0,1))
alpha("blase",np.clip(np.exp(-((R_-.84)/.05)**2)*.9+.10*(R_<.84)+np.clip(1-np.hypot(X+.38,Y+.40)*5,0,1)*.95+np.clip(1-np.hypot(X-.4,Y-.42)*8,0,1)*.4,0,1)*(R_<.97))
bl=np.clip(1-np.abs(X)/(.50*np.sin(np.pi*np.clip((Y+1)/2*.92+.04,0,1))**.8+.01),0,1); alpha("blatt_b",np.clip(bl*7,0,1)*(.72+.28*np.clip((Y+1)/2,0,1)))
def wald(seed,lo,hi,dicht):                                                                                 # Silhouette ferner Riesenbäume, unten gefüllt
    h,w=128,384; m=np.zeros((h,w)); r=np.random.default_rng(seed); yy,xx=np.mgrid[0:h,0:w]
    for i in range(dicht):
        x=r.uniform(0,w); hh=r.uniform(lo,hi)*h; b=r.uniform(2,6); d=np.abs((xx-x+w/2)%w-w/2+2*np.sin(yy*.05+i)); m=np.maximum(m,(d<b*(1+.9*np.exp(-(h-yy)/14)))*(yy>h-hh))
        for k in range(8): cx=x+r.normal()*22; cy=h-hh+r.uniform(-8,22); q=r.uniform(8,17); m=np.maximum(m,(((xx-cx+w/2)%w-w/2)**2+((yy-cy)*1.5)**2)<(q*(1+.10*np.sin(xx*.9)*np.sin(yy*.8)))**2)
    m=np.maximum(m,yy>h-8-4*np.sin(xx/w*2*np.pi*5)-3*np.sin(xx/w*2*np.pi*13)); return G(m.astype(float),.7)
alpha("wald1",wald(1,.45,.72,16)); alpha("wald2",wald(2,.35,.60,20))
f=rausch2(256,64,40,2.2,60,4); Y2,X2=(np.mgrid[0:256,0:64]+.5)/[[[256]],[[64]]]; alpha("wasserfall",np.clip(.62+.30*f,0,1)*np.clip(np.minimum(X2,1-X2)*9,0,1))
def kreis():                                                                                                # Zauberkreis aus Blättern und Ranken
    im=Image.new("L",(512,512),0); d=ImageDraw.Draw(im); c=256
    for r_,w in((246,6),(226,3),(168,4),(108,3),(98,3)): d.ellipse((c-r_,c-r_,c+r_,c+r_),outline=255,width=w)
    for i in range(24):
        a=i/24*2*np.pi; L=[(c+(197+rr)*np.cos(a+da),c+(197+rr)*np.sin(a+da)) for rr,da in((-24,0),(-6,.055),(24,.0),(-6,-.055))]; d.polygon(L,fill=235 if i%2 else 130)
    for i in range(12):
        a=i/12*2*np.pi; P=[(c+r_*np.cos(a+.45*np.sin((r_-108)/60*np.pi)),c+r_*np.sin(a+.45*np.sin((r_-108)/60*np.pi))) for r_ in range(108,169,4)]; d.line(P,fill=255,width=4)
    for i in range(8): a=i/8*2*np.pi; d.polygon([(c+90*np.cos(a),c+90*np.sin(a)),(c+40*np.cos(a+.3),c+40*np.sin(a+.3)),(c+14*np.cos(a),c+14*np.sin(a)),(c+40*np.cos(a-.3),c+40*np.sin(a-.3))],outline=255,width=4)
    m=np.array(im.resize((256,256),Image.LANCZOS))/255.; return np.clip(m+.6*G(m,4),0,1)
alpha("kreis",kreis())
for k_ in ("bluete","blatt","rankenblatt"): AO[k_]=np.clip(.72+.4*np.linalg.norm(M[k_][0],axis=1)/np.linalg.norm(M[k_][0],axis=1).max(),0,1)
for k_ in ("laub1","laub2","gras","farn","bluete","blatt","rankenblatt","tang"): FL[k_]=2                       # Blätter gleichmäßig hell
if __name__=="__main__":
    schreiben(("wiese",)+tuple(k for k in AO))
    if len(sys.argv)>1:
        B_=[]; 
        for k,(rgb,al) in T.items():
            h,w=rgb.shape[:2]; a=np.ones((h,w)) if al is None else al; im=Image.fromarray(np.clip((rgb if al is None else rgb)*a[...,None],0,255).astype('uint8')); im.thumbnail((180,180)); q=Image.new("RGB",(186,200),(40,40,48)); q.paste(im,(3,16)); ImageDraw.Draw(q).text((3,2),k,fill=(255,255,0)); B_.append(q)
        S=Image.new("RGB",(186*10,200*((len(B_)+9)//10))); [S.paste(b,(i%10*186,i//10*200)) for i,b in enumerate(B_)]; S.save(sys.argv[1])
