# Erzeugt den Soundtrack sound/tuschedrache.mp3, passend zum Zeitplan in src/Einstellungen.luau.
import re, subprocess, wave, os
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
HIER=os.path.dirname(os.path.abspath(__file__))+"/.."
cfg=open(HIER+"/src/Einstellungen.luau").read()
zahl=lambda n: float(re.search(n+r" = ([\d.]+)",cfg).group(1))
LUPEN=[tuple(map(float,m)) for m in re.findall(r"\{ ([\d.]+), ([\d.]+), ([\d.]+) \}",cfg)]
def echt(t):                                              # Animationszeit -> echte Zeit
    plus=0
    for ab,d,k in LUPEN:
        if t>ab: plus+=min(d,(t-ab)/k)*(1-k)
    return t+plus
R=44100; TROPF,ZU,DAUER=(echt(zahl(n)) for n in("ERSTARREN","EINSCHLAG","DAUER"))
N=int((DAUER+.3)*R); L=np.zeros((N,2)); H=np.zeros((N,2)); rg=np.random.default_rng(5)   # L: trocken, H: Hallanteil
T=lambda d: np.arange(int(d*R))/R
rausch=lambda d: rg.normal(size=int(d*R))
def filt(x,f,art="low",o=2): return sosfilt(butter(o,f,art,fs=R,output="sos"),x)
def dazu(t,x,g=1.,pan=0.,hall=.25):
    i=max(int(t*R),0); x=x[:max(N-i,0)]
    st=np.stack([x*np.cos((pan+1)*np.pi/4),x*np.sin((pan+1)*np.pi/4)],1)*g*1.41
    L[i:i+len(x)]+=st; H[i:i+len(x)]+=st*hall
def rand(x,a=.005,b=.02):
    a,b=int(a*R)+1,int(b*R)+1; x=x.copy(); x[:a]*=np.linspace(0,1,a); x[-b:]*=np.linspace(1,0,b); return x
def ton(f,d):                                              # f: Zahl oder Verlauf
    return np.sin(2*np.pi*np.cumsum(np.broadcast_to(f,int(d*R)))/R)
def bumm(f0=120,f1=34,d=1.2,schlag=.6,verz=1.6):
    t=T(d); x=ton(f1+(f0-f1)*np.exp(-t*16),d)*np.exp(-t*3.6/d)
    n=filt(rausch(d),1800)*np.exp(-t*22)*schlag*2
    return np.tanh((x*1.2+n)*verz)*np.linspace(1,0,len(t))**.5
def zisch(d,lo,hi,mitte=.7):                               # Luftzug mit wanderndem Filter
    n=rausch(d); t=T(d)/d; h=np.where(t<mitte,(t/mitte)**2.2,((1-t)/(1-mitte))**1.3)
    b=[filt(n,[f,f*1.7],"band") for f in np.geomspace(lo,hi,5)]; p=h*4
    return sum(x*np.clip(1-np.abs(p-i),0,1) for i,x in enumerate(b))*h*3
def knirsch(d,dicht=60,f=(500,3500)):                      # Stein, der bricht
    x=np.zeros(int(d*R)); 
    for q in rg.uniform(0,d*.92,int(dicht*d)):
        m=int(rg.uniform(.004,.03)*R); i=int(q*R); k=rg.normal(size=m)*np.exp(-np.arange(m)/m*5)*rg.uniform(.2,1); m=min(m,len(x)-i); x[i:i+m]+=k[:m]
    return filt(x,f,"band")*2.5
def saege(f,d,stimmen=5,breit=.006):
    t=T(d); return sum(2*((t*f*(1+breit*(i-stimmen/2))+rg.uniform())%1)-1 for i in range(stimmen))/stimmen
def glocke(f,d=1.6): t=T(d); return sum(np.sin(2*np.pi*f*r*t)*np.exp(-t*(2.5+r))*g for r,g in((1,1),(2.01,.5),(2.76,.35),(5.4,.15)))

def gong(f,d=4.):                                          # großer Tempelgong mit schwebenden Teiltönen
    t=T(d); return sum(np.sin(2*np.pi*f*r*t+np.sin(2*np.pi*(3+r)*t)*.12)*np.exp(-t*(.55+.35*r))*(1-np.exp(-t*(60/r)))*g for r,g in((1,1),(1.52,.6),(2.03,.7),(2.74,.45),(3.6,.35),(4.9,.22),(6.3,.12)))/2
