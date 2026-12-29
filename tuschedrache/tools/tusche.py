"""Malt die Tuschewelt: Pinselstriche, Berge, Bäume, Kleckse. Alles einfarbig mit Durchsicht, die Farbe kommt erst im Spiel dazu."""
from grund import *
from scipy.ndimage import map_coordinates
EINS=lambda h,w: np.ones((h,w,3))*255
def glattrausch(n,seed,f,okt=5):                                                                    # 1D-Rauschen 0..1
    r=np.random.default_rng(seed); x=np.linspace(0,1,n); o=0; g=1; s=0
    for k in range(okt):
        m=int(f*2**k)+2; o=o+g*np.interp(x*(m-1),np.arange(m),r.uniform(0,1,m)); s+=g; g*=.5
    return o/s
def rauschen2(h,w,seed,sx,sy,okt=4):                                                                # 2D, gestreckt; Mittel 0, Streuung 1
    r=np.random.default_rng(seed); o=0; g=1
    for k in range(okt): a=G(r.normal(size=(h,w)),(sy/2**k,sx/2**k),mode='wrap'); o=o+g*a/a.std(); g*=.55
    return o/o.std()
class Blatt:
    """Leinwand für Pinselhaare, in doppelter Größe"""
    def __init__(s,w,h,k=2): s.w,s.h,s.k=w,h,k; s.a=np.zeros((h*k,w*k))
    def strich(s,pts,b,seed=0,trocken=.35,dichte=1.,spitz=(.08,.25),n=None,weich=.7):              # pts 0..1 bezogen auf Breite; b = Breite in Pixeln (Zahl oder Verlauf)
        r=np.random.default_rng(seed); P=np.array(pts,float)*s.w*s.k; m=max(int(np.linalg.norm(np.diff(P,axis=0),axis=1).sum()/6),12)
        d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; d/=d[-1]; u=np.linspace(0,1,m)
        if len(P)>3:
            from scipy.interpolate import make_interp_spline
            P=make_interp_spline(d,P,k=3)(u)
        else: P=np.stack([np.interp(u,d,P[:,i]) for i in(0,1)],-1)
        T_=np.gradient(P,axis=0); T_/=np.linalg.norm(T_,axis=1)[:,None]+1e-9; N=np.c_[-T_[:,1],T_[:,0]]
        br=(np.interp(u,np.linspace(0,1,len(b)),b) if np.ndim(b) else np.full(m,b))*s.k/2; br=br*(np.clip(u/spitz[0],0,1)**.5 if spitz[0]>0 else 1)*(np.clip((1-u)/spitz[1],0,1)**.5 if spitz[1]>0 else 1)
        n=n or int(np.clip(br.max()*1.3,5,150)); im=Image.new("L",(s.w*s.k,s.h*s.k),0); dr=ImageDraw.Draw(im)
        for q in np.linspace(-1,1,n):
            tinte=np.clip(1.25-trocken*(u*1.5+.2)*r.uniform(.2,1.9)+.35*(glattrausch(m,r.integers(1e9),6)-.5)-.25*trocken*abs(q)**3,0,1)*dichte; o=q*br*(1+.06*(glattrausch(m,r.integers(1e9),4)-.5))+r.normal(0,.4); L=P+N*o[:,None]; w=max(int(2*br.max()/n*1.7+1),1)
            for i in range(0,m-1):
                if br[i]>.6 and tinte[i]>.12: dr.line([tuple(L[i]),tuple(L[i+1])],fill=int(255*min(tinte[i]**.7,1)),width=w)
        s.a=1-(1-s.a)*(1-G(np.asarray(im).astype(float)/255,weich))
    def tupf(s,x,y,r,a=1.,seed=0,zack=.12,streck=1.,dreh=0.):
        g=np.random.default_rng(seed); w=np.linspace(0,2*np.pi,28,endpoint=False); q=r*s.k*(1+zack*g.normal(size=28)); im=Image.new("L",(s.w*s.k,s.h*s.k),0); px=q*np.cos(w)*streck; py=q*np.sin(w); c,z=np.cos(dreh),np.sin(dreh)
        ImageDraw.Draw(im).polygon(list(zip(x*s.w*s.k+px*c-py*z,y*s.w*s.k+px*z+py*c)),fill=int(255*a)); s.a=1-(1-s.a)*(1-G(np.asarray(im).astype(float)/255,.8))
    def fertig(s,korn=.10,seed=1):
        a=np.asarray(Image.fromarray((np.clip(s.a,0,1)*255).astype('uint8')).resize((s.w,s.h),Image.LANCZOS)).astype(float)/255; k=rauschen2(s.h,s.w,seed,1.2,1.2,2); return np.clip(a*(1+korn*k*(a<.97)),0,1)
