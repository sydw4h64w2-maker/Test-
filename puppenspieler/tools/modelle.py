"""Erzeugt alle 3D-Modelle und Texturen des Puppenspielers als Luau-Module (src/daten/)."""
from grund import *
from skimage.morphology import remove_small_holes
# ---------- Farben und Papier ----------
BLUT,ROT,GOLD_,CREME,NACHT,SEE,SCHWARZ='5a0c1c','b01e30','e8b04a','f6e8c8','141a48','1f7a86','17131f'
def korn(h,w,seed,s=9.): r=np.random.default_rng(seed); f=G(r.normal(size=(h,w)),.7); g=G(r.normal(size=(h,w)),(1,7)); return (f/f.std()*.6+g/g.std()*.6)[...,None]*s
def male(w,h,grund,k=2):                                                                        # Leinwand in k-facher Größe
    im=Image.new("RGB",(w*k,h*k),tuple(int(q) for q in C(grund))); return im,ImageDraw.Draw(im)
def fertig(im,w,h): return np.asarray(im.resize((w,h),Image.LANCZOS)).astype(float)
def aus_maske(w,h,f,k=2): im=Image.new("L",(w*k,h*k),0); f(ImageDraw.Draw(im),w*k,h*k); return np.asarray(im.resize((w,h),Image.LANCZOS))>127
from scipy.ndimage import distance_transform_edt as EDT
def papier(b,maske,seed,rand=5,licht=True):                                                     # Papierkorn, heller Schnittrand, weiche Tiefe
    h,w=maske.shape; d=EDT(maske); b=b+korn(h,w,seed,6.); 
    if licht: b=b*(.80+.20*np.clip(d/26,0,1))[...,None]
    b=mische(b,C(CREME),np.clip((rand-d)/1.2,0,1)); a=np.clip((rand+3-d)/3,0,1)*(d>rand); return np.clip(mische(b,C('20141c'),a*.45),0,255)
F_=lambda n,g: ImageFont.truetype(FONT+n,int(g))
SERIF,KURSIV="liberation/LiberationSerif-Bold.ttf","liberation/LiberationSerif-BoldItalic.ttf"
def welle_(P,n=60): t=np.linspace(0,1,n); return t
def locke(d,x,y,r,f,b,s=1,dreh=1.6):                                                           # Schnecke (für Wellen und Wind)
    p=[(x+s*r*(1-q/dreh/6.283)*np.cos(q),y+r*(1-q/dreh/6.283)*np.sin(q)) for q in np.linspace(0,dreh*6.283*.86,46)]; d.line(p,fill=f,width=int(b),joint="curve")
def stern5(x,y,r,a=0,i=.42): return [(x+(r if q%2==0 else r*i)*np.sin(a+q*np.pi/5),y-(r if q%2==0 else r*i)*np.cos(a+q*np.pi/5)) for q in range(10)]
c_=lambda h: tuple(int(q) for q in C(h))
# ---------- Rückseite des Buchs: gemalter Nachthimmel (180 x 100) ----------
W_,H_=768,427; Y,X=(np.mgrid[0:H_,0:W_]+.5)/[[[H_]],[[W_]]]; b=rampen(1-Y+.03*np.sin(X*9)+.02*np.sin(X*23+2),[(0,'f8c98c'),(.16,'e88f7c'),(.30,'8d6aa0'),(.46,'3b4a94'),(.7,'1d2766'),(1,'0f1240')])
im=Image.fromarray(np.clip(b,0,255).astype('uint8')).resize((W_*2,H_*2)); d=ImageDraw.Draw(im); r_=np.random.default_rng(7)
for i in range(30):                                                                              # Windwirbel
    x,y,r=r_.uniform(.03,.97)*W_*2,r_.uniform(.06,.62)*H_*2,r_.uniform(16,62); f=['4a62b4','6f86cc','f0c878','32459a'][i%4]
    for q in range(3): locke(d,x,y,r*(1-.24*q),c_(f),3.2-.6*q,(-1)**i,1.7)
    d.line([(x+(-1)**i*r+q*2,y+(6*np.sin(q*.09)+q*.1)) for q in range(0,int(r*2.4))],fill=c_(f),width=3)
for i in range(120): x,y=r_.uniform(.01,.99)*W_*2,r_.uniform(.02,.66)*H_*2; d.polygon(stern5(x,y,r_.uniform(2,5)*(2.6 if i%9==0 else 1),r_.uniform(0,1)),fill=c_('ffe9a8' if i%3 else 'fff8e4'))
for q,b_ in((14,5),(26,2)): d.rectangle([q,q,W_*2-q,H_*2-q],outline=c_(GOLD_),width=b_)
b=fertig(im,W_,H_)+korn(H_,W_,1,5.); tex("himmelseite",np.clip(b,0,255))
# ---------- Bodenseite: bedrucktes Pergament ----------
im,d=male(W_,H_,'efdcb0'); w,h=W_*2,H_*2
for q,b_ in((20,6),(36,2),(44,2)): d.rectangle([q,q,w-q,h-q],outline=c_('8c2a30' if b_==6 else '5a4030'),width=b_)
for x in(20,w-20):
    for y in(20,h-20):
        for q in range(4): locke(d,x+(60 if x<99 else -60),y+(60 if y<99 else -60),40-8*q,c_('8c2a30'),4,1 if x<99 else -1,1.5)
TEXT="s war einmal ein Puppenspieler, der hielt die ganze Welt an seinen Fäden. Wenn er die Finger hob, so tanzten die Könige, und wenn er lächelte, so gingen die Lichter aus. Niemand sah je sein Gesicht, denn wer nach oben schaute, der hing schon längst an einer Schnur. Eines Abends aber trat einer auf die Bühne, der hatte keine Fäden. Er verbeugte sich, er schnippte mit den Fingern, und der Vorhang ging auf. "
def satz(x0,x1,y0,y1,g,start=0,ein=None):                                                    # Blocksatz, ein: freier Platz für die Initiale (Breite, Höhe)
    f=F_("liberation/LiberationSerif-Regular.ttf",g); wo=(TEXT+("E"+TEXT)*6).split(); i=start; y=y0
    while y<y1:
        x=x0+(ein[0] if ein and y<y0+ein[1] else 0); z=[]; br=0
        while br+d.textlength(wo[i%len(wo)]+" ",font=f)<x1-x: z.append(wo[i%len(wo)]); br+=d.textlength(wo[i%len(wo)]+" ",font=f); i+=1
        l=(x1-x-sum(d.textlength(q,font=f) for q in z))/max(len(z)-1,1)
        for q in z: d.text((x,y),q,font=f,fill=c_('3a2620')); x+=d.textlength(q,font=f)+l
        y+=g*1.22
    return i
