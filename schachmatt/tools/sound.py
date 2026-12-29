# Erzeugt den Soundtrack sound/schachmatt.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
KOENIG,TURM,LAEUFER,SPRINGER,SCHACH,LAUF,KROENUNG,RIESE,HIEB,FAELLT,MANN,HELD,PICKT,KLAUT,SCHLUSS=(echt(x) for x in(2.50,4.08,5.10,6.48,7.04,7.36,8.80,9.30,10.04,10.95,12.00,13.05,13.95,14.72,15.95))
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
def boing(f=110,d=.5,g=1.):                                # Gummifeder: Ton federt nach oben
    t=T(d); p=f*(1+1.5*np.clip(t/.16,0,1)**.7)*(1+.16*np.sin(2*np.pi*21*t)*np.exp(-t*4)); c=2*np.pi*np.cumsum(p)/R; return np.tanh((np.sin(c)+.5*np.sin(2*c)+.3*np.sin(3.01*c))*1.4)*np.exp(-t*5.5)*np.minimum(t/.004,1)*g
def plopp(f=420,d=.13): t=T(d); return np.sin(2*np.pi*np.cumsum(f*(1+2.2*(t/d)**1.6))/R)*np.exp(-t*20)*np.minimum(t/.003,1)*1.2+filt(rausch(d),[1500,6000],"band")*np.exp(-t*200)
def klatsch(g=1.): t=T(.16); return filt(rausch(.16),[900,4800],"band")*(np.exp(-t*190)+.8*np.exp(-np.abs(t-.011)*260)+1.*np.where(t>.02,np.exp(-(t-.02)*34),0))*3.*g
def trompete(f,d,g=1.): t=T(d); c=2*np.pi*np.cumsum(f*(1+.008*np.sin(2*np.pi*5.6*t)*np.clip(t/.2,0,1)-.03*np.exp(-t*40)))/R; return filt(np.tanh(sum(np.sin(k*c)/k**.55 for k in range(1,12))*.9),[300,5200],"band")*np.minimum(t/.018,1)*np.minimum((d-t)/.05,1)*.62*g
def cembalo(f,d=.6,g=1.):                                  # Cembalo: gezupfte Saite, Oktave, Kielgeräusch
    y=zupf(f,d,.98); y2=zupf(f*2.002,d,.98); m=min(len(y),len(y2)); t=np.arange(m)/R; return filt((y[:m]+.7*y2[:m])*(1+.0*t)+filt(rausch(m/R+.01)[:m],[2500,9000],"band")*np.exp(-t*300)*1.2,260,"high")*1.3*g
def pauke(f=65.41,g=1.): t=T(1.1); p=f*(1+.5*np.exp(-t*40)); return (np.sin(2*np.pi*np.cumsum(p)/R)+.5*np.sin(2*np.pi*np.cumsum(p*1.5)/R)*np.exp(-t*4)+filt(rausch(1.1),900)*np.exp(-t*50)*1.5)*np.exp(-t*3.6)*1.5*g
def marmorschub(d,g=1.):                                   # Stein gleitet auf Stein
    t=T(d); x=filt(rausch(d),[90,1100],"band")*(1+.7*np.sin(2*np.pi*31*t)*np.sin(2*np.pi*7*t))+.6*filt(rausch(d),[2200,5200],"band"); return x*np.minimum(t/.06,1)*np.minimum((d-t)/.05,1)*1.9*g