def rand0(a,b=6):                                                                                    # zum Bildrand hin leer
    h,w=a.shape; y,x=np.mgrid[0:h,0:w]; return a*np.clip(np.minimum(np.minimum(x,w-1-x),np.minimum(y,h-1-y))/b,0,1)
def berg(w,h,seed,gipfel,schroff=1.,nebel=.62):
    """gipfel: Liste (x, Höhe, Breite). Mehrere Grate hintereinander, unten Nebel."""
    x=np.linspace(0,1,w); Y=np.linspace(0,1,h)[:,None]; ges=np.zeros((h,w))
    for g_,(teil_,staerke) in enumerate(gipfel):
        hoe=np.full(w,-.05)
        for i,(px,ph,pb) in enumerate(teil_): z=glattrausch(w,seed+i*7+g_*31,9,6)-.5; vz=glattrausch(w,seed+i*13+g_*3,5,3)-.5; q=np.clip(1-np.abs(x-px+vz*.10*pb/.2*np.clip(np.abs(x-px)/pb*3,0,1))/(pb*np.where(x<px,1.18,.82)),0,1); hoe=np.maximum(hoe,ph*(q**(1.25-.35*schroff*0))*(1+.10*np.sin(q*9+px*20))+z*.30*schroff*np.clip(q*3,0,1)*(1-.55*q)-.02)
        grat=1-hoe; tief=(Y-grat[None]); inn=tief>0; dd=np.gradient(G(hoe,3)); hang=G(np.sign(dd)*np.clip(np.abs(dd)*w*1.2,0,1.3),5)
        X=np.arange(w)[None]+0*Y; yy=np.arange(h)[:,None]+0*x[None]; r=np.random.default_rng(seed+g_*5+99); st=r.normal(size=(h,w)); st=G(st,(9,.9)); st/=st.std(); gr=G(r.normal(size=(h,w)),(16,5)); gr/=gr.std()
        koo=[yy*.9,(X+hang[None]*tief*h*.9+4*np.sin(yy*.07+X*.03))%(w-1)]; cun=map_coordinates(st,koo,order=1,mode='wrap'); gro=map_coordinates(gr,koo,order=1,mode='wrap')        # Falten laufen den Hang hinab
        hh=np.maximum(hoe,.05)[None]; k=np.clip(tief/hh,0,1); wash=.20+.80*np.exp(-tief*9)*.85; seite=np.clip(.5+hang*.55,0,1)[None]; a=wash*np.clip(.62+.30*cun+.34*gro,.08,1.25)*(1.18-.62*seite)+.30*np.exp(-tief*5)*(1-seite)+.55*np.clip(cun*.9+gro*.5-.75,0,1)*np.exp(-tief*3); a=np.maximum(a,np.exp(-np.abs(tief)*h/2.0)*(.55+.45*glattrausch(w,seed+3,40,3)[None])*inn)
        a=a*np.clip(1-k/nebel,0,1)**.75*np.clip(tief*h/1.2,0,1); ges=ges*(1-np.clip(tief*h/2,0,1)*np.clip(1-k/.8,0,1)*.92)*(1)+a*staerke*(1-ges*0)
    return rand0(np.clip(ges,0,1),14)
