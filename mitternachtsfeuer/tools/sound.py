# Erzeugt den Soundtrack sound/mitternachtsfeuer.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
LUNTE,AUS,DREI,ZWEI,EINS,NULL,WOLKEN,OBEN,BRILLE,STURZ,STADT,VOGEL,SCHWEIF,JAHR,LANDEN=(echt(x) for x in(2.15,3.40,4.30,5.00,5.70,6.40,7.50,8.30,8.95,9.55,11.45,12.25,13.25,14.35,15.50))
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
AULD=((-1,-3,1.),(0,0,1.5),(1.5,0,.5),(2,0,1.),(3,2,1.),(4,1,1.5),(5.5,0,.5),(6,1,1.),(7,2,1.))   # „Auld Lang Syne“, gemeinfrei
ULD2=((0,0,1.5),(1.5,0,.5),(2,2,1.),(3,4,1.),(4,5,3.5))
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
# Stille Winternacht: Spieluhr, Wind, Schnee
dazu(0,rand(filt(rausch(GRIFF+.4),[300,1300],"band"),.4,.5),.42,0,.5); dazu(0,pad(GRIFF+.1,(174.61,261.63,349.23,440),2000),.75,0,1.2)
weise(.02,.27,AULD[:6],lambda n,l: celesta(fd(n,698.46),1.7),.95,0,1.5); weise(.02,.27,AULD[:6],lambda n,l: zupf(fd(n,349.23),1.4,.5),.35,-.3,1.2)
[dazu(.1+.27*i*2,tick(i%2),.5,.4,.6) for i in range(4)]; dazu(GRIFF-.34,rand(zisch(.33,300,3200,.95)),1.1,.2,.4)
# Lanze trifft das Pflaster, die Zündschnur fängt Feuer
knall(GRIFF,.7,1.6); dazu(GRIFF,stahl(1.8,1396.9,1.),1.,0,1.3); treffer(GRIFF,(87.31,174.61,261.63,349.23),.8,1.1); knister(GRIFF,1.,.9)
d=AUS-LUNTE; dazu(LUNTE,rand(filt(rausch(d),[2800,9500],"band")*np.linspace(.6,1.5,int(d*R))*(1+.35*np.sin(2*np.pi*31*T(d))),.04,.01),1.05,0,.3); knister(LUNTE,d,1.1,0,90)
for i in range(int(d/.105)): x=i*.105/d; dazu(LUNTE+.105*i,rand(streich(.10,(fd((0,2,4,2)[i%4]+i//6,87.31)*(1.06 if i%8>5 else 1),),1.,1400+2600*x),.004,.03),1.+.9*x,.3*(-1)**i,.4); dazu(LUNTE+.105*i,hat(),.3+.4*x,.4,.2)
dazu(LUNTE,rand(steigen(d-.05,60,900,1.4)),.9,0,.5)
# Die Riesenrakete bricht aus dem Schnee
knall(AUS,1.15,2.4); dazu(AUS,knirsch(1.1,120,(150,2600)),1.7,0,.5); treffer(AUS+.02,(87.31,103.8,174.61,207.65,311.1),1.1,1.3); dazu(AUS+.1,bruell(.9,55),1.3,0,.9); [dazu(AUS+.24+.05*i,stahl(.25,700+90*i,.5),.5,(-1)**i*.6,.4) for i in range(8)]
# Drei, zwei, eins
for i,z in enumerate((DREI,ZWEI,EINS)):
    dazu(z,taiko(48,.9),1.8,0,.6); dazu(z,bumm(80,34,.9,1.,2.),1.5,0,.5); treffer(z,[f*2**(i*2/12) for f in(87.31,174.61,261.63,349.23)],.85,.8); knister(z,.6,1.,(.6,-.6,.4)[i],110); dazu(z,glocke(698.46*2**(i*2/12),1.4),.9,0,1.3)
    e=(ZWEI,EINS,NULL)[i]-z; dazu(z+.02,tick(1),1.6,.3,.5); dazu(z+e/2,tick(0),1.6,-.3,.5); wirbel(z+.15,z+e-.05,.10+.12*i,.35+.25*i)
d=NULL-EINS; dazu(EINS,rand(steigen(d-.12,55,1800,1.5)),1.3,0,.5); dazu(NULL-.55,schub(.5,.05,.6),1.2,.3,.3); seech=lambda a,d,fs,g,h=6.: dazu(a,stimmen(d,fs,h),g,0,1.1); seech(EINS,d-.1,(174.61,233.1,261.63,349.23),1.3)
# Mitternacht: Start
knall(NULL,1.3,3.); [turmglocke(NULL+.46*i,1.-.04*i) for i in range(4)]; d=WOLKEN-NULL; dazu(NULL,rand(schub(d+.3,1.2,.7),.01,.3),2.,0,.4); treffer(NULL+.02,(87.31,174.61,261.63,349.23,440),1.2,1.6)
[boeller(NULL+.10+.11*i,.55,(-1)**i*.7,i%3,0) for i in range(1,9)]; marsch(NULL+.12,WOLKEN-.03,.30,1.); dazu(NULL+.12,streich(d,(174.61,261.63,349.23,523.25),1.,3600),1.2,0,.8); [dazu(NULL+.12+z,horn(fd(n),l,1.),1.1,.2,.9) for z,n,l in((0,0,.3),(.3,2,.3),(.6,4,.5)) if z<d]; dazu(NULL+.2,pfiff(1.,300,1700),.7,.4,.8)
# Über den Wolken: plötzlich weit und still
dazu(WOLKEN-.05,rand(filt(rausch(1.2),[400,6000],"band"),.05,1.)*np.exp(-T(1.2)*2.4),1.7,0,.8); d=BRILLE-WOLKEN; dazu(WOLKEN,pad(d+.5,(174.61,261.63,349.23,440,523.25),3000),1.5,0,1.3); seech(WOLKEN+.05,d,(349.23,440,523.25),1.1,5.); dazu(WOLKEN,rand(schub(STURZ-WOLKEN,.45,.18),.05,.2),.9,0,.4)
[dazu(WOLKEN+.08+.13*i,zupf(fd(n,349.23),1.8,.7),.5,.6*np.sin(i),1.4) for i,n in enumerate((0,2,4,7,9,11,14,11,9,7,4,2)) if .13*i<d]; [dazu(OBEN+z,floe(fd(n,349.23),l,.3),.7,.2,1.5) for z,n,l in((0,4,.3),(.3,5,.15),(.45,7,.5))]
# Brille runter, Sturzflug
dazu(BRILLE+.14,rand(zisch(.2,900,4000)),.8,0,.3); dazu(BRILLE+.35,klick(),2.2,0,.5); dazu(BRILLE+.36,stahl(1.1,2093,1.),.9,.2,1.4); [dazu(BRILLE+.10+.12*i,taiko(60,.4),.5+.25*i,0,.4) for i in range(4)]
d=ZU-STURZ; dazu(STURZ,rand(schub(d,.4,1.5),.02,.01),1.6,0,.3); dazu(STURZ,rand(fallen(d*.55,2400,300)),.9,0,.6); dazu(STURZ+d*.5,rand(steigen(d*.5-.09,90,2600,1.3)),1.4,0,.5); q=STURZ+.05; n=0
while q<ZU-.14: x=(q-STURZ)/d; l=.17*(1-x)+.06; dazu(q,rand(streich(l*.95,(fd(n%8,174.61),fd(n%8,87.31)),1.,2000+2600*x),.004,.02),1.2+.8*x,.3*(-1)**n,.4); dazu(q,taiko(58,.3),.5+.7*x,0,.3); q+=l; n+=1
seech(STURZ+.4,d-.52,(174.61,233.08,277.18,349.23),1.5,7.)
# Durchbohrt: die größte Explosion des Jahres
knall(ZU,1.8,3.4); dazu(ZU,bumm(75,17,3.6,1.2,1.3),2.5,0,.7); dazu(ZU,filt(rausch(2.2),[120,2600],"band")*np.exp(-T(2.2)*1.8),2.2,0,1.); treffer(ZU+.01,(87.31,174.61,261.63,349.23,440,523.25),1.4,2.2); knister(ZU+.25,STADT-ZU,1.3,0,150); [boeller(ZU+.18+.09*i,.6,(-1)**i*.8,1,0) for i in range(10) if .18+.09*i<STADT-ZU]
seech(ZU+.05,STADT-ZU,(349.23,440,523.25,698.46),1.7,7.)
# Zurück in der Stadt
for i,z in enumerate((-.10,.16,.28,.40,.50)): boeller(STADT+z,.95-.08*i,(0,-.7,.7,-.4,.5)[i],0,0)
d=VOGEL-STADT; dazu(STADT,rand(filt(rausch(d+1.),[500,2600],"band")*(1+.5*np.sin(2*np.pi*7*T(d+1.))),.1,.6),.5,0,1.); dazu(STADT+.1,rand(steigen(VOGEL-STADT+.35,110,1300,1.4)),.9,0,.7); wirbel(STADT+.15,VOGEL+.42,.15,.8)
# Der Feuervogel, dazu die alte Neujahrsweise im vollen Orchester
A=VOGEL+.24; Q=(LANDEN-.05-A)/9.
knall(VOGEL+.5,.9,2.); dazu(VOGEL+.42,bruell(1.1,210),1.0,0,1.4); dazu(VOGEL+.45,pfiff(.8,1900,1100),.6,0,1.6)
weise(A,Q,AULD,lambda n,l: horn(fd(n,174.61),l*1.05,1.),1.35,.2,.9); weise(A,Q,AULD,lambda n,l: blech(fd(n,349.23),l),.95,-.2,.9); weise(A,Q,AULD,lambda n,l: stimmen(l*1.08,(fd(n,349.23),fd(n,698.46)),7.),1.1,0,1.2)
for i,ak in enumerate(((0,2,4),(4,6,8),(0,2,4),(3,5,7))): dazu(A+Q*(1+2*i),streich(2*Q,[fd(n,174.61) for n in ak]+[fd(ak[0],87.31)],1.,3400),1.25,0,.9)
marsch(A+Q,LANDEN-.15,Q,1.); [dazu(A+Q*(1+.25*i),glocke(fd((0,4,7,9)[i%4],1396.9),.9),.18,(-1)**i*.7,1.5) for i in range(32)]
for z in(VOGEL+.5,SCHWEIF+.02,SCHWEIF+.38,SCHWEIF+.78): dazu(z,rand(zisch(.42,60,900,.4)),2.2,0,.5); dazu(z+.12,bumm(60,30,.6,.3,1.4),1.2,0,.4)
knister(SCHWEIF+.2,JAHR-SCHWEIF+1.2,1.,0,110); [boeller(JAHR+.02+.08*i,.55,(-.6,-.2,.2,.6)[i],0,0) for i in range(4)]; [boeller(JAHR+.40+.12*i,.5,(-1)**i*.8,i%2,0) for i in range(6)]
# Landung im Schnee, die Weise klingt leise aus
z=LANDEN+.20; dazu(LANDEN-.12,rand(zisch(.34,2600,260,.8)),1.2,0,.4); knall(z,.85,1.4); dazu(z,filt(rausch(.7),[600,5000],"band")*np.exp(-T(.7)*7),1.5,0,.5); dazu(z,stahl(1.2,1396.9,1.),.6,.2,1.)
E=z+.12; Q2=(DAUER-.62-E)/7.2; [dazu(E+zz*Q2,celesta(fd(n,698.46),1.6),.95,.1,1.4) for zz,n,l in ULD2]; [dazu(E+zz*Q2,floe(fd(n,349.23),l*Q2,.3),.85,-.2,1.3) for zz,n,l in ULD2]; dazu(E,pad(DAUER-E-.3,(174.61,261.63,349.23,440),2400),1.2,0,1.1); marsch(E,DAUER-.6,Q2,.45)
[boeller(LANDEN+.30+.17*i,.34,(-1)**i*.7,i%2,.0) for i in range(2,13)]; [dazu(E+.25+.35*i,rand(floe(520-45*i,.16,.6),.01,.05),.4,(-1)**i*.6,.8) for i in range(4)]
treffer(DAUER-.5,(87.31,174.61,261.63,349.23,440),1.2,.5); dazu(DAUER-.5,taiko(56,.5),1.5,0,.5); dazu(DAUER-.5,glocke(1396.9,.6),.8,0,.8)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=np.interp(np.arange(N)/R,[0,GRIFF-.05,GRIFF,GRIFF+.8,AUS-.1,AUS,WOLKEN-.02,WOLKEN+.5,STURZ,ZU-.1,ZU,LANDEN+.3,LANDEN+.8,DAUER-.55,DAUER-.5],[.34,.42,1,.5,.95,1,1,.55,.6,1.05,1.35,1.,.62,.62,1.1])[:,None]   # Dynamik
M*=duck(GRIFF-.05,GRIFF-.004,.25)*duck(AUS-.05,AUS-.004,.2)*duck(NULL-.09,NULL-.004,.08)*duck(ZU-.10,ZU-.004,.04)*duck(LANDEN+.13,LANDEN+.196,.4)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/mitternachtsfeuer.mp3"],check=True); os.remove(w)
    print("Griff",round(GRIFF,2),"Null",round(NULL,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
