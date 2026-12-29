# Erzeugt den Soundtrack sound/tiefenzorn.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
WOGE,BRUCH,RIFF,FINST,LID,ARME,KRAKE,RUF,TIEFE,RACHEN,SPRUNG,RITT,FALL,EBBE,POST,FLASCHE=(echt(x) for x in(2.10,4.30,5.00,6.90,7.32,7.90,8.60,9.30,9.90,10.60,11.95,12.36,13.60,14.00,15.20,16.05))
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
B=60/132                                                   # wiegender Sechsachteltakt wie auf See
dm=lambda i,b=146.83: b*2**((MO[i%7]+12*(i//7))/12)                                             # natürliches Moll auf D
def wal(d,f=190.,auf=1.6):                                 # Walgesang: gleitender Ton mit Obertönen
    t=T(d); p=f*(1+(auf-1)*np.sin(np.pi*np.clip(t/d,0,1)**.7)**2)*(1+.012*np.sin(2*np.pi*4.2*t)); c=2*np.pi*np.cumsum(p)/R; return (np.sin(c)+.4*np.sin(2*c+.4)+.18*np.sin(3*c))*np.minimum(t/.18,1)*np.minimum((d-t)/(.35*d),1)*.8
def blubb(a,b,n,g):                                        # aufsteigende Blasen
    for q in rg.uniform(a,b,n): dazu(q,tropfton(rg.uniform(260,900),.3),g*rg.uniform(.4,1),rg.uniform(-.8,.8),.6)
def wogen(d,lo=70,hi=1400,takt=1.1): t=T(d); return rand(filt(rausch(d),[lo,hi],"band")*(1+.55*np.sin(2*np.pi*t/takt)),.15,.3)
def donner(d=2.2): t=T(d); return np.tanh((filt(rausch(d),130)*4*np.exp(-t*1.6)*(1+.8*np.sin(2*np.pi*5*t+3*np.sin(7*t)))+filt(rausch(d),[300,3500],"band")*np.exp(-t*9)*1.6)*1.4)*np.linspace(1,0,len(t))**.5
def schiffstakt(a,b,g=1.,voll=False):                      # 6/8 mit Pauken
    q=a; i=0
    while q<b-.05:
        k=i%6; dazu(q,taiko(52 if k==0 else 74,.7),g*(1.15 if k==0 else .8 if k==3 else .28),(-1)**i*.25,.45)
        if voll and k in(2,5): dazu(q,snare()*.5,g*.55,.2,.4)
        q+=B/2; i+=1
def bogen(a,ns,l,g=1.,hell=3000): # tiefe Streicher, gestoßen
    for i,n in enumerate(ns): dazu(a+i*l,rand(streich(l*.9,(dm(n,73.42),dm(n,146.83)),1.,hell),.006,.03),g,.25*(-1)**i,.4)
def seechor(a,d,ns,g=1.,hell=4.): dazu(a,stimmen(d,[dm(n) for n in ns],hell),g,0,1.1)
def blaeser(a,noten,g=1.):
    for z,n,l in noten: dazu(a+z*B,horn(dm(n,146.83),l*B,1.),g,.2,.8); dazu(a+z*B,blech(dm(n,293.66),l*B),g*.75,-.2,.8)
# Sturm über dem Tempel
dazu(0,wogen(WOGE+1.2),1.3,0,.4); dazu(0,rand(filt(rausch(GRIFF+1.),[1800,7000],"band"),.3,.6),.30,0,.3); dazu(.52,donner(),1.7,-.3,.8); dazu(.50,filt(rausch(.1),2500,"high")*np.exp(-T(.1)*50),1.2,-.3,.6)
dazu(.1,streich(GRIFF-.2,(73.42,110.),1.),.8,0,.8); dazu(.15,horn(73.42,1.0),.8,.2,1.); dazu(1.15,horn(110,.6),.8,.2,1.); dazu(1.25,rand(zisch(GRIFF-1.27,200,2600,.95)),1.1,.2,.4)
# Der Dreizack schlägt auf
knall(GRIFF,.85,2.); dazu(GRIFF,stahl(2.2,1500,1.),1.,0,1.4); dazu(GRIFF,gong(73.42,3.4),1.,0,1.2); treffer(GRIFF,(73.42,146.83,220,349.2),.8,1.4); [dazu(GRIFF+.04*i,glocke(dm(7+i,293.66),1.5),.25,(-1)**i*.7,1.5) for i in range(8)]
# Das Meer zieht sich zurück, die Welle steigt
d=BRUCH-WOGE; t=T(d); dazu(WOGE,rand(filt(rausch(d),[45,900],"band")*np.linspace(.4,2.2,len(t))**1.3,.2,.02),1.7,0,.4); dazu(WOGE,rand(steigen(d-.12,45,520,1.4)),1.1,0,.6); schiffstakt(WOGE+.1,BRUCH-.15,.95,True); bogen(WOGE+.1,[(0,0,2,0,3,2)[i%6]+(i//6) for i in range(int((d-.3)/(B/2)))],B/2,.85)
seechor(WOGE+.2,d*.5,(0,2,4),1.); seechor(WOGE+d*.5,d*.47,(1,3,5,7),1.5,6.); dazu(3.1,donner(1.6),1.3,.4,.8); dazu(BRUCH-.55,rand(filt(rausch(.5),[700,8000],"band")*np.linspace(0,1,int(.5*R))**2,.01,.01),1.3,0,.4)
# Sie bricht: alles unter Wasser
knall(BRUCH,1.35,2.8); dazu(BRUCH,platsch(2.2),2.6,0,.6); dazu(BRUCH,bumm(60,20,3.,1.,1.),1.8,0,.5); treffer(BRUCH,(73.42,110,146.83,174.6,293.66),1.1,1.8); blubb(BRUCH+.05,RIFF+.6,46,.75)
# Das Riff erblüht
d=FINST-RIFF; dazu(RIFF-.1,pad(d+.3,(146.83,220,293.66,349.2,440),2600),1.25,0,1.2); [dazu(RIFF+.05+B/2*i,celesta(dm(n,587.33),1.6),.60,.6*np.sin(i*1.7),1.6) for i,n in enumerate((0,2,4,7,6,4,2,4,7,9,11,9))if B/2*i<d-.1]
[dazu(RIFF+.05+B/2*i,zupf(dm(n,146.83),1.6,.5),.55,-.4*np.cos(i),1.) for i,n in enumerate((0,4,7,9,7,4,-2,2,5,7,5,2)) if B/2*i<d-.1]; dazu(RIFF+.25,wal(1.3,293.66,1.35),.5,-.5,1.8); blubb(RIFF,FINST,26,.45)
for z,n,l in((0,7,1.),(1,9,.5),(1.5,8,1.5),(3,6,1.)): z*B<d-.25 and dazu(RIFF+.1+z*B,floe(dm(n,293.66),l*B*1.1),.45,.25,1.4)
# Es wird dunkel, ein Auge öffnet sich
dazu(FINST-.15,rand(fallen(1.,520,36)),1.1,0,.6); dazu(FINST,bumm(52,20,2.4,.3,1.),1.8,0,.5); dazu(FINST,wal(1.5,82,.62),1.1,.4,1.6); [dazu(FINST+.10+z,bumm(70,36,.3,.2,2.),1.2,0,.2) for z in(0,.16,.44,.60,.88)]
treffer(LID,(69.3,73.42,103.8,146.83),.9,1.5); dazu(LID,rand(knirsch(.6,50,(90,900))),1.4,.2,.6); dazu(LID+.05,bruell(1.5,38),1.7,.2,1.)
# Fangarme
d=RUF-ARME; schiffstakt(ARME,RUF-.1,1.25,True); bogen(ARME,[(0,1,0,3,0,1)[i%6] for i in range(int((d-.1)/(B/2)))],B/2,1.1,2400)
for z,p in((0,-.6),(.35,.6),(.62,-.3),(.85,.4)): knall(ARME+z,.45,1.) ; dazu(ARME+z,platsch(.8),.9,p,.6)
dazu(KRAKE-.05,bruell(1.2,46),2.3,0,1.); seechor(ARME,d,(-7,0,1,5),1.5,5.); blubb(ARME,RUF,30,.5); dazu(KRAKE,wal(.7,60,1.8),1.,.3,1.)
# Der Ruf in die Tiefe
dazu(RUF-.12,rand(zisch(.3,300,5000,.6)),1.3,0,.5); dazu(RUF+.1,stahl(2.,1175,1.),1.1,.2,1.8); treffer(RUF+.1,(146.83,220,293.66,440),1.,1.2)
for i in range(3): dazu(RUF+.12+.14*i,pieps(1174.7-120*i,.10),.55-.12*i,.5*(-1)**i,2.); dazu(RUF+.12+.14*i,glocke(587.33,1.6),.6-.12*i,.4*(-1)**i,2.)
# Der Abgrund
d=RACHEN-TIEFE; knall(TIEFE,.95,1.8); dazu(TIEFE,rand(filt(rausch(d+.3),[40,700],"band"),.02,.2),2.2,0,.5); dazu(TIEFE+.02,rand(fallen(d*.9,700,45)),1.,0,.6); [dazu(TIEFE+.03+.07*i,knirsch(.4,80,(150,2800)),1.,(-1)**i*.5,.5) for i in range(9)]
dazu(TIEFE+.15,bruell(.8,78),1.,.5,1.2); q=TIEFE+.05; n=0                                                  # zwei Töne, immer schneller: etwas kommt
while q<ZU-.18: x=(q-TIEFE)/(ZU-TIEFE); l=.30*(1-x)+.095; y=streich(l*.9,(dm(0,73.42)*(1.0595 if n%2 else 1),dm(0,36.71)*(1.0595 if n%2 else 1)),1.,1500+2600*x); dazu(q,rand(y,.006,.03),1.2+1.1*x,0,.4); dazu(q,taiko(50,.4),.4+.8*x,0,.3); q+=l; n+=1
d=ZU-RACHEN; dazu(RACHEN-.05,rand(steigen(d-.08,50,1100,1.3)),1.2,0,.5); dazu(RACHEN,rand(filt(rausch(d),[60,1500],"band")*np.linspace(.6,2.4,int(d*R)),.05,.01),1.6,0,.4); seechor(RACHEN,d-.08,(0,1,4,7,8),1.5,7.); blubb(RACHEN,ZU,30,.6)
# Zuschnappen
knall(ZU,1.6,3.); dazu(ZU,bumm(70,18,3.2,1.,1.2),2.2,0,.6); [dazu(ZU+.012*i,stahl(.5,900+160*i,.8),.7,(-1)**i*.5,.6) for i in range(4)]; dazu(ZU,knirsch(.6,160,(300,4500)),2.,0,.4); treffer(ZU+.01,(73.42,110,146.83,220,293.66),1.2,1.6); dazu(ZU+.12,rand(steigen(SPRUNG-ZU-.13,70,1500)),1.1,0,.4)
# Der Sprung in den Sonnenuntergang
knall(SPRUNG,.95,2.4); dazu(SPRUNG,platsch(2.8),3.,0,.6); dazu(SPRUNG+.05,bruell(1.3,62),1.2,0,1.); dazu(SPRUNG,filt(rausch(2.),2600,"high")*np.exp(-T(2.)*1.4),.9,0,1.); d=FALL-SPRUNG
seechor(SPRUNG,d*.52,(0,4,7,9),1.7,7.); seechor(SPRUNG+d*.5,d*.5,(-2,2,5,8),1.7,7.); dazu(SPRUNG,streich(d,(146.83,220,293.66,349.2),1.,3600),1.3,0,.9); blaeser(SPRUNG+.05,((0,0,1.),(1,4,1.5),(2.5,5,.5),(3,4,1.),(4,7,2.2)),1.15); schiffstakt(SPRUNG,FALL-.05,1.15,True); [dazu(SPRUNG+.08*i,glocke(dm(7+i%8,587.33),1.),.2,(-1)**i*.7,1.5) for i in range(24)]
dazu(RITT,rand(filt(rausch(1.1),[500,4500],"band"),.3,.5),.8,0,.4)
# Zurück ins Meer, das Wasser läuft ab
knall(FALL,1.05,2.2); dazu(FALL,platsch(2.2),2.8,0,.7); blubb(FALL+.1,EBBE+.6,30,.7); d=POST-EBBE; dazu(EBBE,rand(filt(rausch(d+.4),[150,3800],"band")*np.linspace(1.5,.2,int((d+.4)*R)),.1,.4),1.5,0,.5); dazu(EBBE+.1,rand(fallen(.8,900,120)),.4,0,.8)
dazu(EBBE,pad(POST-EBBE+.6,(146.83,185,220,293.66,369.99),2600),1.25,0,1.1); [dazu(EBBE+.15+B/2*i,harfe(n,2.,293.66)if False else zupf(293.66*2**(n/12),2.,.7),.55,.5*np.sin(i),1.2) for i,n in enumerate((0,4,7,12,16,19,16,12)) if B/2*i<d]; dazu(EBBE+.3,wal(1.1,220,1.35),.55,.6,1.8)
# Flaschenpost
dazu(POST-.1,rand(filt(rausch(FLASCHE-POST+.1),[250,1600],"band")*(1+.8*np.sin(2*np.pi*np.cumsum(np.linspace(9,2,int((FLASCHE-POST+.1)*R)))/R)),.1,.2),.8,-.4,.4); [dazu(POST+q,glocke(f,.5),.4,-.4+.4*q,.8) for q,f in((.02,1760),(.16,1975),(.34,1568),(.58,1760))]
for z,n,l in((0,4,1.),(1,7,.5),(1.5,9,1.),(2.5,7,.5),(3,12,2.)): dazu(POST+.1+z*B,floe(293.66*2**(n/12),l*B*1.05),.75,-.2,1.3); dazu(POST+.1+z*B,streich(l*B,(146.83*2**(n/12),),1.),.5,.2,.9)
dazu(POST,pad(DAUER-POST-.4,(146.83,185,220,293.66),2200),1.0,0,1.); schiffstakt(POST+.1,DAUER-.55,.5)
dazu(FLASCHE,glocke(1174.7,1.8),.9,0,1.2); dazu(FLASCHE,klick(),1.5,0,.6); dazu(FLASCHE+.65,celesta(1479.98,1.),.5,.3,1.5); [dazu(FLASCHE+.9+.12*i,pieps(760+90*(i%3),.05),.22,.2,.5) for i in range(6)]
treffer(DAUER-.5,(73.42,146.83,185,220,293.66),1.15,.5); dazu(DAUER-.5,taiko(52,.5),1.5,0,.5); dazu(DAUER-.5,stahl(.5,1175,1.),.7,0,.8)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
nass=np.zeros(N)                                           # unter Wasser klingt alles dumpf
for a_,b_ in((BRUCH+.35,SPRUNG),(FALL+.12,EBBE+.35)): nass[int(a_*R):int(b_*R)]=1
nass=np.convolve(nass,np.ones(4001)/4001,"same")[:,None]; M=M*(1-nass)+(filt(M.T,1900).T*1.05+M*.30)*nass
M*=duck(GRIFF-.05,GRIFF-.004,.25)*duck(BRUCH-.07,BRUCH-.004,.15)*duck(LID-.12,LID-.004,.3)*duck(TIEFE-.05,TIEFE-.004,.3)*duck(ZU-.10,ZU-.004,.05)*duck(SPRUNG-.05,SPRUNG-.004,.3)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/tiefenzorn.mp3"],check=True); os.remove(w)
    print("Griff",round(GRIFF,2),"Bruch",round(BRUCH,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
