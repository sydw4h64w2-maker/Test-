"""Erzeugt alle Modelle und Texturen von „Märchenfalle“ aus Formeln: python3 tools/modelle.py [Übersicht.png]"""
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

from scipy.ndimage import distance_transform_edt, zoom
from skimage.measure import find_contours, approximate_polygon
import mapbox_earcut
CREME=np.array([252,243,220.]); TINTE=(44,28,40)
def F(h): return tuple(int(h[i:i+2],16) for i in(0,2,4))

# ---------- Ausschneidebogen: Bild zeichnen, cremefarbenen Rand lassen, ausschneiden, Dicke geben ----------
class Bogen:
    def __init__(s,w,h,px): s.w,s.h=w,h; s.k=px*3/w; s.W,s.H=int(px*3),int(round(px*3*h/w)); s.im=Image.new("RGBA",(s.W,s.H),(0,0,0,0)); s.d=ImageDraw.Draw(s.im)
    def p(s,x,y): return((x+s.w/2)*s.k,s.H-y*s.k)
    def P(s,pts,f,ink=.16,ifarbe=TINTE):
        q=[s.p(*a) for a in pts]; s.d.polygon(q,fill=F(f))
        if ink: s.d.line(q+q[:2],fill=ifarbe,width=max(int(ink*s.k),1),joint="curve")
    def E(s,x,y,a,b,f,ink=.16): x0,y0=s.p(x-a,y+b); x1,y1=s.p(x+a,y-b); s.d.ellipse([x0,y0,x1,y1],fill=F(f),outline=TINTE if ink else None,width=max(int(ink*s.k),1))
    def L(s,pts,f,w): q=[s.p(*a) for a in pts]; s.d.line(q,fill=F(f),width=max(int(w*s.k),1),joint="curve"); [s.d.ellipse([a-w*s.k/2,b-w*s.k/2,a+w*s.k/2,b+w*s.k/2],fill=F(f)) for a,b in(q[0],q[-1])]
    def R(s,x,y,b,h,f,ink=.16): s.P([(x-b/2,y),(x+b/2,y),(x+b/2,y+h),(x-b/2,y+h)],f,ink)
def netz2(ringe):                                                                          # Fläche mit Löchern in Dreiecke
    v=np.concatenate(ringe); e=np.cumsum([len(r) for r in ringe]); return v,np.array(mapbox_earcut.triangulate_float64(v,e.astype(np.uint32))).reshape(-1,3)
