# Erzeugt den Soundtrack sound/frostfuchs.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
UNTER,FUCHS,LANDET,LAUF,AUF,RAMPE,ABFLUG,WIRBEL,STEHT,SCHLAG,FALL,RUTSCH,PING,SCHNUPPER,LUFT,NIESEN,SCHLUSS=(echt(x) for x in(2.30,3.35,4.05,4.60,5.08,5.70,6.40,7.55,8.35,9.30,10.02,12.00,13.15,14.20,14.62,15.02,15.95))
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
ly=lambda i,b=82.41: b*2**(((0,2,4,6,7,9,11)[i%7]+12*(i//7))/12)                              # e-Lydisch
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
def kantele(f,d=1.4): x=zupf(f,d,.95); y=zupf(f*2.003,d,.9); n=min(len(x),len(y)); return x[:n]+.45*y[:n]                     # helle Metallsaiten
def glas(f,d):                                             # Glasharmonika: weicher Einsatz, schwebende Obertöne
    t=T(d); h=np.minimum(t/.09,1)*np.minimum((d-t)/(.35*d),1); return (np.sin(2*np.pi*f*t+.6*np.sin(2*np.pi*5.1*t)*.06)+.35*np.sin(2*np.pi*f*2.004*t)+.18*np.sin(2*np.pi*f*3.01*t)+filt(rausch(d),[f*1.8,min(f*5,16000)],"band")*.10)*h*.7
def frauen(d,fs,g=1.,an=.10):                              # heller Frauenchor
    t=T(d); x=sum(filt(saege(f,d,7,.008),4200) for f in fs)/len(fs); y=filt(x,[750,1150],"band")*2.2+filt(x,[2300,3300],"band")*1.4+filt(x,520)*.8; return y*np.minimum(t/an,1)*np.minimum((d-t)/(.3*d),1)*2.*g
def ruf(f,d,z=1.):                                         # Kulning: hoher Lockruf, der am Ende überschlägt
    t=T(d); u=t/d; p=f*(1-.10*np.exp(-t*16)+.5*z*np.clip((u-.72)/.05,0,1)*np.clip((1-u)/.1,0,1))*(1+.007*np.sin(2*np.pi*6.1*t)*np.clip(t/.25-.4,0,1)); c=2*np.pi*np.cumsum(p)/R; return (np.sin(c)+.42*np.sin(2*c)+.2*np.sin(3*c)+.08*np.sin(4*c))*np.minimum(t/.03,1)*np.minimum((d-t)/(.2*d),1)*.6
def rahmen(f=72,g=1.): t=T(.6); return np.tanh((ton(f+45*np.exp(-t*34),.6)*np.exp(-t*7)*1.6+filt(rausch(.6),[160,900],"band")*np.exp(-t*42)*1.6)*1.5)*g      # Rahmentrommel
def schellen(g=1.): t=T(.26); return sum(np.sin(2*np.pi*f*t+p)*np.exp(-t*q) for f,p,q in((3120,0,16),(4260,1,18),(5470,2,22),(6890,.4,26)))*.22*g*(1+.5*np.sin(2*np.pi*34*t))+filt(rausch(.26),6500,"high")*np.exp(-t*30)*.35*g      # Schlittenglocken
def lied(a,B,noten,spiel,g,p=0.,h=1.): [dazu(a+z*B,spiel(n,l*B),g,p,h) for z,n,l in noten]
def galopp(a,b,B,g=1.):                                    # Sechsachtel: lang-kurz-kurz
    q=a; i=0
    while q<b-.03:
        k=i%6
        if k==0: dazu(q,rahmen(66),g*1.2,0,.4)
        elif k==3: dazu(q,rahmen(88),g*.95,.15,.4)
        else: dazu(q,rahmen(130,.7),g*(.6 if k in(2,5) else .38),-.25,.35)
        dazu(q,schellen(),g*(.75 if k%3==0 else .4),.35,.5); q+=B; i+=1
def thema(a,B,noten,g=1.,o=0):
    lied(a,B,noten,lambda n,l: ruf(ly(n+o,659.26),l*1.02,0),.55*g,.1,1.2); lied(a,B,noten,lambda n,l: geige(ly(n+o,329.63),l*1.05,5200),1.15*g,-.3,1.); lied(a,B,noten,lambda n,l: horn(ly(n+o,164.81),l*1.05,1.),1.1*g,.2,1.); lied(a,B,noten,lambda n,l: kantele(ly(n+o,659.26),max(l,.4)),.9*g,.3,.7)
def pfoten(a,b,B,g=1.):                                    # Pfoten und Krallen auf Eis
    q=a; i=0
    while q<b: dazu(q,bumm(120,52,.14,1.6,1.4),g*rg.uniform(.6,1.),(-1)**i*.3,.35); dazu(q+.01,filt(rausch(.05),[2600,8000],"band")*np.exp(-T(.05)*120)*2.,g*.6,(-1)**i*.4,.4); q+=B*(.6 if i%2 else 1.4); i+=1
def klirr(z,n,g,b=1318.5,s=.03): [dazu(z+s*k,glocke(ly(k%14,b),1.2),g,-.7+1.4*((k*5)%n)/n,1.4) for k in range(n)]
def heulen(d,f=290): t=T(d); u=t/d; p=f*(1+.75*np.clip(u/.25,0,1)**1.5-.30*np.clip((u-.6)/.4,0,1))*(1+.012*np.sin(2*np.pi*5.5*t)*np.clip(t/.3,0,1)); c=2*np.pi*np.cumsum(p)/R; x=np.sin(c)+.55*np.sin(2*c)+.28*np.sin(3*c)+.12*np.sin(4*c); return np.tanh((x+filt(rausch(d),[400,2400],"band")*.25)*1.3)*np.minimum(t/.06,1)*np.minimum((d-t)/(.35*d),1)
D=ly
# eigene Weise in e-Lydisch, Sechsachteltakt
LIED=((0,4,2),(2,5,1),(3,6,2),(5,5,1),(6,4,1),(7,3,1),(8,4,1),(9,2,3))
LIED2=((0,2,2),(2,3,1),(3,4,2),(5,6,1),(6,8,2),(8,7,1),(9,7,3))
# Über den stillen See
dazu(0,rand(filt(rausch(1.9),[300,1600],"band")*(.55+.45*np.sin(2*np.pi*.7*T(1.9))),.05,.5),.5,-.3,.9); dazu(0,frauen(GRIFF-.10,(329.63,493.88,739.99),.55,.3),.9,0,1.4); dazu(0,pad(GRIFF-.1,(82.41,123.47,164.81),700),.8,0,1.2)
lied(.02,.145,((0,4,2),(2,5,1),(3,6,3),(6,3,2),(8,4,2)),lambda n,l: glas(ly(n,659.26),l*1.5),.95,.1,1.6); [dazu(.10+.21*k,celesta(ly((0,4,7,8,11)[k],1318.5),1.2),.28,(-1)**k*.6,1.5) for k in range(5)]
dazu(1.16,schellen(1.2),.8,.3,.7); [dazu(1.26+.013*k,filt(rausch(.05),[1800,9000],"band")*np.exp(-T(.05)*120)*2.2,.75,-.4+.05*k,.5) for k in range(13)]; dazu(1.26,rand(zisch(.24,500,4200,.4)),1.2,0,.6); klirr(1.40,8,.26,1318.5,.022); dazu(1.55,rand(steigen(GRIFF-1.63,240,2600,1.4)),.7,0,.6)
# Der Fächer trifft das Eis
knall(GRIFF,1.0,2.); dazu(GRIFF,eis(1.0,80),1.3,.1,1.); treffer(GRIFF,(82.41,123.47,164.81,246.94,369.99),1.,1.2); klirr(GRIFF+.06,14,.36,1318.5,.026); dazu(GRIFF+.04,knirsch(.5,60,(900,6500)),1.1,-.2,.7); dazu(GRIFF,frauen(.8,(329.63,493.88,739.99),1.),1.2,0,1.4)
for k in range(5): dazu(GRIFF+.26+.02*k,einrasten(900+130*k),.6,-.6+.3*k,.7)
# Ein Licht unter dem Eis: gedämpfte Pfoten, Herzschlag, Glasharmonika
d=FUCHS-UNTER; dazu(UNTER,filt(schub(d,.3,1.4),320)*2.2,1.3,0,.6); z=np.linspace(0,1,13)**.8; [dazu(UNTER+d*q*.93,filt(bumm(95,40,.25,1.4,1.6),500),1.5*(.6+.6*q),.6*np.sin(k*1.3),.6) for k,q in enumerate(z)]
B=d/9.; lied(UNTER,B,((0,0,1),(1,2,1),(2,3,1),(3,4,1),(4,5,1),(5,6,1),(6,7,1.),(7,8,1.),(8,10,.8)),lambda n,l: glas(ly(n,329.63),l*2.2),1.2,-.1,1.5); dazu(UNTER+.1,rand(steigen(d-.14,70,2600,1.8)),1.1,0,.7); dazu(FUCHS-.34,knirsch(.32,120,(300,5000)),1.5,0,.6)
# Der Fuchs bricht hervor
knall(FUCHS,1.8,3.); dazu(FUCHS,bumm(80,22,1.8,1.5,1.5),2.4,0,.7); dazu(FUCHS,eis(1.5,110),1.8,0,1.); dazu(FUCHS,platsch(1.3,1.),1.4,.2,.8); treffer(FUCHS+.01,(82.41,123.47,164.81,246.94,369.99,493.88),1.3,1.5); dazu(FUCHS+.10,heulen(LANDET-FUCHS+.1,250),1.5,.1,1.4); dazu(FUCHS+.05,frauen(LANDET-FUCHS,(329.63,415.3,493.88,739.99),1.3),1.5,0,1.4)
[dazu(FUCHS+.25+.11*k,floe(rg.uniform(500,900)*1.2,.10,.2),.35,rg.uniform(-.8,.8),.7) for k in range(6)]
knall(LANDET,1.,1.6); dazu(LANDET,bumm(110,34,.8,1.6,1.5),2.,-.2,.5); dazu(LANDET+.02,rand(filt(rausch(.6),[900,6000],"band")*np.exp(-T(.6)*6)),1.5,-.2,.6); dazu(LANDET+.12,rand(zisch(LAUF-LANDET-.06,200,1800,.6)),1.4,-.2,.6); [dazu(LANDET+.10+.09*k,kantele(ly((0,4,7,8,11)[k%5],329.63),.7),.9,(-1)**k*.4,.8) for k in range(5)]
# Der Ritt: das Hauptthema im Galopp
q0,q1=LAUF,RAMPE; B=(q1-q0)/12.; knall(LAUF,.7,1.); galopp(q0,q1-.02,B,1.15); thema(q0,B,LIED,1.); pfoten(q0,ABFLUG,.125,.95); [dazu(q0+3*B*k,kontra(ly((0,0,1,0)[k],82.41),B*2.8),1.3,0,.2) for k in range(4)]; dazu(AUF-.20,rand(zisch(.22,300,3000,.6)),1.4,.3,.5); dazu(AUF,rahmen(60,1.3),1.2,0,.4)
# Die Eiswelle hinauf
B=(ABFLUG-RAMPE)/6.; galopp(RAMPE,ABFLUG-.02,B/2,1.3); thema(RAMPE,B,((0,4,1),(1,5,1),(2,6,1),(3,7,1),(4,8,1),(5,10,1)),1.05); dazu(RAMPE,rand(steigen(ABFLUG-RAMPE-.02,90,3400,1.3)),1.2,0,.6); dazu(RAMPE,rand(filt(rausch(ABFLUG-RAMPE),[1500,7000],"band")*np.linspace(.3,1.,int((ABFLUG-RAMPE)*R)),.03,.03),1.,.2,.5); [dazu(RAMPE+2*B*k,kontra(ly(k+3,82.41),B*1.8),1.3,0,.2) for k in range(3)]
# Lauf durch das Polarlicht: weit und schwebend
knall(ABFLUG,1.1,2.4); klirr(ABFLUG,16,.34,1318.5,.03); d=STEHT-ABFLUG; dazu(ABFLUG,frauen(d,(329.63,493.88,622.25,739.99),1.4),1.5,0,1.5); dazu(ABFLUG,streich(d,(164.81,246.94,369.99,493.88),1.,3200),1.,0,1.2); dazu(ABFLUG,rand(zisch(1.1,250,4200,.35)),1.6,0,.8)
B=(WIRBEL-ABFLUG)/12.; thema(ABFLUG+.03,B,LIED2,1.05); galopp(ABFLUG,WIRBEL-.02,B,.85); [dazu(ABFLUG+B*k,kantele(ly((0,2,4,7,4,2)[k%6]+(3 if k>5 else 0),659.26),.9),.55,(-1)**k*.6,1.) for k in range(12)]; [dazu(ABFLUG+3*B*k,kontra(ly((0,1,3,4)[k],82.41),B*2.8),1.2,0,.2) for k in range(4)]
# Schneesturm, die Riesenflocke wächst
d=STEHT-WIRBEL; dazu(WIRBEL,rand(filt(rausch(d+.4),[350,3800],"band")*(.6+.4*np.sin(2*np.pi*(2.*T(d+.4)+1.8*T(d+.4)**2))),.05,.2),1.7,0,.7); dazu(WIRBEL,rand(steigen(d,110,2800,1.3)),1.1,0,.7); [dazu(WIRBEL+.10+d*.8*k/12,einrasten(700+110*k),.75,(-1)**k*.6,.9) for k in range(13)]; [dazu(WIRBEL+.1+d*.85*k/18,glocke(ly(k%16,987.77),1.1),.34,rg.uniform(-.8,.8),1.4) for k in range(18)]; trommeln(WIRBEL,STEHT-.05,.16,.07,1.)
# Er steht auf dem Fuchskopf, der Fächer wird riesig
treffer(STEHT+.02,(82.41,164.81,246.94,369.99,493.88),1.1,1.4); dazu(STEHT,frauen(SCHLAG-STEHT-.10,(329.63,493.88,739.99,987.77),1.3),1.6,0,1.5); dazu(STEHT,pad(SCHLAG-STEHT-.05,(82.41,123.47,164.81,246.94),1600),1.3,0,1.)
[dazu(STEHT+.40+.026*k,filt(rausch(.09),[700+120*k,7000],"band")*np.exp(-T(.09)*60)*2.4,1.1,-.6+.1*k,.6) for k in range(13)]; [dazu(STEHT+.40+.026*k,stahl(.7,1500+90*k,.4),.30,-.6+.1*k,.9) for k in range(13)]; dazu(STEHT+.40,rand(zisch(.45,140,2400,.5)),2.,0,.7); z=np.linspace(STEHT+.42,SCHLAG-.20,5); [dazu(q,taiko(52+3*k,.5),1.+.16*k,0,.5) for k,q in enumerate(z)]
dazu(SCHLAG-.22,rand(zisch(.21,120,2400,.95)),2.6,0,.6)
# Der Fächerschlag
knall(SCHLAG,1.9,2.8); dazu(SCHLAG,bumm(140,36,1.,1.7,1.7),2.6,0,.5); dazu(SCHLAG,stahl(2.,1700,1.),1.4,.2,1.); dazu(SCHLAG,rand(zisch(.9,160,5600,.2)),2.8,0,.8); treffer(SCHLAG+.01,(82.41,164.81,246.94,329.63,493.88,622.25),1.3,1.2); klirr(SCHLAG+.03,12,.4,1975.5,.02)
d=ZU-SCHLAG; dazu(SCHLAG+.12,rand(fallen(d-.18,3000,100)),1.3,0,.7); q=SCHLAG+.18; k=0
while q<ZU-.12: dazu(q,rand(zisch(.13,400,5200,.5)),1.5,(-1)**k*.7,.5); dazu(q,glocke(ly(14-k,659.26),.4),.35,(-1)**k*.6,.9); q+=max(.13-.007*k,.05); k+=1                          # die Flocke dreht sich wie ein Wurfstern
dazu(SCHLAG+.15,schub(d-.22,.4,2.1),2.2,0,.6); dazu(SCHLAG+.25,frauen(d-.35,(329.63,349.23,493.88,739.99),1.2),1.4,0,1.3)
# Einschlag und Eisblume
knall(ZU,2.3,4.); dazu(ZU,bumm(72,15,3.4,1.4,1.5),3.2,0,.8); dazu(ZU,eis(2.2,120),2.2,0,1.1); dazu(ZU,filt(rausch(1.6),[80,2600],"band")*np.exp(-T(1.6)*2.6),2.4,0,1.2); treffer(ZU,(41.2,82.41,164.81,246.94,369.99,493.88),1.6,2.4); dazu(ZU,gong(61.74,4.),2.2,0,1.4)
klirr(ZU+.10,24,.46,987.77,.036); dazu(ZU+.15,frauen(1.7,(329.63,493.88,622.25,739.99,987.77),1.4,.2),1.8,0,1.6); [dazu(ZU+.12+.05*k,knirsch(.12,50,(1200,7000)),.8,-.6+.15*k,.7) for k in range(9)]
q=RUTSCH-1.10; lied(q,.12,((0,4,2),(2,5,1),(3,6,2),(5,4,1),(6,2,3)),lambda n,l: glas(ly(n,659.26),l*1.6),.9,.2,1.6)
# Eiswürfel-Curling: schleifen, klacken, Pizzicato
for k in range(5):
    z=RUTSCH+.05*((k*3+3)%5); dazu(z,rand(filt(rausch(1.05),[600,2600],"band")*(1-T(1.05)/1.05)**1.3*(1+.5*np.sin(2*np.pi*7*T(1.05))),.02,.1),.8,-.5+.25*k,.6); dazu(z+.22,bumm(150,60,.3,1.7,1.4),1.3,-.5+.25*k,.4); dazu(z+.24,einrasten(500+70*k),.7,-.5+.25*k,.6)
B=(PING-RUTSCH)/8.; [dazu(RUTSCH+B*k,kantele(ly((0,4,2,4,1,4,3,4)[k],164.81),.5),1.1,(-1)**k*.3,.5) for k in range(8)]; [dazu(RUTSCH+B*k,rahmen(120,.7),.6,0,.3) for k in range(0,8,2)]
# Die Pinguin-Jury: 10, 9 ... und 3
[dazu(PING+.04+.07*k,rand(np.sin(2*np.pi*np.cumsum(np.linspace(300,900+80*k,int(.12*R)))/R)*.8),.7,.1+.2*k,.5) for k in range(3)]; [dazu(PING+.20+.07*k,bumm(180,90,.12,1.4,1.2),.8,.1+.2*k,.3) for k in range(3)]
for k,(z,n) in enumerate(((.24,4),(.42,7))): dazu(PING+z+.10,celesta(ly(n,1318.5),1.),1.0,.1+.2*k,.9); dazu(PING+z+.10,celesta(ly(n+2,1318.5),1.),.7,.1+.2*k,.9); dazu(PING+z+.06,klick(),.45,.1+.2*k,.4); dazu(PING+z+.13,rand(np.sign(np.sin(2*np.pi*np.cumsum(620+260*np.sin(np.pi*np.linspace(0,1,int(.10*R))))/R))*.25),.5,.1+.2*k,.5)
z=PING+.80; dazu(z,klick(),.5,.5,.4); d=min(.34,SCHNUPPER-z-.02); t=T(d); dazu(z+.02,rand(blech(155.56,d,1.3)*np.exp(-t*2)),1.3,.4,.6); dazu(z+.02,filt(np.sign(np.sin(2*np.pi*np.cumsum(np.linspace(150,104,len(t)))/R)),900)*.5*np.exp(-t*4),.9,.4,.5)
# Schnuppern, Luft holen, Niesen
for k in range(3): dazu(SCHNUPPER+.04+.12*k,rand(filt(rausch(.08),[900,4200],"band")*2.,.02,.03),1.0,-.1,.5)
d=NIESEN-LUFT-.03; t=T(d); u=t/d; [dazu(LUFT+d*a,rand(filt(rausch(d*l),[500+300*k,2600+700*k],"band")*np.linspace(.2,1.,int(d*l*R))*2.4,.03,.02),1.3+.3*k,-.1,.6) for k,(a,l) in enumerate(((0,.28),(.34,.28),(.66,.34)))]; [dazu(LUFT+d*a,kantele(ly(n,329.63),.3),1.,0,.6) for a,n in((0,4),(.34,6),(.66,8))]; wirbel(LUFT,NIESEN-.05,.12,.55)
dazu(NIESEN,rand(filt(rausch(.55),[1600,9500],"band")*np.exp(-T(.55)*7)*3.2,.002,.1),2.2,0,.7); dazu(NIESEN,filt(saege(330,.28,5,.02)*np.exp(-T(.28)*12),[500,2600],"band")*3.,1.6,0,.6); knall(NIESEN,1.0,1.4); dazu(NIESEN+.12,filt(rausch(.7),[120,1400],"band")*np.exp(-T(.7)*6)*2.2,1.8,0,.6); dazu(NIESEN+.16,bumm(110,40,.45,1.7,1.4),1.7,0,.4)
[dazu(NIESEN+.34+.06*k,bumm(210-20*k,90,.14,1.5,1.3),1.,.5-.2*k,.4) for k in range(3)]; dazu(NIESEN+.62,celesta(ly(8,1318.5),.6),.7,-.2,.9); dazu(NIESEN+.72,celesta(ly(4,1318.5),.8),.7,.2,.9)
# Schlussbild: das Thema groß, der Fuchs heult zum Polarlicht
E=SCHLUSS; Q=(DAUER-.50-E)/12.; thema(E,Q,((0,4,2),(2,5,1),(3,6,2),(5,8,1),(6,7,2),(8,8,1),(9,11,3)),1.1); galopp(E,DAUER-.52,Q,1.1); [dazu(E+3*Q*k,kontra(ly((0,3,4,0)[k],82.41),Q*2.8),1.2,0,.2) for k in range(4)]; dazu(E,frauen(DAUER-.52-E,(329.63,493.88,739.99),1.1),1.2,0,1.4); [dazu(E+Q*k,kantele(ly((0,2,4,7,4,2)[k%6]+(3 if k>5 else 0),659.26),.8),.5,(-1)**k*.6,.9) for k in range(12)]
[dazu(E+.5+.02*k,filt(rausch(.05),[1800,9000],"band")*np.exp(-T(.05)*120)*2.,.6,-.4+.05*k,.5) for k in range(10)]
treffer(DAUER-.48,(82.41,164.81,246.94,329.63,493.88,622.25),1.3,.45); klirr(DAUER-.48,10,.42,1318.5,.02); dazu(DAUER-.48,schellen(1.6),1.3,.2,.7); dazu(DAUER-.48,rahmen(62,1.3),1.7,0,.5); dazu(DAUER-.48,frauen(.46,(329.63,493.88,739.99,987.77),1.4,.02),1.6,0,.9)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=np.interp(np.arange(N)/R,(0,GRIFF-.05,GRIFF,UNTER,FUCHS-.05,FUCHS,LANDET+.3,LAUF,RAMPE,ABFLUG,WIRBEL,STEHT,SCHLAG,FALL,ZU,ZU+1.4,RUTSCH,PING,SCHNUPPER,NIESEN,SCHLUSS-.05,SCHLUSS,DAUER),(.6,.72,.95,.85,1.,1.15,.85,.95,1.05,1.,1.05,1.05,1.3,.95,1.35,.95,.75,.85,.7,1.0,.75,.92,.95))[:,None]
M*=duck(GRIFF-.06,GRIFF-.004,.2)*duck(FUCHS-.05,FUCHS-.004,.08)*duck(ABFLUG-.04,ABFLUG-.004,.2)*duck(SCHLAG-.05,SCHLAG-.004,.10)*duck(ZU-.14,ZU-.004,.03)*duck(NIESEN-.05,NIESEN-.004,.05)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/frostfuchs.mp3"],check=True); os.remove(w)
    print("Griff",round(GRIFF,2),"Fuchs",round(FUCHS,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
