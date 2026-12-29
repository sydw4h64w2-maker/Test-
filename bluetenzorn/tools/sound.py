# Erzeugt den Soundtrack sound/bluetenzorn.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
def harfe(i,d=2.2,b=293.66): x=zupf(cd(i,b),d,.75); y=.35*zupf(cd(i,b)*2.002,d*.7,.9); x[:len(y)]+=y; return x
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
SAAT,KEIM,WACHS,MAUL,SCHNAPP,MAMPF,SPUCK,SONNE,STRAHL,FEST,ZWERG,STILL,MOLL,SCHILD,KOMMT,HAPS,SCHLUSS,RUELPS=(echt(x) for x in(2.55,3.40,4.35,5.45,6.35,6.75,7.45,8.00,9.30,10.60,11.65,12.80,13.35,14.00,14.70,15.35,15.95,16.85))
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
cm=lambda i,b=130.81: b*2**(((0,2,3,5,7,8,11)[i%7]+12*(i//7))/12)                              # c-Moll harmonisch
am=lambda i,b=110.: b*2**(((0,2,3,5,7,8,10)[i%7]+12*(i//7))/12)                              # a-Moll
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
def plopp(f=420,d=.13): t=T(d); return np.sin(2*np.pi*np.cumsum(f*(1+2.2*(t/d)**1.6))/R)*np.exp(-t*20)*np.minimum(t/.003,1)*1.2+filt(rausch(d),[1500,6000],"band")*np.exp(-t*200)
def klatsch(g=1.): t=T(.16); return filt(rausch(.16),[900,4800],"band")*(np.exp(-t*190)+.8*np.exp(-np.abs(t-.011)*260)+1.*np.where(t>.02,np.exp(-(t-.02)*34),0))*3.*g
def flattern(d,g=1.,r=17): t=T(d); return filt(rausch(d),[250,2600],"band")*np.clip(np.sin(2*np.pi*r*t),0,1)**1.5*3.*g*np.minimum(t/.02,1)*np.minimum((d-t)/.05,1)
def pauke(f=65.41,g=1.): t=T(1.1); p=f*(1+.5*np.exp(-t*40)); return (np.sin(2*np.pi*np.cumsum(p)/R)+.5*np.sin(2*np.pi*np.cumsum(p*1.5)/R)*np.exp(-t*4)+filt(rausch(1.1),900)*np.exp(-t*50)*1.5)*np.exp(-t*3.6)*1.5*g
gd=lambda n,b=196.: b*2**(n/12)                                                                    # Halbtöne über G
def marimba(n,d=.5): f=gd(n,392.); t=T(d); return (np.sin(2*np.pi*f*t)*np.exp(-t*8)+.45*np.sin(2*np.pi*f*3.93*t)*np.exp(-t*26)+.15*np.sin(2*np.pi*f*9.2*t)*np.exp(-t*60)+filt(rausch(d),[800,3000],"band")*np.exp(-t*220)*.8)*.9
def uke(ns,d=.4,g=1.):                                                                             # Ukulele, von unten nach oben angeschlagen
    x=np.zeros(int((d+.1)*R))
    for k,n in enumerate(ns): y=zupf(gd(n,392.),d,.55); m=int(.011*k*R); e=min(m+len(y),len(x)); x[m:e]+=y[:e-m]*.5
    return x*g
def knarz(d,f0,f1,g=1.):                                                                           # Pflanze wächst: Dehnen und Knacken
    t=T(d); f=np.geomspace(f0,f1,len(t))*(1+.10*np.sin(2*np.pi*9*t)); c=np.cumsum(f)/R; p=(np.sin(2*np.pi*np.cumsum(np.geomspace(18,46,len(t)))/R)>.1)*1.; return rand(filt((2*(c%1)-1)*(.35+.65*p),[f0*1.5,4200],"band")*1.5*g+filt(knirsch(d,60,(400,3500))[:len(t)],3000)*.6*g,.02,.08)
def ruelps(d,g=1.):                                                                                # tief, flatternd, mit nassem Ende
    t=T(d); u=t/d; f=(74+22*np.sin(np.pi*u)-26*u)*(1+.05*np.sin(2*np.pi*31*t)); c=np.cumsum(f)/R; x=(2*(c%1)-1)*(.45+.55*np.abs(np.sin(2*np.pi*np.cumsum(27-9*u)/R)))+rausch(d)*.18
    return np.tanh((filt(x,[260+0,620],"band")*2.2+filt(x,[800,1500],"band")*1.3+filt(x,190)*1.5)*2)*np.minimum(t/.02,1)*np.clip((1-u)/.18,0,1)*g
def kauen(g=1.): d=.24; t=T(d); return (knirsch(d,130,(250,3200))[:len(t)]*np.exp(-t*7)*1.6+ton(120-300*t,d)*np.exp(-t*16)*1.1+filt(rausch(d),[600,2200],"band")*np.exp(-np.abs(t-.12)*40)*1.2)*g
def giessen(d,g=1.):                                                                               # Wasser aus der Brause
    r=np.random.default_rng(3); t=T(d); x=filt(rausch(d),[1800,9000],"band")*.55*(1+.4*np.sin(2*np.pi*13*t))
    for _ in range(int(46*d)): z=r.uniform(0,max(d-.1,.01)); y=tropfton(r.uniform(700,2200),.09); k=int(z*R); e=min(k+len(y),len(x)); x[k:e]+=y[:e-k]*r.uniform(.2,.6)
    return rand(x,.04,.08)*g
def biene(d,f=215): t=T(d); return filt(saege(f*(1+.05*np.sin(2*np.pi*3*t)),d,3,.006),[200,2600],"band")*np.sin(np.pi*t/d)*.6
def zwitsch(z,g=1.,p=0.): [dazu(z+.09*k,rand(pfiff(.07,2600+500*(k%2),4200-600*(k%2)),.005,.02),.35*g,p,.7) for k in range(4)]
def gruppe(a,b,akk,g=1.,sch=.15,schwer=0):                                                         # fröhliche Gartenkapelle (Animationszeit)
    k=0; q=a
    while q<b-.02:
        z=echt(q); d=echt(min(q+sch,b))-z; ak=akk[(k//4)%len(akk)]
        if k%2==0: dazu(z,kontra(gd(ak[0]-24),d*1.7),1.25*g,0,.08)
        else: dazu(z,uke(ak,d*1.6),1.15*g,-.35,.3)
        dazu(z,hat(.04),.42*g,.4,.1)
        if schwer:
            if k%2==0: dazu(z,kick(1.),1.35*g,0,.1)
            if k%4==2: dazu(z,snare(.9),1.2*g,.1,.3)
        elif k%4==2: dazu(z,klatsch(.5),.8*g,.2,.3)
        q+=sch; k+=1
G_,C_,D_,E_=(0,4,7,12),(5,9,12,17),(7,11,14,19),(-3,0,4,9)
def leise(liste,spiel,g,p=0.,h=.4): [dazu(echt(q),spiel(n),g,p,h) for q,n in liste]
# Morgen im Garten: Vögel, Biene, Marimba
zwitsch(.05,1.,-.5); zwitsch(.62,.8,.6); zwitsch(1.2,.6,-.2); dazu(0,biene(1.1),.7,.5,.3); gruppe(0,1.20,(G_,C_),1.); leise([(.0,12),(.15,16),(.30,19),(.45,16),(.60,21),(.75,19),(.90,16),(1.05,14)],marimba,1.5,.25)
dazu(1.20,rand(zisch(.5,400,5000,.7)),1.,0,.5); dazu(1.40,glocke(2349,.9),1.,.2,1.); dazu(1.35,steigen(GRIFF-1.35,200,1600,1.5),.8,0,.5); [dazu(1.35+.055*k,marimba(12+2*k,.2),1.1,-.4+.09*k,.4) for k in range(9)]
# Zauberwasser im hohen Bogen, dann packen die Ranken zu
dazu(GRIFF-.02,rand(pfiff(.36,900,2600)),.7,0,.6); dazu(GRIFF,giessen(.75),1.8,0,.4); [dazu(GRIFF+.03*k,glocke(gd((0,4,7,12,16,19,24,28)[k],784.),.5),.55,-.4+.1*k,.8) for k in range(8)]
z=GRIFF+.34; knall(z,.9,1.4); dazu(z,knarz(.9,90,620),2.,-.2,.5); [dazu(z+.05*k,knarz(.4,140+30*k,700+90*k),.9,-.6+.3*k,.4) for k in range(5)]; dazu(z,sum(blech(gd(n-12),.5) for n in(0,3,6)),1.0,0,.6); [dazu(echt(2.55+.10*k),knirsch(.12,120,(400,3000)),1.2,-.5+.12*k,.3) for k in range(8)]
[dazu(echt(2.45+.15*k),kontra(gd((0,1)[k%2]-24),.14),1.4,0,.1) for k in range(6)]; [dazu(echt(2.45+.15*k),geige(gd((0,1)[k%2]),.13),.9,.3,.3) for k in range(6)]; dazu(SAAT+.1,schub(.6,.8,.2),.7,0,.4)
# Ein Samen, ein bisschen Wasser … plopp
leise([(3.44,12),(3.59,16),(3.74,14),(3.89,19)],marimba,1.5,.2,.5); dazu(KEIM+.24,plopp(300),1.5,0,.3); dazu(KEIM+.40,giessen(.46),1.5,-.1,.3); dazu(KEIM+.64,plopp(620,.16),2.6,.1,.5); dazu(KEIM+.68,glocke(1568,.7),1.,.1,.8); dazu(WACHS-.17,wirbel and rand(ton(52+30*np.linspace(0,1,int(.16*R)),.16)),1.4,0,.3)
# WACHS! Die Bohnenranke schießt in den Himmel
knall(WACHS,1.6,2.2); d=MAUL-WACHS; dazu(WACHS,knarz(d,70,900),2.2,0,.5); dazu(WACHS,knarz(d,110,1500),1.3,.4,.5); dazu(WACHS,steigen(d,90,2400,1.1),1.2,0,.6); dazu(WACHS,schub(d,1.4,.4),1.1,0,.4); [dazu(WACHS+.066*k,uke(((0,4,7,12),(5,9,12,17))[k//4%2],.2),1.0,-.4,.4) for k in range(15)]
[dazu(WACHS+.052*k,solo_(k) if False else marimba((0,4,7,12,16,19,24)[k%7]+12*(k//7)-5,.3),1.5,-.5+.05*k,.6) for k in range(20)]; [dazu(echt(4.35+.15*k),kick(1.),1.7,0,.15) for k in range(7)]; [dazu(echt(4.50+.30*k),snare(1.),1.3,.1,.3) for k in range(4)]; [dazu(WACHS+.2+.3*k,sum(blech(gd(n),.30) for n in((0,4,7),(5,9,12),(7,11,14))[k]),1.0,0,.6) for k in range(3)]
# Die Fliegenfalle bricht aus
knall(MAUL,1.9,2.6); dazu(MAUL,bumm(66,20,1.8,1.5,1.5),2.6,0,.5); dazu(MAUL+.12,bruell(.62,60),2.8,0,.7); dazu(MAUL+.12,bruell(.62,92),1.7,.2,.7); d=SCHNAPP-MAUL; dazu(MAUL,knirsch(.8,150,(150,2400)),1.6,0,.4); [dazu(echt(5.45+.15*k),sum(blech(gd(n-12),.13) for n in(0,1,7)),1.2,(-.3,.3)[k%2],.5) for k in range(6)]; [dazu(echt(5.45+.15*k),taiko(58),1.7,0,.4) for k in range(6)]
dazu(echt(5.95),rand(pfiff(.35,500,1800)),.7,-.3,.5); dazu(SCHNAPP-.36,steigen(.33,150,3000,1.4),1.3,0,.5); dazu(SCHNAPP-.34,rand(zisch(.33,200,6000,.9)),1.4,0,.4)
# SCHNAPP! Kauen.
knall(SCHNAPP,1.4,1.6); dazu(SCHNAPP,klatsch(2.),3.,0,.3); dazu(SCHNAPP,bumm(140,40,.6,1.6,1.5),2.4,0,.3); dazu(SCHNAPP,klick(),2.5,0,.3); [dazu(MAMPF-.06+.126*k,kauen(1.),2.6,(-.25,.25)[k%2],.2) for k in range(5)]; [dazu(echt(6.60+.15*k),kontra(gd((0,-1,0,3,1)[k%5]-24),.16),1.5,0,.1) for k in range(5)]; [dazu(echt(6.60+.15*k),besen(.12),.9,.3,.1) for k in range(5)]
dazu(SPUCK-.17,rand(ton(90+240*np.linspace(0,1,int(.16*R))**2,.16)),1.8,0,.3); knall(SPUCK,1.0,1.4); dazu(SPUCK,plopp(170,.3),4.,0,.4); dazu(SPUCK,ruelps(.3,.8),1.8,0,.4); dazu(SPUCK+.05,rand(pfiff(.45,400,2600)),1.1,0,.7)
# Die Sonnenblume geht auf
d=8.7-8.0; dazu(SONNE,chor(1.0,(196.,246.9,293.7,392.)),1.6,0,1.4); dazu(SONNE,streich(1.0,(196.,293.7,392.,493.9)),1.5,0,.9); dazu(SONNE,knarz(.4,120,800),1.3,0,.4); [dazu(SONNE+.22+.024*k,glocke(gd((0,4,7,11,12,16,19,23,24)[k%9]+12*(k//9),392.),.8),.75,-.6+.08*k,1.) for k in range(16)]; [dazu(SONNE+.22+.024*k,klatsch(.3),.6,-.6+.08*k,.3) for k in range(16)]; dazu(SONNE,pauke(98.,1.2),1.6,0,.6); dazu(SONNE+.36,pauke(98.,1.2),1.8,0,.6)
dazu(SONNE+.4,sum(horn(gd(n-12),.5) for n in(0,7,12)),1.0,0,.8); d=STRAHL-echt(8.55); dazu(echt(8.55),steigen(d,70,3400,1.3),1.7,0,.6); dazu(echt(8.55),schub(d,.2,2.2),1.4,0,.5); dazu(echt(8.55),chor(d,(196.,261.6,293.7,392.)),1.5,0,1.2); wirbel(echt(8.6),STRAHL-.03,.3,1.4)
# Der Sonnenstrahl
d=ZU-STRAHL; knall(STRAHL,1.5,2.0); t=T(d+.35); dazu(STRAHL,rand(np.tanh(3*sum(saege(f,d+.35,5,.012) for f in(98.,196.,294.)))*(1+.4*np.sin(2*np.pi*38*t))*.6,.004,.1),1.7,0,.5); dazu(STRAHL,rand(np.sin(2*np.pi*np.cumsum(np.geomspace(2600,700,len(t)))/R)*.5,.004,.1),1.2,.2,.6); dazu(STRAHL,schub(d+.2,1.6,2.2),1.6,0,.4)
# Einschlag: eine Blume aus Licht
knall(ZU,2.3,3.2); dazu(ZU,bumm(74,15,2.6,1.5,1.6),2.9,0,.6); [dazu(ZU,sum(blech(gd(n),1.1) for n in(0,4,7,12)),1.3,p,.9) for p in(-.5,.5)]; dazu(ZU,chor(1.6,(196.,246.9,293.7,392.,587.3)),2.,0,1.4); [dazu(ZU+.10+.045*k,glocke(gd((24,28,31,35,36,40,43)[k%7],392.),.9),.7,(-.7,.7,-.3,.3)[k%4],1.) for k in range(22)]; dazu(ZU+.2,pauke(98.,1.2),1.6,0,.6)
# Alles blüht auf: die Kapelle spielt groß
z=FEST+.14; knall(z,.9,1.2); gruppe(10.74,11.62,(G_,C_,D_),1.25,.15,1); [dazu(FEST+.16+.040*k,plopp(420+38*(k%9),.10),1.0,-.8+.08*k,.3) for k in range(20)]; [dazu(echt(q),sum(blech(gd(n+m),l) for m in(0,4,7)),1.15,0,.6) for q,n,l in((10.74,0,.26),(11.04,5,.13),(11.19,5,.13),(11.34,7,.26))]; leise([(10.74,19),(10.89,24),(11.04,21),(11.19,24),(11.34,26),(11.49,23)],marimba,1.7,.3)
# Fünf Gartenzwerge
for k in range(5): z=echt(ZW:=11.65+.10*(k+1)); dazu(z,bumm(210,90,.2,1.3,1.2),1.7,.5-.25*k,.3); dazu(z,marimba((0,4,7,12,16)[k],.4),2.,.5-.25*k,.4); dazu(z-.12,rand(pfiff(.12,2200,900)),.5,.5-.25*k,.3)
[dazu(echt(12.24+.15*k),uke((G_,D_,G_)[k],.3),1.2,-.2,.4) for k in range(3)]; dazu(echt(12.54),sum(blech(gd(n),.22) for n in(0,4,7,12)),1.1,0,.6); dazu(echt(12.54),pauke(98.,1.),1.5,0,.4)
# Ruhe im Garten. Dann rumpelt die Erde.
zwitsch(STILL+.08,.8,.5); dazu(STILL+.05,biene(.5,240),.5,-.5,.4); [dazu(MOLL-.30+.07*k,knirsch(.10,150,(120,1500)),1.5+.2*k,.3,.2) for k in range(4)]; dazu(MOLL,plopp(200,.25),3.6,.2,.4); dazu(MOLL,bumm(150,50,.4,1.3,1.3),1.6,.2,.3); dazu(MOLL,platsch(.35)*.5,.8,.2,.3)
[dazu(echt(13.60+.10*k),kontra(gd((0,2,3,2)[k]-24),.10),1.4,.2,.1) for k in range(4)]; dazu(SCHILD,bumm(180,60,.3,1.5,1.3),2.2,.4,.3); dazu(SCHILD,klick(),2.2,.4,.3); dazu(SCHILD+.04,ton(290+30*np.sin(2*np.pi*34*T(.4)),.4)*np.exp(-T(.4)*8),1.,.4,.4); dazu(SCHILD+.16,rand(pfiff(.16,2300,2500)),1.4,.2,.5); dazu(SCHILD+.36,rand(pfiff(.24,2300,2500)),1.4,.2,.5)
# Ein Schatten …
d=HAPS-KOMMT; dazu(KOMMT-.02,knarz(.55,60,170),1.6,0,.6); [dazu(KOMMT+.02+.15*k,sum(kontra(gd(n-24+k),.16) for n in(0,1)),1.4,0,.3) for k in range(4)]; dazu(KOMMT+.10,bruell(.4,48),1.0,0,.6); dazu(KOMMT+.42,plopp(900,.16)[::-1],2.,.2,.3); dazu(HAPS-.14,rand(zisch(.13,300,7000,.9)),1.3,0,.3)
dazu(HAPS,klatsch(2.),3.,0,.3); dazu(HAPS,bumm(150,45,.5,1.6,1.5),2.5,0,.3); [dazu(HAPS+.12+.125*k,knirsch(.14,190,(700,5200)),1.9,(-.2,.2)[k%2],.2) for k in range(4)]
# Schlussbild: Ritt auf der Fliegenfalle
knall(SCHLUSS,.8,1.2); gruppe(15.95,16.62,(G_,C_),1.25,.15,1); leise([(15.95,24),(16.10,23),(16.25,19),(16.40,21),(16.55,23)],marimba,1.7,.3); [dazu(echt(q),sum(blech(gd(n+m),l) for m in(0,4,7)),1.1,0,.6) for q,n,l in((15.95,0,.28),(16.25,5,.13),(16.40,5,.13))]; dazu(SCHLUSS,giessen(DAUER-SCHLUSS-.05),.8,0,.3)
dazu(RUELPS-.20,rand(ton(80+120*np.linspace(0,1,int(.18*R))**2,.18)),1.5,0,.3); dazu(RUELPS,ruelps(.85,1.),4.2,0,.5); dazu(RUELPS,bumm(90,40,.7,.8,1.3),1.6,0,.4); dazu(RUELPS+.70,klick(),1.6,-.4,.3); dazu(RUELPS+.70,bumm(180,60,.25,1.4,1.3),1.4,-.4,.3)
dazu(DAUER-.42,uke(D_,.16),1.4,-.2,.3); dazu(DAUER-.28,uke(G_,.26),1.8,-.2,.3); dazu(DAUER-.28,sum(blech(gd(n),.24) for n in(0,4,7,12)),1.2,0,.4); dazu(DAUER-.28,pauke(98.,1.)[:int(.27*R)]*np.linspace(1,0,int(.27*R)),1.7,0,.2); dazu(DAUER-.14,rand(pfiff(.10,3000,4200)),.5,.4,.3)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=np.interp(np.arange(N)/R,(0,GRIFF-.05,GRIFF+.34,KEIM-.05,KEIM+.1,WACHS-.1,WACHS,MAUL,SCHNAPP,MAMPF,SPUCK,SONNE,STRAHL-.05,STRAHL,ZU-.05,ZU,FEST,ZWERG,STILL-.02,STILL+.1,MOLL,KOMMT,HAPS,SCHLUSS,RUELPS-.1,RUELPS,DAUER),(.85,.8,1.05,.95,1.2,1.2,1.1,1.15,1.15,1.,1.05,1.05,1.05,1.15,.9,1.35,1.05,1.05,1.1,1.3,1.3,1.15,1.1,1.05,1.,1.35,1.1))[:,None]
M*=duck(WACHS-.05,WACHS-.004,.12)*duck(MAUL-.06,MAUL-.004,.12)*duck(SCHNAPP-.04,SCHNAPP-.004,.12)*duck(STRAHL-.06,STRAHL-.004,.10)*duck(ZU-.12,ZU-.004,.04)*duck(RUELPS-.03,RUELPS-.004,.2)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/bluetenzorn.mp3"],check=True); os.remove(w)
    print("Griff",round(GRIFF,2),"Schnapp",round(SCHNAPP,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