satz(110,470,100,h-130,29,0,(150,150)); satz(w-470,w-110,100,h-130,29,33)
d.rectangle([110,102,246,242],fill=c_('8c2a30')); d.rectangle([118,110,238,234],outline=c_(GOLD_),width=3); f=F_(SERIF,140); d.text((178,172),"E",font=f,fill=c_('ffe2a0'),anchor="mm")
cx,cy=w/2,h*.47                                                                               # Sonnenrad in der Mitte, dort stehen die Gegner
for i in range(32): a=i/32*6.283; q=.5 if i%2 else 1; d.polygon([(cx+240*np.sin(a-.06),cy-240*np.cos(a-.06)),(cx+(240+66*q)*np.sin(a),cy-(240+66*q)*np.cos(a)),(cx+240*np.sin(a+.06),cy-240*np.cos(a+.06))],fill=c_('b8433a' if i%2 else 'd89a3c'))
for r,b_,f in((236,7,'8c2a30'),(222,2,'5a4030'),(150,3,'5a4030'),(140,1,'5a4030')): d.ellipse([cx-r,cy-r,cx+r,cy+r],outline=c_(f),width=b_)
for i in range(12): a=i/12*6.283; d.regular_polygon((cx+186*np.sin(a),cy-186*np.cos(a),17),4,rotation=0,fill=c_('8c2a30' if i%2 else '1f5a66'))
d.polygon(stern5(cx,cy,128,0,.45),outline=c_('8c2a30'),fill=c_('ecc57a')); d.polygon(stern5(cx,cy,60,.63,.45),fill=c_('b8433a'))
b=fertig(im,W_,H_); fl=G(np.random.default_rng(5).normal(size=(H_,W_)),34); tex("bodenseite",np.clip(b*(1+.10*(fl/fl.std()))[...,None]**.6*.74+korn(H_,W_,2,5.),0,255))
# ---------- Einband ----------
w0,h0=512,290; f=kachel(w0,h0,11,40,40); f2=kachel(w0,h0,12,4,4); b=rampen(np.clip(.45+.08*f+.10*f2,0,1),[(0,'2c0610'),(.5,'7c1426'),(1,'b83244')]); im=Image.fromarray(np.clip(b,0,255).astype('uint8')).resize((w0*2,h0*2)); d=ImageDraw.Draw(im); w,h=w0*2,h0*2; g=c_('f0bc58')
for q,b_ in((22,7),(38,3)): d.rectangle([q,q,w-q,h-q],outline=g,width=b_)
for x in(38,w-38):
    for y in(38,h-38):
        for q in range(4): locke(d,x+(52 if x<99 else -52),y+(52 if y<99 else -52),46-9*q,g,4,1 if x<99 else -1,1.6)
d.text((w/2,h*.50),"ENDE",font=F_(SERIF,210),fill=g,anchor="mm")
for y in(h*.22,h*.80): d.line([(w*.24,y),(w*.45,y)],fill=g,width=4); d.line([(w*.55,y),(w*.76,y)],fill=g,width=4); d.polygon(stern5(w*.5,y,24),fill=g)
tex("einband",np.clip(fertig(im,w0,h0),0,255)); im=Image.fromarray(np.clip(b,0,255).astype('uint8')); tex("leder",np.asarray(im.crop((0,0,256,256))).astype(float))
# ---------- Papierschnitte der Bühne ----------
def schloss(d,w,h,m):                                                                           # m: Maske (True) oder Bild
    r_=np.random.default_rng(4); f=(lambda c:255) if m else (lambda c:c_(c)); hu=[(0,h)]+[(x*w,h*(.80-.16*np.exp(-((x-.5)/.2)**2)+.03*np.sin(x*21))) for x in np.linspace(0,1,40)]+[(w,h)]
    T_=[(.50,.055,.66,1),(.42,.035,.50,0),(.585,.038,.54,1),(.35,.030,.38,1),(.66,.030,.40,0),(.29,.022,.28,1),(.72,.024,.26,1),(.465,.022,.74,1),(.54,.020,.60,1)]
    for i,(x,b,q,art) in enumerate(sorted(T_,key=lambda q:-q[2])):
        x,b=x*w,b*w; t=h*(1-q)*.92; u=h*.86; c=['7a5a9c','6a4c90','8f6cae'][i%3]; d.rectangle([x-b/2,t,x+b/2,u],fill=f(c)); 
        if not m: d.rectangle([x+b*.12,t,x+b/2,u],fill=f('553c78'))
        if art: d.polygon([(x-b*.72,t),(x,t-b*1.9),(x+b*.72,t)],fill=f('c23a48')); m or d.polygon([(x+b*.05,t),(x,t-b*1.9),(x+b*.72,t)],fill=f('93263c'))
        else:
            for j in range(4): q0=x-b*.66+j*b*.38; d.rectangle([q0,t-b*.34,q0+b*.2,t],fill=f(c)); 
            d.rectangle([x-b*.66,t-b*.04,x+b*.68,t+b*.2],fill=f(c))
        d.line([(x,t-b*1.8*art),(x,t-b*(1.9*art+.9))],fill=f('e8b04a'),width=5); d.polygon([(x,t-b*(1.9*art+.9)),(x+b*.62,t-b*(1.9*art+.72)),(x,t-b*(1.9*art+.5))],fill=f('f0bc58'))
        if not m:
            for y in np.arange(t+b*.3,u,b*.72):
                if r_.uniform()<.75: q0=x+(-.2 if int(y)%2 else .1)*b; d.rectangle([q0-b*.10,y,q0+b*.10,y+b*.30],fill=f('ffe08a')); d.pieslice([q0-b*.10,y-b*.10,q0+b*.10,y+b*.10],180,360,fill=f('ffe08a'))
    d.polygon(hu,fill=f('4c3a7c'))
    if not m:
        for i in range(26): x=r_.uniform(0,1)*w; y=h*(.86+.12*r_.uniform()); d.arc([x-26,y-14,x+26,y+16],180,350,fill=f('6a56a0'),width=4)