def ausschnitt(name,b,rand=.8,dick=.35,seed=1,tol=1.2):
    a=np.array(b.im.resize((b.W//3,b.H//3),Image.LANCZOS)).astype(float); al=a[...,3]/255; h,w=al.shape; k=w/b.w; pad=int(rand*k)+3
    a=np.pad(a,((pad,pad),(pad,pad),(0,0))); al=np.pad(al,pad); rgb=a[...,:3]; H_,W_=al.shape; q=np.clip(al,.001,1)
    innen=distance_transform_edt(al>.5); aussen_=distance_transform_edt(al<=.5); maske=G((aussen_<=rand*k).astype(float),1.2)
    f=rausch2(H_,W_,seed,40,40,5); korn=np.random.default_rng(seed).normal(size=(H_,W_)); rgb=rgb*(1+.055*f+.022*korn)[...,None]*(1-.16*np.exp(-innen/(.9*k)))[...,None]
    bild=CREME*(1+.02*f+.012*korn)[...,None]*(1-al)[...,None]+rgb*al[...,None]; bild=np.where((aussen_>rand*k+2)[...,None],CREME,bild); T[name]=(np.clip(bild,0,255),None)
    R_=[]
    for c in find_contours(np.pad(maske,1),.5):
        c=approximate_polygon(c-1,tol)
        if len(c)>3 and abs(np.sum(c[:-1,0]*c[1:,1]-c[1:,0]*c[:-1,1]))/2>30: R_.append(c[:-1,::-1])
    fl=lambda c: np.sum(c[:,0]*np.roll(c[:,1],-1)-np.roll(c[:,0],-1)*c[:,1])/2
    au=[c for c in R_ if fl(c)*fl(max(R_,key=lambda c:abs(fl(c))))>0]; lo=[c for c in R_ if not any(c is x for x in au)]; V_,T_,U_=[],[],[]; n=0
    from skimage.measure import points_in_poly; from scipy.ndimage import map_coordinates
    for c in au:
        ringe=[c]+[l for l in lo if points_in_poly(l[:1],c)[0]]; v,t=netz2([r.astype(float) for r in ringe]); X=(v[:,0]-W_/2)/k; Y=(H_-pad-v[:,1])/k; uv=v/[W_,H_]
        fr=np.stack([X,Y,np.full(len(X),dick/2)],-1); ba=fr*[1,1,-1]; o=np.cross(fr[t[:,1]]-fr[t[:,0]],fr[t[:,2]]-fr[t[:,0]])[:,2]; t=np.where((o<0)[:,None],t[:,::-1],t)
        V_+=[fr,ba]; U_+=[uv,uv]; T_+=[t+n,t[:,::-1]+n+len(v)]; n+=2*len(v); i0=0
        for r in ringe:
            m=len(r); i=np.arange(i0,i0+m); j=np.roll(i,-1); s4=np.stack([fr[i],fr[j],ba[j],ba[i]],1).reshape(-1,3); q=np.arange(m)[:,None]*4; f1=np.c_[q,q+1,q+2]; f2=np.c_[q,q+2,q+3]
            nn=np.cross(s4[1::4]-s4[0::4],s4[2::4]-s4[0::4])[:,:2]; nn/=np.maximum(np.linalg.norm(nn,axis=1),1e-9)[:,None]; mi=(r+np.roll(r,-1,0))/2; pr=lambda g: map_coordinates(maske,[mi[:,1]-nn[:,1]*g,mi[:,0]+nn[:,0]*g],order=1,mode='nearest')
            fa=(pr(2.)>pr(-2.))[:,None]; V_.append(s4); U_.append(np.full((4*m,2),.5/W_)); T_.append(np.r_[np.where(fa,f1[:,::-1],f1),np.where(fa,f2[:,::-1],f2)]+n); n+=4*m; i0+=m
    dazu(name,np.concatenate(V_),np.concatenate(T_),np.concatenate(U_),2)
def zacken(P,tief,n,seed=0):                                                               # Fell- oder Blattzacken entlang eines Umrisses
    P=np.array(P,float); Q=np.r_[P,P[:1]]; l=np.r_[0,np.cumsum(np.linalg.norm(np.diff(Q,axis=0),axis=1))]; s=np.linspace(0,l[-1],n*2,endpoint=False); q=np.stack([np.interp(s,l,Q[:,i]) for i in(0,1)],-1); c=P.mean(0); d=q-c; d/=np.linalg.norm(d,axis=1)[:,None]; r=np.random.default_rng(seed); q[1::2]+=d[1::2]*tief*r.uniform(.6,1.3,(n,1)); return [tuple(a) for a in q]
def bogenrand(x0,x1,y,n,t): return [(x0+(x1-x0)*u,y-t*abs(math.sin(u*n*math.pi))) for u in np.linspace(0,1,n*8+1)]

# ---------- Seite 1: der dunkle Wald ----------
def tanne(name,w,h,f1,f2,seed):
    b=Bogen(w,h,300); b.R(0,0,w*.13,h*.16,'6c4030'); r=r_(seed)
    for i in range(5):
        y=h*(.12+.155*i); q=w*.48*(1-i*.17); o=y+h*.30*(1-i*.05); b.P([(0,o)]+bogenrand(q,-q,y,6-i%2,w*.045),f1 if i%2 else f2)
        for j in range(5): x=q*(-.7+.35*j)*.8; b.L([(x,y+h*.03),(x*.7,y+h*.09)],'d8e8a0' if (i+j)%3==0 else '1c4c48',w*.012)
        for j in range(3): b.E(r.uniform(-.55,.55)*q,y+h*r.uniform(.03,.09),w*.022,w*.022,('ffd45c','f0644c','ffffff')[j],.05)
    b.P([(w*.055*(1 if k%2==0 else .45)*math.sin(k*math.pi/5),h*.965+w*.055*(1 if k%2==0 else .45)*math.cos(k*math.pi/5)) for k in range(10)],'ffd45c',.08); ausschnitt(name,b,.7,.4,seed)
tanne("w_tanne1",20,34,'2c7c64','3c9c70',1); tanne("w_tanne2",16,40,'205c60','2c7870',2)
def gruselbaum():
    b=Bogen(34,44,384); r=r_(5)
    def ast(x,y,a,l,w,k):
        x1,y1=x+l*math.sin(a),y+l*math.cos(a); n=np.array([math.cos(a),-math.sin(a)]); m=(x+x1)/2+r.uniform(-.1,.1)*l,(y+y1)/2; b.P([(x-n[0]*w,y-n[1]*w),(m[0]-n[0]*w*.8,m[1]-n[1]*w*.8),(x1-n[0]*w*.55,y1-n[1]*w*.55),(x1+n[0]*w*.55,y1+n[1]*w*.55),(m[0]+n[0]*w*.8,m[1]+n[1]*w*.8),(x+n[0]*w,y+n[1]*w)],'4c3454',0)
        if k>0: [ast(x1,y1,a+q+r.uniform(-.15,.15),l*r.uniform(.62,.8),w*.55,k-1) for q in((-.55,.5) if k<4 else(-.75,-.1,.7))]
        elif r.uniform()<.8: b.E(x1,y1,1.1,.8,('e8743c','f4a844','c8443c')[int(r.uniform(0,3))],.10)
    b.P([(-7,0),(-4,3),(-3.2,9),(-2.8,16),(2.8,16),(3.2,9),(4,3),(8,0),(3,1.4),(0,0),(-3,1.4)],'4c3454',0); ast(0,14,0,7.5,2.9,4)
    for s in(-1,1): b.P([(s*.5,9.4),(s*2.4,11.2),(s*2.2,9.2)],'ffd84c',.10)
    b.P([(-2,6.4),(-1.2,7.2),(-.4,6.5),(.4,7.2),(1.2,6.5),(2,7.2),(1.6,5.2),(0,4.6),(-1.5,5.2)],'1c1020',.1); [b.L([(q,1.5),(q*.8,4.2)],'70507c',.18) for q in(-2.4,-1,1.2,2.6)]; ausschnitt("w_grusel",b,.6,.4,6)
gruselbaum()
def huegel(name,w,h,f1,f2,f3,seed,art):
    b=Bogen(w,h,768); r=r_(seed); X=np.linspace(-w/2+1,w/2-1,120); Y=h*(.42+.16*np.sin(X/w*9+seed)+.10*np.sin(X/w*23+seed*2)); 
    for i in range(46 if art==0 else 9):
        x=r.uniform(-w*.47,w*.47); y=float(np.interp(x,X,Y))-1.2
        if art==0: q=r.uniform(1.6,3.); g=r.uniform(.24,.46)*h; [b.P([(x-q*(1-j*.22),y+g*.26*j),(x,y+g*(.52+.24*j)),(x+q*(1-j*.22),y+g*.26*j)],f3 if j%2 else f2,.10) for j in range(3)]
        else: q=r.uniform(7,13); g=r.uniform(.35,.55)*h; b.P([(x-q,y-3),(x-q*.35,y+g*.62),(x,y+g),(x+q*.3,y+g*.66),(x+q,y-3)],f2); b.P([(x-q*.35,y+g*.62),(x,y+g),(x+q*.3,y+g*.66),(x+q*.12,y+g*.56),(x-.5,y+g*.68),(x-q*.16,y+g*.54)],'fffaf0',.1)
    b.P([(-w/2+1,0)]+list(zip(X,Y))+[(w/2-1,0)],f1)
    for k in range(1,4): b.L(list(zip(X,Y*(1-.22*k))),f2,.22)
    for i in range(70): x=r.uniform(-w*.47,w*.47); y=r.uniform(.1,.85)*float(np.interp(x,X,Y)); b.E(x,y,.35,.35,('ffe07c','ff8c6c','ffffff')[i%3],0)
    ausschnitt(name,b,.8,.5,seed)
huegel("w_huegel",112,24,'3c7c5c','1c5450','2c6c5c',3,0); huegel("s_berge",112,34,'7cb87c','5c84b4','88acd0',4,1)
def huette():
    b=Bogen(24,26,384); b.R(6,14,2.6,9,'c8705c'); [b.E(6+q*.8,23.4+q*.6,1.2+.2*q,1.,'e8e4f0',.1) for q in(0,1,2)]
    b.R(0,0,16,11,'d8945c'); b.P([(-11,10),(0,22),(11,10),(8.4,9.4),(-8.4,9.4)],'a8543c')
    for k in range(5): y=10.6+2.2*k; q=10-2*k; b.P([(-q,y)]+[(-q+2*q*u,y+1.8-.0*u) for u in(0,1)]+[(q,y)]+bogenrand(q,-q,y,max(2*int(q/1.2),2),.8),('ff8cac','fff4dc')[k%2],.10)
    b.P([(-1.9,0),(-1.9,4.6),(-1,6),(1,6),(1.9,4.6),(1.9,0)],'7c3c34'); b.E(1.1,2.8,.25,.25,'ffd45c',.05)
    for q in(-5,5): b.R(q,3.4,3.4,3.8,'ffdc6c'); b.L([(q,3.4),(q,7.2)],'7c3c34',.25); b.L([(q-1.7,5.3),(q+1.7,5.3)],'7c3c34',.25); b.P([(q-2.1,3.6)]+bogenrand(q-2.1,q+2.1,3.,3,-.0)+[(q+2.1,3.6)],'ffffff',.1)
    for i in range(12): b.E(-7.4+i*1.35,.9,.45,.45,('ff6c7c','7cd0c0','ffd45c')[i%3],.08)
    for q in(-1,1): b.L([(q*7.8,0),(q*7.8,8.6)],'ffffff',.9); [b.L([(q*7.8-.4,.8+1.5*i),(q*7.8+.4,1.6+1.5*i)],'f0506c',.45) for i in range(6)]
    ausschnitt("w_huette",b,.6,.4,8)
huette()
def busch():
    b=Bogen(18,9,256); r=r_(9)
    for x,y,q in((-5,2.4,3.2),(5,2.2,3.4),(-1.6,3.6,3.6),(2.4,3.2,3.4)): b.P([(x+q*(1+.10*math.sin(9*a))*math.cos(a),max(y+q*(1+.10*math.sin(9*a))*math.sin(a),.1)) for a in np.linspace(0,6.283,50)],'44945c')
    [b.E(r.uniform(-7,7),r.uniform(.8,5.),.38,.38,('ff5c6c','ffd45c')[i%2],.08) for i in range(16)]; ausschnitt("w_busch",b,.5,.35,9)
busch()
# Der böse Wolf in Lagen: Rücken, Kopf, Unterkiefer, Schnauze, Tatze
sp=lambda L: L+[(-x,y) for x,y in L[::-1]]
def wolf():
    fell,hell,dkl='3c4460','6c7898','20263c'
    b=Bogen(74,50,640); b.P([(-33,0)]+zacken([(-33,0),(-34,12),(-27,28),(-15,39),(0,44),(15,39),(27,28),(34,12),(33,0)],3.6,44,1)[2:-2]+[(33,0)],fell,.22); r=r_(11)
    for i in range(130): x=r.uniform(-28,28); y=r.uniform(2,38*(1-(x/36)**2)); b.L([(x,y),(x*1.04+r.uniform(-.4,.4),y-r.uniform(1.6,3.2))],hell if i%3 else dkl,.35)
    ausschnitt("wolf_ruecken",b,1.1,.6,11)
    b=Bogen(62,54,768); um=sp([(0,40),(5,39),(8,41),(13.5,52),(17.5,41),(20,33),(25,29.5),(21.5,27),(27.5,21.5),(22.5,20.5),(26,14),(19.5,14.5),(20,8.5),(14,10),(11,4),(6,7),(3,2)]); b.P(um,fell,.24)
    for s in(-1,1): b.P([(s*9.5,40.5),(s*13.3,48.5),(s*15.8,40),(s*13,37.5)],'c8607c'); b.P(sp([])or[(s*2,33),(s*16,31.5),(s*18,24),(s*12,20),(s*4,23)],hell,0)
    for i in range(90):
        s=1 if i%2 else -1; x=r.uniform(8,22); y=r.uniform(9,36); b.L([(s*x,y),(s*(x+1.),y-2.2)],dkl if i%3 else hell,.32)
    for s in(-1,1): b.P([(s*3.6,25),(s*8,31.5),(s*14.6,31),(s*12.4,26),(s*8,24)],'ffd834',.35); b.E(s*8.6,27.6,1.15,2.3,'180c14',0); b.E(s*9.2,29,.5,.5,'ffffff',0); b.P([(s*2.4,28),(s*8,34.6),(s*17,34),(s*16.6,31.6),(s*8.4,31.6)],dkl,.2)
    b.P(sp([(0,21),(9.5,19),(11.5,12),(8,5.6),(0,4.2)]),'70142c',.3); b.P(sp([(0,17),(6,15),(7,10),(0,7)]),'3c0818',0); ausschnitt("wolf_kopf",b,1.1,.6,12)
    b=Bogen(30,20,512); b.P(sp([(0,.6),(6,1.6),(10.4,6),(12.6,13),(10.6,15),(9.5,9),(0,7)]),fell,.24); b.P(sp([(0,7),(9.3,9),(10.4,14.4),(8,12.2),(0,10.6)])[:0]or sp([(0,3.2),(5,4),(8.6,7.6),(10.2,13.6),(0,11.4)]),'a01c3c',.2); b.P(sp([(0,4.4),(4,5.4),(5.6,9.4),(4.4,12.6),(.6,13.2)]),'ff6c84',.2); b.L([(0,6),(0,12)],'c83c5c',.35)
    for q in(-9.6,-6.6,6.6,9.6): h_=5.4 if abs(q)>8 else 3.4; b.P([(q-1.35,9.4+.22*abs(q)),(q+1.35,9.4+.22*abs(q)),(q*1.02,9.4+.22*abs(q)+h_)],'fffcf0',.2)
    for q in(-3.6,-1.2,1.2,3.6): b.P([(q-1.,4.2),(q+1.,4.2),(q,6.8)],'fffcf0',.16)
    ausschnitt("wolf_kiefer",b,.8,.6,13)
    b=Bogen(32,24,512); b.P(sp([(0,21.5),(5,21),(7.6,16),(12.6,12),(14,7.4),(10.6,4.4),(5.6,5.8),(0,8)]),hell,.24); b.P(sp([(0,22),(4.6,21.6),(5.4,18.6),(3,15.8),(0,14.8)]),'181020',.2); b.E(-1.8,20,1.2,.6,'8890b0',0); b.L([(0,15),(0,8.4)],dkl,.4)
    for s in(-1,1): b.L([(s*13.6,7.4),(s*10,5.2),(s*5.6,6.4),(0,8.6)],dkl,.45); [b.E(s*x,y,.35,.35,dkl,0) for x,y in((6.4,10.6),(8.6,9),(8.2,11.8),(10.6,8.8))]; [b.L([(s*8,10.4),(s*15.4,y)],'f0ecff',.2) for y in(13.6,10.8,7.6)]
    for q,h_ in((11.4,4.6),(8.4,3.2),(5.6,3.6),(2.6,2.6)): [b.P([(s*q-1.3,5.4+.0*q+(8-5.4)*max(1-q/6,0)),(s*q+1.3,5.4+(8-5.4)*max(1-q/6,0)),(s*q,5.4+(8-5.4)*max(1-q/6,0)-h_)],'fffcf0',.2) for s in(-1,1)]
    ausschnitt("wolf_schnauze",b,.8,.6,14)
    b=Bogen(20,24,320); b.P(zacken([(-6,23),(-7,10),(-8,4),(-4,1.6),(4,1.6),(8,4),(7,10),(6,23)],1.,18,3),fell,.22)
    for q in(-6,-2,2,6): b.E(q,4,2.6,3.4,hell); b.P([(q-1.1,2.8),(q+1.1,2.8),(q*1.05,-.0)],'fffcf0',.18)
    ausschnitt("wolf_tatze",b,.7,.6,15)
wolf()

# ---------- Seite 2: das Schloss ----------
def stein(b,x,y,w,h,f,r,ink='b89c8c'):
    for i in range(int(w*h/5)): a,c=r.uniform(x-w/2+1,x+w/2-1),r.uniform(y+.6,y+h-1); b.L([(a-.55,c),(a+.55,c)],ink,.22)
def fenster(b,x,y,q): b.P([(x-q,y),(x-q,y+1.9*q)]+[(x+q*math.cos(a),y+1.9*q+q*1.2*math.sin(a)) for a in np.linspace(math.pi,0,9)]+[(x+q,y)],'ffdc6c'); b.L([(x,y),(x,y+3*q)],'5c3c50',.16*q); b.L([(x-q,y+1.6*q),(x+q,y+1.6*q)],'5c3c50',.16*q)
def dach(b,x,y,w,h,f1,f2):
    b.P([(x-w/2,y),(x+w*.03-w*.03,y+h),(x+w/2,y)]+bogenrand(x+w/2,x-w/2,y,5,h*.05),f1)
    for k in range(1,5): q=w/2*(1-k/5.); b.L(bogenrand(x+q,x-q,y+h*k/5.,max(5-k,1),h*.04),f2,.24)
def fahne(b,x,y,f): b.L([(x,y-.5),(x,y+5)],'5c3c30',.28); b.P([(x,y+5),(x+4.6,y+4.2),(x+3.2,y+3.2),(x+4.8,y+2.),(x,y+2.2)],f,.14)
def turm(name,w,h,dh,mauer,d1,d2,seed,fz):
    b=Bogen(w+4,h+dh+6,360); r=r_(seed); b.P([(-w*.36,0),(-w*.32,h*.8),(-w*.44,h*.86),(-w*.44,h),(w*.44,h),(w*.44,h*.86),(w*.32,h*.8),(w*.36,0)],mauer,.2); stein(b,0,0,w*.6,h*.78,mauer,r)
    for i in range(4): b.R(-w*.33+i*w*.22,h*.90,w*.11,h*.05 if h>30 else 1.6,'5c3c50',.1)
    for i in range(fz): fenster(b,(-1)**i*w*.12,h*(.14+.62*i/fz),w*.075)
    b.L([(-w*.34,h*.42),(w*.34,h*.42)],'d8a85c',.5); dach(b,0,h,w*1.08,dh,d1,d2); fahne(b,0,h+dh,'ffc83c'); ausschnitt(name,b,.7,.5,seed)
turm("s_turm1",16,46,22,'f0dcd0','e0587c','ffa0b4',21,4); turm("s_turm2",13,34,17,'f4e4d0','5884d4','a4c4ff',22,3); turm("s_turm3",20,30,26,'ead4e0','7c54b8','c8a4f0',23,3)
def mauer():
    b=Bogen(76,24,768); r=r_(24); Z=[(-37,0),(-37,17)]
    for i in range(18): x=-37+i*74/18; Z+=[(x,20 if i%2==0 else 17.2),(x+74/18,20 if i%2==0 else 17.2)]
    b.P(Z+[(37,0)],'f4e4d4',.22); stein(b,0,0,72,15,'',r); b.L([(-36.6,14.8),(36.6,14.8)],'d8a85c',.6)
    b.P([(-6,0),(-6,8)]+[(6*math.cos(a),8+5*math.sin(a)) for a in np.linspace(math.pi,0,16)]+[(6,0)],'5c3440',.3); [b.L([(q,0),(q,8+4.6*math.sqrt(max(1-(q/6)**2,0)))],'c89c5c',.32) for q in(-4.5,-3,-1.5,0,1.5,3,4.5)]; [b.L([(-5.8,q),(5.8,q)],'c89c5c',.32) for q in(2,4.4,6.8,9.2)]
    for q in(-29,-20,-12,12,20,29): fenster(b,q,6,1.25)
    for q in(-16,16): b.P([(q-2.4,13.6),(q+2.4,13.6),(q+2.4,5),(q,3),(q-2.4,5)],'e0587c'); b.P([(q+1.5*(1 if k%2==0 else .45)*math.sin(k*math.pi/5),9+1.5*(1 if k%2==0 else .45)*math.cos(k*math.pi/5)) for k in range(10)],'ffd45c',.1)
    ausschnitt("s_mauer",b,.8,.6,24)
mauer()
def gesicht(b,x,y,q): 
    for s in(-1,1): b.E(x+s*.36*q,y+.14*q,.10*q,.15*q,'3c2030',0); b.E(x+s*.33*q,y+.19*q,.035*q,.045*q,'ffffff',0); b.E(x+s*.56*q,y-.16*q,.15*q,.10*q,'ff8c6c',0)
    b.L([(x+.3*q*math.sin(a),y-.12*q-.22*q*math.cos(a)) for a in np.linspace(-1.1,1.1,12)],'3c2030',.06*q); b.L([(x-.02*q,y+.06*q),(x+.06*q,y-.05*q),(x-.03*q,y-.07*q)],'c8743c',.045*q)
def himmelsbilder():
    b=Bogen(30,30,400); [b.P([(15+q*math.sin(a-.13)-15,15+q*math.cos(a-.13)),(14.6*math.sin(a+.0),15+14.6*math.cos(a)) if i%2 else (12*math.sin(a),15+12*math.cos(a)),(q*math.sin(a+.13),15+q*math.cos(a+.13))],'ffc83c' if i%2 else 'ff8c3c') for i in range(20) for a,q in((i/20*6.283,8.6),)]; b.E(0,15,9,9,'ffd84c',.25); gesicht(b,0,15,8); ausschnitt("sonne_p",b,.7,.5,31)
    b=Bogen(22,24,360); O=[(9.5*math.cos(a),12+10.5*math.sin(a)) for a in np.linspace(-1.05,-5.23,50)]; I=[(4.6+7.4*math.cos(a),12+8.6*math.sin(a)) for a in np.linspace(-4.95,-1.33,40)][::1]; b.P(O+I,'ffe89c',.25); b.E(-4.2,14.6,.6,1.,'3c2030',0); b.L([(-6.6,9.4),(-5,8.2),(-3.4,8.6)],'3c2030',.4); b.E(-6.4,11.4,1.1,.8,'ffb47c',0); [b.E(x,y,.6,.5,'f0cc6c',0) for x,y in((-6.6,17.6),(-3.4,19.6),(-4.4,5.2))]; ausschnitt("mond_p",b,.7,.5,32)
    for nm,sd in(("wolke_p1",41),("wolke_p2",42)):
        r=r_(sd); b=Bogen(30,15,384); K=[(-9,4.6,4.4),(-3.6,7,5.6),(3.4,6.6,6.),(9.4,4.4,4.2)]
        for x,y,q in K: b.E(x,y,q,q*.92,'dcecff')
        b.P([(-12,1),(12,1),(12,5),(-12,5)],'dcecff',0); b.L([(-11.4,.8),(11.4,.8)],'2c1c28',.22)
        for x,y,q in K: b.L([(x+q*.62*(1-u*.7)*math.cos(5.2*u+1.),y+q*.56*(1-u*.7)*math.sin(5.2*u+1.)) for u in np.linspace(0,1,26)],'7ca4d8' if sd==41 else 'b48cd0',.32)
        ausschnitt(nm,b,.7,.45,sd)
himmelsbilder()

# ---------- Origami-Kranich: Kopf nach -Z ----------
def beidseitig(T_): V_=np.array(T_,float).reshape(-1,3); t=np.arange(len(V_)).reshape(-1,3); n=np.cross(V_[1::3]-V_[0::3],V_[2::3]-V_[0::3]); n/=np.linalg.norm(n,axis=1)[:,None]; o=n.repeat(3,0)*.006; return np.r_[V_+o,V_-o],np.r_[t,t[:,::-1]+len(V_)]
def falten(name,T_): v,t=beidseitig(T_); p=v[t].reshape(-1,3); dazu(name,p,np.arange(len(p)).reshape(-1,3),np.stack([p[:,0]*.55+p[:,1]*.4,p[:,2]*.55+p[:,1]*.3],-1),2 if name=="k_ganz" else 1)
A_,B_,O_,K_,Rr,Ll=(0,0,-.5),(0,0,.5),(0,.30,0),(0,-.24,0),(.17,.0,0),(-.17,.0,0)
leib=[(A_,O_,Rr),(O_,B_,Rr),(A_,Ll,O_),(O_,Ll,B_),(A_,Rr,K_),(K_,Rr,B_),(A_,K_,Ll),(K_,B_,Ll)]
for s,(sp_,z) in enumerate((((0,.72,-1.02),-1),((0,.80,1.10),1))):
    q=(0,-.02,.30*z); leib+=[((-.075,-.04,.34*z),(0,.13,.30*z),sp_),((.075,-.04,.34*z),(0,.13,.30*z),sp_),((-.075,-.04,.34*z),(.075,-.04,.34*z),sp_)]
leib+=[((-.03,.66,-.96),(0,.74,-1.0),(0,.55,-1.30)),((.03,.66,-.96),(0,.74,-1.0),(0,.55,-1.30)),((-.03,.66,-.96),(.03,.66,-.96),(0,.55,-1.30))]
fl_=lambda s: [((s*.03,.12,-.40),(s*.03,.12,.40),(s*.60,.26,.02)),((s*.03,.12,.40),(s*1.42,.18,.20),(s*.60,.26,.02)),((s*.03,.12,-.40),(s*1.42,.18,.20),(s*.60,.26,.02))]
falten("k_leib",leib); falten("k_fluegel",fl_(1)); falten("k_ganz",leib+fl_(1)+fl_(-1)); falten("k_quadrat",[((-.7,0,-.7),(-.7,0,.7),(.7,.0,.7)),((-.7,0,-.7),(.7,0,.7),(.7,.03,-.7))])

# ---------- Das Zauberbuch: aufgeschlagen, Rücken entlang Z, Seitenmaß 58 × 78 ----------
BB,BT=58.,78.
wuerf=lambda c,h,b=.05: quader(h,b,c)
def plan_oben(v,x0,x1,z0,z1): return np.stack([(v[:,0]-x0)/(x1-x0),(v[:,2]-z0)/(z1-z0)],-1)
v,t=wuerf((BB/2+.6,-1.1,0),(BB/2+1.6,.55,BT/2+1.8),.25); 
def deckel_uv(v): return np.stack([(v[:,0]+1)/(BB+3.2),.5-v[:,2]/(BT+3.6)],-1)   # von außen lesbar
p=v[t].reshape(-1,3); dazu("deckel",p,np.arange(len(p)).reshape(-1,3),deckel_uv(p),1)                      # rechte Hälfte, Scharnier x=0, Außenseite unten
def block():                                                                               # Seitenstapel mit sanfter Wölbung zum Bund
    X=np.r_[0,np.linspace(.4,BB,26)]; Yo=1.1+1.5*np.exp(-((X-7)/9.)**2)*np.minimum(X/3.,1)-.25*np.maximum(X/BB-.9,0)*10*.2; o=np.stack([X,Yo],-1); u=np.stack([X,np.full(len(X),-.5)],-1); return o,u
o,u=block(); n=len(o); ob=np.r_[np.c_[o[:,0],o[:,1],np.full(n,-BT/2)],np.c_[o[:,0],o[:,1],np.full(n,BT/2)]]; i=np.arange(n-1); t=np.r_[np.c_[i,i+n,i+n+1],np.c_[i,i+n+1,i+1]]
dazu("seite",np.r_[ob,[[BB/2,-.45,0]]],np.r_[t,[[0,1,2*n]]],np.r_[plan_oben(ob,0,BB,-BT/2,BT/2),[[.02,.02]]],2)
S_=[]
for z in(-BT/2,BT/2): a=np.r_[np.c_[o,np.full(n,z)],np.c_[u,np.full(n,z)]]; tt=np.r_[np.c_[i,i+1,i+n+1],np.c_[i,i+n+1,i+n]]; S_.append((a,tt if z<0 else tt[:,::-1]))
a=np.array([[BB,o[-1,1],-BT/2],[BB,o[-1,1],BT/2],[BB,-.5,BT/2],[BB,-.5,-BT/2]]); S_.append((a,np.array([[0,1,2],[0,2,3]]))); v,t=ver(*S_); p=v[t].reshape(-1,3); dazu("schnitt",p,np.arange(len(p)).reshape(-1,3),np.stack([(p[:,0]+p[:,2])*.03,p[:,1]*.5],-1),1)
for k in range(10):                                                                        # umblätternde Seite aus zehn Streifen, jeder dreht sich um seine Kante
    w=BB/10; v,t=wuerf((w/2,0,0),(w/2+.05,.07,BT/2-.4),.02); p=v[t].reshape(-1,3); dazu("blatt%d"%k,p,np.arange(len(p)).reshape(-1,3),np.stack([(p[:,0]+k*w)/BB,(p[:,2]+BT/2)/BT],-1),1)
flach("ruecken",*ver(wuerf((0,-1.1,0),(1.6,.6,BT/2+1.8),.3)),8)
G_=[]
for z in(-1,1): G_.append(wuerf((BB-3.2,-1.35,z*(BT/2-2.6)),(5.4,.75,4.6),.4)); G_.append(lage(kug((0,0,0),(1.5,.8,1.5),12,8),None,(BB-3.6,-2.1,z*(BT/2-3)))) 
v,t=ver(*G_); glatt("ecken",v,t,8.)
v,t=ver(quader((1.6,7.,2.4),.4,(0,0,0)),kranz(1.0,2.2,.7,.2,24,2.6),kug((0,0,2.8),(1.,1.,.7),12,8)); glatt("schliesse",v,t,6.)

# ---------- Kleines Buch in der Hand (geschlossen: Deckel zeigt nach +Z) ----------
v,t=wuerf((0,0,.29),(1.02,1.36,.07),.03); p=v[t].reshape(-1,3); dazu("k_deckel",p,np.arange(len(p)).reshape(-1,3),np.stack([.5+p[:,0]/2.04*.96,.5-p[:,1]/2.72*.96],-1),1)
flach("k_block",*wuerf((.02,0,0),(.94,1.27,.24),.02),2.,.5); glatt("k_gold",*ver(*[wuerf((x*.86,y*1.2,.33),(.20,.20,.06),.03) for x in(-1,1) for y in(-1,1)],kug((1.04,0,.0),(.14,.26,.30),10,8)),1.)

# ---------- Zauberstab und Hut ----------
v,t=schlauch([(0,-1.0,0),(0,-.5,0),(.03,.2,0),(-.02,1.,0),(.03,1.9,0)],[.10,.12,.085,.065,.045],10); glatt("stab",v,t,1.); v,t=ver(lage(kranz(.09,.16,.05,.02,20),rx(90),(0,-.42,0)),lage(kranz(.07,.13,.04,.02,20),rx(90),(.02,.1,0)),kug((0,-1.05,0),(.15,.15,.15),12,8)); glatt("stab_gold",v,t,1.); einfarbig("stab_stern",*lage(gitter(stern,16,10)[:2],None,(.03,2.05,0),(.24,.26,.24)))
u=np.linspace(0,1,16); hut=schlauch([(0,.42+1.85*q,.05+.62*max(q-.45,0)**1.5*2.2) for q in u],.70*(1-u)**.85+.035,22); kr=dreh([(.60,.42),(1.28,.36),(1.34,.42),(1.28,.48),(.62,.54)],40); v,t=ver(hut,kr); v=v.copy(); v[:,1]+=.05*np.sin(np.arctan2(v[:,0],v[:,2])*3)*np.clip(np.hypot(v[:,0],v[:,2])-.7,0,1)*2; glatt("hut",v,t,1.6); v,t=ver(dreh([(.70,.50),(.735,.52),(.70,.76),(.66,.78)],30),wuerf((0,.64,-.72),(.20,.17,.05),.02)); glatt("hut_gold",v,t,1.)
einfarbig("hutspitze",*lage(gitter(stern,14,10)[:2],None,(0,2.30,.62),(.17,.17,.17)))

# ---------- Die alte Bibliothek ----------
def regal():
    H=[]; b,h=27.,70.
    for x in(-b,b): H.append(wuerf((x,h/2,0),(1.4,h/2,4.),.2)); H+= [wuerf((x,1.6,1.),(2.,1.6,4.4),.3),wuerf((x,h-2,1.),(2.,1.4,4.4),.3)]
    H.append(wuerf((0,h/2,-3.6),(b,h/2,.4),.1)); H+=[wuerf((0,y,0),(b,.55,3.8),.12) for y in(2.4,13.6,24.8,36.,47.2,58.4)]; H+=[wuerf((0,h-.8,.6),(b+2.4,1.3,5.),.3),wuerf((0,h+1.4,.2),(b+1.2,1.,4.4),.3),wuerf((0,1.,.4),(b,1.,4.2),.2),wuerf((0,h/2,.2),(1.,h/2,3.9),.2)]
    H+=[lage(kranz(1.4,2.6,.6,.2,20),None,(0,h-5,4.4))]; v,t=ver(*H); return v,t
flach("regal",*regal(),14.,30.)
def buecher(seed):
    r=r_(seed); V_,T_,U_=[],[],[]; n=0
    for y in(2.95,14.15,25.35,36.55,47.75,58.95):
        for x0,x1 in((-25.4,-1.4),(1.4,25.4)):
            x=x0
            while x<x1-1.:
                w=min(r.uniform(.9,2.3),x1-x); h=r.uniform(6.6,9.6); 
                if r.uniform()<.06: x+=r.uniform(1,2.6); continue
                c=(int(r.uniform(0,16))+.5)/16; ti=r.uniform(0,.35); k=rz(-9) if r.uniform()<.07 else None; v,t=quader((w/2-.04,h/2,2.6),.22,(0,h/2,0),None); vv=v.copy(); v=(v@k.T if k is not None else v)+[x+w/2,y,.3-ti]
                V_.append(v[t].reshape(-1,3)); q=vv[t].reshape(-1,3); T_.append(np.arange(len(q)).reshape(-1,3)+n); n+=len(q); U_.append(np.stack([c+q[:,0]/w*.05,1-q[:,1]/h*.98-.01],-1)); x+=w
    dazu("buecher%d"%seed,np.concatenate(V_),np.concatenate(T_),np.concatenate(U_),1)
buecher(1); buecher(2)
v,t=ver(wuerf((0,0,3.4),(31.,1.,6.),.3),wuerf((0,1.4,8.6),(31.,.5,.8),.2),wuerf((0,8.4,8.6),(31.,.5,.9),.2),*[dreh([(.0,1.6),(.5,1.7),(.35,2.6),(.75,4.),(.35,5.6),(.5,8.),(0,8.2)],8) and lage(dreh([(.02,1.6),(.5,1.7),(.35,2.6),(.75,4.),(.35,5.6),(.5,8.),(.02,8.2)],8),None,(x,0,8.6)) for x in np.linspace(-28,28,11)]); flach("galerie",v,t,14.,30.)
v,t=ver(*[wuerf((s*2.2,18.,0),(.35,18.,.35),.08) for s in(-1,1)],*[wuerf((0,2.+2.8*i,0),(2.2,.28,.28),.06) for i in range(12)]); flach("leiter",*lage((v,t),rx(-14)),8.)
v,t=ver(dreh([(.02,0),(1.7,0),(1.9,.3),(.6,.8),(.35,2.),(.7,3.),(.35,4.),(.4,5.),(1.2,5.6),(1.25,5.9),(.02,5.9)],16)); glatt("leuchter",v,t,4.); glatt("kerze",*dreh([(.02,0),(.42,0),(.44,1.9),(.36,2.1),(.30,2.0),(.02,1.95)],12),2.); einfarbig("flamme",*dreh([(.01,2.1),(.16,2.25),(.20,2.5),(.13,2.9),(.05,3.25),(.005,3.5)],10))
def bord():
    r=r_(63); V_,T_,U_=[],[],[]; n=0
    for x0,x1 in((-15.,-.62),(.62,15.)):
        x=x0
        while x<x1-.5:
            w=min(r.uniform(.8,1.9),x1-x); h=r.uniform(6.2,8.8); c=(int(r.uniform(0,16))+.5)/16; v,t=quader((w/2-.03,h/2,2.8),.2,(0,h/2,0)); q=v[t].reshape(-1,3); V_.append(q+[x+w/2,0,-r.uniform(0,.3)]); T_.append(np.arange(len(q)).reshape(-1,3)+n); n+=len(q); U_.append(np.stack([c+q[:,0]/w*.05,1-q[:,1]/h*.98-.01],-1)); x+=w
    dazu("bordbuecher",np.concatenate(V_),np.concatenate(T_),np.concatenate(U_),1)
bord(); flach("bord",*ver(wuerf((0,-.5,0),(17,.5,3.8),.2),wuerf((0,-1.2,-.4),(16,.3,3.2),.1),wuerf((0,5.5,-4.),(17.6,7.4,.4),.1),wuerf((0,12.6,-.4),(17.6,.6,3.8),.2),*[wuerf((s_*17.,5.5,-.3),(.6,7.,3.7),.2) for s_ in(-1,1)]),14.,30.)
def fahne_():
    b=Bogen(9,12,256); b.L([(-1.2,0),(-1.2,11)],'b07840',.42); b.P([(-1.,11)]+[(-1+5.*u,11-.5*math.sin(u*6)) for u in np.linspace(.1,1,10)]+[(4-5*u,7.4-.5*math.sin((1-u)*6)) for u in np.linspace(0,1,10)],'ffffff',.12); b.L([(-1.2,0),(-1.2,3.)],'4c5470',2.0); b.E(-1.2,3.8,1.25,1.1,'4c5470',.12); [b.L([(-2.1,3.3+.42*i),(-.3,3.3+.42*i)],'20263c',.1) for i in range(3)]; ausschnitt("fahne_p",b,.35,.16,64)
fahne_()
v,t,uv=gitter(kugel,36,18); dazu("globus",v*5.+[0,11.,0],putz(v,t),uv); v,t=ver(lage(kranz(5.4,6.,.35,.1,48),ry(90)@rx(0),(0,11,0)),dreh([(.02,0),(3.2,0),(3.4,.5),(1.,1.2),(.5,3.),(.9,4.4),(.5,5.2),(.02,5.3)],20)); glatt("globusfuss",v,t,5.)
r=r_(61); H=[]; y=0
for i in range(7): h=r.uniform(.5,.9); H.append((quader((r.uniform(2.2,3.),h,r.uniform(1.6,2.1)),.14,(0,y+h,0),ry(r.uniform(-28,28))),i)); y+=2*h
V_,T_,U_=[],[],[]; n=0
for (v,t),i in H: q=v[t].reshape(-1,3); V_.append(q); T_.append(np.arange(len(q)).reshape(-1,3)+n); n+=len(q); U_.append(np.stack([np.full(len(q),(i*5%16+.5)/16)+.02*np.sin(q[:,0]),.5+q[:,0]*.08],-1))
dazu("stapel",np.concatenate(V_),np.concatenate(T_),np.concatenate(U_),1)
def saal(U,W): a=U*2*np.pi; b=np.clip(W/.35,0,1); k=np.clip((W-.35)/.65,0,1)*np.pi/2; R=np.where(W<.35,1.,np.cos(k)); return np.stack([R*np.sin(a),np.where(W<.35,b*.92,.92+.62*np.sin(k)),-R*np.cos(a)],-1)
v,t,uv=gitter(saal,64,24); vv=putz(v,t); n_=np.cross(v[vv[:,1]]-v[vv[:,0]],v[vv[:,2]]-v[vv[:,0]]); m=(n_*(v[vv].mean(1)-[0,.6,0])).sum(1)>0; vv=np.where(m[:,None],vv[:,::-1],vv); dazu("saal",v,vv,np.stack([uv[:,0]*1.,1-uv[:,1]],-1),2)
P=[]; Rr_=1.
v=np.array([[math.sin(a)*q,0,math.cos(a)*q] for q in(0,.34,.67,1.) for a in np.arange(48)/48*2*np.pi]); ix=np.arange(4*48).reshape(4,48); a,c=ix[:-1],ix[1:]; q=np.stack([a,c,np.roll(c,-1,1),np.roll(a,-1,1)],-1).reshape(-1,4); t=np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]; ar=np.linalg.norm(np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]),axis=1); t=t[ar>1e-9]; n_=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])[:,1]; t=np.where((n_<0)[:,None],t[:,::-1],t)
vb=np.r_[v,[[0,-.02,0],[.1,-.02,0],[0,-.02,.1]]]; tb=np.r_[t,[[192,193,194]]]; dazu("boden",vb,tb,vb[:,[0,2]]*9,2); dazu("teppich",vb,tb,.5+vb[:,[0,2]]*.5,2)
v,t=ver(kranz(.93,1.06,.05,.012,64),*[lage(quader((.013,.93,.02),.004),rz(i*30)) for i in range(6)],kranz(.44,.48,.03,.008,48),kranz(.16,.22,.04,.01,32)); glatt("fensterrahmen",v,t,.4)
fetz=quader((.5,.02,.6),.008); v,t=fetz; dazu("fetzen",v,t,plan_uv(v,2,2),1)

