# Erzeugt den Soundtrack sound/pharaonenfluch.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
R=44100; GRIFF,ZU,DAUER=(echt(zahl(n)) for n in("ERSTARREN","EINSCHLAG","DAUER"))
N=int((DAUER+.3)*R); L=np.zeros((N,2)); H=np.zeros((N,2)); rg=np.random.default_rng(8)   # L: trocken, H: Hallanteil
T=lambda d: np.arange(int(d*R))/R
rausch=lambda d: rg.normal(size=int(d*R))
def filt(x,f,art="low",o=2): return sosfilt(butter(o,f,art,fs=R,output="sos"),x)
def dazu(t,x,g=1.,pan=0.,hall=.25):
    i=max(int(t*R),0); x=x[:max(N-i,0)]
    st=np.stack([x*np.cos((pan+1)*np.pi/4),x*np.sin((pan+1)*np.pi/4)],1)*g*1.41
    L[i:i+len(x)]+=st; H[i:i+len(x)]+=st*hall
def rand(x,a=.005,b=.02):
    a,b=min(int(a*R)+1,len(x)//2),min(int(b*R)+1,len(x)//2); x=x.copy(); x[:a]*=np.linspace(0,1,a); x[-b:]*=np.linspace(1,0,b); return x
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
MO=[0,2,3,5,7,8,10]; mn=lambda i,b=110.: b*2**((MO[i%7]+12*(i//7))/12)                          # natürliches Moll auf A
def horn(f,d,g=1.):                                        # tiefes Kriegshorn
    t=T(d); h=np.minimum(t/.12,1)*np.minimum((d-t)/(d*.35),1); x=saege(f*(1-.03*np.exp(-t*9)),d,5,.004)+.6*saege(f*1.5,d,3,.004)*.5
    return np.tanh(filt(x,500+1500*1,"low")*(1+.8*h)*1.8)*h*g
def stimmen(d,fs,hell=4.): t=T(d); h=np.minimum(t/.25,1)*np.minimum((d-t)/(.3*d),1); return chor(d,fs,hell)*h
def harfe(i,d=2.2,b=293.66): x=zupf(ln(i,b),d,.75); y=.35*zupf(ln(i,b)*2.002,d*.7,.9); x[:len(y)]+=y; return x
def celesta(f,d=1.6): t=T(d); return (np.sin(2*np.pi*f*t)+.4*np.sin(2*np.pi*f*4*t)*np.exp(-t*8)+.15*np.sin(2*np.pi*f*9.2*t)*np.exp(-t*25))*np.exp(-t*3.6)
def floe(f,d,hauch=.3):                                    # Waldflöte
    t=T(d); p=f*(1-.04*np.exp(-t*18))*(1+.010*np.sin(2*np.pi*5.4*t)*np.clip(t/.35-.4,0,1)); c=2*np.pi*np.cumsum(p)/R
    return rand(np.sin(c)*.6+.2*np.sin(2*c)+.07*np.sin(3*c)+filt(rausch(d),[f*.9,min(f*2.6,15000)],"band")*hauch*(1+2*np.exp(-t*22)),.05,min(.2,d/3))
def geige(f0,l,hell=3800):
    t=T(l); v=1+.007*np.sin(2*np.pi*5.6*t)*np.clip(t/.2-.3,0,1); return rand(filt(sum(2*((np.cumsum(f0*v*(1+k))/R)%1)-1 for k in(-.004,-.001,.002,.005))/4,hell),.05,.1)
def streich(d,fs,g=1.,hell=3000): t=T(d); h=np.minimum(t/.2,1)*np.minimum((d-t)/(.25*d),1); return sum(filt(saege(f,d,5,.006),hell) for f in fs)/len(fs)*2.*h*g
def vogelruf(f,n=4):                                       # Waldvogel
    x=np.zeros(int((.10*n+.2)*R))
    for i in range(n): t=T(.085); y=np.sin(2*np.pi*np.cumsum(f*(1+.35*np.sin(np.pi*t/.085)*(-1)**i+.06*i))/R)*np.sin(np.pi*t/.085)**1.5; a=int(i*.10*R); x[a:a+len(y)]+=y
    return x*.5
def wart(x,d): t=np.arange(len(x))/R; return x*np.exp(-t/d)
def kick(g=1.): t=T(.34); return np.tanh((ton(46+190*np.exp(-t*42),.34)*np.exp(-t*9)*1.8+filt(rausch(.34),4000)*np.exp(-t*240))*2)*g*np.linspace(1,0,len(t))**.4
def snare(g=1.): t=T(.30); x=ton(185+90*np.exp(-t*50),.30)*np.exp(-t*18)*.9+filt(rausch(.30),[900,9000],"band")*np.where(t<.17,1,np.exp(-(t-.17)*60))*1.1; return np.tanh(x*1.6)*g   # Schnarre mit abgeschnittenem Hall
def hat(d=.05): t=T(.12); return filt(rausch(.12),7500,"high")*np.exp(-t/d)*.8
def bass(f,d,offen=1.):                                    # knurrender Sägezahnbass, Filter klappt zu
    t=T(d); x=saege(f,d,4,.012)+.7*np.sign(np.sin(2*np.pi*f*.5*t)); y=sum(filt(x,c)*w for c,w in((260,1.),(900*offen,.9*np.exp(-t*9)),(2600*offen,.5*np.exp(-t*20)))); return rand(np.tanh(y*1.8),.003,.02)
def lead(f,d,hell=5200):                                   # breite Synthesizerstimme mit Gleiten
    t=T(d); p=f*(1-.06*np.exp(-t*30))*(1+.006*np.sin(2*np.pi*5.8*t)*np.clip(t/.2-.4,0,1)); x=sum(2*((np.cumsum(p*(1+k))/R+k*40)%1)-1 for k in(-.009,-.004,0,.004,.009))/5+.3*np.sin(np.pi*np.cumsum(p)/R); return rand(filt(x,hell)*1.3,.008,min(.12,d/3))
def pad(d,fs,hell=1800): t=T(d); h=np.minimum(t/.12,1)*np.minimum((d-t)/(.2*d),1); return sum(filt(saege(f,d,7,.010),hell) for f in fs)/len(fs)*2.4*h
def pieps(f,d=.07): t=T(d); return rand(np.sign(np.sin(2*np.pi*f*t))*.4+np.sin(4*np.pi*f*t)*.3,.001,.01)
def stoer(d,dicht=26):                                     # Bildstörung: gehackte Bruchstücke
    x=np.zeros(int(d*R)); 
    for q in rg.uniform(0,d*.9,int(dicht*d)):
        m=rg.uniform(.012,.05); f=rg.choice([90,180,440,1200,2600,5200]); y=(np.sign(np.sin(2*np.pi*f*T(m)))*.5+rausch(m)*.35)*rg.uniform(.3,1); i=int(q*R); y=y[:len(x)-i]; x[i:i+len(y)]+=y
    return np.tanh(x)
def einrasten(f): t=T(.22); return filt(rausch(.22),[2500,9000],"band")*np.exp(-t*140)*3+np.sin(2*np.pi*f*t)*np.exp(-t*26)*.5+np.sin(2*np.pi*f*2.76*t)*np.exp(-t*40)*.35+ton(90+80*np.exp(-t*60),.22)*np.exp(-t*30)*.7
def summen(d,f=110): t=T(d); return filt(np.sign(np.sin(2*np.pi*f*t+1.2*np.sin(2*np.pi*.7*t)))+saege(f*2.003,d,3,.004),[300,3800],"band")*(1+.4*np.sin(2*np.pi*23*t))*.5   # die Klinge summt
def steigen(d,a=200,b=3200,p=1.6): x=np.linspace(0,1,int(d*R)); return rand(filt(sum(2*((np.cumsum(a*(b/a)**(x**p)*(1+k))/R)%1)-1 for k in(-.006,0,.006))/3,6000)*x**1.4+filt(rausch(d),[1500,9000],"band")*x**2*.8,.02,.004)
def fallen(d,a=1800,b=60): x=np.linspace(0,1,int(d*R)); return rand(np.tanh(sum(2*((np.cumsum(a*(b/a)**(x**.6)*(1+k))/R)%1)-1 for k in(-.008,.008))),.004,.1)*(1-x)**.5
STRUDEL,KAEFER,ROLLEN,RAMPE,OBEN,SPRUNG,ZUENDEN,KERN,SCHLAG,FALL,SARG,DECKEL,NASE,PLUMPS,GUCK,SCHLUSS=(echt(x) for x in(2.35,3.35,4.15,5.38,6.96,7.35,8.25,8.67,9.30,10.05,12.25,13.00,14.10,15.02,15.09,15.95))
hm=lambda i,b=220.: b*2**((MOLL[i%7]+12*(i//7))/12)                                             # harmonisches Moll auf A
def blech(f,d,wah=1.,hell=3000):                           # Trompete mit Dämpfer
    t=T(d); p=f*(1-.05*np.exp(-t*35))*(1+.008*np.sin(2*np.pi*5.8*t)*np.clip(t/.18-.4,0,1)); x=sum(2*((np.cumsum(p*(1+k))/R)%1)-1 for k in(-.003,0,.003))/3; h=np.minimum(t/.02,1)
    return rand((filt(x,700)*.8+filt(x,[900,hell],"band")*(1.1+wah*np.sin(np.clip(t/d,0,1)*np.pi)))*1.5*h,.006,min(.07,d/3))
def satz(d,noten,b=220.,wah=1.): return sum(blech(hm(n,b),d,wah) for n in noten)/len(noten)**.6            # Bläsersatz
def orgel(f,d):                                            # Zirkusorgel
    t=T(d); v=1+.006*np.sin(2*np.pi*6.5*t); c=2*np.pi*np.cumsum(f*v)/R; return rand((np.sin(c)+.5*np.sin(2*c)+.35*np.sin(3*c)+.2*np.sin(4*c)+.12*np.sin(6*c))*.45*(1+.2*np.sin(2*np.pi*6.5*t))+filt(rausch(d),[2000,6000],"band")*.03,.012,.04)
def kontra(f,d): t=T(d); return np.tanh((np.sin(2*np.pi*np.cumsum(f*(1+.03*np.exp(-t*40)))/R)*1.2+.5*np.sin(4*np.pi*f*t)*np.exp(-t*7)+.25*np.sin(6*np.pi*f*t)*np.exp(-t*12)+filt(rausch(d),[600,2500],"band")*np.exp(-t*110)*1.2)*1.5)*np.exp(-t*3.2)*np.minimum((d-t)/.03,1)
def besen(d=.16): t=T(d); return filt(rausch(d),[2500,11000],"band")*np.exp(-t*26)*.8
def ride(d=.5): t=T(d); return (filt(rausch(d),6500,"high")*np.exp(-t*11)*.55+sum(np.sin(2*np.pi*f*t) for f in(5230,6710,8340))*.05*np.exp(-t*7))
def schnipp(): t=T(.16); return filt(rausch(.16),[1400,5200],"band")*np.exp(-t*85)*4.5+np.sin(2*np.pi*1500*t)*np.exp(-t*75)*1.1
def flapp(g=1.): d=rg.uniform(.035,.07); t=T(d); return filt(rausch(d),[900,6500],"band")*np.exp(-t*70)*2.2*g+np.sin(2*np.pi*rg.uniform(220,420)*t)*np.exp(-t*80)*.7*g    # eine Karte schlägt um
def riffeln(a,b,n,g,p=1.): 
    for i in range(n): dazu(a+(b-a)*(i/n)**p,flapp(),g*(.6+.4*rg.uniform()),rg.uniform(-.8,.8),.3)
def wirbel(a,b,g0,g1):                                     # Trommelwirbel
    q=a; i=0
    while q<b-.02: x=(q-a)/(b-a); dazu(q,snare()*.6,(g0+(g1-g0)*x**1.5)*rg.uniform(.75,1),(-1)**i*.12,.4); q+=.044; i+=1
def lachen(a,n,g,f=150.):                                  # „Ha-ha-ha“: Kehlton mit zwei Formanten
    for i in range(n):
        d=.15; t=T(d); p=f*(1.5-.055*i)*(1+.45*np.exp(-t*20)-.35*t/d); x=2*((np.cumsum(p)/R)%1)-1+.6*(2*((np.cumsum(p*.501)/R)%1)-1)+rausch(d)*.35*np.exp(-t*30)
        y=(filt(x,[650,1000],"band")*1.8+filt(x,[1100,1700],"band")*1.3+filt(x,[2500,3500],"band")*.6+filt(x,250)*.8)*np.minimum(t/.012,1)*np.exp(-t*9)*np.minimum((d-t)/.02,1); dazu(a+i*.158,np.tanh(y*2.6),g,.15*(-1)**i,.9)
def applaus(a,b,g):
    d=b-a; t=T(d); h=np.minimum(t/.35,1)*np.minimum((d-t)/.5,1)
    x=np.zeros(int(d*R))
    for q in rg.uniform(0,d-.05,int(330*d)): m=int(.018*R); k=rg.normal(size=m)*np.exp(-np.arange(m)/m*6)*rg.uniform(.2,1); i_=int(q*R); k=k[:len(x)-i_]; x[i_:i_+len(k)]+=k
    for c in(-.6,.6): dazu(a,(filt(x,[700,4200],"band")*1.3+filt(rausch(d),[500,2600],"band")*.22)*h,g,c,.6)
    for q in rg.uniform(a+.3,max(b-.7,a+.4),3): u=T(.5); dazu(q,np.sin(2*np.pi*np.cumsum(1700+900*np.sin(np.pi*u/.5)**.6)/R)*np.sin(np.pi*u/.5)*.4,.32*g,rg.uniform(-.8,.8),1.)       # Pfiffe
fd=lambda i,b=174.61: b*2**(((0,2,4,5,7,9,11)[i%7]+12*(i//7))/12)                              # F-Dur
ph=lambda i,b=73.42: b*2**(((0,1,4,5,7,8,10)[i%7]+12*(i//7))/12)                              # d-Phrygisch-Dominant
dd=lambda i,b=73.42: b*2**(((0,2,3,5,7,8,10)[i%7]+12*(i//7))/12)                              # d-Moll
gd=dd
def knister(a,d,g,p=0.,dicht=70):                          # Funkenprasseln
    for q in a+d*rg.uniform(0,1,int(dicht*d))**1.4: l=rg.uniform(.004,.016); dazu(q,filt(rausch(l+.01),[1800,11000],"band")*np.exp(-T(l+.01)/l*3)*4,g*rg.uniform(.2,1),np.clip(p+rg.uniform(-.5,.5),-1,1),.35)
def pfiff(d,f0=700,f1=2600): t=T(d); f=np.geomspace(f0,f1,len(t))*(1+.012*np.sin(2*np.pi*17*t)); return rand(np.sin(2*np.pi*np.cumsum(f)/R)*.5+filt(rausch(d),[1500,6000],"band")*.5,.05,.03)
def boeller(z,g=1.,p=0.,art=0,vor=.45):                    # Rakete: Pfeifen, Knall, Prasseln
    vor and dazu(z-vor,pfiff(vor,rg.uniform(500,900),rg.uniform(1800,3000)),.30*g,p,.8); dazu(z,bumm(rg.uniform(85,125),32,1.3,1.3,2.),1.5*g,p,1.2); dazu(z,filt(rausch(.5),[250,3200],"band")*np.exp(-T(.5)*11),1.6*g,p,1.4)
    if art!=1: knister(z+.18,.9,.55*g,p,80)
def schub(d,g0,g1): t=T(d); return np.tanh((filt(rausch(d),[35,500],"band")*3+filt(rausch(d),[500,3500],"band")*.7)*np.linspace(g0,g1,len(t))*(1+.25*np.sin(2*np.pi*23*t)))
def turmglocke(z,g=1.): dazu(z,sum(np.sin(2*np.pi*f*T(3.4))*np.exp(-T(3.4)*q)*k for f,q,k in((174.6,1.1,1.),(349.2,1.4,.8),(415.3,1.7,.6),(523.3,2.,.5),(698.5,2.4,.5),(1047,3.6,.3),(1400,5.,.2))),.62*g,0,1.5); dazu(z,filt(rausch(.05),3000,"high")*np.exp(-T(.05)*90),.6*g,0,.6)
def weise(a,B,noten,spiel,g,p=0.,h=1.):
    for z,n,l in noten: dazu(a+(z+1)*B,spiel(n,l*B),g,p,h)
def marsch(a,b,B,g=1.):
    q=a; i=0
    while q<b-.04: (dazu(q,taiko(56,.6),g*1.1,0,.4) if i%4==0 else dazu(q,snare()*.6,g*.7,.2,.4) if i%4==2 else dazu(q,snare()*.3,g*.45,-.2,.3)); q+=B/2; i+=1
def oud(f,d=.8):                                           # gezupfte Laute: doppelte Saite, warm, kurzes Anreißen
    x=zupf(f,d,.55); y=zupf(f*1.004,d,.5); n=min(len(x),len(y)); z=x[:n]+.8*y[:n]; t=np.arange(n)/R; return filt(z,4200)*np.exp(-t*2.2)+filt(rausch(n/R)[:n],[1500,5000],"band")[:n]*np.exp(-t*200)*.5 if len(rausch(n/R))>=n else z
def dum(g=1.): t=T(.5); return np.tanh((ton(78+70*np.exp(-t*40),.5)*np.exp(-t*8)*1.7+filt(rausch(.5),[200,900],"band")*np.exp(-t*70)*1.5)*1.6)*g     # Darbuka tief
def tek(g=1.): t=T(.16); return (filt(rausch(.16),[1800,8000],"band")*np.exp(-t*60)*2.6+np.sin(2*np.pi*620*t)*np.exp(-t*55)*.9)*g                    # Darbuka Rand
def riq(g=1.): t=T(.22); return filt(rausch(.22),7000,"high")*(np.exp(-t*24)+.5*np.exp(-np.abs(t-.045)*160))*g+sum(np.sin(2*np.pi*f*t) for f in(6120,7480,9010))*np.exp(-t*26)*.10*g   # Schellen
def trommel(a,b,B,g=1.,m="D-T-DDT-D-TTDTtt"):              # Maqsum-artiger Grundschlag in Sechzehnteln
    q=a; i=0
    while q<b-.02:
        c=m[i%len(m)]
        if c=="D": dazu(q,dum(),g*1.1,0,.3)
        elif c=="T": dazu(q,tek(),g*.75,.25,.4)
        elif c=="t": dazu(q,tek(.6),g*.6,-.3,.4)
        if i%2==0: dazu(q,riq(),g*(.42 if i%4==0 else .26),-.4,.5)
        q+=B; i+=1
def ney(f,d):                                              # Schilfflöte: viel Hauch, Anschleifen, Vibrato
    t=T(d); fr=f*(1-.055*np.exp(-t*22))*(1+.010*np.sin(2*np.pi*5.6*t)*np.clip((t-.16)/.2,0,1)); p=2*np.pi*np.cumsum(fr)/R; h=np.minimum(t/.05,1)*np.minimum((d-t)/(.2*d),1); return (np.sin(p)+.35*np.sin(2*p)+.12*np.sin(3*p)+filt(rausch(d),[f*.9,f*3.2],"band")*.55)*h*.7
def mizmar(f,d):                                           # laute Schalmei
    t=T(d); fr=f*(1-.04*np.exp(-t*30))*(1+.008*np.sin(2*np.pi*6.2*t)); p=(np.cumsum(fr)/R)%1; x=np.tanh(filt(2*p-1,[f*.9,min(f*9,9000)],"band")*3.2); return x*np.minimum(t/.012,1)*np.minimum((d-t)/(.12*d),1)*.55
def rufer(d,fs,g=1.):                                      # großer gemischter Chor auf „a“
    t=T(d); x=sum(filt(saege(f,d,7,.010),2600) for f in fs)/len(fs); y=filt(x,[600,900],"band")*2.3+filt(x,[1050,1400],"band")*1.5+filt(x,320)*.9; return y*np.minimum(t/.05,1)*np.minimum((d-t)/(.25*d),1)*2.*g
def maenner(d,fs,g=1.):                                    # tiefer Männerchor 
    t=T(d); x=sum(filt(saege(f,d,7,.010),1500) for f in fs)/len(fs); y=filt(x,[330,620],"band")*2.2+filt(x,[720,1150],"band")*1.6+filt(x,260)*.9; h=np.minimum(t/.05,1)*np.minimum((d-t)/(.25*d),1); return y*h*2.*g
def thema(a,B,noten,g=1.):
    weise(a,B,noten,lambda n,l: mizmar(ph(n,293.66),l*1.02),.62*g,-.25,.9); weise(a,B,noten,lambda n,l: blech(ph(n,293.66),l),.9*g,.25,.9); weise(a,B,noten,lambda n,l: horn(ph(n,146.83),l*1.04,1.),1.0*g,0,1.); weise(a,B,noten,lambda n,l: oud(ph(n,146.83),max(l,.3)),1.0*g,-.1,.5)
def lauf(a,b,n0,n,g=1.): [dazu(a+(b-a)*k/n,oud(ph(n0+k,146.83),.5),g*(.6+.4*k/n),-.5+k/n,.6) for k in range(n)]
def krabbeln(a,b,B,g=1.):                                  # Chitinbeine im Galopp
    q=a; i=0
    while q<b: dazu(q,filt(rausch(.05),[900,5200],"band")*np.exp(-T(.05)*110)*2.,g*rg.uniform(.5,1.),(-1)**i*.5,.25); q+=B*rg.uniform(.85,1.15); i+=1
def rollen(a,b,g0,g1): d=b-a; t=T(d); dazu(a,rand((filt(rausch(d),[30,190],"band")*3.4+filt(rausch(d),[300,2600],"band")*.6)*np.linspace(g0,g1,len(t))*(1+.35*np.sin(2*np.pi*(6*t+1.2*t*t))),.05,.06),1.5,0,.4)
def sirren(d,f=58,g=1.): t=T(d); m=.5+.5*np.sign(np.sin(2*np.pi*f*t)); return filt((filt(rausch(d),[200,2400],"band")*2+saege(f*2,d,3,.01)*.8)*(.35+.65*m),3200)*rand(np.ones(len(t)),.06,.1)*g   # Käferflügel
D=ph
# eigene Weise in d-Phrygisch-Dominant
LIED=((0,4,1.),(1,5,.5),(1.5,4,.5),(2,3,.5),(2.5,2,.5),(3,1,1.),(4,2,1.),(5,3,.5),(5.5,2,.5),(6,1,.5),(6.5,0,1.5))
RUF=((0,0,.5),(.5,2,.5),(1,4,1.),(2,5,.5),(2.5,4,.5),(3,7,1.))
# Flug über die Allee: Wind, Schilfflöte, ferne Trommel
dazu(0,rand(filt(rausch(1.7),[250,1400],"band")*(.6+.4*np.sin(2*np.pi*.9*T(1.7))),.05,.4),.55,.3,.9); dazu(0,pad(GRIFF-.10,(73.42,110.,146.83),900),.9,0,1.2)
weise(.04,.155,((0,4,1.5),(1.5,5,.5),(2,4,.5),(2.5,3,.5),(3,2,1.),(4,1,1.),(5,2,2.)),lambda n,l: ney(ph(n,587.33),l),1.0,.15,1.5); trommel(.04,1.14,.155,.55)
dazu(1.15,dum(),1.6,0,.4); dazu(1.16,riq(1.5),1.2,.2,.6); d=GRIFF-1.30; [dazu(1.30+d*k/5,rand(zisch(.13,300,2800,.5)),1.1+.12*k,(-1)**k*.5,.4) for k in range(5)]; dazu(1.32,rand(steigen(GRIFF-1.42,200,2200,1.4)),.7,0,.6); lauf(1.32,GRIFF-.10,0,7,.9)
# Der Stab trifft den Sand
knall(GRIFF,1.1,2.2); dazu(GRIFF,gong(146.83,3.),1.5,0,1.2); treffer(GRIFF,(73.42,110.,146.83,220.,293.66),1.1,1.3); dazu(GRIFF+.02,rufer(.9,(146.83,220.,293.66,369.99)),1.3,0,1.3)
[dazu(GRIFF+.10+.05*k,glocke(ph(k,1174.66),.9),.42,-.6+.15*k,1.3) for k in range(9)]; dazu(GRIFF+.1,rand(filt(rausch(STRUDEL-GRIFF),[900,6000],"band")*np.linspace(.2,1.,int((STRUDEL-GRIFF)*R)),.05,.05),.9,0,.5)
# Treibsand
d=KAEFER-STRUDEL; dazu(STRUDEL,rand(filt(rausch(d),[400,5200],"band")*(.6+.4*np.sin(2*np.pi*(2.2*T(d)+1.6*T(d)**2))),.05,.05),1.6,0,.5); dazu(STRUDEL,schub(d,.4,1.1),1.6,0,.5); dazu(STRUDEL,rand(fallen(d*.9,700,70)),.8,0,.6)
trommel(STRUDEL,KAEFER-.12,.125,1.,"DTtTDtTt"); weise(STRUDEL,.125,((0,7,1.),(1,6,.5),(1.5,5,.5),(2,4,1.),(3,3,.5),(3.5,2,.5),(4,1,1.),(5,0,1.5)),lambda n,l: ney(ph(n,293.66),l),1.1,-.2,1.1); [dazu(STRUDEL+.1+.16*k,rufer(.14,(ph(6-k,293.66),)),.5,(-1)**k*.6,.8) for k in range(5)]
# Der Skarabäus bricht hervor
knall(KAEFER,1.6,2.8); dazu(KAEFER,bumm(66,24,1.6,1.4,1.5),2.4,0,.6); dazu(KAEFER+.05,bruell(.9,62),1.6,0,.9); treffer(KAEFER+.02,(73.42,110.,146.83,220.,311.13,369.99),1.3,1.4); dazu(KAEFER+.08,sirren(ROLLEN-KAEFER-.12),1.5,.1,.5); dazu(KAEFER,rand(filt(rausch(1.1),[300,5000],"band")*np.exp(-T(1.1)*2.5)),2.,0,.7)
Q=(ROLLEN-KAEFER-.15)/4.; thema(KAEFER+.12,Q,RUF,.95); trommel(KAEFER+.12,ROLLEN-.05,Q/2,1.)
# Die wilde Jagd: das Hauptthema
knall(ROLLEN,1.2,1.8); rollen(ROLLEN,OBEN,.5,1.5); krabbeln(ROLLEN,OBEN,.045,.9); B=(RAMPE-ROLLEN)/8.; thema(ROLLEN,B,LIED,1.); trommel(ROLLEN,RAMPE-.02,B/2,1.15); [dazu(ROLLEN+B*k,kontra(ph((0,0,1,0)[k%4],73.42),B*.9),1.2,0,.2) for k in range(8)]
[dazu(ROLLEN+.12+.21*k,rufer(.10,(rg.uniform(380,620),)),.35,rg.uniform(-.7,.7),.5) for k in range(6)]
# Die Pyramide hinauf, alles eine Quarte höher und dichter
knall(RAMPE,.9,1.4); B=(OBEN-.06-RAMPE)/8.; thema(RAMPE,B,tuple((a,n+3,l) for a,n,l in LIED[:-1])+((6.5,7,1.5),),1.1); trommel(RAMPE,OBEN-.05,B/2,1.25,"DTTtDTDt"); [dazu(RAMPE+B*k,kontra(ph(k//2+(0 if k%2 else 0),73.42),B*.9),1.3,0,.2) for k in range(8)]; [dazu(z,bumm(110,52,.16,1.3,1.3),.9,rg.uniform(-.4,.4),.3) for z in np.arange(RAMPE,OBEN-.05,.088)]
dazu(RAMPE,rand(steigen(OBEN-RAMPE-.03,60,2400,1.4)),1.2,0,.6)
# Abschuss in den Himmel
knall(OBEN,1.4,2.2); dazu(OBEN,rand(zisch(ZUENDEN-OBEN-.1,160,5000,.3)),2.2,0,.7); dazu(OBEN+.1,sirren(SPRUNG-OBEN+.35,64),1.,-.2,.5); treffer(OBEN,(146.83,220.,293.66,369.99,440.),1.2,1.4); dazu(SPRUNG,rand(zisch(.5,250,3800,.4)),1.8,.2,.6); d=ZUENDEN-SPRUNG
dazu(OBEN+.15,streich(ZUENDEN-OBEN-.05,(293.66,369.99,440.,587.33),1.,3600),.9,0,1.2); weise(SPRUNG,d/4.,((0,4,1.),(1,5,.5),(1.5,6,.5),(2,7,2.)),lambda n,l: ney(ph(n,587.33),l),1.,.2,1.4); [dazu(SPRUNG+d*k/8,riq(.8),.5,(-1)**k*.5,.7) for k in range(8)]
# Finsternis: vier Strahlen, die Kugel wird zur Sonne
for k in range(4): dazu(ZUENDEN-.10+.05*k,einrasten(420+90*k),1.2,(-.7,.7,-.3,.3)[k],.7)
d=KERN-ZUENDEN; dazu(ZUENDEN-.12,summen(d+.35,73.42),1.8,0,.7); dazu(ZUENDEN-.12,summen(d+.35,110.),1.3,.2,.7); dazu(ZUENDEN,rand(steigen(d,80,3200,1.2)),1.3,0,.7); dazu(ZUENDEN-.25,rufer(d+.3,(73.42,110.,146.83,155.56)),1.7,0,1.4)
knall(KERN,1.4,2.8); dazu(KERN,schub(SCHLAG-KERN+.1,1.1,.6),1.9,0,.7); dazu(KERN,rufer(SCHLAG-KERN-.08,(146.83,220.,293.66,369.99,440.)),2.,0,1.4); dazu(KERN,gong(73.42,3.),1.8,0,1.4)
z=np.linspace(KERN+.12,SCHLAG-.30,6); [dazu(q,taiko(50+3*k,.5),1.+.16*k,0,.5) for k,q in enumerate(z)]; dazu(SCHLAG-.24,rand(zisch(.22,120,2600,.95)),2.6,0,.6)
# Der Schlag
knall(SCHLAG,2.,2.8); dazu(SCHLAG,bumm(150,40,.8,1.7,1.7),2.6,0,.5); dazu(SCHLAG,stahl(2.,1100,1.),1.8,.2,1.); dazu(SCHLAG,gong(220.,3.),2.,0,1.2); treffer(SCHLAG+.01,(73.42,146.83,220.,293.66,369.99,440.),1.3,1.2)
d=ZU-SCHLAG; dazu(SCHLAG+.12,rand(fallen(d-.18,2600,90)),1.6,0,.7); dazu(SCHLAG+.15,schub(d-.22,.5,2.3),2.4,0,.6); dazu(FALL,rand(zisch(ZU-FALL-.06,180,5600,.95)),2.4,0,.6); trommeln(SCHLAG+.3,ZU-.14,.11,.035,1.3); dazu(SCHLAG+.25,rufer(d-.35,(146.83,155.56,220.,293.66)),1.4,0,1.3)
# Einschlag: Sand wird Glas
knall(ZU,2.3,4.); dazu(ZU,bumm(72,15,3.4,1.4,1.5),3.2,0,.8); dazu(ZU,filt(rausch(2.),[80,2600],"band")*np.exp(-T(2.)*2.2),2.8,0,1.2); treffer(ZU,(36.71,73.42,146.83,220.,293.66,369.99),1.6,2.4); dazu(ZU,gong(55.,4.),2.6,0,1.4)
[dazu(ZU+.10+.028*k,glocke(ph(k%15,880.),1.5),.5,rg.uniform(-.8,.8),1.5) for k in range(18)]; dazu(ZU+.08,eis(1.3,90),1.6,0,1.); dazu(ZU+.25,rand(filt(rausch(1.6),[3000,12000],"band")*np.exp(-T(1.6)*2.4)),1.6,0,.9); [dazu(ZU+rg.uniform(.5,2.),glocke(rg.uniform(2200,5200),.8),.22,rg.uniform(-.8,.8),1.5) for _ in range(18)]
dazu(ZU+.7,sirren(.9,60),1.,-.4,.5); dazu(ZU+1.62,bumm(110,46,.4,1.4,1.4),1.6,-.4,.4)
q=SARG-1.05; weise(q,.13,((0,7,1.5),(1.5,6,.5),(2,5,1.),(3,4,1.),(4,3,.5),(4.5,2,.5),(5,1,2.)),lambda n,l: ney(ph(n,293.66),l),.9,.2,1.5)
# Särge und Mumien: schleichendes Pizzicato
for k in range(5): z=SARG+.05+.07*(k+1); dazu(z,rand(filt(rausch(.3),[80,700],"band")*3.,.02,.1),1.2,-.4+.25*k,.5); dazu(z+.2,bumm(120,60,.2,1.4,1.3),1.1,-.4+.25*k,.4)
[dazu(SARG+.42+.055*k,tick(k%2),.7,rg.uniform(-.6,.6),.5) for k in range(6)]
for k in range(5): z=DECKEL+.04*(k+1); dazu(z,knirsch(.2,30,(200,1800)),.6,-.4+.25*k,.5); dazu(z+.30,bumm(170,60,.35,1.6,1.5),1.5,-.4+.25*k,.5); dazu(z+.30,einrasten(300+40*k),.7,-.4+.25*k,.5)
z0=DECKEL+.42; B=(NASE-z0)/6.; [dazu(z0+B*k,oud(ph((0,4,1,4,2,5)[k],146.83),.5),1.3,(-1)**k*.3,.6) for k in range(6)]; [dazu(z0+B*k,dum(.8) if k%2==0 else tek(.9),1.,0,.4) for k in range(6)]; dazu(z0+.05,maenner(.5,(73.42,77.78),1.),1.5,-.3,1.); dazu(z0+.62*(NASE-z0),maenner(.34,(77.78,92.5),1.),1.4,.3,1.)
# Die Nase
dazu(NASE+.05,knirsch(.26,16,(300,2600)),1.4,.2,.7); d=PLUMPS-NASE-.32; t=T(d); dazu(NASE+.32,rand(np.sin(2*np.pi*np.cumsum(np.geomspace(1500,260,len(t))*(1+.01*np.sin(2*np.pi*9*t)))/R)*.7+filt(rausch(d),[600,2400],"band")*.15,.01,.03),1.1,.1,.8)
dazu(PLUMPS,bumm(120,36,.7,1.7,1.6),2.4,.1,.5); dazu(PLUMPS,rand(filt(rausch(.4),[200,2600],"band")*np.exp(-T(.4)*9)),1.6,.1,.5); dazu(PLUMPS+.13,bumm(150,60,.25,1.5,1.3),.9,.1,.4)
dazu(GUCK+.10,tick(1),1.,0,.8); dazu(GUCK+.36,oud(ph(1,293.66),.35),1.1,-.2,.7); dazu(GUCK+.54,oud(ph(0,293.66),.6),1.2,.2,.9); dazu(GUCK+.54,riq(1.),.7,.3,.8)
# Schlussbild: das Thema noch einmal groß
E=SCHLUSS; Q2=(DAUER-.50-E)/8.; dazu(E,sirren(.9,58),1.,0,.5); thema(E,Q2,((0,4,1.),(1,5,.5),(1.5,4,.5),(2,3,.5),(2.5,2,.5),(3,4,1.),(4,7,1.5),(5.5,8,.5),(6,7,2.)),1.15); trommel(E,DAUER-.52,Q2/2,1.2,"DTTtDTDt"); [dazu(E+Q2*k,kontra(ph((0,0,1,1,4,4,0,0)[k],73.42),Q2*.9),1.2,0,.2) for k in range(8)]; dazu(E,rufer(DAUER-.55-E,(146.83,220.,293.66,369.99)),1.1,0,1.2)
treffer(DAUER-.48,(73.42,146.83,220.,293.66,369.99,440.),1.35,.45); dazu(DAUER-.48,gong(146.83,.47),1.6,0,1.); dazu(DAUER-.48,dum(1.3),1.8,0,.5); dazu(DAUER-.48,riq(1.6),1.2,.2,.7); dazu(DAUER-.48,rufer(.46,(146.83,220.,293.66,369.99)),1.8,0,.9)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=np.interp(np.arange(N)/R,(0,GRIFF-.05,GRIFF,STRUDEL,KAEFER,ROLLEN,OBEN,SPRUNG+.2,ZUENDEN,KERN,SCHLAG,FALL,ZU,ZU+1.4,SARG,DECKEL,NASE,PLUMPS,SCHLUSS-.05,SCHLUSS,DAUER),(.6,.7,.95,.85,1.1,.9,1.1,.75,.9,1.1,1.3,.9,1.35,.9,.7,.8,.75,.95,.75,.9,.95))[:,None]
M*=duck(GRIFF-.06,GRIFF-.004,.2)*duck(KAEFER-.09,KAEFER-.004,.08)*duck(OBEN-.04,OBEN-.004,.2)*duck(KERN-.05,KERN-.004,.12)*duck(SCHLAG-.05,SCHLAG-.004,.10)*duck(ZU-.16,ZU-.004,.03)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/pharaonenfluch.mp3"],check=True); os.remove(w)
    print("Griff",round(GRIFF,2),"Kaefer",round(KAEFER,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