def stein(g=1.,f=180): t=T(.3); return (np.sin(2*np.pi*f*t)*np.exp(-t*30)+.7*np.sin(2*np.pi*f*2.76*t)*np.exp(-t*42)+.5*np.sin(2*np.pi*f*5.1*t)*np.exp(-t*60)+filt(rausch(.3),[900,6000],"band")*np.exp(-t*120)*1.4)*1.6*g
def gurren(d=.55,f=330): t=T(d); p=f*(1+.22*np.sin(np.pi*np.clip(t/d,0,1))+.035*np.sin(2*np.pi*24*t)); c=2*np.pi*np.cumsum(p)/R; return (np.sin(c)+.35*np.sin(2*c)+.12*np.sin(3*c))*(.65+.35*np.sin(2*np.pi*24*t))*np.minimum(t/.06,1)*np.minimum((d-t)/.12,1)
def flattern(d,g=1.,r=17): t=T(d); return filt(rausch(d),[250,2600],"band")*np.clip(np.sin(2*np.pi*r*t),0,1)**1.5*3.*g*np.minimum(t/.02,1)*np.minimum((d-t)/.05,1)
def ticktack(a,b,B,g=1.):
    q=a; k=0
    while q<b-.02: dazu(q,tick(k%2),g,.25*(-1)**k,.6); dazu(q,stein(.18,900 if k%2 else 700),g*.6,.25*(-1)**k,.5); q+=B; k+=1
def lauf(a,b,von,n,g=1.,spr=1): [dazu(a+(b-a)*k/n,cembalo(cm(von+spr*k,261.63),.35),g,-.4+.8*k/n,.6) for k in range(n)]
def akkord(z,n,d,g=1.):                                    # volles Orchester auf einem Schlag
    fs=tuple(cm(k,65.41) for k in n); dazu(z,streich(d,tuple(f*2 for f in fs)),1.1*g,-.2,.9); [dazu(z,horn(f*2,d,1.),.55*g,.2,.9) for f in fs[:3]]; dazu(z,chor(d,tuple(f*4 for f in fs)),1.0*g,0,1.2); dazu(z,pauke(fs[0]),1.8*g,0,.5); [dazu(z+.012*k,cembalo(cm(q,130.81),.7),.7*g,-.4+.2*k,.6) for k,q in enumerate(n)]