def blatt(name,w,h,f,hoehe,seed,dicke=.02,rand=4,fein=.9):
    m=aus_maske(w,h,lambda d,a,b:f(d,a,b,True)); m=remove_small_holes(m,max_size=260) if name in("wald","wolke","baum","schloss") else m; im,d=male(w,h,'000000'); f(d,w*2,h*2,False); tex(name,papier(fertig(im,w,h),m,seed,rand)); papierschnitt(name,m,hoehe,dicke,fein)
blatt("schloss",512,256,schloss,1.,21,.018)
def wald(d,w,h,m):
    r_=np.random.default_rng(9); f=(lambda c:255) if m else (lambda c:c_(c))
    for lage_,(c,c2,n,g) in enumerate((('1c4a5e','173c50',15,1.),('256a6c','1d5660',13,.76))):
        for i in range(n):
            x=(i+.5+r_.uniform(-.3,.3))/n*w; q=h*g*r_.uniform(.62,.93); b=w*.046*r_.uniform(.8,1.25)
            for s in range(4): y0=h*.98-q*(.10+.21*s); d.polygon([(x-b*(1-.2*s),y0),(x,y0-q*.36),(x+b*(1-.2*s),y0)],fill=f(c)); m or d.polygon([(x+b*.1,y0),(x,y0-q*.36),(x+b*(1-.2*s),y0)],fill=f(c2))
        d.rectangle([0,h*.90,w,h],fill=f(c))
blatt("wald",512,176,wald,1.,22,.02)
def meer(seed,c1,c2,c3):
    def f(d,w,h,m):
        g=(lambda c:255) if m else (lambda c:c_(c)); n=8; b=w/n; yy=lambda x:h*(.52+.10*np.cos((x/w*n)*6.283+seed))
        d.polygon([(0,h)]+[(x,yy(x)) for x in np.linspace(0,w,160)]+[(w,h)],fill=g(c1)); 
        for i in range(-1,n+1):                                                                  # Wellenkämme mit Krallen
            x=(i+.5)*b-seed/6.283*b; r=b*.36; y=h*.40; d.ellipse([x-r,y-r,x+r,y+r],fill=g(c1)); d.polygon([(x-r*1.7,h*.70),(x-r*.95,y),(x,y-r*.2),(x+r,h*.75)],fill=g(c1))
            if m: d.ellipse([x+r*.02,y-r*.20,x+r*.72,y+r*.52],fill=0); d.polygon([(x+r*.2,y+r*.4),(x+r*1.4,y-r*.1),(x+r*1.4,y+r*.62)],fill=0)
            else:
                for q in range(4): d.arc([x-r*(.94-.16*q),y-r*(.94-.16*q),x+r*(.94-.16*q),y+r*(.94-.16*q)],150,372,fill=g(c3 if q%2==0 else c2),width=int(9-q))
                for q in range(5): a=-.2+q*.36; X0,Y0=x+r*np.cos(-a),y+r*np.sin(-a); d.ellipse([X0-8,Y0-8,X0+8,Y0+8],fill=g(CREME))
        if not m:
            for k in range(4): d.line([(x,yy(x)+h*(.14+.10*k)) for x in np.linspace(0,w,160)],fill=g(c2 if k%2 else c3),width=7-k)
    return f
blatt("welle1",512,112,meer(0.,'1f7a86','2f9aa0','8fd4c8'),1.,23,.03); blatt("welle2",512,112,meer(2.4,'1a5676','2a7494','78b8cc'),1.,24,.03)
def schiff(d,w,h,m):
    f=(lambda c:255) if m else (lambda c:c_(c)); d.polygon([(w*.10,h*.66),(w*.90,h*.62),(w*.98,h*.55),(w*.80,h*.92),(w*.24,h*.92)],fill=f('8a4a2c')); d.rectangle([w*.485,h*.06,w*.515,h*.70],fill=f('5c3222')); d.rectangle([w*.27,h*.16,w*.292,h*.68],fill=f('5c3222'))
    d.polygon([(w*.53,h*.10),(w*.90,h*.52),(w*.53,h*.58)],fill=f('f2dcae')); d.polygon([(w*.475,h*.12),(w*.475,h*.58),(w*.30,h*.55),(w*.32,h*.20)],fill=f('d8453f')); d.polygon([(w*.262,h*.20),(w*.262,h*.58),(w*.10,h*.56)],fill=f('f2dcae')); d.polygon([(w*.50,h*.01),(w*.50,h*.10),(w*.66,h*.055)],fill=f('f0bc58'))
    if not m:
        for q in range(3): d.line([(w*(.14+.03*q),h*(.71+.06*q)),(w*(.90-.03*q),h*(.67+.07*q))],fill=f('5c3222'),width=4)
        for q in range(5): d.ellipse([w*(.30+.11*q)-9,h*.74-9,w*(.30+.11*q)+9,h*.74+9],fill=f('ffd884'),outline=f('3a2018'),width=3)
        for q in range(3): d.line([(w*.53,h*(.22+.11*q)),(w*(.62+.09*q),h*(.24+.11*q))],fill=f('c8a878'),width=4)
blatt("schiff",256,256,schiff,1.,25,.03)
def mond(d,w,h,m):
    f=(lambda c:255) if m else (lambda c:c_(c)); d.ellipse([w*.06,h*.06,w*.94,h*.94],fill=f('ffdc88'))
    if m: d.ellipse([w*.40,h*-.02,w*1.16,h*.78],fill=0); d.polygon([(w*.36,h*.40),(w*.53,h*.47),(w*.40,h*.53)],fill=255); return
    for q in range(5): d.arc([w*(.08+.03*q),h*(.08+.03*q),w*(.92-.03*q),h*(.92-.03*q)],80,250,fill=f('f0b850'),width=4)
    d.arc([w*.22,h*.36,w*.36,h*.46],10,170,fill=f('7c4a1c'),width=7); d.arc([w*.24,h*.56,w*.42,h*.70],20,120,fill=f('a03030'),width=8); d.ellipse([w*.17,h*.52,w*.28,h*.62],fill=f('f09a6c'))
blatt("mond",256,256,mond,1.,26,.035)
def wolke(d,w,h,m):
    f=(lambda c:255) if m else (lambda c:c_(c)); K=[(.20,.66,.15),(.36,.46,.20),(.56,.40,.24),(.74,.56,.18),(.86,.70,.12),(.5,.68,.24)]
    for x,y,r in K: d.ellipse([w*(x-r*.62),h*(y-r*1.24),w*(x+r*.62),h*(y+r*1.24)],fill=f('f3e2c8'))
    d.rectangle([w*.10,h*.74,w*.93,h*.92],fill=f('f3e2c8'))
    if not m:
        for x,y,r in K[:5]:
            for q in range(3): d.arc([w*(x-r*(.56-.13*q)),h*(y-r*(1.12-.26*q)),w*(x+r*(.56-.13*q)),h*(y+r*(1.12-.26*q))],170,300,fill=f('c99a8c' if q%2 else '9a86b4'),width=5)