# ---------- Texturen ----------
n=256; f=rausch2(512,256,71,3,60,5); g=rausch2(512,256,72,10,120,4); tex("holz",rampen(np.clip(.45+.17*f+.12*np.sin(g*5),0,1),[(0,'2a0f12'),(.4,'5c2820'),(.75,'94482c'),(1,'c87840')])); tex("holz_hell",rampen(np.clip(.5+.18*f+.10*np.sin(g*5),0,1),[(0,'5c3018'),(.5,'a8683c'),(1,'e0a868')]))
tex("gold",rampen(np.clip(.55+.2*rausch2(128,128,73,20,20,4),0,1),[(0,'8c5418'),(.5,'e8a838'),(1,'fff0a0')])); tex("papier",CREME*(1+.02*rausch2(128,128,74,12,12,4))[...,None]); tex("wachs",rampen(np.clip(.6+.15*rausch2(64,64,75,9,9,3),0,1),[(0,'e0c89c'),(1,'fffaf0')]))
y,x=np.mgrid[0:128,0:128]/128.; tex("schnitt_t",rampen(np.clip(.7+.3*np.sin(y*2*np.pi*16+rausch2(128,128,76,30,2,3)*.6),0,1),[(0,'a88858'),(.5,'e8d4a4'),(1,'fff8e0')]))
def leder_(h,w,seed,a,b_,c): z=rausch2(h,w,seed,5,5,3); return rampen(np.clip(.5+.15*z+.12*rausch2(h,w,seed+1,60,60,4),0,1),[(0,a),(.5,b_),(1,c)])
tex("leder_t",leder_(256,256,77,'0a3028','14604c','2c8c6c'))
FA=('8c2434','1c5c54','243c7c','c87c2c','5c2c6c','2c6c3c','a84030','d8c08c','1c3c4c','7c5030','b03c5c','3c7c94','4c4c5c','c8a040','6c1c2c','305c8c')
B_=np.zeros((256,512,3)); r=r_(78)
for i,c in enumerate(FA):
    a=B_[:,i*32:i*32+32]; a[:]=C(c); xx=np.abs(np.arange(32)-15.5)/16; a*=(1.12-.35*xx**2)[None,:,None]
    for y0 in(18,30,226,238)+((90,150) if i%3==0 else ()): a[y0:y0+4]=C('f0c860')
    q=(60,150) if i%2 else (44,100); a[q[0]:q[1],4:28]=C(('3c1820','101c30','f0e0b0')[i%3])*1.; a[q[0]:q[0]+3,4:28]=C('f0c860'); a[q[1]-3:q[1],4:28]=C('f0c860')
    for k in range(3): u=q[0]+14+k*14; u<q[1]-8 and a.__setitem__((slice(u,u+4),slice(9,23)),C('f0c860') if i%3<2 else C('5c3020'))