T_=lambda n,a: tex(n,EINS(*a.shape),np.clip(a,0,1))
# ---------- Berge ----------
T_("berg1",berg(768,320,11,[([(.30,.78,.20),(.62,.60,.22),(.86,.45,.16)],.45),([(.12,.46,.16),(.47,.95,.21),(.74,.70,.17)],.95)]))
T_("berg2",berg(768,320,23,[([(.2,.62,.2),(.5,.5,.2),(.8,.8,.2)],.42),([(.27,.88,.15),(.40,.66,.14),(.70,.58,.2),(.9,.40,.12)],.95)]))
T_("berg3",berg(640,220,37,[([(.1,.5,.2),(.35,.75,.25),(.65,.6,.25),(.9,.7,.2)],.7)],.8,.8))
T_("nadel",berg(256,512,5,[([(.32,.70,.24)],.5),([(.56,.96,.30),(.82,.55,.16)],1.)],1.3,.9))
# ---------- Striche, Wolken, Kleckse ----------
b=Blatt(768,128,2); b.strich([(.02,.085),(.3,.080),(.65,.088),(.985,.08)],104,3,.75,1,(.02,.10),110); T_("strich",rand0(b.fertig(),3))
def wolke(seed,n):
    b=Blatt(384,160,2); r=np.random.default_rng(seed)
    for i in range(n):                                                                               # Schneckenwolken mit fließendem Schweif
        x,y,q=.16+.68*(i+.5)/n+r.uniform(-.03,.03),.21+r.uniform(-.07,.05),r.uniform(.055,.085); s=1 if i%2 else -1; w=np.linspace(0,5.0*np.pi/2*1.35,26); k=q*(1-.80*w/w[-1]); b.strich(np.c_[x+s*k*np.cos(w-1.2),y+k*np.sin(w-1.2)],[11,9,6,3],seed+i,.25,.95,(.06,.3))
    for i in range(4): y=.30+.03*i; b.strich([(.06+.05*i,y),(.3,y+.012),(.62,y-.012),(.95-.06*i,y+.006)],[3,9,7,2],seed+50+i,.6,.75,(.2,.4))
    a=b.fertig(); return rand0(np.clip(a+.16*np.clip(G(a,14)*3,0,1),0,1),8)
T_("wolke1",wolke(5,5)); T_("wolke2",wolke(9,3))
n=256; y,x=(np.mgrid[0:n,0:n]+.5)/n*2-1; r=np.hypot(x,y); w=np.arctan2(y,x)
def klecks(seed,arme=26):
    g=np.random.default_rng(seed); b=Blatt(256,256,2); b.tupf(.5,.5,62,1,seed,.10)
    for i in range(arme):
        a=g.uniform(0,6.283); l=g.uniform(.20,.47)**1.0; e=(.5+l*np.cos(a),.5+l*np.sin(a)); b.strich([(.5+.14*np.cos(a),.5+.14*np.sin(a)),((.5+e[0])/2+.01*np.sin(a),(.5+e[1])/2),e],[g.uniform(10,22),g.uniform(3,6),2],seed+i,.05,1,(.01,.05)); b.tupf(e[0],e[1],g.uniform(2,7),1,seed+i,.08,g.uniform(1,1.7),a)
    for i in range(46): a=g.uniform(0,6.283); l=g.uniform(.25,.49); b.tupf(.5+l*np.cos(a),.5+l*np.sin(a),g.uniform(.6,3.2),1,i)
    return rand0(b.fertig(.03),3)