blatt("wolke",256,128,wolke,1.,27,.05)
def baum(d,w,h,m):                                                                                # knorriger Baum als Rahmen vorne
    f=(lambda c:255) if m else (lambda c:c_(c)); r_=np.random.default_rng(3); d.polygon([(w*.40,h),(w*.44,h*.66),(w*.36,h*.42),(w*.46,h*.44),(w*.52,h*.30),(w*.56,h*.46),(w*.70,h*.36),(w*.60,h*.60),(w*.62,h),],fill=f('4a2a34'))
    if not m:
        for q in range(4): d.line([(w*(.45+.04*q),h),(w*(.47+.03*q),h*.6),(w*(.44+.05*q),h*.42)],fill=f('6e4450'),width=5)
    for i in range(40):
        a=i*2.39996; q=(i/40)**.5; x,y=w*(.5+.34*q*np.cos(a)),h*(.27+.19*q*np.sin(a)); r=w*r_.uniform(.09,.14); d.ellipse([x-r,y-r,x+r,y+r],fill=f(['c2412f','d8683a','a83040','e08a40'][i%4]))
        if not m:
            for k in(.7,.4): d.arc([x-r*k,y-r*k,x+r*k,y+r*k],150,330,fill=f('7c2030' if i%2 else 'f4c070'),width=4)
blatt("baum",256,320,baum,1.,28,.03)
y,x=np.mgrid[0:128,0:128]/127*2-1; w=np.arctan2(x,-y); q=np.abs(((w/(2*np.pi)*5)%1)-.5)*2; papierschnitt("goldstern",np.hypot(x,y)<.40+.56*q**1.5,1.,.14,.5)
v,t,uv=gitter(lambda U,W:np.stack([U-.5,(W-.5)*.7,.10*np.sin(U*4.5)+.05*np.cos(W*3)],-1),5,3); dazu("zettel",np.r_[v,v],np.r_[t,t[:,::-1]+len(v)],np.r_[uv,uv])
v,t=quader((.5,.5,.5),.008); kiste("quader",v,t,1.)
# ---------- Vorhang, Schabracke, Saal, Dielen ----------
def doppelt(name,v,t,uv,d=.003): n=normalen(v,t); dazu(name,np.r_[v,v-n*d],np.r_[t,t[:,::-1]+len(v)],np.r_[uv,uv])
def falten(U,W): f=np.sin(U*2*np.pi*11+.6*np.sin(U*17)); return np.stack([U,-W,(.5*f+.18*np.sin(U*2*np.pi*23+W*2))*(.75+.35*W)],-1)
v,t,uv=gitter(falten,170,20); n=normalen(v*[1,1,.02],t); dazu("vorhang",np.r_[v,v+[0,0,-.02]],np.r_[t,t[:,::-1]+len(v)],np.r_[uv*[5,1],uv*[5,1]])
def schaber(U,W): k=np.abs(np.sin(U*np.pi*5)); l=.40+.60*k; f=np.sin(W*22*(.5+.5*k)); return np.stack([U-.5,-W*l,.05*f*k+.03*np.sin(U*2*np.pi*5)],-1)
v,t,uv=gitter(schaber,140,32); dazu("schabracke",np.r_[v,v+[0,0,-.01]],np.r_[t,t[:,::-1]+len(v)],np.r_[uv*[4,1],uv*[4,1]])
def saal(U,W): a=U*2*np.pi; r=1+.022*np.sin(a*64)+.010*np.sin(a*128+1); return np.stack([np.sin(a)*r,W,np.cos(a)*r],-1)
v,t,uv=gitter(saal,520,5); n=(normalen(v,t)*v*[1,0,1]).sum(); t=t if n<0 else t[:,::-1]; dazu("saal",v,t,np.c_[uv[:,0]*24,1-uv[:,1]])
bogen=lambda w:1+.012*np.abs(np.sin(w*18))                                                       # Balkon des Zuschauerraums mit geschwungener Brüstung
def rang(P,n): 
    P=np.array(P,float); w=np.arange(n+1)/n*2*np.pi; k=len(P); r=P[:,0,None]-.016*np.abs(np.sin(w*16))[None]*(P[:,0,None]<.96); v=np.stack([r*np.sin(w),np.repeat(P[:,1,None],n+1,1),r*np.cos(w)],-1); ix=np.arange(k*(n+1)).reshape(k,n+1); a,b=ix[:-1],ix[1:]; q=np.stack([a[:,:-1],b[:,:-1],b[:,1:],a[:,1:]],-1).reshape(-1,4); t=np.r_[q[:,[0,1,2]],q[:,[0,2,3]]]; return v.reshape(-1,3),t