tex("buecher_t",np.clip(B_*(1+.05*rausch2(256,512,79,4,14,4))[...,None],0,255))
def malen(w,h,hinter,mach,k=2): im=Image.new("RGB",(w*k,h*k),F(hinter)); d=ImageDraw.Draw(im); mach(d,k,w,h); return np.array(im.resize((w,h),Image.LANCZOS)).astype(float)
FB=FONT+"freefont/FreeSerifBoldItalic.ttf"; FS=FONT+"freefont/FreeSerifBold.ttf"
def sternchen(d,cx,cy,q,f_,m=5,ri=.42,dr=0): d.polygon([(cx+q*(1 if j%2==0 else ri)*math.sin(j*math.pi/m+dr),cy-q*(1 if j%2==0 else ri)*math.cos(j*math.pi/m+dr)) for j in range(2*m)],fill=f_)
def ranke(d,x,y,a,l,f_,w,k,sg=1):                                                             # eingerollte Goldranke
    P=[]
    for u in np.linspace(0,1,40): b=a+sg*(5.6*u**2.2); x+=l/40*math.cos(b); y+=l/40*math.sin(b); P.append((x,y))
    d.line(P,fill=f_,width=w,joint="curve"); [d.ellipse([P[i][0]-w*1.3*q,P[i][1]-w*1.3*q,P[i][0]+w*1.3*q,P[i][1]+w*1.3*q],fill=f_) for i,q in((39,1.4),(14,1.),(24,.9))]