for i in(1,2): T_(f"klecks{i}",klecks(i*13))
T_("ringtusche",np.clip(np.exp(-((r-.80-.02*np.sin(w*5)-.012*np.sin(w*11+1))/.035)**2)*(.6+.4*np.sin(w*3+1))+.45*np.exp(-((r-.60)/.02)**2)*(.5+.5*np.sin(w*2))+.25*np.exp(-((r-.42)/.02)**2),0,1)*(r<.98))
T_("schein",np.clip(1-r,0,1)**2.0); T_("strahlen",(lambda g: np.clip(sum(np.clip(np.cos(w-a),0,1)**k*v for a,k,v in zip(g.uniform(0,6.28,54),g.uniform(700,4000,54),g.uniform(.4,1,54)))*np.clip(1-r,0,1)**1.0+np.clip(1-r*4,0,1),0,1))(np.random.default_rng(4)))
T_("funkel",np.clip(np.clip(.03/(np.abs(x)+.02)*(1-np.abs(y))**3+.03/(np.abs(y)+.02)*(1-np.abs(x))**3,0,1)*np.clip(1.05-r,0,1)+np.clip(1-r*3,0,1),0,1))
k=rauschen2(n,n,8,16,4,4); s=np.clip((.93+.018*rauschen2(n,n,3,6,6)-r)*40,0,1)*np.clip(.90+.10*k+.10*np.clip(r-.6,0,1),0,1); T_("sonne",s)                                                 # rote Sonne, mit breitem Pinsel gemalt
yy=(np.arange(128)+.5)/128; T_("nebel",(np.sin(yy*np.pi)**1.6)[:,None]*np.clip(.86+.10*rauschen2(128,256,4,30,5),0,1)*np.clip(np.minimum(np.arange(256),255-np.arange(256))/60,0,1)[None])
T_("verlauf",((np.arange(128)+.5)/128)[:,None]**1.4*np.ones((1,8)))
q=rauschen2(384,384,21,40,40,5); y2,x2=(np.mgrid[0:384,0:384]+.5)/192-1; r2=np.hypot(x2,y2); w2=np.arctan2(y2,x2); ra=.72+.05*np.sin(w2*3+1)+.05*np.sin(w2*7)+.03*np.sin(w2*17+2)+.03*q; T_("flut",np.clip((ra-r2)*14,0,1)*np.clip(.80+.10*q+.5*np.exp(-((ra-r2)/.03)**2),0,1))   # Farblache mit dunklem Rand
# ---------- Pflanzen und Bauten ----------
def baum(w,h,seed,x0,neig,tiefe=7,l0=.24,b0=30,offen=.42):
    st=Blatt(w,h,2); r=np.random.default_rng(seed); spitzen=[]
    def ast(x,y,a,l,b,t):
        k=r.uniform(-.25,.25); m=(x+l*.5*np.sin(a+k),y-l*.5*np.cos(a+k)); e=(m[0]+l*.5*np.sin(a-k*.6),m[1]-l*.5*np.cos(a-k*.6)); st.strich([(x-.010*np.sin(a),y+.010*np.cos(a)),m,(e[0]+.004*np.sin(a),e[1]-.004*np.cos(a))],[b*1.04,b*.84,b*.72],int(r.integers(1e8)),.45,1,(.0,.0),None); st.tupf(e[0],e[1],b*.34,.95,3,.05)
        if t<=3: spitzen.append((e[0],e[1],t))
        if t==0: return
        for q in range(2 if t>1 else 3): ast(e[0],e[1],a+(-1)**q*r.uniform(offen*.55,offen*1.5)+r.uniform(-.1,.1)+.10*(a>0)-.10*(a<0),l*r.uniform(.66,.86),b*(.68 if q==0 else .5),t-1)
    ast(x0,h/w*.985,neig,l0,b0,tiefe); return st,spitzen
st,sp=baum(384,384,17,.45,.16,6,.23,30); T_("kirsche",rand0(st.fertig(),3)); g=np.random.default_rng(3); bl=Blatt(384,384,2)
im=Image.new("L",(768,768),0); d=ImageDraw.Draw(im)
def bluete(d,x,y,r,a,f):
    for q in range(5): u=a+q*1.2566; cx,cy=x+r*.58*np.cos(u),y+r*.58*np.sin(u); d.ellipse([cx-r*.5,cy-r*.5,cx+r*.5,cy+r*.5],fill=f)
    d.ellipse([x-r*.16,y-r*.16,x+r*.16,y+r*.16],fill=int(f*.35))