L_=[]
for y0 in(0,): L_=rang([(1.0,.0),(.955,.0),(.935,.012),(.928,.03),(.934,.036),(.932,.075),(.922,.082),(.922,.094),(.94,.10),(1.0,.10)],320)
v,t=L_; dazu("rang",np.r_[v,v],np.r_[t,t[:,::-1]+len(v)],np.r_[np.stack([np.arctan2(v[:,0],v[:,2])/6.283*64,1-v[:,1]*10],-1)]*2 if 0 else np.concatenate([np.stack([np.arctan2(v[:,0],v[:,2])/6.283*64,1-np.clip(v[:,1]*10,0,1)],-1)]*2))
v,t=ver(*[ver(quader((.40,.10,.40),.05,(x,.55,-.05)),quader((.42,.52,.08),.07,(x,1.05,.38),rx(8)),quader((.05,.32,.36),.03,(x+.47,.62,-.02))) for x in np.arange(-7,8)]); kiste("reihe",v,t,1.)
def scheibe_(U,W): a=U*2*np.pi; return np.stack([W*np.sin(a),0*W,W*np.cos(a)],-1)
v,t,uv=gitter(scheibe_,72,20); v=v+[0,1,0]; t=putz(v,t); t=t if normalen(v,t)[:,1].sum()>0 else t[:,::-1]; v[np.hypot(v[:,0],v[:,2])>.99,1]-=.1; dazu("dielen",v,t,v[:,[0,2]]*14)
def kegel_(U,W): a=U*2*np.pi; r=.16+.84*W; return np.stack([r*np.sin(a),-W,r*np.cos(a)],-1)
v,t,uv=gitter(kegel_,40,8); dazu("lichtkegel",np.r_[v,v],np.r_[t,t[:,::-1]+len(v)],np.r_[uv,uv])
h=384; y,x=(np.mgrid[0:h,0:256]+.5)/[[[h]],[[256]]]; f=kachel(256,h,71,2,1); st=.5+.5*np.sin(x*2*np.pi*4); b=rampen(np.clip(.38+.14*st+.05*f+.10*(1-y),0,1),[(0,'2a0410'),(.45,'8a1222'),(.8,'d4303a'),(1,'ff7060')])
b=mische(b,C('e8b04a'),(np.abs(y-.940)<.005)|(np.abs(y-.952)<.0025)); fr=(y>.968); b=np.where(fr[...,None],rampen(.45+.4*np.abs(np.sin(x*np.pi*64)),[(0,'6a3a0c'),(.6,'e0a03a'),(1,'ffe6a0')]),b); tex("samt",np.clip(b+korn(h,256,72,4.),0,255))
y,x=(np.mgrid[0:256,0:64]+.5)/[[[256]],[[64]]]; st=.5+.5*np.sin(x*2*np.pi*4); b=rampen(np.clip((.15+.5*st)*np.interp(y,[0,.55,.80,1],[0.0,.10,.62,1]),0,1),[(0,'050207'),(.3,'1e0510'),(.65,'5c0c20'),(1,'94182c')]); tex("saalwand",b*.42)
y,x=(np.mgrid[0:128,0:128]+.5)/128; f=kachel(128,128,79,4,4); b=rampen(np.clip(.42+.08*f,0,1),[(0,'2a0410'),(.5,'7a1024'),(1,'d4303a')]); m=np.minimum(np.abs(x-.5)*2,1); g_=(np.abs(y-.5+.18*np.cos(x*2*np.pi)*(1))<.030)|(np.hypot((x-.5)/.10,(y-.36)/.10)<1)|(y<.16)|(y>.90)|(np.abs(np.hypot((x-.5)/.26,(y-.40)/.26)-1)<.07); tex("rang",mische(b,C('e8ac44'),g_*(.85+.15*f))*.62)
h=256; y,x=(np.mgrid[0:h,0:h]+.5)/h; br=(x*4).astype(int); q=x*4%1; f=kachel(h,h,75,30,2); f2=kachel(h,h,76,6,1); b=rampen(np.clip(.44+.10*f+.09*f2+np.array([.05,-.07,.02,-.03])[br],0,1),[(0,'1c0d10'),(.45,'5a3026'),(1,'b06c44')]); st=((y+np.array([.1,.6,.35,.85])[br])%1); b=mische(b,C('0c0508'),np.clip(1.5-np.minimum(np.minimum(q,1-q)/.028,np.minimum(st,1-st)/.008),0,1)); tex("dielen",b)
# ---------- Lampen, Spielkreuz, Schere, Buchteile ----------
v,t=ver(dreh([(.30,0),(.42,.02),(.42,.10),(.30,.14)],28),lage(dreh([(.001,-.10),(.30,-.06),(.52,.10),(.60,.32),(.56,.34),(.46,.14),(.26,.02),(.001,-.02)],36,tiefe=lambda w:1+.06*np.abs(np.cos(w*6))),rx(-38),(0,.34,.10)),lage(dreh([(.10,0),(.14,.04),(.14,.16),(.10,.20)],16),rx(-38),(0,.18,.02))); kiste("lampe",v,t,1.6)
v,t=ver(stab((-1,0,0),(1,0,0),.085,.055,.03),stab((0,0,-.8),(0,0,.9),.085,.055,.03),stab((-.55,.0,-.55),(.55,0,-.55),.06,.045,.02),dreh([(.10,-.09),(.15,-.05),(.15,.07),(.10,.11),(.05,.14),(.001,.15)],20),*[lage(kranz(.030,.060,.016,.005,16),rx(0),(x,-.10,z)) for x,z in((-.92,0),(.92,0),(0,-.74),(0,.84),(-.5,-.55),(.5,-.55))]); kiste("kreuz",v,t,1.4)
def klingenform(p):                                                                               # Scherenhälfte: Spitze +Y, Drehpunkt im Ursprung
    x,y,z=p[...,0],p[...,1],np.abs(p[...,2]); s=np.clip(y,0,1); b=.115*(1-s)**.62+.004; a=np.maximum(np.abs(x-.035-.05*s*(1-s))-b*.5,np.maximum(y-1.,-y-.10))*.8; a=np.maximum(a,z-.030*np.clip(1.15-s,0,1)-.004+.16*np.clip(x-.035,0,1)); return a
v,t=netz(klingenform,(-.16,-.14,-.06),(.20,1.03,.06),.0095,9000); dazu("klinge",v,t,np.stack([v[:,0]*2.2+.5,-v[:,1]*1.2],-1))
oval=[(-.30+.155*np.cos(a),-.62+.235*np.sin(a),0) for a in np.linspace(0,2*np.pi,41)]
v,t=ver(schlauch([(.03,-.04,0),(.0,-.12,0),(-.07,-.24,0),(-.155,-.38,0),(-.17,-.50,0)],[.055,.05,.042,.042,.046],12),schlauch(oval,.046,12),schlauch([(-.30+.10*np.cos(a),-.62+.18*np.sin(a),.0) for a in np.linspace(0,2*np.pi,33)],.014,6),*[lage(dreh([(.001,-.05),(.05,0),(.001,.05)],10),None,(-.30+.155*np.cos(a),-.62+.235*np.sin(a),0),1.2) for a in(1.57,3.14,4.71)],lage(dreh([(.05,-.05),(.085,-.03),(.085,.03),(.05,.05),(.02,.065),(.001,.07)],24),rx(90))); kiste("scherengriff",v,t,2.)
v,t=quader((.5,.5,.5),.012); dazu("deckelplatte",v,t,np.stack([v[:,0]+.5,.5+v[:,2]],-1))              # Bild von oben (Y), Unterkante bei +Z
E_=[]                                                                                               # Goldecken und Schließen: Einheit = halbe Breite
for sx in(-1,1):
    for sz in(-1,1): E_+=[quader((.085,.5,.045),.008,(sx*.418,0,sz*.458)),quader((.028,.5,.10),.008,(sx*.476,0,sz*.41)),lage(dreh([(.03,.48),(.035,.6),(.02,.68),(.001,.70)],12),None,(sx*.44,0,sz*.42))]