def figur(d,x,y,q,f_): d.rounded_rectangle([x-.30*q,y-1.0*q,x+.30*q,y-.42*q],.10*q,fill=f_); d.rectangle([x-.5*q,y-.42*q,x+.5*q,y+.55*q],fill=f_); d.rectangle([x-.94*q,y-.42*q,x-.56*q,y+.5*q],fill=f_); d.rectangle([x+.56*q,y-.42*q,x+.94*q,y+.5*q],fill=f_); d.rectangle([x-.5*q,y+.60*q,x-.04*q,y+1.5*q],fill=f_); d.rectangle([x+.04*q,y+.60*q,x+.5*q,y+1.5*q],fill=f_)
def deckelbild(d,k,w,h,leer=False):
    go=F('f4c454'); go2=F('b07828'); W,H=w*k,h*k
    for q,b_ in((16,7),(30,3),(44,3)): d.rounded_rectangle([q*k,q*k,W-q*k,H-q*k],18*k,outline=go,width=b_*k)
    for sx in(0,1):
        for sy in(0,1):
            for a,sg in((.25,1),(1.32,-1)): aa=a if not sx else math.pi-a; sg2=sg*(1 if sx==0 else -1); aa=aa if not sy else -aa; sg2=sg2*(1 if sy==0 else -1); ranke(d,(58*k if not sx else W-58*k),(58*k if not sy else H-58*k),aa,150*k,go,4*k,k,sg2)
    fo=ImageFont.truetype(FB,92*k); d.text((W/2+3*k,150*k+3*k),"Märchen",font=fo,fill=go2,anchor="mm"); d.text((W/2,150*k),"Märchen",font=fo,fill=go,anchor="mm")
    cx,cy=W/2,H*.56; d.ellipse([cx-172*k,cy-172*k,cx+172*k,cy+172*k],outline=go,width=6*k); d.ellipse([cx-160*k,cy-160*k,cx+160*k,cy+160*k],fill=F('0c2c3c'),outline=go2,width=3*k)
    for i in range(24): a=i/24*2*math.pi; sternchen(d,cx+186*k*math.sin(a),cy-186*k*math.cos(a),7*k if i%2 else 11*k,go,4,.4)
    r=r_(80); [sternchen(d,cx+q*math.sin(a),cy-q*math.cos(a),z,go,4,.35) for a,q,z in zip(r.uniform(-1.4,1.4,14),r.uniform(60,140,14)*k,r.uniform(3,8,14)*k)]
    if not leer:
        for x,y,q in((-112,46,21),(-60,26,24),(0,10,29),(60,26,24),(112,46,21)): figur(d,cx+x*k,cy+(y+22)*k,q*k,go)
    fo=ImageFont.truetype(FB,30*k); d.text((W/2,H-100*k),"Platz für Schurken" if leer else "von fiesen Schurken",font=fo,fill=go,anchor="mm")