for x_,y_,t in sp:
    for i in range(7 if t<2 else 4): bluete(d,x_*768+g.normal(0,20),y_*768+g.normal(0,16),g.uniform(4,10.5),g.uniform(0,6),int(g.uniform(90,255)))
a=np.asarray(im.resize((384,384),Image.LANCZOS))/255.; T_("bluetenmeer",rand0(np.clip(a+.42*np.clip(G(a,9)*1.7,0,1)*(1-a),0,1),3))
im=Image.new("L",(128,128),0); d=ImageDraw.Draw(im); bluete(d,64,64,46,.3,255); T_("bluete",np.asarray(im.resize((64,64),Image.LANCZOS))/255.)
st,sp=baum(384,320,29,.30,.55,4,.24,26,.5); g=np.random.default_rng(6)                                    # Kiefer mit flachen Nadelkissen
for x_,y_,t in sp:
    if t>2: continue
    for i in range(16): u=g.uniform(-1.35,1.35); l=g.uniform(.03,.055); bx=x_+g.normal(0,.030); st.strich([(bx,y_),(bx+l*np.sin(u),y_-l*np.cos(u)*.62)],2.4,int(g.integers(1e8)),.1,.9,(.01,.5),3)
T_("kiefer",rand0(st.fertig(),3))
b=Blatt(192,512,2); g=np.random.default_rng(12)
def blatt_(x,y,w,l,k,sd): dx,dy=np.sin(w)*l,np.cos(w)*l; b.strich([(x,y),(x+dx*.35+.004,y+dy*.35-.008),(x+dx*.7,y+dy*.7),(x+dx,y+dy+.012)],[2.5,11*k,8*k,1],sd,.18,.98 if k>.8 else .55,(.02,.35))   # hängendes Bambusblatt
for i,(x0,b0,n0) in enumerate(((.24,13,-.03),(.58,21,.07),(.80,10,.05))):
    y0=2.66; kr=(.55,1,.6)[i]
    for q in range(9):
        l=.33*(1-.035*q); x1=x0+n0*l*(1+.12*q); b.strich([(x0,y0-.014),((x0+x1)/2,y0-l/2),(x1,y0-l+.014)],[b0*1.10,b0*.86,b0*1.10],i*20+q,.42,.92 if i==1 else .5,(0,0)); b.strich([(x1-b0/300,y0-l),(x1+b0/300,y0-l)],3.4,i*20+q,.1,1,(.1,.1),4)
        if q>1:
            for z in range(2 if i==1 else 1):
                r=(-1)**(z+q); zw=g.uniform(.10,.24)*(1 if i==1 else .7); e=(x1+r*zw,y0-l-g.uniform(.02,.09)); b.strich([(x1,y0-l),((x1+e[0])/2,(y0-l+e[1])/2-.01),e],[3.4,2.4,1.6],q*7+z,.1,.9 if i==1 else .5,(0,0),3)
                for m_ in range(int(g.integers(4,7))):
                    u=g.uniform(.35,1.05); blatt_(x1+(e[0]-x1)*u,y0-l+(e[1]-y0+l)*u,r*g.uniform(-.25,1.25),g.uniform(.13,.25)*(1 if i==1 else .8),kr,int(g.integers(1e8)))
        x0,y0=x1,y0-l; b0*=.95
