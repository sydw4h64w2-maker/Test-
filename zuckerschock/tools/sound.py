# Erzeugt den Soundtrack sound/zuckerschock.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
SCHATTEN,BAER,SCHLUCK,SPRUNG,HOP0,HOP1,HOP2,HOP3,OBEN,BLASE,STEHT,SCHLAG,FALL,STAPEL,MANN,HELD,DRUECK,DRIN,PLOPP,SCHLUSS=(echt(x) for x in(2.42,3.30,4.20,4.80,5.10,5.55,6.00,6.45,7.35,7.52,8.35,9.30,10.02,10.52,12.00,13.05,14.10,14.42,15.42,15.95))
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
cd=lambda i,b=65.41: b*2**(((0,2,4,5,7,9,11)[i%7]+12*(i//7))/12)                              # C-Dur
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
def lied(a,B,noten,spiel,g,p=0.,h=1.): [dazu(a+z*B,spiel(n,l*B),g,p,h) for z,n,l in noten]
def boing(f=110,d=.5,g=1.):                                # Gummifeder: Ton federt nach oben
    t=T(d); p=f*(1+1.5*np.clip(t/.16,0,1)**.7)*(1+.16*np.sin(2*np.pi*21*t)*np.exp(-t*4)); c=2*np.pi*np.cumsum(p)/R; return np.tanh((np.sin(c)+.5*np.sin(2*c)+.3*np.sin(3.01*c))*1.4)*np.exp(-t*5.5)*np.minimum(t/.004,1)*g
def plopp(f=420,d=.13): t=T(d); return np.sin(2*np.pi*np.cumsum(f*(1+2.2*(t/d)**1.6))/R)*np.exp(-t*20)*np.minimum(t/.003,1)*1.2+filt(rausch(d),[1500,6000],"band")*np.exp(-t*200)
def klatsch(g=1.): t=T(.16); return filt(rausch(.16),[900,4800],"band")*(np.exp(-t*190)+.8*np.exp(-np.abs(t-.011)*260)+1.*np.where(t>.02,np.exp(-(t-.02)*34),0))*3.*g
def klavier(f,d=.5): t=T(d); return sum(np.sin(2*np.pi*f*r*t)*np.exp(-t*q)*k for r,q,k in((1,6,1),(2.76,9,.5),(5.4,16,.28),(8.9,30,.12)))*np.minimum(t/.002,1)+filt(rausch(d),[2000,6000],"band")*np.exp(-t*220)*.6      # Spielzeugklavier
def uku(akk,d=.22,ab=True,b=261.63):                       # Ukulele: kurzer Schlag über vier Saiten
    x=np.zeros(int((d+.05)*R)); 
    for k,n in enumerate(akk if ab else akk[::-1]): y=zupf(cd(n,b),d,.8); o=int(k*.009*R); m=min(len(y),len(x)-o); x[o:o+m]+=y[:m]
    return rand(x*np.minimum((d+.05-T(d+.05)[:len(x)])/.05,1) if False else x,.001,.04)/2.2
def kazoo(f,d): t=T(d); c=2*np.pi*np.cumsum(f*(1+.012*np.sin(2*np.pi*6.5*t)*np.clip(t/.15,0,1)-.05*np.exp(-t*30)))/R; x=np.tanh(3*np.sin(c)+1.6*np.sin(2*c)); return filt(x+.35*np.sign(np.sin(c))*rausch(d),[500,4200],"band")*np.minimum(t/.015,1)*np.minimum((d-t)/.03,1)*.8
def pfeife(f,d): t=T(d); c=2*np.pi*np.cumsum(f*(1+.016*np.sin(2*np.pi*5.8*t)*np.clip(t/.12,0,1)-.06*np.exp(-t*26)))/R; return (np.sin(c)+.10*np.sin(2*c)+filt(rausch(d),[f*.9,min(f*1.6,15000)],"band")*.35)*np.minimum(t/.02,1)*np.minimum((d-t)/.04,1)*.6   # fröhliches Pfeifen
def kinder(d,fs,g=1.):                                     # „La“ aus vielen hellen Kehlen
    t=T(d); x=sum(filt(saege(f,d,7,.011),6000) for f in fs)/len(fs); return (filt(x,[850,1300],"band")*2.4+filt(x,[2700,3900],"band")*1.7+filt(x,600)*.5)*np.minimum(t/.03,1)*np.minimum((d-t)/(.3*d),1)*2.2*g
def glucks(d,n,f=300): 
    x=np.zeros(int(d*R)+4000)
    for k in range(n): y=plopp(f*rg.uniform(.7,1.7),.09); o=int(rg.uniform(0,d*.95)*R); x[o:o+len(y)]+=y*rg.uniform(.4,1.)
    return x
def zappel(d,f=70,r=11): t=T(d); return np.tanh(filt(np.sin(2*np.pi*np.cumsum(f*(1+.5*np.sin(2*np.pi*r*t)))/R)+.5*rausch(d)*(.5+.5*np.sin(2*np.pi*r*t)),700)*2)*np.exp(-t*3.2/d*1.2)     # Wackelpudding
def polka(a,b,B,akk,g=1.):                                 # Bass, Nachschlag, Klatschen; akk: ein Akkord je Viertel*2
    q=a; i=0
    while q<b-.03:
        A=akk[(i//4)%len(akk)]
        if i%2==0: dazu(q,kontra(cd(A[0]+(4 if i%4==2 else 0),65.41),B*1.5),1.35*g,0,.2); dazu(q,kick(1.),1.05*g,0,.2)
        else: dazu(q,uku([n for n in A[1]],.16),1.15*g,-.35,.4); dazu(q,klatsch(),(.75 if i%4==3 else .32)*g,.3,.5); dazu(q,uku([n+7 for n in A[1]],.12,False),.4*g,.4,.4)
        dazu(q,hat(.03),.42*g,.4,.2); q+=B; i+=1
def thema(a,B,noten,g=1.,o=0):
    lied(a,B,noten,lambda n,l: pfeife(cd(n+o,1046.5),l*.95),.62*g,.1,.8); lied(a,B,noten,lambda n,l: klavier(cd(n+o,1046.5),max(l,.3)),.62*g,-.3,.7); lied(a,B,noten,lambda n,l: kazoo(cd(n+o,523.25),l*.9),.40*g,.25,.5); lied(a,B,noten,lambda n,l: uku((n+o,n+o+2),max(l,.2),True,523.25),.55*g,-.1,.5)
def glitzer(z,n,g,s=.03): [dazu(z+s*k,klavier(cd((0,2,4,7,9,11,14,16)[k%8]+(k//8)*3,1046.5),.5),g,-.7+1.4*((k*5)%n)/n,1.2) for k in range(n)]
AK={"C":(0,(4,7,9,11)),"F":(3,(3,7,10,12)),"G":(4,(4,6,8,11)),"A":(5,(5,7,9,12)),"D":(1,(5,8,10,12))}
# eigene Melodie in C-Dur, Zweiertakt
LIED=((0,4,1),(1,4,.5),(1.5,5,.5),(2,4,1),(3,2,1),(4,3,1),(5,5,.5),(5.5,4,.5),(6,3,1),(7,1,1))
LIED2=((0,2,1),(1,4,.5),(1.5,7,.5),(2,9,1),(3,7,1),(4,8,.5),(4.5,7,.5),(5,6,.5),(5.5,8,.5),(6,7,1.8))
# Flug über das Zuckerland: Spieluhr und Pfeifen
B=.145; lied(.02,B,((0,4,1),(1,4,.5),(1.5,5,.5),(2,4,1),(3,2,1),(4,3,1),(5,5,.5),(5.5,4,.5),(6,4,1.6)),lambda n,l: klavier(cd(n,1046.5),.5),1.0,.1,.9); lied(.02,B,((0,4,1),(1,4,.5),(1.5,5,.5),(2,4,1),(3,2,1),(4,3,1),(5,5,.5),(5.5,4,.5),(6,4,1.6)),lambda n,l: pfeife(cd(n,1046.5),l),.45,-.2,1.)
[dazu(.02+2*B*k,uku(AK["CAFG"[k]][1],.2),.9,-.3,.5) for k in range(4)]; [dazu(.02+2*B*k+B,uku(AK["CAFG"[k]][1],.14,False),.6,.3,.5) for k in range(4)]; dazu(0,pad(1.15,(130.8,196.,329.6),1200),.7,0,1.); dazu(0,glucks(1.1,9,260),.4,-.4,.6)
dazu(1.16,rand(zisch(.34,300,3400,.5)),1.1,0,.6); [dazu(1.20+.045*k,tick(k%2),.6,(-1)**k*.4,.4) for k in range(12)]; dazu(1.42,rand(pfiff(.42,500,1900)),.7,0,.7); glitzer(1.42,8,.28,.03)
# Der Lolli trifft den Keks: Hypnosespirale, Karamell klebt
knall(GRIFF,.8,1.5); dazu(GRIFF,knirsch(.22,110,(900,7000)),1.5,0,.4); treffer(GRIFF,(65.41,130.8,196.,329.6,523.25),.9,.9); dazu(GRIFF,boing(130,.6),1.4,0,.5); glitzer(GRIFF+.04,12,.34,.022)
d=SCHATTEN-GRIFF; t=T(d+.5); dazu(GRIFF+.06,rand(np.sin(2*np.pi*np.cumsum(420*(1+.35*np.sin(2*np.pi*5.5*t)))/R)*.5+np.sin(2*np.pi*np.cumsum(633*(1+.35*np.sin(2*np.pi*5.5*t+1.6)))/R)*.35,.05,.2),.75,0,1.); [dazu(GRIFF+.20+.05*k,plopp(300+60*k,.12),1.,-.6+.3*k,.4) for k in range(5)]; [dazu(GRIFF+.24+.05*k,filt(rausch(.18),[300,1500],"band")*np.exp(-T(.18)*14)*2.,.9,-.6+.3*k,.4) for k in range(5)]
# Etwas fällt vom Himmel: Pfeifton, Trommelwirbel
d=BAER-SCHATTEN; t=T(d-.02); dazu(SCHATTEN,rand(np.sin(2*np.pi*np.cumsum(np.geomspace(2300,260,len(t))*(1+.02*np.sin(2*np.pi*9*t)))/R)*.6,.02,.02),1.1,0,.8); wirbel(SCHATTEN,BAER-.06,.10,.75); [dazu(BAER-d+.12+(d-.2)*(k/8)**.8,klavier(cd(14-2*k,523.25),.3),.7,(-1)**k*.5,.6) for k in range(8)]
# Der Gummibär landet
knall(BAER,1.6,2.4); dazu(BAER,boing(62,1.0,1.),2.6,0,.4); dazu(BAER,zappel(1.1,64,10),2.2,0,.3); dazu(BAER,platsch(.9,.8),1.2,.2,.6); treffer(BAER+.01,(65.41,130.8,196.,261.6,329.6,523.25),1.2,1.2); dazu(BAER+.02,kinder(.7,(523.25,659.3,784.),1.2),1.4,0,1.1); dazu(BAER+.30,boing(120,.5),1.2,-.3,.4)
[dazu(BAER+.12+.05*k,plopp(rg.uniform(350,900)),.7,rg.uniform(-.8,.8),.5) for k in range(10)]; d=SCHLUCK-BAER; dazu(BAER+.34,rand(steigen(d-.36,160,1800,1.4)),.9,0,.5)
for k in range(5): z=SCHLUCK-.28+.06*(k+1); dazu(z,rand(pfiff(.06,900+100*k,300)),.6,(-1)**k*.4,.4); dazu(z+.01,plopp(260-20*k,.12),1.3,(-1)**k*.2,.3)
t=T(.34); dazu(SCHLUCK+.05,rand(np.sin(2*np.pi*np.cumsum(150-70*np.sin(np.pi*t/.34)+40*(t>.2))/R)*1.4+filt(rausch(.34),[200,900],"band")*.6,.01,.08),2.,0,.2); [dazu(SCHLUCK+.42+.16*k,bumm(130,60,.16,1.4,1.3),1.5,(-1)**k*.3,.3) for k in range(max(1,int((SPRUNG-SCHLUCK-.42)/.16)+1))]; dazu(SCHLUCK+.40,boing(90,.4),1.,0,.3)
dazu(SPRUNG-.04,rand(pfiff(.34,500,2100)),.9,0,.6); dazu(HOP0-.16,boing(80,.4),1.4,0,.3)
# Marshmallow-Hüpfer: Polka, bei jedem Aufprall ein Boing
B=(HOP3-HOP0)/12.; polka(HOP0,HOP3-.02,B,[AK[c] for c in "CFG"],1.1); thema(HOP0,B,((0,4,1),(1,4,.5),(1.5,5,.5),(2,4,1),(3,2,1),(4,3,1),(5,5,.5),(5.5,4,.5),(6,3,1),(7,5,1),(8,6,1),(9,8,.5),(9.5,6,.5),(10,7,1),(11,8,1)),1.05)
for k,z in enumerate((HOP0,HOP1,HOP2,HOP3)): dazu(z,boing(88+18*k,.6),2.,0,.35); dazu(z,bumm(110,38,.5,1.3,1.4),1.7,0,.3); dazu(z,zappel(.4,90,14),1.1,0,.3)
# Hinauf durch die Donuts
d=OBEN-HOP3; knall(HOP3,.7,1.2); dazu(HOP3,rand(steigen(d-.04,130,2600,1.2)),1.,0,.6); dazu(HOP3,kinder(d,(523.25,659.3,784.,1046.5),1.),1.3,0,1.2); polka(HOP3,OBEN-.04,d/8,[AK["F"],AK["G"]],.85); lied(HOP3,d/8,((0,4,1),(1,5,1),(2,6,1),(3,7,1),(4,8,1),(5,9,1),(6,10,1),(7,11,1)),lambda n,l: pfeife(cd(n,1046.5),l),.7,.1,.9)
for k,x in enumerate((.24,.44,.63)): z=echt(6.45+.90*x); dazu(z,glocke(cd(7+2*k,1046.5),1.2),1.0,-.4+.4*k,1.); dazu(z,rand(zisch(.2,500,5000,.4)),1.,-.4+.4*k,.5); dazu(z,klavier(cd(11+2*k,1046.5),.6),.9,-.4+.4*k,1.)
dazu(OBEN,boing(70,.6),1.9,0,.4); dazu(OBEN,filt(rausch(.5),[200,2000],"band")*np.exp(-T(.5)*7)*2.,1.4,0,.6); dazu(OBEN,treff:=filt(kinder(.3,(1046.5,1318.5),.8),6000),.8,0,1.)
# Die Kaugummiblase wächst
d=STEHT-BLASE; t=T(d); dazu(BLASE,rand(filt(np.sign(np.sin(2*np.pi*np.cumsum(62+24*np.sin(2*np.pi*3*t))/R))+rausch(d)*.6,[90,900],"band")*2.2*np.exp(-t*4),.01,.1),1.7,0,.3)     # Bäuerchen
dazu(BLASE+.05,rand(np.sin(2*np.pi*np.cumsum(np.geomspace(110,620,len(t))*(1+.05*np.sin(2*np.pi*24*t)))/R)*.8,.05,.05),1.3,0,.5); dazu(BLASE+.05,rand(filt(saege(1.,d,1,0.)*0+rausch(d),[300,2600],"band")*np.linspace(.2,1.2,len(t)),.05,.03),1.1,0,.5); [dazu(BLASE+.12+.055*k,plopp(420+50*k),.9,(-1)**k*.4,.5) for k in range(5)]; dazu(STEHT-.05,plopp(180,.2),2.,0,.5)
# Der Lolli wird riesig und dreht sich
d=SCHLAG-STEHT; treffer(STEHT+.02,(87.3,174.6,261.6,349.2,523.25),1.,1.1); B=d/8; [dazu(STEHT+B*k,klatsch(),.7,(-1)**k*.3,.5) for k in range(1,8,2)]; [dazu(STEHT+B*k,taiko(66+2*k,.4),.9+.06*k,0,.4) for k in range(8)]; lied(STEHT,B,((0,3,1),(1,4,1),(2,5,1),(3,6,1),(4,7,1),(5,8,1),(6,9,.9)),lambda n,l: kazoo(cd(n,523.25),l),.8,.2,.6); lied(STEHT,B,((0,3,1),(1,4,1),(2,5,1),(3,6,1),(4,7,1),(5,8,1),(6,9,.9)),lambda n,l: klavier(cd(n,1046.5),.4),.8,-.2,.8)
dazu(STEHT+.22,rand(zisch(.42,140,2400,.5)),1.7,0,.6); dazu(STEHT+.24,boing(74,.6),1.6,0,.4); q=STEHT+.45; k=0
while q<SCHLAG-.12: dazu(q,rand(zisch(.10,500,4200,.5)),1.1,(-1)**k*.6,.4); q+=max(.13-.01*k,.055); k+=1
dazu(STEHT,kinder(d-.12,(698.5,880.,1046.5),1.),1.2,0,1.1); dazu(SCHLAG-.20,rand(zisch(.19,130,2600,.95)),2.4,0,.5)
# Schlag auf die Blase
knall(SCHLAG,1.6,2.2); dazu(SCHLAG,boing(56,.9),2.8,0,.4); dazu(SCHLAG,zappel(.8,80,18),1.8,0,.3); treffer(SCHLAG+.01,(65.41,130.8,196.,329.6,523.25,784.),1.2,1.); glitzer(SCHLAG+.03,12,.4,.018)
d=ZU-SCHLAG; t=T(d-.14); dazu(SCHLAG+.10,rand(np.sin(2*np.pi*np.cumsum(np.geomspace(1900,180,len(t))*(1+.03*np.sin(2*np.pi*13*t)))/R)*.7,.03,.02),1.4,0,.7); dazu(SCHLAG+.10,schub(d-.16,.3,1.8),1.8,0,.5); [dazu(SCHLAG+.14+(d-.26)*(k/14),klavier(cd(21-k,523.25),.25),.7,(-1)**k*.6,.6) for k in range(15)]
# Die Blase platzt
knall(ZU,2.2,3.4); dazu(ZU,plopp(95,.4),3.,0,.5); dazu(ZU,bumm(76,17,2.8,1.5,1.5),2.8,0,.6); dazu(ZU,platsch(1.8,1.2),1.9,0,.9); dazu(ZU,filt(rausch(.5),[700,9000],"band")*np.exp(-T(.5)*14)*3.,1.8,0,.6); treffer(ZU,(32.7,65.41,130.8,196.,329.6,523.25,659.3),1.5,2.)
glitzer(ZU+.08,20,.40,.032); [dazu(ZU+.15+rg.uniform(0,.9),plopp(rg.uniform(250,900)),.9,rg.uniform(-.8,.8),.5) for k in range(18)]
# Etage für Etage: Tonleiter aus Plopps, dann die Kirsche
for k in range(5): z=echt(10.52+.13*k); dazu(z-.03,plopp(200+70*k,.18),2.2,-.4+.2*k,.4); dazu(z,boing(90+22*k,.4),1.4,-.4+.2*k,.3); dazu(z,klavier(cd((0,2,4,7,9)[k],523.25),.8),1.3,-.4+.2*k,.9); dazu(z,horn(cd((0,2,4,7,9)[k],130.8),.30,1.),1.1,.1,.8)
z=echt(11.24); dazu(z-.24,rand(pfiff(.2,2200,500)),1.,0,.6); dazu(z,treff,1.2,0,1.); dazu(z,bumm(130,50,.5,1.4,1.4),1.7,0,.4); dazu(z,glocke(1046.5,1.8),1.3,0,1.2); dazu(z,horn(261.6,.6,1.2),1.3,-.2,1.); dazu(z,kinder(.7,(523.25,659.3,784.,1046.5),1.3),1.6,0,1.2); [dazu(z+.10+.025*k,filt(rausch(.10),[1500,8000],"band")*np.exp(-T(.10)*40)*1.6,.6,-.7+.1*k,.5) for k in range(14)]
# Lebkuchen-Tanz: Spielzeugklavier und Fingerschnippen
B=(HELD-MANN)/8.; polka(MANN,HELD-.03,B,[AK["C"],AK["G"]],.8); lied(MANN,B,LIED[:-1]+((7,4,1),),lambda n,l: klavier(cd(n,1046.5),.4),1.05,.1,.7); lied(MANN,B,LIED[:-1]+((7,4,1),),lambda n,l: kazoo(cd(n,523.25),l*.8),.55,-.2,.4)
for k in range(5): z=echt(12.02+.13*k); dazu(z,plopp(380+60*k),1.6,-.6+.3*k,.4); dazu(z+.03,rand(pieps(900+120*k,.06)),.4,-.6+.3*k,.4)
# Der Bär will kuscheln
d=DRUECK-HELD; B=d/6.; lied(HELD,B,((0,4,2),(2,6,1),(3,5,2),(5,8,1)),lambda n,l: geige(cd(n,261.63),l*1.05,3600),1.1,-.1,1.); lied(HELD,B,((0,0,1),(1,2,1),(2,4,1),(3,3,1),(4,5,1),(5,4,1)),lambda n,l: celesta(cd(n,523.25),.8),.7,.2,1.); [dazu(HELD+.12+.24*k,boing(150+20*(k%2),.28),.7,(-1)**k*.3,.4) for k in range(int(d/.24))]
dazu(DRUECK-.30,rand(steigen(.42,140,900,1.4)),1.,0,.4); dazu(DRUECK-.02,kinder(.5,(523.25,659.3),.7),.9,0,1.); d=DRIN-DRUECK; t=T(.55); dazu(DRUECK+.10,rand(np.sin(2*np.pi*np.cumsum(np.geomspace(520,75,len(t))*(1+.08*np.sin(2*np.pi*16*t)))/R)*1.1,.01,.1),1.7,0,.4); dazu(DRUECK+.08,zappel(.6,110,16),1.6,0,.3); dazu(DRIN,plopp(120,.2),2.,0,.3)
# Im Bauch: alles dumpf, die Musik wie unter Wasser, zwei Herzschläge
d=PLOPP-DRIN; B=d/6.; x=np.zeros(int((d+.4)*R))
for z,n,l in ((0,4,1),(1,4,.5),(1.5,5,.5),(2,4,1),(3,2,1),(4,3,1),(5,2,.8)): y=klavier(cd(n,523.25),.5); o=int(z*B*R); m=min(len(y),len(x)-o); x[o:o+m]+=y[:m]
dazu(DRIN+.04,filt(x,900)*1.8,1.5,0,.9); dazu(DRIN+.04,glucks(d-.15,12,200),1.1,.1,.5); [dazu(DRIN+.14+.42*k,filt(bumm(90,40,.25,1.3,1.4),400),1.8,0,.3) for k in range(int(d/.42))]; [dazu(DRIN+d*u,tropfton(500,.3),.5,.3,.8) for u in(.35,.55,.75)]
t=T(.3); dazu(PLOPP-.34,rand(np.sin(2*np.pi*np.cumsum(np.geomspace(90,300,len(t)))/R)*np.linspace(.2,1.,len(t)),.02,.01),1.4,0,.3)
# Plopp!
dazu(PLOPP,plopp(150,.30),3.2,0,.4); knall(PLOPP,.8,1.); dazu(PLOPP,boing(100,.6),1.9,-.2,.4); dazu(PLOPP+.06,rand(pfiff(.18,1500,600)),.8,0,.5); dazu(PLOPP+.24,bumm(140,60,.25,1.4,1.3),1.6,0,.3); [dazu(PLOPP+.10+.05*k,plopp(rg.uniform(500,1100),.08),.6,rg.uniform(-.6,.6),.4) for k in range(6)]; lachen(PLOPP+.28,2,.5,330)
# Schlussbild: alle tanzen
E=SCHLUSS; n=12; Q=(DAUER-.50-E)/n; polka(E,DAUER-.53,Q,[AK["C"],AK["F"],AK["G"]],1.15); thema(E,Q,((0,4,1),(1,4,.5),(1.5,5,.5),(2,4,1),(3,2,1),(4,3,1),(5,5,.5),(5.5,4,.5),(6,3,1),(7,5,1),(8,6,1),(9,8,.5),(9.5,9,.5),(10,8,1),(11,6,1)),1.15); lied(E,Q,((0,4,2),(2,2,2),(4,3,2),(6,5,2),(8,6,4)),lambda n,l: horn(cd(n,130.8),l*.95,1.),.9,.2,.8); dazu(E,kinder(DAUER-.55-E,(523.25,659.3,784.),.8),.9,0,1.1)
z=echt(16.45); dazu(z,rand(zisch(.3,400,5200,.4)),1.2,0,.5); glitzer(z,14,.36,.03); applaus(z+.1,DAUER-.4,.35)
treffer(DAUER-.48,(65.41,130.8,196.,261.6,329.6,523.25,784.),1.3,.45); dazu(DAUER-.48,klatsch(),1.5,0,.5); dazu(DAUER-.48,plopp(300,.2),1.8,0,.4); glitzer(DAUER-.48,8,.42,.02); dazu(DAUER-.48,kinder(.46,(523.25,659.3,784.,1046.5),1.4),1.6,0,.8); dazu(DAUER-.48,kick(1.4),1.5,0,.3)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=np.interp(np.arange(N)/R,(0,GRIFF-.05,GRIFF,SCHATTEN,BAER-.05,BAER,SCHLUCK,SPRUNG,HOP0,HOP3,OBEN,BLASE,STEHT,SCHLAG,FALL,ZU,ZU+1.2,MANN,HELD,DRUECK,DRIN,PLOPP-.05,PLOPP,SCHLUSS,DAUER),(.65,.72,1.,.85,.95,1.15,.95,.85,1.,1.05,1.,.95,1.05,1.3,.95,1.35,1.05,.9,.75,.85,.75,.8,1.15,1.,1.))[:,None]
M*=duck(GRIFF-.06,GRIFF-.004,.2)*duck(BAER-.07,BAER-.004,.06)*duck(SCHLAG-.05,SCHLAG-.004,.10)*duck(ZU-.12,ZU-.004,.03)*duck(PLOPP-.05,PLOPP-.004,.08)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/zuckerschock.mp3"],check=True); os.remove(w)
    print("Griff",round(GRIFF,2),"Bär",round(BAER,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