for nm_,le_ in(("deckel_t",False),("deckel_leer",True)):
    a=malen(512,680,'14604c',lambda *q: deckelbild(*q,le_)); z=leder_(680,512,81,'0a3028','14604c','2c8c6c'); m=(np.abs(a-C('14604c')).sum(-1)<30); T[nm_]=(np.where(m[...,None],z,a*(1+.06*rausch2(680,512,82,6,6,3))[...,None]).clip(0,255),None)
def rahmen(d,k,w,h,f_):
    W,H=w*k,h*k; d.rectangle([26*k,26*k,W-26*k,H-26*k],outline=F(f_),width=4*k); d.rectangle([36*k,36*k,W-36*k,H-36*k],outline=F('c89838'),width=2*k)
    for i in range(20): t_=26*k; q=(i+.5)/20; [d.ellipse([x-5*k,y-5*k,x+5*k,y+5*k],fill=F('c89838')) for x,y in((t_+(W-2*t_)*q,t_),(t_+(W-2*t_)*q,H-t_))]
    for i in range(26): q=(i+.5)/26; [d.ellipse([x-5*k,y-5*k,x+5*k,y+5*k],fill=F('c89838')) for x,y in((26*k,26*k+(H-52*k)*q),(W-26*k,26*k+(H-52*k)*q))]
def textseite(gross,zeilen,f_):
    def m(d,k,w,h):
        rahmen(d,k,w,h,f_); d.rounded_rectangle([60*k,64*k,210*k,214*k],12*k,fill=F(f_),outline=F('c89838'),width=5*k); [ranke(d,135*k,139*k,a_,70*k,F('ffd45c'),3*k,k,sg) for a_,sg in((.4,1),(2.6,-1),(3.6,1),(5.8,-1))]; d.text((135*k,142*k),gross[0],font=ImageFont.truetype(FS,150*k),fill=F('fffaf0'),anchor="mm",stroke_width=3*k,stroke_fill=F('3c1c24'))
        fo=ImageFont.truetype(FB,43*k); d.text((226*k,108*k),gross[1:],font=ImageFont.truetype(FB,60*k),fill=F('3c1c24'),anchor="lm"); 
        for i,z in enumerate(zeilen): d.text(((226 if i==0 else 62)*k,(176+(i*72 if i else 0)+(6 if i else 0))*k),z,font=fo,fill=F('3c1c24'),anchor="lm")
        y=(176+len(zeilen)*78+10)*k; [ranke(d,w*k/2+s*8*k,y,0 if s>0 else math.pi,170*k,F('c89838'),4*k,k,s*sg) for s in(-1,1) for sg in(1,-1)]; sternchen(d,w*k/2,y,16*k,F(f_),8,.55)
    return m
