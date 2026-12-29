# Erzeugt den Soundtrack sound/totengericht.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
KAEFER,ANUBIS,BLICK,SCHALE,FEDER,URTEIL,SCHLAG,FALL,RUF,FLUG,AUGE,LADEN,STRAHL,SARG,STAUB,MORGEN,TIEF,KAEFERIN=(echt(x) for x in(2.05,3.10,4.50,5.10,5.95,7.05,7.24,7.58,7.80,8.35,9.98,10.40,11.35,13.45,15.45,16.05,16.85,17.93))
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
B=60/116                                                   # Maqsum: orientalischer Vierer mit Darbuka
HJ=(0,1,4,5,7,8,11)                                        # Hidschas: doppelt harmonische Tonleiter
def hj(n,b=146.83): return b*2**((HJ[n%7]+12*(n//7))/12)
def dum(g=1.): t=T(.42); return np.tanh((ton(74+90*np.exp(-t*40),.42)*np.exp(-t*8)*1.7+filt(rausch(.42),[200,1200],"band")*np.exp(-t*60))*1.6)*g*np.linspace(1,0,len(t))**.3
def tek(g=1.): t=T(.14); return (filt(rausch(.14),[1800,8500],"band")*np.exp(-t*70)*2.6+np.sin(2*np.pi*430*t)*np.exp(-t*55)*.9)*g
def rahmen(d=1.6): t=T(d); return np.tanh((ton(48+40*np.exp(-t*20),d)*np.exp(-t*3.2)*1.6+filt(rausch(d),[90,700],"band")*np.exp(-t*16))*1.4)*np.linspace(1,0,len(t))**.4
def zills(d=.7): t=T(d); return sum(np.sin(2*np.pi*f*t)*np.exp(-t*q) for f,q in((3120,7),(3171,6),(5230,10),(7411,14)))*.32
def oud(n,d=1.1,b=146.83): x=zupf(hj(n,b),d,.42); y=.8*zupf(hj(n,b)*1.004,d,.35); k=int(.012*R); x[k:]+=y[:len(x)-k]; return x
def ney(n,d,b=293.66):                                     # Rohrflöte: Hauch, Schleifer, Zittern
    t=T(d); f=hj(n,b)*(1-.06*np.exp(-t*14))*(1+.011*np.sin(2*np.pi*5.4*t)*np.minimum(t/.35,1)); p=2*np.pi*np.cumsum(f)/R
    h=np.minimum(t/.07,1)*np.minimum((d-t)/.12,1); return (np.sin(p)+.32*np.sin(2*p)+.12*np.sin(3*p)+filt(rausch(d),[900,5200],"band")*.42)*h
def maqsum(a,b,g=1.,voll=False):
    q=a; i=0
    while q<b-.04:
        k=i%8
        if k in(0,4): dazu(q,dum(),1.15*g,0,.25)
        if k in(1,3,6): dazu(q,tek(),.8*g,.3,.45)
        if voll and k in(2,5,7): dazu(q,tek(),.4*g,-.35,.45)
        if voll and k in(0,4): dazu(q,taiko(58,.7),.85*g,-.1,.5)
        if k==2: dazu(q,zills(),.35*g,.5,.9)
        q+=B/2; i+=1
def lauf(a,ns,s,g=1.,b=293.66): [dazu(a+i*s,oud(n,1.2,b),g,.45*np.sin(i*1.3),.9) for i,n in enumerate(ns)]
def tiefchor(a,d,ns,g=1.,hell=4.): dazu(a,stimmen(d,[hj(n,146.83) for n in ns],hell),g,0,1.1)
def summgesang(a,d,g=1.): dazu(a,rand(filt(saege(73.4,d,5,.008),[120,900],"band")*1.6+np.sin(2*np.pi*73.4*T(d))*.7,.15,.25),g,0,.8)
def schwarm(a,b,g): d=b-a; t=T(d); dazu(a,rand(filt(saege(182*(1+.25*np.sin(2*np.pi*.9*t)),d,7,.03),[250,3400],"band")*(1+.5*np.sin(2*np.pi*31*t)),.1,.25),g,0,.4); riffeln(a,b,70,.45*g,1.)
# Wüstennacht: Wind, Feuer, eine Rohrflöte
dazu(0,rand(filt(rausch(ANUBIS+.6),[180,900],"band")*(1+.6*np.sin(2*np.pi*.5*T(ANUBIS+.6))),.3,.5),.75,0,.6); summgesang(0,GRIFF-.02,.8); dazu(0,rahmen(),1.1,0,.6)
for a_,n,d in((.10,4,.55),(.62,5,.16),(.78,4,.16),(.94,3,.70)): dazu(a_,ney(n,d),.62,-.15,1.4)
for i in range(18): dazu(rg.uniform(0,GRIFF),knirsch(.06,120,(1500,7000)),.18,rg.uniform(-.7,.7),.3)
dazu(1.02,rahmen(.9),.8,0,.6); lauf(1.18,(0,2,4),.11,.55)
# Der Stab trifft den Stein: Siegel, alles steht still
knall(GRIFF,.62,1.8); dazu(GRIFF,stahl(1.8,1800,.8),.75,0,1.5); dazu(GRIFF,gong(110,3.),.8,0,1.2); [dazu(GRIFF+.05*i,glocke(hj(7+i,293.66),1.4),.26,(-1)**i*.6,1.4) for i in range(8)]
[dazu(GRIFF+.10+.05*i,rand(zisch(.35,300,3000,.3)),.6,(-1)**i*.7,.6) for i in range(6)]
# Skarabäen
schwarm(KAEFER,ANUBIS+.35,1.15); [dazu(KAEFER+.05+B/4*i,tek(),.45+.03*i,(-1)**i*.5,.5) for i in range(int((ANUBIS-KAEFER)/(B/4)))]; tiefchor(KAEFER+.1,ANUBIS-KAEFER+.2,(0,4,7),.8); lauf(KAEFER+.05,(0,1,2,3,4,5,6,7),.12,.55)
# Anubis steigt aus dem Sand
d=BLICK-ANUBIS; dazu(ANUBIS-.05,rand(filt(rausch(d+.6),[60,1600],"band")*np.linspace(1.3,.6,int((d+.6)*R)),.1,.5),2.0,0,.5); dazu(ANUBIS,bumm(70,24,2.2,.7,1.2),1.4,0,.5); knirsch_=[dazu(ANUBIS+.1+.17*i,knirsch(.4,60,(200,2600)),.8,(-1)**i*.5,.5) for i in range(7)]
[dazu(echt(z),x_,1.5,p,.5) for z,p,x_ in((3.72,.5,bumm(100,30,1.1,1.3,2.4)),(3.88,-.5,bumm(110,30,1.1,1.3,2.4)))]; trommeln(ANUBIS+.1,BLICK-.1,.26,.11,.85)
dazu(ANUBIS+.15,horn(73.4,d*.9,1.2),1.1,0,.9); dazu(ANUBIS+.5,horn(110,d*.7,1.),.8,.2,.9); tiefchor(ANUBIS+.1,d,(-7,0,4),1.35)
# Augen
treffer(BLICK,(73.4,146.8,220,293.7,311.1),1.,1.6); dazu(BLICK,glocke(1174.7,2.),.7,0,1.6); dazu(BLICK,rand(steigen(.4,400,3000)),.5,0,.6); dazu(BLICK+.1,bruell(1.1,52),1.0,0,1.)
# Die Waage
dazu(SCHALE-.02,gong(146.8,2.4),.65,0,1.); dazu(SCHALE,stahl(1.4,1500,.8),.6,-.4,1.2); maqsum(SCHALE+.05,URTEIL-.42,.72,True); summgesang(SCHALE,URTEIL-SCHALE,.8)
for i in range(16): dazu(SCHALE+.05+.055*i,klick(),.55,-.4+.05*i,.6)
lauf(SCHALE+.05,(4,5,4,2,1,2,4,7),B/4,.75); tiefchor(SCHALE,FEDER-SCHALE,(0,2,4),.9)
# Die Feder schwebt
d=URTEIL-FEDER; dazu(FEDER,pad(d,(293.7,370,440,587.3),2400),.8,0,1.2)
for i,n in enumerate((14,12,11,9,8,7,5,4,2,1)): dazu(FEDER+.06+d*.085*i,celesta(hj(n,293.66),1.4),.62,.6*np.sin(i),1.6)
dazu(FEDER+.1,ney(7,.55,293.66),.5,.2,1.5); dazu(FEDER+.7,ney(5,.6,293.66),.45,.2,1.5); [dazu(URTEIL-.62+z,bumm(80,42,.3,.2,2.),1.1,0,.2) for z in(0,.17,.40,.57)]
# Schuldig
dazu(URTEIL,rand(zisch(SCHLAG-URTEIL+.05,200,3000,.9)),1.8,-.3,.4); knall(SCHLAG,.75,1.6); dazu(SCHLAG,gong(98,2.4),1.,-.3,1.); treffer(SCHLAG,(73.4,103.8,146.8,207.7),1.1,1.2); dazu(SCHLAG+.03,bruell(RUF-SCHLAG+.2,60),1.6,0,.7)
dazu(echt(7.36),stahl(.9,2400,1.),.9,-.5,1.); riffeln(echt(7.36),FALL,60,1.); knall(FALL,.8,1.4); dazu(FALL,knirsch(.7,120,(300,5000)),1.2,-.3,.4)
# Zepter hoch, die Pyramide hebt ab
dazu(RUF-.1,rand(zisch(.3,500,7000,.5)),1.8,.2,.4); treffer(RUF+.05,(146.8,185,220,293.7),1.,1.2); dazu(RUF+.05,stahl(1.6,2200,.8),.7,.2,1.4); wirbel(RUF+.1,FLUG,.2,.75)
d=AUGE-FLUG; dazu(FLUG,bumm(56,22,3.,.8,1.),1.8,0,.5); dazu(FLUG,rand(filt(rausch(d+.3),[45,1100],"band")*np.linspace(1.4,.5,int((d+.3)*R)),.05,.4),2.4,0,.5); [dazu(FLUG+.02+.12*i,knirsch(.5,70,(150,2600)),1.1-.05*i,(-1)**i*.5,.5) for i in range(11)]
maqsum(FLUG+.05,AUGE-.15,1.25,True); tiefchor(FLUG,d,(0,4,7,9),1.55,6.)
for z,n,l in((0,4,1.),(1,5,.5),(1.5,4,.5),(2,2,.5),(2.5,1,.5)): z*B<d-.3 and (dazu(FLUG+.05+z*B,blech(hj(n,146.83),l*B*.95),1.05,.1,.8),dazu(FLUG+.05+z*B,horn(hj(n,73.4),l*B*.95,1.),.9,-.1,.8))
dazu(AUGE-.55,rand(zisch(.55,150,2600,.95)),1.8,0,.5)
# Das Auge des Horus
knall(AUGE,.6,1.6); dazu(AUGE,gong(73.4,3.4),1.2,0,1.2); tiefchor(AUGE,LADEN-AUGE+.3,(0,4,7,8,11),1.9,7.); dazu(AUGE,bruell(.9,150),.35,0,1.5); [dazu(AUGE+.045*i,glocke(hj(i,587.3),1.6),.3,(-1)**i*.7,1.6) for i in range(10)]
# Laden und Strahl
d=ZU-LADEN; dazu(LADEN,rand(steigen(STRAHL-LADEN,60,1500)),1.3,0,.4); wirbel(LADEN,STRAHL-.04,.12,.8); trommeln(LADEN,STRAHL-.05,.21,.08,.9); [dazu(LADEN+.08*i,glocke(hj(i,440.),.6),.22,(-1)**i*.7,1.) for i in range(11)]
knall(STRAHL,.9,1.6); d=ZU-STRAHL-.06; dazu(STRAHL,rand(summen(d,73.4),.02,.03),1.7,0,.4); dazu(STRAHL,rand(filt(rausch(d),[700,7000],"band"),.02,.05),1.1,0,.4); tiefchor(STRAHL,d,(0,4,7,11),1.5,7.); dazu(STRAHL,rand(steigen(d-.05,120,3000,1.2)),1.1,0,.3); trommeln(STRAHL+.05,ZU-.06,.13,.055,1.05)
# Einschlag
knall(ZU,1.5,3.2); dazu(ZU,bumm(64,19,3.4,1.,1.),2.2,0,.6); treffer(ZU+.01,(73.4,110,146.8,220,293.7,440),1.3,2.2); dazu(ZU,gong(55,4.),1.3,0,1.2); [dazu(ZU+.05+.09*i,knirsch(.6,90,(150,4200)),1.3-.09*i,(-1)**i*.6,.5) for i in range(12)]
d=SARG-ZU; dazu(ZU+.1,rand(filt(rausch(d),[200,3200],"band")*np.exp(-T(d)*1.1),.05,.3),1.9,0,.5); dazu(ZU+.35,bruell(1.4,56),.8,0,1.2)
dazu(echt(12.95),rand(filt(rausch(1.1),[70,1500],"band"),.3,.2),2.0,0,.5); [dazu(echt(12.98)+.1*i,knirsch(.4,70,(200,2600)),.9,(-1)**i*.5,.5) for i in range(8)]
# Särge: Gold klappt zu, Stille
[(dazu(echt(13.55+.05*i),dum(),1.2,(-1)**i*.4,.6),dazu(echt(13.62+.05*i),glocke(hj(4+i,440.),1.5),.35,(-1)**i*.6,1.4)) for i in range(6)]; summgesang(SARG,STAUB-SARG,.7); d=STAUB-SARG; tiefchor(SARG+.1,d-.2,(0,4,7),.75,3.)
for z,n,l in((.25,7,.5),(.75,8,.14),(.9,7,.14),(1.05,5,.6)): dazu(SARG+z,ney(n,l,293.66),.55,-.2,1.5)
dazu(STAUB-.5,rand(zisch(.4,300,2500,.5)),.5,0,.5)
# Ein Tippen, sie zerfallen zu Sand
dazu(STAUB,klick(),2.2,.1,1.4); dazu(STAUB,rahmen(),1.5,0,.8); dazu(STAUB,glocke(587.3,2.4),.7,0,1.6); d=1.5; dazu(STAUB+.06,rand(filt(rausch(d),[2200,9000],"band")*np.exp(-T(d)*1.7),.05,.3),1.5,0,.5); schwarm(STAUB+.12,STAUB+1.35,.7)
# Sonnenaufgang
d=TIEF+.7-MORGEN; dazu(MORGEN-.1,pad(d+.4,(146.8,220,293.7,370,440),2600),1.5,0,1.); tiefchor(MORGEN,d,(0,2,4,7),1.2,6.); maqsum(MORGEN+.05,DAUER-.75,.8,True)
for z,n,l in((0,7,1.),(1,8,.5),(1.5,9,.5),(2,11,1.)): dazu(MORGEN+.05+z*B,ney(n,l*B*1.05,293.66),.6,-.2,1.3); dazu(MORGEN+.05+z*B,horn(hj(n-7,146.83),l*B,1.),.65,.2,.9)
dazu(TIEF,rand(filt(rausch(1.),[60,1400],"band"),.15,.4),1.7,0,.5); dazu(TIEF+.2,bumm(66,24,1.6,.6,1.4),1.2,0,.5)
# Der goldene Käfer landet
dazu(KAEFERIN-.7,rand(filt(saege(210*(1+.12*np.sin(T(.7)*21)),.7,5,.02),[400,3400],"band"),.1,.04),.55,.5,.4); dazu(KAEFERIN,klick(),1.2,.3,.9); [dazu(KAEFERIN+.03+.05*i,glocke(hj(7+2*i,587.3),1.4),.36,.3,1.6) for i in range(4)]
treffer(DAUER-.5,(73.4,146.8,220,293.7,370),1.15,.5); dazu(DAUER-.5,dum(),1.5,0,.5); dazu(DAUER-.5,gong(146.8,.5),.6,0,.8)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=duck(GRIFF-.05,GRIFF-.004,.25)*duck(BLICK-.06,BLICK-.004,.3)*duck(SCHLAG-.05,SCHLAG-.004,.3)*duck(AUGE-.07,AUGE-.004,.25)*duck(STRAHL-.05,STRAHL-.004,.3)*duck(ZU-.10,ZU-.004,.06)*duck(STAUB-.10,STAUB-.004,.3)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/totengericht.mp3"],check=True); os.remove(w)
    print("Griff",round(GRIFF,2),"Auge",round(AUGE,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