T_("bambus",rand0(b.fertig(),3))
b=Blatt(256,256,2); b.strich([(.03,.17),(.25,.215),(.5,.225),(.75,.215),(.97,.17)],[30,25,24,25,30],1,.4,1,(.02,.03)); b.strich([(.10,.36),(.5,.365),(.90,.36)],17,2,.5,1,(.02,.03)); b.strich([(.5,.22),(.5,.36)],17,3,.2,1,(0,0))
for s in(0,1): x0=.235+.53*s; b.strich([(x0+(.012 if s==0 else -.012),.22),(x0,.6),(x0-(.03 if s==0 else -.03),.99)],[21,23,27],5+s,.5,1,(0,.02))
T_("tor",rand0(b.fertig(),2))
b=Blatt(256,384,2); y0=1.40
for i in range(5):                                                                                     # Pagode
    br=.36*(1-.15*i); hh=.205*(1-.09*i)
    for q in(-1,1): b.strich([(.5+q*br*.52,y0),(.5+q*br*.52,y0-hh*.62)],8-i,i*9+q+5,.3,.95,(0,0))
    for q in np.linspace(-.3,.3,4): b.strich([(.5+q*br,y0),(.5+q*br,y0-hh*.6)],3,i*7+int(q*9)+9,.3,.7,(0,0),3)
    b.strich([(.5-br*.55,y0-.012),(.5+br*.55,y0-.012)],6,i,.3,.9,(0,0)); yd=y0-hh*.60; b.strich([(.5-br*1.18,yd-.035),(.5-br*.75,yd+.004),(.5,yd-.01),(.5+br*.75,yd+.004),(.5+br*1.18,yd-.035)],[7,17,25,17,7],i+40,.25,1,(.03,.03)); b.strich([(.5-br*.7,yd-.012),(.5,yd-.05),(.5+br*.7,yd-.012)],[8,20,8],i+60,.4,1,(.1,.1)); y0=yd-.035
b.strich([(.5,y0+.03),(.5,.03)],[9,5,2],99,.2,1,(0,.3)); 
for q in range(4): b.strich([(.475,y0-.04-.035*q),(.525,y0-.04-.035*q)],4,q,.1,1,(.1,.1),4)
T_("pagode",rand0(b.fertig(),2))
b=Blatt(384,112,2); g=np.random.default_rng(8)
for i in range(120): x0=g.uniform(.03,.97); l=g.uniform(.06,.25)*np.exp(-((x0-.5)/.42)**4); n0=g.normal(.03,.06); b.strich([(x0,.29),(x0+n0*.4,.29-l*.6),(x0+n0*1.6,.29-l)],[5,4,1],i,.3,g.uniform(.5,1),(0,.6),4)
T_("schilf",rand0(b.fertig(),2))
b=Blatt(128,96,2); b.strich([(.06,.30),(.28,.18),(.48,.36)],[2,11,9],1,.3,1,(.05,.05)); b.strich([(.48,.36),(.66,.12),(.95,.10)],[9,12,2],2,.4,1,(.05,.3)); b.strich([(.30,.52),(.48,.38),(.72,.36),(.86,.30)],[3,9,5,2],3,.2,1,(.1,.2)); T_("kranich",rand0(b.fertig(),2))
# ---------- Siegel ----------
from PIL import ImageFont as IF
SCHRIFT=sys.argv[2] if len(sys.argv)>2 else "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"               # Pinselschrift „Yuji Syuku“ (freie Lizenz)
im=Image.new("L",(512,512),0); d=ImageDraw.Draw(im); d.rounded_rectangle([26,26,486,486],44,fill=255); d.rounded_rectangle([50,50,462,462],26,outline=0,width=9); d.text((256,250),"龍",font=IF.truetype(SCHRIFT,352),fill=0,anchor="mm",stroke_width=5,stroke_fill=0)
a=np.asarray(im.resize((256,256),Image.LANCZOS))/255.; T_("siegel",a*np.clip(.96+.16*rauschen2(256,256,2,3,3)-.5*np.clip(rauschen2(256,256,9,2,2,2)-2.0,0,1),0,1))
def blatt_ansehen(pfad):
    b=Image.new("RGB",(1900,1700),(238,230,212)); X_=Y_=mh=0
    for k,(rgb,al) in T.items():
        im=Image.fromarray(np.clip(rgb*(.08 if al is not None and np.ptp(rgb)==0 else 1),0,255).astype('uint8'))
        if X_+im.width>1900: X_=0; Y_+=mh+6; mh=0
        b.paste(im,(X_,Y_),None if al is None else Image.fromarray((np.clip(al,0,1)*255).astype('uint8'))); X_+=im.width+6; mh=max(mh,im.height)
    b.save(pfad)
if __name__=="__main__": blatt_ansehen(sys.argv[1])