def taiko(f=62,d=.7): t=T(d); return np.tanh((ton(f+f*1.1*np.exp(-t*28),d)*np.exp(-t*6)*1.5+filt(rausch(d),[250,1400],"band")*np.exp(-t*45)*1.6)*1.5)*np.linspace(1,0,len(t))**.5
def zupf(f,d=1.6,hell=.5):                                 # gezupfte Saite (Karplus-Strong)
    p=int(R/f); b=filt(rg.normal(size=p),9000*hell+800); b/=np.abs(b).max(); y=[b]
    for _ in range(int(d*R/p)): b=.996*(.5*b+.5*np.roll(b,1)); y.append(b)
    x=np.concatenate(y)[:int(d*R)]; return rand(x,.001,.2)
def bruell(d,f=70):                                        # Drachenschrei: rauer Kehlton mit wandernden Formanten
    t=T(d); h=np.minimum(t/.12,1)*np.minimum((d-t)/(d*.45),1); p=f*(1+.9*np.exp(-t*3)*np.minimum(t/.1,1)-.25*t/d)*(1+.03*np.sin(2*np.pi*27*t)+.02*np.cumsum(rausch(d))/np.sqrt(R)/3)
    x=2*((np.cumsum(p)/R)%1)-1+.7*(2*((np.cumsum(p*1.49)/R)%1)-1); x=np.tanh((x+filt(rausch(d),2500)*.9)*2)*(1+.6*np.sin(2*np.pi*33*t))
    return np.tanh((filt(x,[250,700],"band")*1.6+filt(x,[900,1700],"band")*1.2+filt(x,[2400,3600],"band")*.7+filt(x,160)*1.2)*1.6)*h
def eis(d,dicht=70):                                       # klirrende Splitter
    x=np.zeros(int(d*R))
    for q in np.sort(rg.uniform(0,1,int(dicht*d)))**1.5*d*.85:
        g=glocke(rg.uniform(1800,7000),rg.uniform(.08,.5))*rg.uniform(.1,.6); i=int(q*R); g=g[:len(x)-i]; x[i:i+len(g)]+=g
    return x*.6*np.linspace(1,0,len(x))**1.4