def altpapier(a,seed): h,w=a.shape[:2]; Y,X=np.mgrid[0:h,0:w]; e=np.minimum(np.minimum(X,w-X)/w,np.minimum(Y,h-Y)/h); return np.clip(a*(1+.035*rausch2(h,w,seed,50,50,5)-.12*np.exp(-e*22))[...,None]*[1,.99,.96],0,255)
def boden_wald(d,k,w,h):
    r=r_(83); W,H=w*k,h*k; d.rounded_rectangle([20*k,20*k,W-20*k,H-20*k],20*k,fill=F('8cc47c'),outline=F('3c7c5c'),width=5*k); P=[(W*(.5+.26*math.sin(u*5.2)),H*(1-u)) for u in np.linspace(.03,.97,60)]
    for q,f_ in((74,'b08c5c'),(62,'f0d8a0')): [d.ellipse([x-q*k*(1.1-.5*(1-y/H)),y-q*k*.6,x+q*k*(1.1-.5*(1-y/H)),y+q*k*.6],fill=F(f_)) for x,y in P]
    for i in range(170):
        x,y=r.uniform(40,w-40)*k,r.uniform(40,h-40)*k
        if min(math.hypot(x-a_,(y-b_)*1.3) for a_,b_ in P)<78*k: continue
        if i%3: [d.line([(x,y),(x+q*k,y-14*k)],fill=F('3c8c5c'),width=3*k) for q in(-7,0,7)]
        else: [d.ellipse([x+7*k*math.cos(g_)-5*k,y+7*k*math.sin(g_)-5*k,x+7*k*math.cos(g_)+5*k,y+7*k*math.sin(g_)+5*k],fill=F(('ff7c94','fff4e0','c494f0')[i//3%3])) for g_ in np.arange(5)*1.257]; d.ellipse([x-4*k,y-4*k,x+4*k,y+4*k],fill=F('ffd45c'))
def boden_schloss(d,k,w,h):
    W,H=w*k,h*k; d.rounded_rectangle([20*k,20*k,W-20*k,H-20*k],20*k,fill=F('a8d88c'),outline=F('4c8c5c'),width=5*k)
    for i in range(9):
        for j in range(12):
            if (i+j)%2: d.rectangle([(30+i*50)*k,(40+j*50)*k,(80+i*50)*k,(90+j*50)*k],fill=F('98cc7c'))
    d.ellipse([W*.12,H*.5,W*.88,H*.92],fill=F('5cb4e0'),outline=F('fff4dc'),width=8*k); [d.arc([W*(.2+.12*i),H*(.58+.05*(i%3)),W*(.34+.12*i),H*(.64+.05*(i%3))],180,360,fill=F('d8f4ff'),width=4*k) for i in range(5)]; d.ellipse([W*.44,H*.66,W*.56,H*.75],fill=F('fff4dc'),outline=F('c89838'),width=4*k)
    for i in range(22): a_=i/22*2*math.pi; x,y=W*(.5+.42*math.cos(a_)),H*(.71+.245*math.sin(a_)); d.ellipse([x-13*k,y-13*k,x+13*k,y+13*k],fill=F('4ca45c'),outline=F('2c6c44'),width=2*k); d.ellipse([x-6*k,y-9*k,x+4*k,y+1*k],fill=F('ff7c94'))
    d.rectangle([W*.44,H*.05,W*.56,H*.50],fill=F('f0d8a0'),outline=F('b08c5c'),width=4*k)
sw,sh=512,680
T["seite_l1"]=(altpapier(malen(sw,sh,'fcf3dc',textseite("Es war",["einmal …","ein mutiger Zauberer.","Den wollten ein paar","Schurken bestehlen.","Das war nicht klug."],'2c6c5c')),84)[::-1,::-1],None); T["seite_r1"]=(altpapier(malen(sw,sh,'fcf3dc',boden_wald),85),None)
T["seite_l2"]=(altpapier(malen(sw,sh,'fcf3dc',textseite("Doch",["im Schloss",'wohnten Kraniche,','und die falteten gern.','Sie nahmen alle mit','und klappten zu.'],'a83c5c')),86)[::-1,::-1],None); T["seite_r2"]=(altpapier(malen(sw,sh,'fcf3dc',boden_schloss),87),None)
def blattbild(d,k,w,h):
    rahmen(d,k,w,h,'5c4c94'); W,H=w*k,h*k
    for q,f_ in((190,'ecdcb4'),(150,'fcf3dc')): sternchen(d,W/2,H/2,q*k,F(f_),12,.62)
    sternchen(d,W/2,H/2,92*k,F('d8b45c'),8,.5); sternchen(d,W/2,H/2,58*k,F('5c4c94'),8,.5); [ranke(d,W/2,H/2+s*210*k,q,150*k,F('c89838'),4*k,k,g_) for s in(-1,1) for q,g_ in((.3,1),(math.pi-.3,-1),(-.3,-1),(math.pi+.3,1))]
T["blatt_t"]=(altpapier(malen(sw,sh,'fcf3dc',blattbild),88),None)
# Bibliothek
k_=512; Y,X=np.mgrid[0:k_,0:k_]; u=(X+Y)/k_*8; w_=(X-Y)/k_*8; par=((np.floor(u*.5)+np.floor(w_*.5))%2); q=np.where(par>0,u,w_); fu=np.where(par>0,w_,u); ka=np.minimum(q%1,1-q%1); kb=np.minimum((fu%2),2-(fu%2)); r=r_(90); ton=r.uniform(-.5,.5,(64,64))[np.floor(q).astype(int)%64,(np.floor(fu/2).astype(int)*3+par.astype(int))%64]
b=rampen(np.clip(.5+.45*ton+.12*kachel(k_,k_,91,9,9),0,1),[(0,'3c1a14'),(.5,'6c3420'),(1,'a05c34')]); tex("boden_t",mische(b,C('200c0c'),np.clip(1-np.minimum(ka,kb)*18,0,1)))
N_=1024; Y,X=(np.mgrid[0:N_,0:N_]+.5)/N_*2-1; R_=np.hypot(X,Y); W_=np.arctan2(X,-Y)
def teppich():
    b=np.ones((N_,N_,3))*C('0c4c40'); go,ro,cr=C('e8b44c'),C('8c2438'),C('f4e4b8'); ringe=lambda q,b_: np.clip((b_-np.abs(R_-q))*N_*.5,0,1)
    b=mische(b,ro,((R_>.70)&(R_<.93)).astype(float)); ro_=lambda n_,q0,q1,ph=0: np.clip((q1-q0)*.5*np.clip(np.cos((W_+ph)*n_)*1.2,0,1)-np.abs(R_-(q0+q1)/2),0,1)*N_*.5
    b=mische(b,cr,np.clip(ro_(24,.72,.80),0,1)); b=mische(b,go,np.clip(ro_(24,.82,.91,math.pi/24),0,1)); b=mische(b,go,np.clip(ro_(12,.40,.66),0,1)*(np.clip(1-ro_(12,.45,.61)*3,0,1))); b=mische(b,ro,np.clip(ro_(12,.46,.60),0,1)); b=mische(b,cr,np.clip(ro_(12,.30,.44,math.pi/12),0,1)); b=mische(b,go,np.clip((.26*(1-.45*np.abs(np.sin(W_*4)))-R_)*N_*.5,0,1)); b=mische(b,C('0c4c40'),np.clip((.13*(1-.3*np.abs(np.sin(W_*4)))-R_)*N_*.5,0,1)); b=mische(b,cr,np.clip((.05-R_)*N_*.5,0,1))
    for q,b_ in((.28,.006),(.68,.008),(.70,.004),(.945,.012),(.975,.012)): b=mische(b,go,ringe(q,b_))
    return np.clip(b*(1+.05*np.random.default_rng(92).normal(size=(N_,N_))+.05*rausch2(N_,N_,93,60,60,4))[...,None],0,255)
tex("teppich_t",teppich())
def saalbild():
    w,h=1024,512; k=2; im=Image.new("RGB",(w*k,h*k),F('0c3038')); d=ImageDraw.Draw(im); y1=int(h*.65)*k                                     # oben Kuppel, unten Wand
    for y in range(y1): u=y/y1; c=[int(a+(b_-a)*u) for a,b_ in zip(F('050f4c'),F('12488c'))]; d.line([(0,y),(w*k,y)],fill=tuple(c))
    r=r_(94); go=F('f0c860')
    for i in range(12):
        x0=(i+.5)*w*k/12; P=[(x0+r.uniform(-34,34)*k,r.uniform(120,290)*k) for _ in range(6)]; P.sort(key=lambda p:p[0]); d.line(P,fill=F('c89c4c'),width=2*k); [sternchen(d,x,y,r.uniform(4,8)*k,go,4,.38) for x,y in P]
    [sternchen(d,r.uniform(0,w)*k,r.uniform(20,310)*k,r.uniform(1.2,3.4)*k,F('ffecb4'),4,.4) for _ in range(420)]
    for i in range(12): x=i*w*k/12; d.rectangle([x-5*k,0,x+5*k,y1],fill=F('8c5424')); d.line([(x,0),(x,y1)],fill=go,width=2*k)
    d.rectangle([0,y1-14*k,w*k,y1+10*k],fill=F('6c3420')); d.line([(0,y1-14*k),(w*k,y1-14*k)],fill=go,width=3*k); d.line([(0,y1+10*k),(w*k,y1+10*k)],fill=go,width=3*k); d.rectangle([0,y1+12*k,w*k,h*k],fill=F('1c4c40'))
    for i in range(48):
        for j in range(4): x,y=(i+.5*(j%2))*w*k/48,y1+(30+36*j)*k; sternchen(d,x,y,8*k,F('2c6c58'),4,.5)
    return np.array(im.resize((w,h),Image.LANCZOS)).astype(float)*(1+.03*rausch2(h,w,95,20,20,4))[...,None]
tex("saal_t",np.clip(saalbild(),0,255))
def rosette():
    n=768; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R=np.hypot(X,Y); W=np.arctan2(X,-Y); FA_=[C(c) for c in('ffe08c','3cc49c','5ca4f0','f07c94','fff4cc','b48cf0')]; i=np.floor((W+math.pi)/(2*math.pi)*12).astype(int)%12; w12=((W+math.pi)/(2*math.pi)*12)%1
    b=np.zeros((n,n,3)); ring_=np.digitize(R,[.19,.46,.70,.93]); idx=(ring_*2+i*(1+ring_%2)+(w12>.5)*(ring_>=2))%6
    for q in range(6): b[idx==q]=FA_[q]
    li=np.minimum.reduce([np.abs(R-q) for q in(.19,.46,.70,.93)]+[np.abs(w12-.5)*R*.52*(R>.46)+9*(R<=.46),np.minimum(w12,1-w12)*R*.52]); blatt_=np.abs(R-(.58+.10*np.cos(W*12))); li=np.minimum(li,blatt_)
    b=b*(.82+.22*rausch2(n,n,96,26,26,4))[...,None]*(1.12-.35*R)[...,None]; b=mische(b,C('fffbe8'),np.exp(-(R/.35)**2)*.75); b=mische(b,C('140c14'),np.clip((.011-li)*200,0,1)); return np.clip(b,0,255),np.clip((.985-R)*80,0,1)
T["fenster"]=rosette()
def karte_():
    f=rausch2(256,512,97,60,40,6); g=rampen(np.clip(.5+.25*f,0,1),[(0,'3c8c94'),(.52,'7cb8ac'),(.54,'e8cc8c'),(.8,'c89850'),(1,'8c6438')]); Y,X=np.mgrid[0:256,0:512]; return mische(g,C('6c4828'),(((X%43)<1.5)|((Y%32)<1.5))*.5)
tex("globus_t",karte_())
f=rausch2(256,256,98,30,30,5); h_=rampen(np.clip(.5+.16*f+.05*np.random.default_rng(1).normal(size=(256,256)),0,1),[(0,'063428'),(.5,'0c6c50'),(1,'2ca47c')]); y,x=np.mgrid[0:256,0:256]/256
tex("hut_t",mische(h_,C('ffd860'),np.maximum.reduce([np.clip((q*(1-.5*np.abs(np.sin(2.*np.arctan2((x-cx+.5)%1-.5,(y-cy+.5)%1-.5))))-np.hypot((x-cx+.5)%1-.5,(y-cy+.5)%1-.5))*70,0,1) for cx,cy,q in((.2,.2,.09),(.7,.42,.07),(.35,.72,.075),(.88,.85,.09))])))
# Faltpapier-Muster
n=256; y,x=(np.mgrid[0:n,0:n]+.5)/n
def schuppen(a,b_,c):
    o=np.zeros((n,n,3))+C(a); g=8.
    for j in range(-1,18):
        for i in range(-1,10): cx,cy=(i+.5*(j%2))/g,(j)/(2*g)*1.; d_=np.hypot(x-cx,y-cy-1/g*.5)*g; m=(d_<.56); rr=(np.floor(d_*9)%2)[...,None]; o=np.where(m[...,None],np.where(rr>0,C(b_),C(a)),o); o=np.where((np.abs(d_-.55)<.03)[...,None],C(c),o)
    return o
def sterne_(a,b_,c): 
    o=np.zeros((n,n,3))+C(a); u=x*6; v_=y*6*1.; q=np.minimum.reduce([np.abs(((u*math.cos(t_)+v_*math.sin(t_))%1)-.5) for t_ in(0,math.pi/3,2*math.pi/3)]); q2=np.minimum.reduce([np.abs(((u*math.cos(t_)+v_*math.sin(t_))%1)-.0) for t_ in(math.pi/6,math.pi/2,5*math.pi/6)]); return mische(mische(o,C(b_),np.clip((.07-q)*30,0,1)),C(c),np.clip((.045-q2)*30,0,1))
def blumen(a,b_,c,seed):
    k=2; im=Image.new("RGB",(n*k,n*k),F(a)); d=ImageDraw.Draw(im); r=r_(seed)
    for i in range(26):
        cx,cy,q,ph=r.uniform(0,n)*k,r.uniform(0,n)*k,r.uniform(10,22)*k,r.uniform(0,6)
        for ox in(-n*k,0,n*k):
            for oy in(-n*k,0,n*k): [d.ellipse([cx+ox+q*.6*math.cos(g_)-q*.45,cy+oy+q*.6*math.sin(g_)-q*.45,cx+ox+q*.6*math.cos(g_)+q*.45,cy+oy+q*.6*math.sin(g_)+q*.45],fill=F(b_ if i%2 else c)) for g_ in ph+np.arange(5)*1.257]; d.ellipse([cx+ox-q*.28,cy+oy-q*.28,cx+ox+q*.28,cy+oy+q*.28],fill=F('ffd45c'))
    return np.array(im.resize((n,n),Image.LANCZOS)).astype(float)
tex("muster_a",schuppen('d83048','ffe8d8','ffcc5c')); tex("muster_b",sterne_('1c7c8c','c8f4e8','ffdc7c')); tex("muster_c",blumen('fff0e8','f0688c','c43c6c',99)); tex("muster_d",blumen('2c3c8c','ffd45c','f0f4ff',100))
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n*2-1; R_=np.hypot(X,Y); W_=np.arctan2(Y,X); ALT=.03
alpha("schein",np.clip(1-R_,0,1)**2.2); alpha("funkel",np.clip(np.clip(ALT/(np.abs(X)+.02)*(1-np.abs(Y))**3+ALT/(np.abs(Y)+.02)*(1-np.abs(X))**3,0,1)*np.clip(1.05-R_,0,1)*np.clip((.98-R_)*2.5,0,1)+np.clip(1-R_*3,0,1),0,1))
r=np.random.default_rng(8); s=np.zeros((n,n))
for i in range(60): a=r.uniform(-np.pi,np.pi); s+=np.exp(-(np.angle(np.exp(1j*(W_-a)))/r.uniform(.006,.03))**2)*np.clip(1-R_/r.uniform(.6,1),0,1)*r.uniform(.4,1)
alpha("strahlen",s*np.clip(R_*4,0,1)+np.clip(1-R_*3,0,1)); alpha("ring",np.clip(np.exp(-((R_-.88)/.035)**2)+.25*np.exp(-((R_-.66)/.03)**2),0,1)*(R_<.985)); alpha("sonne",np.clip(np.clip((.52-R_)*30,0,1)+np.clip(1-(R_-.5)/.5,0,1)**2.5*.6,0,1)*(R_<.99))
f=rausch2(n,n,33,30,26,6); alpha("dunst",np.clip((.55+.28*f)*np.clip(1.05-R_*1.05,0,1)**.8,0,1)*np.clip((1-R_)*5,0,1)); f=rausch2(n,n,34,22,22,6); alpha("gischt",np.clip((.98+.24*f-R_*1.35)*2.4,0,1)*np.clip((1-R_)*6,0,1))
f=rausch2(n,n,35,34,20,5); alpha("wolke",np.clip((.95+.34*f-np.hypot(X*1.05,Y*1.7))*2.2,0,1)*np.clip((1-np.abs(X))*5,0,1)*np.clip((1-np.abs(Y))*5,0,1))
Y1,X1=(np.mgrid[0:128,0:64]+.5)/[[[128]],[[64]]]; u=np.abs(X1*2-1); alpha("aura",(np.clip(1-u,0,1)**2.6*.8+np.exp(-(u/.10)**2)*.7)*np.clip(np.minimum(Y1,1-Y1)*9,0,1)); alpha("lichtschacht",np.clip(1-u,0,1)**1.3*np.clip(1-Y1,0,1)**.9*np.clip(Y1*12,0,1)*(.8+.2*rausch2(128,64,48,3,60,3).clip(-1,1)))
for i,z in enumerate(("A","g","ß","&","M","e","?","ä")):
    im=Image.new("L",(256,256),0); ImageDraw.Draw(im).text((128,128),z,font=ImageFont.truetype(FB if i%2 else FS,190),fill=255,anchor="mm"); a=np.array(im.resize((96,96),Image.LANCZOS))/255.; alpha("zeichen%d"%(i+1),np.clip(a+G(a,3)*.7,0,1))

if __name__=="__main__":
    schreiben(tuple(k for k in M if FL[k]==3 or FL[k]==2 or k in("saal","boden","teppich","globus")))
    if len(sys.argv)>1:
        B_=[]
        for k,(rgb_,al) in T.items():
            h,w=rgb_.shape[:2]; a=np.ones((h,w)) if al is None else al; im=Image.fromarray(np.clip(rgb_*a[...,None],0,255).astype('uint8')); im.thumbnail((180,240)); q=Image.new("RGB",(186,262),(40,40,48)); q.paste(im,(3,16)); ImageDraw.Draw(q).text((3,2),k,fill=(255,255,255)); B_.append(q)
        S=Image.new("RGB",(186*11,262*((len(B_)+10)//11))); [S.paste(b,(i%11*186,i//11*262)) for i,b in enumerate(B_)]; S.save(sys.argv[1])