# eigenes Thema: feierlich, punktiert
THEMA=((0,0,1.5),(1.5,2,.5),(2,4,1.5),(3.5,3,.5),(4,2,1),(5,1,1),(6,6,1),(7,1,1),(8,0,1.5),(9.5,4,.5),(10,7,1.5),(11.5,8,.5),(12,9,1),(13,8,1),(14,7,2))
def satz_(a,B,noten,g=1.,o=0): lied(a,B,noten,lambda n,l: trompete(cm(n+o,261.63),l*.93),1.0*g,.15,.9); lied(a,B,noten,lambda n,l: geige(cm(n+o,523.25),l*1.02,4600),.75*g,-.25,.9); lied(a,B,noten,lambda n,l: cembalo(cm(n+o,523.25),max(l,.3)),.6*g,.3,.6)
def puls(a,b,B,bass_,g=1.):                                # treibende Sechzehntel
    q=a; k=0
    while q<b-.02:
        n=bass_[(k//8)%len(bass_)]; dazu(q,cembalo(cm(n+(0,2,4,2)[k%4],130.81),.25),.62*g,-.35 if k%2 else .35,.4); dazu(q,geige(cm(n+(0,4,7,4)[k%4],130.81),B*.9,2600),.50*g,-.3,.5)
        if k%4==0: dazu(q,kontra(cm(n,65.41),B*3.6),1.4*g,0,.2)
        if k%8==0: dazu(q,pauke(cm(n,65.41)),1.2*g,0,.4)
        q+=B; k+=1
# Flug zum Brett: Cembalo, Chor, die Uhr tickt
ticktack(.02,1.14,.26,1.3); dazu(0,chor(1.35,(130.8,196.,311.1,523.25)),1.2,0,1.4); lied(.03,.13,((0,7,1),(1,9,1),(2,11,1),(3,10,1),(4,9,1),(5,8,1),(6,7,2)),lambda n,l: cembalo(cm(n,261.63),.5),1.2,.1,.8); dazu(.02,pauke(65.41),1.2,0,.6); dazu(.02,streich(1.3,(130.8,196.,311.1)),.8,-.2,1.)
dazu(1.18,rand(filt(rausch(.35),[2500,9000],"band")*np.linspace(.2,1.2,int(.35*R))[:len(rausch(.35))]),.9,.2,.6); dazu(1.40,glocke(1568,1.4),1.,.2,1.2); dazu(1.42,stahl(.8,1900),.8,.2,.8); wirbel(1.25,GRIFF-.05,.08,.6); dazu(1.2,steigen(GRIFF-1.26,180,1300,1.6),.5,0,.6)
# Stich ins Brett, die Felder rollen als Welle davon
knall(GRIFF,1.1,1.6); dazu(GRIFF,stahl(.7,1200),1.6,0,.7); akkord(GRIFF+.01,(0,2,4,7),.55,1.0); [dazu(GRIFF+.05+.048*k,stein(1.1,150+16*k),1.2-.06*k,-.5+.1*k,.4) for k in range(11)]
[dazu(GRIFF+.33+.035*k,plopp(300+80*k),1.3,-.6+.3*k,.4) for k in range(5)]; [dazu(GRIFF+.36+.035*k,stein(.8,420),1.,-.6+.3*k,.3) for k in range(5)]
# Der schwarze König
d=TURM-KOENIG; dazu(KOENIG,bruell(1.0,46),2.4,0,.8); dazu(KOENIG,marmorschub(.95,1.3),1.8,0,.6); dazu(KOENIG,schub(.95,.3,2.2),1.9,0,.5); dazu(KOENIG,chor(1.0,(65.4,92.5,130.8,185.)),1.7,0,1.3); [dazu(KOENIG+.12*k,pauke(cm(-k%7,65.41) if False else 61.7),1.3+.08*k,0,.5) for k in range(8)]; dazu(echt(3.2),treff:=bumm(80,24,1.2,1.4,1.6),2.4,0,.7); [dazu(echt(3.2),horn(f,.42,1.3),1.2,.1,.9) for f in(65.41,92.5,130.8)]
# Turm: gleitet, rammt
z0=echt(3.48); dazu(z0,marmorschub(TURM-z0,1.4),2.2,.4,.5); lauf(z0,TURM-.03,0,8,.9); puls(z0,TURM-.03,(TURM-z0)/8,[0,4],.9)
knall(TURM,1.5,2.0); dazu(TURM,stein(2.,95),2.4,0,.6); akkord(TURM+.01,(0,2,4,7),.5,1.2); [dazu(TURM+.08+.06*k,stein(.9,rg.uniform(200,600)),.8,rg.uniform(-.7,.7),.4) for k in range(7)]
# Läufer: Diagonale, Lichtstrahl
z0=echt(4.46); z1=echt(4.84); dazu(z0,marmorschub(z1-z0,1.2),1.9,-.3,.5); puls(TURM+.42,LAEUFER-.04,(LAEUFER-TURM-.46)/8,[3,4],1.); dazu(z1,steigen(LAEUFER-z1,300,3600,1.3),1.,-.2,.6); lauf(z0,z1,4,7,.8)
knall(LAEUFER,1.0,1.4); t=T(.42); dazu(LAEUFER,rand(np.tanh(3*np.sin(2*np.pi*np.cumsum(520+30*np.sin(2*np.pi*60*t))/R)+1.4*np.sin(2*np.pi*np.cumsum(1040+0*t)/R))*.6+rausch(.42)*.3,.004,.08),1.5,.1,.7); akkord(LAEUFER+.01,(3,5,7,10),.45,1.1); dazu(LAEUFER,glocke(1244.5,1.2),1.1,0,1.)
# Springer: wiehert, zwei Sprünge, von oben
t=T(.36); z0=echt(5.55); dazu(z0,rand(np.tanh(2*np.sin(2*np.pi*np.cumsum(np.interp(t,(0,.08,.36),(700,1250,560))*(1+.10*np.sin(2*np.pi*17*t)))/R))*(.6+.4*np.sin(2*np.pi*17*t))+rausch(.36)*.15,.01,.06),1.,-.5,.9); z1=echt(5.66); z2=echt(6.02); dazu(z1,rand(zisch(.32,250,2800,.5)),1.5,-.4,.5); dazu(z2,stein(1.7,120),2.,-.3,.5); knall(z2,.5,.8); dazu(z2+.02,rand(zisch(.40,250,3600,.6)),1.8,-.2,.6); puls(LAEUFER+.40,SPRINGER-.04,(SPRINGER-LAEUFER-.44)/8,[5,6],1.); lauf(z2,SPRINGER-.02,4,8,1.)
knall(SPRINGER,1.6,2.0); dazu(SPRINGER,stein(2.,85),2.4,0,.6); akkord(SPRINGER+.01,(4,6,8,11),.5,1.25); [dazu(SPRINGER+.08+.05*k,stein(.8,rg.uniform(200,700)),.8,rg.uniform(-.7,.7),.4) for k in range(7)]
# Schach! Der Gegenschlag
z0=echt(6.80); dazu(z0,bruell(SCHACH-z0+.1,60),2.,0,.6); knall(SCHACH,1.9,2.6); dazu(SCHACH,bumm(70,18,1.6,1.5,1.6),2.6,0,.6); [dazu(SCHACH,horn(f,.32,1.4),1.3,0,.8) for f in(61.74,87.3,123.5,174.6)]; dazu(SCHACH,chor(.4,(246.9,349.2,415.3)),1.4,0,1.2); [dazu(SCHACH+.04+.035*k,stein(1.,rg.uniform(110,400)),1.1,rg.uniform(-.8,.8),.5) for k in range(8)]
# Acht Felder hinauf: jede Stufe ein Ton
for k in range(1,9):
    z=echt(7.36+.145*k); dazu(z,stein(1.3,200+24*k),1.6,(-1)**k*.3,.4); dazu(z,glocke(cm(k-1,523.25),.9),1.2,(-1)**k*.3,1.); dazu(z,trompete(cm(k-1,261.63),.14),1.1,.1,.7); dazu(z,pauke(65.41 if k%2 else 98.),1.4,0,.3); dazu(z,streich(.16,(cm(k-1,261.63),cm(k+1,261.63))),1.,-.2,.7)
    if k in(2,4,6): dazu(z+.17,bumm(100,34,.5,1.4,1.5),2.2,.4*(-1)**k,.4); dazu(z+.17,stein(1.6,110),1.6,.4*(-1)**k,.4)
puls(LAUF,echt(8.55),.0725,[0,0],1.1)
# Umwandlung
dazu(KROENUNG-.18,rand(pfiff(.2,500,2300)),.7,0,.8); knall(KROENUNG,.8,1.4); d=RIESE-KROENUNG; dazu(KROENUNG,chor(d+.3,(261.6,329.6,392.,523.25,659.3)),1.9,0,1.5); [dazu(KROENUNG+.022*k,harfe(k,1.4,261.63),.8,-.7+.1*k,1.) for k in range(14)]; [dazu(KROENUNG,horn(f,d+.1,1.2),1.,.1,1.) for f in(130.8,196.,261.6,329.6)]; dazu(KROENUNG,glocke(1046.5,2.),1.4,0,1.4); dazu(KROENUNG+.05,flattern(.3,.8,9),.9,0,.6)
# Das Schwert wächst
d=HIEB-RIESE; dazu(RIESE,steigen(d,90,2600,1.3),1.3,0,.6); dazu(RIESE,stahl(.9,1500),1.3,0,.9); dazu(RIESE+.1,orgel(65.41,d-.1),1.5,0,.9); dazu(RIESE+.1,orgel(98.,d-.1),1.2,0,.9); satz_(RIESE,d/4,((0,4,1),(1,7,1),(2,8,1),(3,9,1)),1.1); wirbel(RIESE+.05,HIEB,.10,1.); dazu(RIESE,schub(d,.2,2.4),1.7,0,.5); dazu(RIESE,chor(d,(261.6,392.,523.25)),1.3,0,1.2)
# Der Hieb in Zeitlupe, dann Stille und der Schnitt
d=ZU-HIEB; t=T(d-.06); dazu(HIEB,rand(filt(rausch(d-.06)*np.linspace(.2,1.4,len(t)),[160,5000],"band"),.05,.02),1.9,-.2,.5); dazu(HIEB,rand(np.sin(2*np.pi*np.cumsum(np.geomspace(1100,120,len(t)))/R)*.6,.05,.02),1.4,0,.6); dazu(HIEB,chor(d-.05,(196.,277.2,392.)),1.1,0,1.3); [dazu(HIEB+k*(d-.1)/3,filt(bumm(80,36,.3,1.3,1.4),600),1.8,0,.3) for k in range(3)]
knall(ZU,2.3,3.4); dazu(ZU,stahl(1.6,1400),2.4,0,1.1); dazu(ZU,stahl(1.6,2100),1.6,.2,1.1); dazu(ZU,bumm(72,15,2.8,1.5,1.6),2.9,0,.6); akkord(ZU+.01,(0,2,4,7),1.1,1.5); [dazu(ZU+.05+rg.uniform(0,.6),stein(1.,rg.uniform(140,600)),1.,rg.uniform(-.8,.8),.5) for k in range(14)]
# Er fällt auseinander
dazu(FAELLT-.18,knirsch(.5,120,(400,4200)),1.7,0,.4); dazu(FAELLT,glocke(523.25,2.2),1.5,0,1.3); dazu(FAELLT,marmorschub(.70,1.3),2.2,0,.6); t=T(.7); dazu(FAELLT,rand(np.sin(2*np.pi*np.cumsum(np.geomspace(300,55,len(t)))/R),.03,.03),1.8,0,.5); z=echt(11.67); knall(z,1.6,2.2); dazu(z,stein(2.,70),2.6,-.4,.6); dazu(z+.03,stein(2.,80),2.6,.4,.6); [dazu(z+.05+rg.uniform(0,.35),stein(1.,rg.uniform(120,700)),1.1,rg.uniform(-.9,.9),.5) for k in range(16)]
satz_(FAELLT+.05,.16,((0,7,1),(1,9,1),(2,11,2)),1.); dazu(FAELLT+.05,chor(.9,(261.6,329.6,392.,523.25)),1.2,0,1.3)
# Der Kasten
for k in range(5): z=echt(11.94+.10*(k+1)); dazu(z,stein(1.1,360+40*k),1.7,-.5+.25*k,.3); dazu(z,klatsch(.4),.6,-.5+.25*k,.2); dazu(z,cembalo(cm((0,2,4,6,7)[k],523.25),.4),1.4,-.5+.25*k,.7)
z=echt(12.70); dazu(z-.16,rand(filt(rausch(.16),[300,1400],"band")*np.linspace(.2,1.2,int(.16*R))[:len(rausch(.16))]),1.1,0,.3); dazu(z,bumm(150,60,.4,1.5,1.4),2.6,0,.4); dazu(z,stein(1.6,240),1.8,0,.3); dazu(z+.09,klick(),1.6,.1,.3); lied(z+.10,.11,((0,7,.8),(1,4,.8)),lambda n,l: cembalo(cm(n,261.63),.4),1.2,0,.7)
# Die Taube
ticktack(HELD+.05,PICKT-.2,.24,.9); dazu(HELD,flattern(.46,1.2),1.8,.5,.5); dazu(HELD+.50,gurren(.32,340),1.9,.4,.5); lied(HELD+.10,.20,((0,0,.6),(1,2,.6),(2,4,.6),(3,3,.6)),lambda n,l: zupf(cm(n,130.81),.4,.5),1.6,-.2,.5)
dazu(PICKT-.05,klatsch(),1.3,.4,.3)
for k in range(6): z=echt(13.97+.105*k)+.12; dazu(z,stein(1.5,560-60*k),2.0,.5-.2*k,.4); dazu(z,cembalo(cm(9-2*k,261.63),.35),1.3,.5-.2*k,.6)
dazu(echt(14.70),stein(2.,140),2.3,-.4,.5); dazu(echt(14.70),bumm(120,50,.3,1.4,1.3),1.8,-.4,.3)
dazu(KLAUT-.20,flattern(.8,1.2),1.8,0,.5); dazu(KLAUT,rand(pfiff(.14,900,2200)),1.0,0,.5); dazu(KLAUT,glocke(1568,.7),1.,0,.8); t=T(.4); dazu(KLAUT+.12,blech(cm(4,130.81),.18),1.1,-.3,.5); dazu(KLAUT+.32,blech(cm(2,130.81),.26),1.1,-.3,.5)
z=echt(15.42); dazu(z,gurren(.30,360),2.2,0,.5); dazu(z+.24,gurren(.30,400),2.2,0,.5); lied(z,.12,((0,4,.8),(1,4,.4),(1.5,4,.4),(2,7,1.8)),lambda n,l: trompete(cd(n,261.63),l*.9,.7),1.0,.1,.7)
# Schluss in Dur: Festmusik, und die Uhr tickt weiter
E=SCHLUSS; n=16; Q=(DAUER-.52-E)/n; M_=((0,4,1.5),(1.5,5,.5),(2,6,1),(3,7,1),(4,9,1.5),(5.5,8,.5),(6,7,2),(8,5,1),(9,6,1),(10,7,1),(11,8,1),(12,7,1),(13,6,1),(14,7,1.8))
lied(E,Q,M_,lambda n,l: trompete(cd(n,261.63),l*.93),1.2,.15,.9); lied(E,Q,M_,lambda n,l: geige(cd(n,523.25),l*1.02,4600),.9,-.25,.9); lied(E,Q,M_,lambda n,l: cembalo(cd(n,523.25),max(l,.3)),.8,.3,.6)
for k,(b_,q) in enumerate(((0,(0,2,4)),(3,(3,5,7)),(4,(4,6,8)),(0,(0,2,4)))): z=E+4*Q*k; dazu(z,streich(4*Q,tuple(cd(x,130.81) for x in q)),1.,-.2,.9); [dazu(z+2*Q*j,pauke(cd(b_ if j==0 else 4,65.41)),1.6,0,.4) for j in(0,1)]; dazu(z,chor(4*Q,tuple(cd(x,261.63) for x in q)),1.,0,1.2); dazu(z,kontra(cd(b_,65.41),4*Q),1.4,0,.2); [dazu(z+Q*j,snare(.7),.6,.1,.3) for j in(1,2,3,3.5)]
dazu(E,flattern(.36,1.),1.4,0,.4); dazu(E+.38,klatsch(.6),.8,0,.3); dazu(echt(16.6),gurren(.34,380),1.6,.1,.5); dazu(echt(17.0),gurren(.34,380),1.4,.1,.5)
akkord_=(65.41,130.8,196.,261.6,329.6,523.25,784.); treffer(DAUER-.48,akkord_,1.5,.45); dazu(DAUER-.48,pauke(65.41),2.,0,.3); dazu(DAUER-.48,stein(1.5,200),1.6,0,.3); dazu(DAUER-.46,glocke(1046.5,.5),1.1,0,.7); dazu(DAUER-.48,chor(.46,(261.6,329.6,392.,523.25)),1.5,0,.8)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=np.interp(np.arange(N)/R,(0,GRIFF-.05,GRIFF,KOENIG,TURM-.05,TURM,LAEUFER,SPRINGER,SCHACH,LAUF,KROENUNG,RIESE,HIEB,ZU-.05,ZU,FAELLT,MANN,HELD,PICKT,KLAUT,SCHLUSS,DAUER),(.8,.8,1.,.95,1.,1.15,1.1,1.2,1.2,1.,1.1,1.05,.85,.8,1.4,1.05,.9,.8,.95,.9,1.,1.))[:,None]
M*=duck(GRIFF-.06,GRIFF-.004,.15)*duck(TURM-.05,TURM-.004,.12)*duck(LAEUFER-.05,LAEUFER-.004,.12)*duck(SPRINGER-.05,SPRINGER-.004,.12)*duck(SCHACH-.06,SCHACH-.004,.08)*duck(KROENUNG-.05,KROENUNG-.004,.12)*duck(ZU-.13,ZU-.004,.03)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/schachmatt.mp3"],check=True); os.remove(w)
    print("Griff",round(GRIFF,2),"Turm",round(TURM,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