MOLL=[0,2,3,5,7,8,11]; note=lambda i,b=220.: b*2**((MOLL[i%7]+12*(i//7))/12)                                   # harmonisches Moll auf A
def stahl(d=1.2,f=2100,g=1.):                              # Klinge, die nachklingt
    t=T(d); return sum(np.sin(2*np.pi*f*r*t+p)*np.exp(-t*(3+r*1.6)) for r,p in((1,0),(1.007,1),(1.83,2),(2.71,.5),(3.94,1.4),(5.2,.2)))/4*g+filt(rausch(d),[3500,11000],"band")*np.exp(-t*30)*1.2
def klick(): t=T(.25); return filt(rausch(.25),[1500,7000],"band")*np.exp(-t*160)*4+sum(np.sin(2*np.pi*f*t)*np.exp(-t*q) for f,q in((820,60),(1730,45),(3900,30)))*.8
def trommeln(a,b,s0,s1,g):
    q=a; n=0
    while q<b-.05:
        x=(q-a)/(b-a); dazu(q,taiko(56 if n%4==0 else 80,.7),g*(.5+.5*x)*(1 if n%4==0 else .6),(-1)**n*.35,.4); q+=s0+(s1-s0)*x; n+=1
def spieluhr(n,d=1.8): t=T(d); f=note(n)*2; return (np.sin(2*np.pi*f*t)+.35*np.sin(2*np.pi*f*3.01*t)*np.exp(-t*9)+.2*np.sin(2*np.pi*f*5.4*t)*np.exp(-t*20))*np.exp(-t*3.2)
def tick(hoch): t=T(.12); f=2300 if hoch else 1700; return (np.sin(2*np.pi*f*t)*np.exp(-t*90)+filt(rausch(.12),[2500,9000],"band")*np.exp(-t*260)*2.5+np.sin(2*np.pi*f*.31*t)*np.exp(-t*60)*.7)
def ratsche(d,n,g=1.): # Zahnräder greifen
    x=np.zeros(int(d*R)); 
    for i in range(n): k=tick(i%2)*rg.uniform(.6,1); a=int(d*R*(i/n)**1.15); k=k[:len(x)-a]; x[a:a+len(k)]+=k
    return x*g
def chor(d,fs,hell=5.): return sum(filt(saege(f,d,7,.009),[f*1.5,f*hell],"band") for f in fs)/len(fs)*2.4
def knall(t0,g,lang=2.6): 
    dazu(t0,bumm(240,24,lang,2.2,4),1.45*g,0,.55); t=T(lang); dazu(t0+.005,np.tanh(filt(rausch(lang),2600)*np.exp(-t*2.6)*3)*.75,.95*g,0,.45); dazu(t0,filt(rausch(lang),100)*np.exp(-t*1.2),2.3*g,0,.2); dazu(t0+.03,knirsch(min(lang,1.4),90,(200,3200)),.9*g,.1,.5)
SKALA=[0,2,3,7,8]; hn=lambda i,b=220.: b*2**((SKALA[i%5]+12*(i//5))/12)                       # japanische Leiter (Hirajoshi) auf A
def koto(i,d=2.,b=220.):                                   # Koto: Anriss, Saite, leichtes Nachziehen
    f=hn(i,b); x=zupf(f,d,.85)+.5*zupf(f*2.003,d,.9); x[:int(.02*R)]+=filt(rausch(.02),[2000,8000],"band")*.4; return x*.8
def floete(i,d,b=440.,a=.09):                              # Bambusflöte mit Hauch und spätem Vibrato
    t=T(d); f=hn(i,b)*(1-.05*np.exp(-t*14))*(1+.012*np.sin(2*np.pi*5.3*t)*np.clip(t/.5-.4,0,1)); x=np.sin(2*np.pi*np.cumsum(f)/R); x=x+.32*np.sin(4*np.pi*np.cumsum(f)/R+.5)+.12*np.sin(6*np.pi*np.cumsum(f)/R)
    return rand(x*.6+filt(rausch(d),[hn(i,b)*.9,hn(i,b)*2.4],"band")*.35*(1+2*np.exp(-t*18)),a,min(.25,d/3))
def pinsel(d,g=1.):                                        # nasse Borsten auf Papier
    t=T(d)/d; h=np.minimum(t/.12,1)*(1-t)**.7; korn=1+.5*filt(rausch(d),60)*6; return (filt(rausch(d),[500,2600],"band")*1.2+filt(rausch(d),[2600,8000],"band")*.8)*h*np.clip(korn,.2,2)*g
def tropfton(f=900,d=.5): t=T(d); return np.sin(2*np.pi*np.cumsum(f*(1+1.6*np.minimum(t/.07,1)**2))/R)*np.exp(-t*17)
def platsch(d,g=1.):                                       # Wassermassen
    t=T(d); x=filt(rausch(d),[180,5200],"band")*np.minimum(t/.03,1)*np.exp(-t*2.4)*1.6
    for q in rg.uniform(.05,d*.8,int(34*d)): p=tropfton(rg.uniform(400,1500),.25)*rg.uniform(.05,.35); i_=int(q*R); p=p[:len(x)-i_]; x[i_:i_+len(p)]+=p
    return x*g
def treffer(t0,fs,g,lang=1.3):                             # Orchesterschlag
    t=T(lang); x=sum(saege(f,lang,5,.007) for f in fs)/len(fs)*2.6; dazu(t0,rand(filt(x,4200)*np.exp(-t*2.6),.004,.2),g,0,.7); dazu(t0,taiko(50,1.),g*1.1,0,.5); dazu(t0,filt(rausch(.9),3000,"high")*np.exp(-T(.9)*5),.35*g,0,.8)
MALEN,STEMPEL,KREIS,GEBURT,BLIND,SPRUNG,PUNKT,BRUELL,STEIG,STURZ,FLUG,SIEGEL,ROLLE,ROLLZU=(echt(x) for x in(2.5,4.35,4.9,6.0,8.2,9.5,10.5,11.15,12.2,13.1,15.0,16.85,17.3,18.05))
# Stille, leeres Blatt: ein Atemzug Flöte, der Tropfen löst sich
dazu(.02,rand(filt(rausch(1.2),[300,900],"band"),.4,.4),.10,0,.5); dazu(.08,floete(4,1.0,220),.42,-.2,1.2); dazu(.12,koto(0,1.6,110),.5,.3,.9)
dazu(TROPF-.02,tropfton(620,.9),1.6,0,1.6); dazu(TROPF,bumm(150,40,1.4,.7,2),1.0,0,.9); dazu(TROPF,gong(82.4,4.),.55,0,1.)
for i in range(4): dazu(TROPF+.16*(i+1),tropfton(760+140*i,.4),.45*.8**i,(-1)**i*.6,1.4)
dazu(TROPF+.12,rand(filt(rausch(1.2),[150,900],"band"),.3,.5),.5,0,.5); trommeln(TROPF+.45,MALEN,.24,.07,.6)
# Die Welt wird gemalt: jeder Pinselzug ein Hieb, Koto läuft hinterher
def zug(q,d,g,p): dazu(q-.03,pinsel(d),1.5*g,p,.35); dazu(q-.05,rand(zisch(.32,300,4200,.35)),1.0*g,p,.3); dazu(q,taiko(58,1.),1.35*g,0,.45); dazu(q,bumm(130,42,.7,.5,2.2),.7*g,0,.3)
for q,d,g,p in((2.76,.42,1,-.5),(3.44,.40,1,.4),(3.88,.42,1.1,-.2)): zug(echt(q),d,g,p)
for i,n in enumerate((0,2,3,4,5,7,8,9,10,9,8,7,5,7,8,10,12)): dazu(MALEN+.28+i*.092,koto(n,1.5),.42*(1+.02*i),np.sin(i*1.3)*.6,.7)
for i in range(14): dazu(echt(3.42)+i*.05,filt(rausch(.12),[900+90*i,5000],"band")*np.exp(-T(.12)*34),.3,np.sin(i*2.4)*.8,.4)    # Bambus wächst
# Der rote Stempel der Sonne
treffer(STEMPEL,(55,110,164.8,220,261.6,329.6),1.15,1.5); dazu(STEMPEL,gong(110,4.5),.8,0,.9); dazu(STEMPEL,bumm(200,30,1.2,1.6,3),.9,0,.4); dazu(STEMPEL+.05,floete(8,.55,220,.02),.35,.3,1.)
# Kreis: ein langer Zug mit steigendem Ton, die Tusche läuft zusammen
d=.74; dazu(KREIS+.08,pinsel(d),2.2,0,.4); x=np.linspace(0,1,int(d*R)); dazu(KREIS+.08,np.sin(2*np.pi*np.cumsum(110*2**(x*1.5))/R)*np.sin(np.pi*x)**.6*.6,.5,0,.8); [dazu(KREIS+.1+i*.06,koto(i,1.4),.25,-.8+.14*i,.8) for i in range(12)]
d=GEBURT-echt(5.55)-.02; dazu(echt(5.55),rand(chor(d,(55,82.4,87.3),4)*np.linspace(.1,1,int(d*R)),.05,.01),1.1,0,.6); dazu(echt(5.55),rand(zisch(d,60,1500,.96)),2.2,0,.2); trommeln(echt(5.5),GEBURT,.12,.04,.7)
# Der Drache bricht hervor und rauscht vorbei
knall(GEBURT,.95,2.); dazu(GEBURT+.05,bruell(1.7,62),2.3,0,.9); dazu(GEBURT+.02,platsch(1.2),.7,0,.4); dazu(echt(6.62),rand(zisch(1.0,90,2800,.32)),3.4,-.4,.35); dazu(echt(6.66),rand(filt(rausch(1.1),110),.2,.5),3.0,0,.1)
def reiter(a,b,g):                                         # galoppierende Trommeln unter dem Flug
    q=a; n=0
    while q<b-.04: dazu(q,taiko((50,78,78,62,78,78)[n%6],.6),g*(1,.45,.55,.85,.45,.55)[n%6],(-1)**n*.3,.4); q+=.118; n+=1
reiter(echt(6.9),BLIND-.1,1.15); [dazu(echt(6.9)+i*.177,rand(filt(saege(hn((0,0,2,0,3,2,4)[i],55),.17,5,.008),900),.01,.05),.9,0,.3) for i in range(7)]
for i,n in enumerate((10,9,8,7,9,8,7,5)): dazu(echt(6.95)+i*.155,koto(n,1.),.42,np.sin(i)*.6,.6)
dazu(echt(7.35),rand(zisch(.8,120,1800,.5)),2.0,.6,.4)
# Auge in Auge: Atem, Herzschlag
dazu(BLIND,bumm(90,30,1.6,.5,2),1.1,0,.8); [dazu(q,rand(filt(rausch(d_),[140,700],"band")*np.sin(np.pi*T(d_)/d_)**1.5,.05,.1),1.7*g,.2,.6) for q,d_,g in((BLIND+.05,.6,1),(BLIND+.68,.5,.8))]
dazu(BLIND+.1,floete(5,1.0,220),.36,-.3,1.3); [dazu(BLIND+.15+i*.42,bumm(60,38,.3,.1,1.2),1.1,0,.2) for i in range(3)]; dazu(BLIND+.02,rand(chor(1.25,(55,58.3,110),3),.3,.2),.55,0,.8)
# Sprung, alles wird langsam, der Punkt
dazu(SPRUNG,rand(zisch(.7,300,4500,.3)),2.0,-.2,.5); dazu(SPRUNG,taiko(66,.9),1.2,0,.4); [dazu(SPRUNG+.05+i*.05,koto(3+i,1.),.30,-.5+.09*i,.7) for i in range(11)]
q=echt(10.3); d=PUNKT-q; dazu(q,rand(np.sin(2*np.pi*np.cumsum(np.linspace(440,220,int(d*R)))/R)*.4+filt(rausch(d),500)*.8,.1,.05),.5,0,.9); [dazu(q+i*d/3,bumm(56,36,.35,.1,1.2),1.5,0,.2) for i in range(3)]
dazu(PUNKT,tropfton(980,1.1),1.7,0,1.8); dazu(PUNKT,pinsel(.18),1.3,.1,.8); dazu(PUNKT,koto(10,2.2),.6,0,1.2)
W=echt(10.67); dazu(W,glocke(1318,2.6),.7,.2,1.2); dazu(W,glocke(1976,2.2),.5,-.2,1.2); dazu(W,bumm(180,32,1.3,1.2,3),1.1,0,.5); d=BRUELL-W; x=np.linspace(0,1,int(d*R)); dazu(W,rand(filt(sum(saege(f,len(x)/R) for f in(110,164.8,220,329.6))[:len(x)]/2,4200)*x**1.6,.02,.01),.9,0,.5)
for i in range(16): dazu(W+.03+i*d/17,glocke(hn(5+i,440),.8),.13,-.8+.1*i,1.)                                               # die Farbe läuft über die Schuppen
# Brüllen
knall(BRUELL,1.05,2.4); dazu(BRUELL+.02,bruell(1.5,78),3.3,0,.9); dazu(BRUELL+.05,bruell(1.3,117),1.2,.3,.9); treffer(BRUELL,(55,82.4,110,164.8,220),.9,1.6)
# Aufstieg: Wirbel, immer schneller
d=STURZ-STEIG; reiter(STEIG,STURZ,1.2); dazu(STEIG,rand(zisch(d,120,3600,.85)),3.0,0,.3); [dazu(STEIG+i*d/14,koto(i,1.),.42,np.sin(i*1.8)*.8,.6) for i in range(14)]
x=np.linspace(0,1,int(d*R)); dazu(STEIG,rand(filt(sum(saege(f,len(x)/R) for f in(110,130.8,164.8,220))[:len(x)]/2,3200)*(.2+.8*x),.05,.04),.8,0,.5)
# Sturz
dazu(STURZ+.02,bruell(.8,100),1.7,0,.9); d=ZU-STURZ-.1; x=np.linspace(0,1,int(d*R)); dazu(STURZ+.08,rand(np.sin(2*np.pi*np.cumsum(1500*2**(-x*2.6))/R)*x*.6+filt(rausch(len(x)/R)[:len(x)],[300,2400],"band")*x**2*2.4,.05,.004),1.2,0,.3); trommeln(STURZ+.1,ZU-.05,.10,.035,.8)
# Einschlag: Farbe spritzt
knall(ZU,1.3,3.4); dazu(ZU,platsch(2.6),2.3,0,.6); dazu(ZU+.12,platsch(2.0),1.2,.5,.6); dazu(ZU+.18,platsch(2.0),1.2,-.5,.6); treffer(ZU+.01,(55,82.4,110,164.8,220,277.2),1.15,2.6); dazu(ZU+.03,gong(55,5.),1.0,0,.8)
# Die bunte Welt: aus der dunklen Leiter wird eine helle
DUR=[0,2,4,7,9]; dn=lambda i,b=440.: b*2**((DUR[i%5]+12*(i//5))/12); A=echt(14.62); d=ROLLE-A-.05
t=T(d); h=np.minimum(t/.5,1)*np.minimum((d-t)/.3,1); dazu(A,sum(filt(saege(f,d,7,.006),2600) for f in(110,164.8,220,277.2,329.6))/3*h,1.0,0,.8); dazu(A,chor(d,(220,277.2,329.6),4)*h,.45,0,.9)
M_=((0,.5,7),(.5,.25,8),(.75,.6,9),(1.4,.25,8),(1.65,.75,5))
for q,l,n in M_:
    if A+q+l<ROLLE-.05: f0=dn(n,220.); t=T(l+.12); v=1+.010*np.sin(2*np.pi*5.4*t)*np.clip(t/.3-.3,0,1); p=np.cumsum(f0*v)/R; dazu(A+q,rand(np.sin(2*np.pi*p)+.35*np.sin(4*np.pi*p)+.12*np.sin(6*np.pi*p)+filt(rausch(l+.12),[f0,f0*2.5],"band")*.4,.05,.12),.60,-.15,1.1)
i=0; q=A+.1
while q<ROLLE-.2: x=zupf(dn((0,2,4,5,7,5,4,2)[i%8],220),1.4,.85); dazu(q,x,.42,np.sin(i*1.1)*.7,.8); q+=.125; i+=1
q=A
while q<ROLLE-.25: dazu(q,taiko(52,.9),1.0,0,.5); dazu(q+.25,taiko(78,.5),.5,.2,.4); dazu(q+.375,taiko(78,.5),.45,-.2,.4); q+=.5
dazu(echt(15.35),bruell(1.0,92),.8,.4,1.4); dazu(echt(15.1),rand(zisch(1.3,200,2200,.5)),1.3,0,.4)
# Stempel, Schriftrolle
dazu(SIEGEL-.10,rand(zisch(.12,300,2500,.9)),1.2,.3,.2); dazu(SIEGEL,bumm(170,36,1.,2.2,4),1.5,.1,.4); dazu(SIEGEL,taiko(48,1.),1.4,0,.5); dazu(SIEGEL,klick(),1.4,.2,.5)
dazu(ROLLE,gong(110,3.),.5,0,1.); dazu(ROLLE,rand(filt(rausch(.35),[600,5000],"band"),.01,.3),.6,0,.4); d=ROLLZU-echt(17.72); dazu(echt(17.72),rand(filt(rausch(d+.1),[700,5200],"band")*(1+.8*np.sin(2*np.pi*22*T(d+.1))),.05,.05),.8,0,.3); dazu(ROLLZU,taiko(110,.4),1.0,0,.3); dazu(ROLLZU,filt(rausch(.06),[800,4000],"band"),1.2,0,.3)
dazu(ROLLZU+.1,rand(zisch(.55,400,3000,.6)),1.1,.2,.4); F_=echt(18.6); dazu(F_,taiko(95,.4),.9,.2,.3); dazu(F_,koto(0,1.6,220),.7,.2,1.); dazu(F_+.12,koto(2,1.4,220),.5,-.2,1.)
E_=echt(19.05); dazu(E_-.02,tropfton(620,.7),1.6,0,1.5); dazu(E_+.05,bumm(110,32,.7,.8,2.4),1.4,0,.5)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=duck(0,TROPF-.03,.55)*duck(BLIND+.05,SPRUNG-.02,.6)*duck(echt(10.3),PUNKT-.004,.40)*duck(PUNKT+.02,echt(10.66),.6)*duck(ZU-.05,ZU-.004,.12)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/tuschedrache.mp3"],check=True); os.remove(w)
    print("Tropf",round(TROPF,2),"Punkt",round(PUNKT,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