v,t=ver(*E_); kiste("ecken",v,t,1.4)
def block(p): return p
v,t=quader((.5,.5,.5),.01); dazu("seiten",v,t,np.stack([v[:,0]*.5+v[:,2]*.5,-v[:,1]],-1))
y,x=(np.mgrid[0:64,0:128]+.5)/[[[64]],[[128]]]; f=kachel(128,64,78,3,30); tex("schnitt",rampen(np.clip(.55+.22*np.sin(y*2*np.pi*11)+.10*f,0,1),[(0,'9a6a34'),(.4,'dcbc84'),(1,'fff2cc')]))
# ---------- Harlekin ----------
def antlitz(p):
    q=spiegel(p); x,y,z=q[...,0],q[...,1],q[...,2]
    a=ell(p,(0,.16,.05),(.80,.92,.80)); a=sm(a,ell(q,(0,-.50,-.12),(.44,.50,.56)),.24); a=sm(a,kegel(p,(0,-.86,-.52),(0,-1.12,-.74),.17,.06),.16)                              # spitzes Kinn
    a=sm(a,kegel(q,(.10,.38,-.76),(.62,.66,-.44),.10,.05),.10); a=sm(a,ell(q,(.46,-.12,-.54),(.25,.17,.22)),.14)                                                             # geschwungene Brauen, Wangen
    a=sm(a,kegel(p,(0,.34,-.78),(0,.04,-1.08),.065,.085),.08); a=sm(a,kegel(p,(0,.04,-1.08),(0,-.20,-1.24),.085,.028),.06); a=sm(a,kegel(q,(.03,.02,-.95),(.12,-.02,-.86),.06,.05),.05)          # Hakennase
    m_=kegel(q,(.12,.17,-.90),(.44,.33,-.66),.105,.055); a=-sm(-a,m_,.035)                                                                                                   # schräge Augen
    yc=-.62+.62*np.clip(x,0,1)**1.7; g=np.maximum(np.abs(y-yc)-(.115*np.clip(1-(x/.66)**2,0,1)**.6),np.maximum(x-.64,z+.38)); g=np.maximum(g,-(z+1.2)); a=-sm(-a,g*.8,.03)      # breites Grinsen
    return np.maximum(a,z-.10)
v,t=netz(antlitz,(-1.,-1.3,-1.45),(1.,1.25,.25),.036,18500); dazu("antlitz",v,t,np.stack([v[:,0]*.5+.5,.5-v[:,1]*.4],-1))
ZA=[]
for i in range(-6,7):                                                                               # Zähne folgen dem Grinsen
    x=i*.088; yc=-.62+.62*abs(x)**1.7; k=np.clip(1-(x/.66)**2,0,1)**.6; z=-.70+.42*abs(x)**1.6; w=np.degrees(np.arctan(.62*1.7*abs(x)**.7))*np.sign(x)
    for s in(-1,1): ZA.append(quader((.040,.072*k+.012,.05),.014,(x,yc+s*(.062*k+.006),z),rz(w)@ry(-np.sign(x)*32*abs(x)/.5)))
v,t=ver(*ZA); dazu("zaehne",v,t,plan_uv(v,1,1))
v,t=ver(dreh([(.10,-.70),(.50,-.62),(.74,-.30),(.84,.05),(.83,.40),(.70,.80),(.40,1.08),(.001,1.18)],36)); v=v+[0,0,.14]; kiste("haube",v,t,1.2)
def horn(pts,r0): 
    from scipy.interpolate import CubicSpline as CS
    P=np.array(pts,float); s=np.linspace(0,1,len(P)); q=np.linspace(0,1,26); return schlauch(CS(s,P)(q),np.interp(q,[0,.25,.7,1],[r0,r0*.92,r0*.45,r0*.10]),20)
HN=[[(-.34,.72,.10),(-.86,1.34,.10),(-1.52,1.34,.0),(-1.86,.62,-.10)],[(.34,.72,.10),(.86,1.34,.10),(1.52,1.34,.0),(1.86,.62,-.10)],[(0,.88,.16),(.10,1.62,.22),(-.12,2.10,.05),(.30,2.44,-.30)]]
glocke_=lambda p,s=1.: lage(ver(dreh([(.001,-.17),(.10,-.15),(.165,-.05),(.18,0),(.165,.05),(.10,.14),(.04,.17),(.04,.21),(.001,.22)],24),kranz(.165,.20,.022,.008,28),lage(quader((.022,.05,.19),.01),None,(0,-.12,0))),None,p,s)
v,t=horn(HN[0],.46); kiste("horn1",v,t,1.); v,t=horn(HN[1],.46); kiste("horn2",v,t,1.); v,t=horn(HN[2],.40); kiste("horn3",v,t,1.)
v,t=ver(*[glocke_((h_[-1][0],h_[-1][1]-.14*(i<2)+.10*(i==2),h_[-1][2]),1.15) for i,h_ in enumerate(HN)],lage(kranz(.76,.86,.09,.03,60),rx(100),(0,.80,.06)),*[lage(dreh([(.001,-.05),(.07,0),(.001,.09)],12),rx(-90),(np.sin(a)*.84,.80+.15*np.cos(a),-np.cos(a)*.84+.06),(1,1,1)) for a in np.linspace(-1.2,1.2,7)]); kiste("schellen",v,t,1.6)
def krause(U,W): a=U*2*np.pi; r=.50+.95*W; return np.stack([r*np.sin(a),(.16*np.sin(a*15)*W**.7),r*np.cos(a)*.92],-1)
v,t,uv=gitter(krause,300,9); doppelt("krause",v,t,uv*[15,1],.018)
def rumpf(p): q=spiegel(p); a=ell(p,(0,-.6,.10),(1.15,1.7,.80)); a=sm(a,ell(q,(1.05,.42,.10),(.52,.42,.46)),.35); return np.maximum(a,-p[...,1]-2.0)
v,t=netz(rumpf,(-1.8,-2.1,-1.),(1.8,1.3,1.1),.075,6000); dazu("rumpf",v,t,np.stack([np.arctan2(v[:,0],-v[:,2]*1.3)/6.283*6,-v[:,1]*.9],-1))
def rock(U,W): a=U*2*np.pi; r=np.interp(W,[0,.12,.5,1],[.98,1.10,1.75,2.7])*(1+.09*W**.6*np.sin(a*13)); return np.stack([r*np.sin(a),-4.8*W,r*np.cos(a)*np.interp(W,[0,.5,1],[.80,.42,.32])+.35*W],-1)
v,t,uv=gitter(rock,156,12); t=t if (normalen(v,t)*v*[1,0,1]).sum()>0 else t[:,::-1]; dazu("rock",v,t,uv*[6,4.2])
aer=lambda name,P: (lambda n: dazu(name,n[0],n[1],np.stack([np.arctan2(n[0][:,0],n[0][:,2])/6.283*4,-n[0][:,1]*4],-1)))(dreh(P,36,tiefe=lambda w:1+.05*np.cos(w*9)))   # Ärmel, hängen nach -Y, Länge 1
aer("aermel1",[(.001,.10),(.12,.08),(.20,0),(.235,-.15),(.24,-.40),(.20,-.62),(.13,-.80),(.10,-.92),(.12,-1.0),(.06,-1.05),(.001,-1.05)]); aer("aermel2",[(.001,.07),(.09,.05),(.13,-.02),(.15,-.2),(.14,-.5),(.115,-.8),(.095,-1.0),(.001,-1.01)])
def krause2(U,W): a=U*2*np.pi; r=.10+.20*W; return np.stack([r*np.sin(a),.045*np.sin(a*11)*W**.7-.05*W,r*np.cos(a)],-1)
v,t,uv=gitter(krause2,200,6); doppelt("manschette",v,t,uv*[11,1],.006)
# Handschuh: Handfläche (Handgelenk oben, Finger nach -Y, Handrücken zeigt nach -Z), Fingerglieder der Länge 1
def flaeche(p):
    x,y,z=p[...,0],p[...,1],p[...,2]; a=kasten(p,(0,-.48,0),(.36-.0,.40,.115),.11); a=sm(a,kegel(p,(0,.05,0),(0,-.25,0),.20,.24),.14); a=sm(a,ell(p,(.27,-.32,.08),(.17,.26,.15)),.12)
    for i in range(4): a=sm(a,ell(p,(-.285+.19*i,-.84+.03*abs(i-1.4),-.02),(.105,.10,.125)),.05)
    return a
v,t=netz(flaeche,(-.6,-1.1,-.35),(.6,.32,.35),.026,7000); dazu("handflaeche",v,t,plan_uv(v,1,1)); dazu("handflaeche_l",v*[-1,1,1],t[:,::-1],plan_uv(v,1,1))
v,t=ver(*[schlauch([(-.19+.19*i,-.66,-.125),(-.185+.185*i,-.45,-.150),(-.16+.16*i,-.26,-.165)],.018,6) for i in range(3)]); dazu("naht",v,t,plan_uv(v,1,1))
v,t=dreh([(.001,.15),(.09,.12),(.145,.04),(.15,-.06),(.128,-.35),(.128,-.65),(.145,-.92),(.145,-1.02),(.09,-1.12),(.001,-1.15)],20); dazu("glied",v,t,plan_uv(v,1,1))
v,t=dreh([(.001,.15),(.09,.12),(.145,.04),(.15,-.06),(.13,-.35),(.115,-.70),(.07,-1.05),(.022,-1.32),(.001,-1.38)],20); dazu("kuppe",v,t,plan_uv(v,1,1))
# ---------- Texturen des Harlekins ----------
n=384; Y,X=(np.mgrid[0:n,0:n]+.5)/n; xs=np.abs(X-.5); f=kachel(n,n,41,2,2); f2=kachel(n,n,42,60,60); el=rampen(np.clip(.66+.08*f+.02*f2,0,1),[(0,'b09a88'),(.5,'ead9c0'),(1,'fff6e4')]); sw=rampen(np.clip(.40+.10*f+.02*f2,0,1),[(0,'0c0a14'),(.6,'2c2438'),(1,'5c4c6c')]); li=(X<.5); b=np.where(li[...,None],el,sw)
yy=.5-Y; auge=lambda s,b_: np.clip(1.3-(np.abs(xs-.14)/.062+np.abs(Y-.40)/s)/1.0,0,1)*b_                                                                                                   # Rauten über den Augen
b=mische(b,np.where(li[...,None],C(ROT),C('f0bc58')),auge(.215,8.)); b=mische(b,np.where(li[...,None],el*.98,sw),auge(.155,8.)*0); xo=(xs-.03)*2; au=np.hypot((xs-.14)/.115,(Y-.40)/.058); b=mische(b,C('120a18'),np.clip((1-au)*3,0,1))
b=mische(b,np.where(li[...,None],C('e05a50'),C('9a2038')),np.clip(1.15-np.hypot((X-.5-np.sign(X-.5)*.265)/.075,(Y-.56)/.055),0,1)*.9)                                                                 # rote Wangen
x2=xs*2; yc=.5-.4*(-.62+.62*x2**1.7); hoe=.4*(.115*np.clip(1-(x2/.66)**2,0,1)**.6); lip=np.abs(Y-yc)-hoe; b=mische(b,C('a01428'),np.clip(1-(lip-.004)/.020,0,1)*(x2<.70)); b=mische(b,C('1a0408'),np.clip(1-(lip+.006)/.004,0,1)*(x2<.66))
b=mische(b,C(GOLD_),np.clip(1.4-xs/.0045,0,1)*(np.abs(Y-.40)>.0)); tr=np.hypot((X-.36)/.018,(Y-.60)/.034)+.0; b=mische(b,C(ROT),np.clip((1-tr)*6,0,1)); r_=np.random.default_rng(2)
tex("antlitz",np.clip(b+korn(n,n,43,3.),0,255))
n=256; Y,X=(np.mgrid[0:n,0:n]+.5)/n; u,w=X*2,Y*2; i=np.floor(u+w).astype(int); j=np.floor(u-w).astype(int); k=(i%2)*2+(j%2); f=kachel(n,n,44,3,3); f2=kachel(n,n,45,50,50); FA=np.stack([C(q) for q in('a81c30','f0dfbc','1b1726','1f6a70')]); b=FA[k]*(1+.10*f+.05*f2)[...,None]; q=np.minimum(np.abs((u+w+.5)%1-.5),np.abs((u-w+.5)%1-.5)); b=mische(b,C('f0bc58'),np.clip(1.5-q/.022,0,1)); tex("rauten",np.clip(b,0,255))
f=kachel(192,192,46,2,3); f2=kachel(192,192,47,50,50); s_=np.clip(.52+.13*f+.05*f2,0,1); tex("stoffrot",rampen(s_,[(0,'3c0612'),(.5,'a81c30'),(1,'f0605a')])); tex("sitz",rampen(s_,[(0,'12030a'),(.5,'48101e'),(1,'7c2434')])[::3,::3]); tex("stoffdunkel",rampen(s_,[(0,'06060e'),(.5,'221c34'),(1,'5a5078')])); tex("stoffgruen",rampen(s_,[(0,'06222a'),(.5,'1f6a70'),(1,'6cc4b8')])); tex("handschuh",rampen(np.clip(.70+.09*f+.03*f2,0,1),[(0,'9c90a4'),(.5,'e6deea'),(1,'ffffff')]))
y,x=(np.mgrid[0:128,0:64]+.5)/[[[128]],[[64]]]; b=rampen(np.clip(.60+.25*np.sin(x*2*np.pi),0,1),[(0,'b49c90'),(.5,'f0e2c8'),(1,'fffaf0')]); b=mische(b,C(ROT),np.clip((y-.90)*40,0,1)); b=mische(b,C(GOLD_),np.clip(1.5-np.abs(y-.86)/.012,0,1)); tex("spitze",b)
tex("zahn",rampen(np.clip(.6+.12*kachel(64,64,49,2,2),0,1),[(0,'c0a468'),(.5,'f2e2b4'),(1,'fffbe8')]))
f=kachel(256,256,31,2,2); f2=kachel(256,256,32,3,50); f3=kachel(256,256,33,30,30); tex("gold",rampen(np.clip(.55+.07*f+.012*f2+.02*f3,0,1),[(0,'6a3206'),(.35,'c47c1a'),(.62,'ffca54'),(1,'fff6d0')]))
f=kachel(256,256,34,2,2); f2=kachel(256,256,35,70,2); tex("stahl",rampen(np.clip(.52+.10*f+.05*f2,0,1),[(0,'2c3450'),(.4,'8a98b8'),(.7,'dfe8f4'),(1,'ffffff')]))
f=kachel(256,256,36,2,26); f2=kachel(256,256,37,4,4); tex("holz",rampen(np.clip(.48+.10*f+.10*np.sin(f2*3),0,1),[(0,'3a1c10'),(.45,'8a4e28'),(1,'e0a060')]))
f=kachel(128,128,38,30,30); tex("papier",rampen(np.clip(.7+.06*f,0,1),[(0,'c8c0b8'),(1,'ffffff')]))
# ---------- Bilder mit Durchsicht ----------
n=256; weiss=np.ones((n,n,3))*255; y,x=np.mgrid[0:n,0:n]/(n-1)*2-1; r=np.hypot(x,y); w=np.arctan2(y,x)
tex("schein",weiss,np.clip(1-r,0,1)**2.2); tex("lichtfleck",weiss,np.clip((1-r)*2.6,0,1)**1.3*(.75+.25*np.clip(r,0,1)))
f=np.clip(.03/(np.abs(x)+.02)*(1-np.abs(y))**3+.03/(np.abs(y)+.02)*(1-np.abs(x))**3,0,1)*np.clip(1.05-r,0,1); tex("funkel",weiss,np.clip(f+np.clip(1-r*3,0,1),0,1))
tex("ring",weiss,np.clip(np.exp(-((r-.86)/.035)**2)+.35*np.clip(r/.86,0,1)**7*(r<.86),0,1))
rg=np.random.default_rng(4); st=sum(np.clip(np.cos(w-a),0,1)**k*v for a,k,v in zip(rg.uniform(0,6.28,46),rg.uniform(900,5000,46),rg.uniform(.4,1,46))); tex("strahlen",weiss,np.clip(st*np.clip(1-r,0,1)**1.1+np.clip(1-r*4,0,1),0,1))
q=np.maximum(np.abs(x)/.62+np.abs(y),0); tex("pupille",weiss,np.clip(np.clip((.92-q)*9,0,1)*np.clip((np.hypot(x/.16,y/.52)-1)*5,0,1)+.0,0,1))                                    # Raute mit Schlitzpupille
yy,xx=(np.mgrid[0:64,0:256]+.5)/[[[32]],[[128]]]-1; tex("glanz",np.ones((64,256,3))*255,np.clip(1-np.abs(yy)/(np.clip(1-np.abs(xx),0,1)**1.5*.9+1e-3),0,1)**1.3)
def faden_(n=512):                                                                                  # Zauberkreis aus Fäden für den Boden
    k=3; im=Image.new("L",(n*k,n*k),0); d=ImageDraw.Draw(im); m=n*k/2; P=lambda r,a:(m+r*m*np.sin(a),m-r*m*np.cos(a))
    for r,b in((.95,9),(.90,3),(.62,5),(.30,4)): d.ellipse([m-r*m,m-r*m,m+r*m,m+r*m],outline=255,width=b*k//2)
    for i in range(24): d.line([P(.90,i/24*6.283),P(.90,(i+9)/24*6.283)],fill=210,width=3)
    for i in range(12): a=i/12*6.283; p=P(.76,a); d.regular_polygon((p[0],p[1],.07*m),4,rotation=45-np.degrees(a),outline=255,width=6)
    a=np.array(im.resize((n,n),Image.LANCZOS))/255; return np.ones((n,n,3))*255,np.clip(a+.45*G(a,4),0,1)
tex("fadenkreis",*faden_())
ex=np.load(Path(__file__).parent/"staub.npz")                                                       # Haufenwolken für den Staub beim Zuschlagen
for k_ in ex.files:
    if k_.startswith("ballen") and k_.endswith("_v"): M[k_[:-2]]=(ex[k_].astype(float),ex[k_[:-2]+"_t"],np.zeros((len(ex[k_]),2))); FL[k_[:-2]]=3
schreiben(ohne_ao=("linse","stern","kugel","lichtkegel","dielen","saal","rang","zettel","quader","deckelplatte","seiten","vorhang","schabracke","schloss","wald","welle1","welle2","schiff","mond","wolke","baum","goldstern","glied","kuppe"))
if len(sys.argv)>1:
    b=Image.new("RGB",(1900,1500),(90,110,130)); X_=Y_=mh=0
    for k,(rgb,al) in T.items():
        im=Image.fromarray(np.clip(rgb,0,255).astype('uint8')); 
        if X_+im.width>1900: X_=0; Y_+=mh+6; mh=0
        b.paste(im,(X_,Y_),None if al is None else Image.fromarray((np.clip(al,0,1)*255).astype('uint8'))); X_+=im.width+6; mh=max(mh,im.height)
    b.save(sys.argv[1])
