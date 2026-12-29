# Erzeugt den Soundtrack sound/hoellenexpress.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
PFEIFT,SCOOP,SPRUNG,REIT,FRONT,QUER,STEHT,SCHUSS,SCHLAG,STURZ,MANN,HELD,ZIEHT,UMFALL,SCHLUSS=(echt(x) for x in(2.42,3.85,4.42,4.98,5.60,7.00,8.35,8.95,9.30,9.75,12.00,13.05,14.12,14.95,15.95))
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
def pfeifer(f,d):                                          # einsames Westernpfeifen mit Vibrato
    t=T(d); c=2*np.pi*np.cumsum(f*(1+.014*np.sin(2*np.pi*5.4*t)*np.clip(t/.18,0,1)-.09*np.exp(-t*20)))/R; return (np.sin(c)+.06*np.sin(2*c)+filt(rausch(d),[f*.92,min(f*1.3,15000)],"band")*.30)*np.minimum(t/.03,1)*np.minimum((d-t)/.05,1)*.7
def twang(f,d=.6,g=1.):                                    # Baritongitarre mit Tremolo und Federhall
    y=zupf(f,d,.9)+.6*zupf(f*1.003,d,.7); t=T(d+1); t=t[:len(y)] if len(t)>=len(y) else np.arange(len(y))/R
    return np.tanh(filt(y,4200)*(1-.35*(.5+.5*np.sin(2*np.pi*8.5*t)))*1.6)*g
def mundharmonika(f,d,g=1.):
    t=T(d); c=2*np.pi*np.cumsum(f*(1-.05*np.exp(-t*9)+.006*np.sin(2*np.pi*5.2*t)))/R; x=sum(np.sin(k*c)/k**.7*(1 if k%2 else .55) for k in range(1,9)); x+=.7*sum(np.sin(k*c*1.006)/k**.8 for k in range(1,6))
    return filt(x*(1+.35*np.sin(2*np.pi*5.2*t)),[450,3800],"band")*np.minimum(t/.06,1)*np.minimum((d-t)/.08,1)*.42*g
def trompete(f,d,g=1.): t=T(d); c=2*np.pi*np.cumsum(f*(1+.008*np.sin(2*np.pi*5.6*t)*np.clip(t/.2,0,1)-.03*np.exp(-t*40)))/R; return filt(np.tanh(sum(np.sin(k*c)/k**.55 for k in range(1,12))*.9),[300,5200],"band")*np.minimum(t/.018,1)*np.minimum((d-t)/.05,1)*.62*g
def dampf(d,g=1.,q=16): t=T(d); return filt(rausch(d),[350,4200],"band")*np.exp(-t*q)*np.minimum(t/.004,1)*2.6*g
def zugpfeife(d,g=1.,s=1.):                                # Dampfpfeife: vier schräge Töne, Luft
    t=T(d); w=(1-.07*np.exp(-t*9)-.10*np.clip((t-d+.16)/.16,0,1)**2)*s; x=sum(np.tanh(2*np.sin(2*np.pi*np.cumsum(f*w*(1+.003*np.sin(2*np.pi*7*t+k)))/R)) for k,f in enumerate((311.1,370.,466.2,554.4,622.3)))/5
    return (filt(x,[260,5000],"band")*1.2+filt(rausch(d),[900,7000],"band")*.45)*np.minimum(t/.05,1)*np.minimum((d-t)/.10,1)*1.5*g
def rattern(a,b,s0,s1,g=1.):                               # Auspuffschläge und Schienenstöße, werden schneller
    q=a; k=0
    while q<b-.03:
        x=(q-a)/(b-a); D=s0+(s1-s0)*x; dazu(q,dampf(min(D*1.4,.22),1.15 if k%4==0 else .75,22),g*(.7+.5*x),(-1)**k*.18,.25); dazu(q,bumm(96,48,.10,1.2,1.2),g*(.8 if k%4==0 else .35),0,.15)
        if k%4==2: dazu(q,stahl(.12,620),g*.30,.4,.2); dazu(q+D*.4,stahl(.12,540),g*.24,.4,.2)
        q+=D; k+=1
def galopp(a,b,B,akk,g=1.):                                # Reitender Rhythmus: Bass, Gitarre, Snare
    q=a; i=0
    while q<b-.03:
        A=akk[(i//8)%len(akk)]
        if i%4==0: dazu(q,kontra(am(A[0],55.),B*3),1.3*g,0,.2); dazu(q,kick(1.),1.1*g,0,.2)
        if i%4==2: dazu(q,snare(.9),.75*g,.1,.35)
        if i%4 in(0,2,3): [dazu(q+.006*k,twang(am(n,110.),.22,.7),.55*g,-.35+.2*k,.35) for k,n in enumerate(A[1])]
        dazu(q,filt(rausch(.05),[2600,8000],"band")*np.exp(-T(.05)*70),(.7 if i%4==0 else .4)*g,.4,.2); q+=B; i+=1
def peitsche(g=1.): t=T(.3); return (filt(rausch(.3),[1200,11000],"band")*np.exp(-t*60)*3.5+np.sin(2*np.pi*np.cumsum(np.geomspace(5200,500,len(t)))/R)*np.exp(-t*45)*1.2)*g
def schuss(g=1.): t=T(1.); return (filt(rausch(1.),[180,7000],"band")*np.exp(-t*24)*3.4+filt(rausch(1.),[120,1400],"band")*np.exp(-t*6)*.9+np.sin(2*np.pi*np.cumsum(60+190*np.exp(-t*30))/R)*np.exp(-t*11)*1.8)*g
def querschlaeger(d=.7): t=T(d); return np.sin(2*np.pi*np.cumsum(np.geomspace(3400,900,len(t))*(1+.05*np.sin(2*np.pi*26*t)))/R)*np.exp(-t*4.5)*np.minimum(t/.003,1)
def sporn(z,g=.6): [dazu(z+o,filt(glocke(f,.35),2500,"high"),g*q,.2,.4) for o,f,q in((0,3100,1),(.05,3700,.7),(.11,2900,.4))]
AK={"a":(0,(0,2,4,7)),"F":(-2,(-2,0,2,5)),"G":(-1,(-1,1,3,6)),"d":(3,(0,3,5,7)),"C":(2,(2,4,6,9))}
# eigenes Westernthema in a-Moll
THEMA=((0,4,1.5),(1.5,7,.5),(2,6,1),(3,4,1),(4,5,1.5),(5.5,4,.5),(6,2,2),(8,3,1.5),(9.5,4,.5),(10,5,1),(11,3,1),(12,4,3.6))
# Die Stadt im Abendrot: Pfeifen, Wüstenwind, Kirchenglocke
t=T(1.6); dazu(0,rand(filt(rausch(1.6),[250,900],"band")*(1+.5*np.sin(2*np.pi*1.3*t)),.2,.4),1.1,-.3,.9); lied(.05,.135,((0,4,1),(1,7,.8),(2,4,1),(3,7,.8),(4,6,4)),lambda n,l: pfeifer(am(n,440.),l),1.15,.1,1.4); dazu(.04,twang(am(0,55.),1.2),1.5,-.2,.9); dazu(.60,twang(am(-2,55.),.9),1.3,-.2,.9); dazu(.30,turmglocke(220.,1.6) if False else glocke(220.,1.8),.7,.5,1.4); [sporn(z,.45) for z in(.35,.80)]
# Das Lasso kreist
[dazu(1.18+.14*k,rand(zisch(.13,300,2200+200*k,.5)),1.4,(-1)**k*.6,.4) for k in range(5)]; dazu(1.16,twang(am(0,110.),.7),1.,0,.8); wirbel(1.2,GRIFF-.04,.06,.45)
# Wurf und Fessel
knall(GRIFF,.7,1.); dazu(GRIFF,peitsche(1.1),1.6,0,.7); dazu(GRIFF,rand(zisch(.34,400,3600,.5)),1.5,0,.6); dazu(GRIFF+.40,peitsche(1.),1.7,.2,.7); dazu(GRIFF+.42,knirsch(.30,90,(400,3500)),1.6,0,.3); treffer(GRIFF+.42,(55.,110.,164.8,220.,329.6),1.,.9); lachen(GRIFF+.55,2,.35,300)
# Die Schienen singen, der Zug kommt aus der Sonne
d=SCOOP-PFEIFT; t=T(d); dazu(PFEIFT,rand(filt(np.sin(2*np.pi*np.cumsum(np.geomspace(700,2100,len(t))*(1+.01*np.sin(2*np.pi*31*t)))/R)*.5+rausch(d)*.2,[500,6000],"band")*np.linspace(.2,1,len(t)),.1,.02),.8,0,.8); [dazu(PFEIFT+.045*k,stahl(.12,480+22*k),.75,-.6+.09*k,.5) for k in range(14)]
dazu(PFEIFT+.30,zugpfeife(.85),1.1,.2,1.6); rattern(PFEIFT+.15,SCOOP-.05,.17,.075,.95); dazu(PFEIFT+.2,schub(d-.25,.1,2.2),1.7,0,.5); galopp(PFEIFT+.10,SCOOP-.06,(d-.16)/12,[AK["a"],AK["G"]],.9); [dazu(PFEIFT+.1+(d-.2)*u,glocke(660,.4),.6,.3,.7) for u in(0,.16,.32,.48,.64,.80)]
# Aufgesammelt!
knall(SCOOP,1.6,2.2); dazu(SCOOP,stahl(.9,170),2.,0,.6); dazu(SCOOP,zugpfeife(.75,1.2,1.12),1.6,-.1,1.4); treffer(SCOOP+.01,(55.,110.,164.8,220.,261.6,329.6),1.4,1.2); rattern(SCOOP+.05,SPRUNG,.075,.07,1.2); dazu(SCOOP+.05,schub(SPRUNG-SCOOP,.7,2.4),2.2,0,.4)
dazu(SPRUNG,peitsche(.9),1.3,.2,.6); dazu(SPRUNG,rand(zisch(.45,250,3000,.6)),1.7,0,.6); dazu(REIT,bumm(130,55,.3,1.4,1.3),1.7,0,.3); sporn(REIT+.02,.7)
# Himmelsritt: Galopp, Trompeten, Chor, Pfeifer
B=(STEHT-SPRUNG)/16./2.; galopp(SPRUNG,STEHT-.03,B,[AK["a"],AK["F"],AK["G"],AK["a"]],1.25); lied(SPRUNG,B*2,THEMA,lambda n,l: trompete(am(n,440.),l*.96),1.15,.15,.9); lied(SPRUNG,B*2,THEMA,lambda n,l: horn(am(n,110.),l,1.),.9,-.3,.9); lied(SPRUNG,B*2,THEMA,lambda n,l: geige(am(n,220.),l*1.02,4200),.75,-.2,.9)
for k,A in enumerate(("a","F","G","a")): z=SPRUNG+8*B*k; dazu(z,chor(8*B,tuple(am(n,220.) for n in AK[A][1][:3]),1.) if False else streich(8*B,tuple(am(n,220.) for n in AK[A][1][:3])) if False else pad(8*B+.1,tuple(am(n,220.) for n in AK[A][1][:3]),1800),1.0,0,1.); dazu(z,taiko(60,.7),1.7,0,.5)
rattern(SPRUNG,STEHT,.072,.085,.75); dazu(FRONT,zugpfeife(.55,.9),1.0,.3,1.4); dazu(QUER,rand(zisch(.5,200,2200,.5)),1.2,.4,.7); dazu(QUER+.55,zugpfeife(.30,.7,1.06),.55,-.4,1.8); dazu(QUER+.92,zugpfeife(.42,.7,1.06),.55,-.4,1.8)
# Revolver: Wirbel, Klick, Stille
d=SCHUSS-STEHT; [dazu(STEHT+.10+(d-.34)*(k/9)**.9,rand(zisch(.07,900,5200,.5)),1.,(-1)**k*.5,.3) for k in range(9)]; [dazu(STEHT+.10+(d-.34)*(k/9)**.9,klick(),.8,0,.3) for k in range(9)]; dazu(STEHT+.04,twang(am(0,55.),1.),1.6,0,.9); dazu(STEHT+.1,mundharmonika(am(4,440.),d-.25),1.,-.1,1.2); dazu(SCHUSS-.17,einrasten() if False else klick()*1.6,2.2,0,.4); dazu(SCHUSS-.14,stahl(.1,900),.8,0,.3)
# Schuss und Kugelflug
knall(SCHUSS,1.4,1.6); dazu(SCHUSS,schuss(1.3),2.4,0,1.2); d=SCHLAG-SCHUSS; t=T(d-.03); dazu(SCHUSS+.05,rand(filt(np.sin(2*np.pi*np.cumsum(260+60*np.sin(2*np.pi*22*t))/R)*.7+rausch(d-.03)*.7,[200,3000],"band"),.05,.02),1.7,0,.5); [dazu(SCHUSS+.12+.15*k,filt(bumm(80,40,.2,1.3,1.4),500),1.6,0,.3) for k in range(max(1,int((d-.15)/.15)))]
# Treffer auf die Weiche
knall(SCHLAG,1.1,1.6); dazu(SCHLAG,glocke(988.,1.6),2.1,.2,1.1); dazu(SCHLAG,stahl(.7,780),1.7,.2,.7); dazu(SCHLAG+.02,querschlaeger(),1.1,.5,.9); treffer(SCHLAG+.01,(58.27,116.5,174.6,233.1,349.2),1.1,1.); [dazu(SCHLAG+.06+.05*k,klick(),.9,.3,.3) for k in range(6)]
# Sturzflug
d=ZU-SCHLAG; t=T(d-.12); dazu(SCHLAG+.10,rand(np.sin(2*np.pi*np.cumsum(np.geomspace(1700,150,len(t))*(1+.02*np.sin(2*np.pi*11*t)))/R)*.6,.05,.02),1.3,0,.7); dazu(SCHLAG+.12,schub(d-.2,.3,2.6),2.2,0,.4); dazu(SCHLAG+.22,zugpfeife(d-.40,1.2,.94),1.4,0,1.2); rattern(SCHLAG+.15,ZU-.12,.09,.045,1.); wirbel(SCHLAG+.2,ZU-.12,.10,.9); [dazu(SCHLAG+.15+(d-.3)*k/7,trompete(am(7-k,440.),d/8),.8,.1,.7) for k in range(7)]
# Aufprall
knall(ZU,2.3,3.6); dazu(ZU,bumm(70,15,3.,1.5,1.6),3.,0,.6); dazu(ZU,filt(rausch(2.4),[90,2600],"band")*np.exp(-T(2.4)*2.4)*2.,2.2,0,.9); [dazu(ZU+z,stahl(.9,f),1.3,p,.6) for z,f,p in((.0,140,0),(.12,230,-.4),(.22,310,.5),(.40,190,-.2),(.62,420,.3))]; treffer(ZU,(27.5,55.,110.,164.8,220.,329.6,440.),1.6,2.)
[dazu(ZU+.25+rg.uniform(0,1.),knirsch(.08,120,(500,4000)),.9,rg.uniform(-.8,.8),.4) for k in range(10)]; [dazu(ZU+.5+rg.uniform(0,.8),bumm(120,60,.12,1.2,1.3),1.,rg.uniform(-.7,.7),.3) for k in range(7)]; dazu(ZU+.45,dampf(1.1,.7,2.4),1.,.2,.7)
d=MANN-ZU; lied(ZU+.42,(d-.5)/4,((0,4,.9),(1,7,.8),(2,6,1),(3,4,1)),lambda n,l: pfeifer(am(n,440.),l),1.2,0,1.5); dazu(ZU+.40,twang(am(0,55.),1.),1.5,-.2,.9)
# Steckbriefe: Hammer und Stempel im Takt
for k in range(5): z=echt(12.11+.15*k); dazu(z,bumm(170,80,.12,1.4,1.3),2.,-.6+.3*k,.3); dazu(z,klatsch(),1.3,-.6+.3*k,.3); dazu(z,twang(am((0,2,4,6,7)[k],110.),.4),1.4,-.6+.3*k,.6); z=echt(12.25+.15*k); dazu(z,bumm(110,50,.16,1.5,1.4),1.9,-.6+.3*k,.3); dazu(z,snare(1.),1.0,-.6+.3*k,.3); dazu(z,trompete(am((4,6,7,9,11)[k],440.),.11),.7,0,.6)
# Duell: Wind, Uhr, Mundharmonika
d=ZIEHT-HELD; dazu(HELD,rand(filt(rausch(d+.1),[250,800],"band"),.1,.1),1.2,-.3,.9); [dazu(HELD+.02+.045*k,knirsch(.05,140,(600,5000)),.8,.7-.06*k,.3) for k in range(8)]
[dazu(HELD+d*k/6,tick(k%2),1.3,.1,.9) for k in range(6)]; dazu(HELD+d*.32,mundharmonika(am(2,440.),d*.30),1.3,-.2,1.4); dazu(HELD+d*.62,mundharmonika(am(1,440.),d*.32),1.3,.2,1.4); dazu(HELD+d*.32,twang(am(0,55.),.9),1.7,0,1.); dazu(HELD+d*.64,twang(am(-1,55.),.9),1.7,0,1.); dazu(HELD+d*.32,glocke(220.,1.4),.6,.5,1.4)
# Ziehen … und eine kleine Fahne
dazu(ZIEHT,rand(zisch(.08,600,5000,.7)),1.7,0,.3); dazu(ZIEHT+.05,klick()*1.6,2.,0,.3); z=echt(14.24); dazu(z,plopp(260,.2),3.,.2,.4); dazu(z,rand(pfiff(.16,700,1500)),.9,.2,.5); dazu(z+.12,boing(150,.5),1.7,.2,.4); dazu(z+.30,snare(.8),1.,0,.3); dazu(z+.40,snare(.8),1.,0,.3); dazu(z+.50,kick(1.2),1.3,0,.3); dazu(z+.50,hat(.3),1.2,.3,.4)
# Der Steppenläufer stirbt den großen Tod
t=T(.5); dazu(UMFALL+.02,rand(np.sin(2*np.pi*np.cumsum(np.geomspace(760,170,len(t))*(1+.06*np.sin(2*np.pi*9*t)))/R)*1.,.02,.1),1.5,0,.6); z=echt(15.21); dazu(z,bumm(130,55,.25,1.4,1.3),1.9,0,.3); dazu(z,knirsch(.2,110,(600,5000)),1.4,0,.3); lied(UMFALL+.30,.17,((0,4,.9),(1,3,.9),(2,2,.9),(3,0,1.4)),lambda n,l: trompete(am(n,220.),l*.95,.9),.9,.2,.9); dazu(echt(15.6),plopp(500,.1),1.,.2,.4)
# Schlussbild: alles zusammen
E=SCHLUSS; n=16; Q=(DAUER-.52-E)/n; galopp(E,DAUER-.55,Q/1.,[AK["a"],AK["G"]],1.25); lied(E,Q,((0,4,1.5),(1.5,7,.5),(2,6,1),(3,4,1),(4,5,1.5),(5.5,4,.5),(6,2,2),(8,3,1),(9,4,1),(10,5,1),(11,6,1),(12,7,3.6)),lambda n,l: trompete(am(n,440.),l*.96),1.2,.15,.9); lied(E,Q,((0,4,1.5),(1.5,7,.5),(2,6,1),(3,4,1),(4,5,1.5),(5.5,4,.5),(6,2,2),(8,3,1),(9,4,1),(10,5,1),(11,6,1),(12,7,3.6)),lambda n,l: pfeifer(am(n,880.),l),.8,-.2,1.2); lied(E,Q,((0,4,4),(4,2,4),(8,3,4),(12,4,4)),lambda n,l: horn(am(n,110.),l*.95,1.),1.,-.2,.9)
z=echt(16.35); dazu(z,rand(zisch(.3,400,5200,.4)),1.2,0,.5); dazu(z,zugpfeife(.5,.7,.9),.7,.4,1.4); [dazu(E+.2+.45*k,boing(170,.25),.7,.4,.3) for k in range(4)]
treffer(DAUER-.48,(55.,110.,164.8,220.,329.6,440.,659.3),1.4,.45); dazu(DAUER-.48,schuss(.9),1.4,0,.5); dazu(DAUER-.48,peitsche(1.),1.2,.2,.5); dazu(DAUER-.48,kick(1.4),1.5,0,.3); dazu(DAUER-.44,glocke(440.,.5),.9,0,.7)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=np.interp(np.arange(N)/R,(0,GRIFF-.05,GRIFF,PFEIFT,SCOOP-.05,SCOOP,SPRUNG,STEHT-.05,STEHT,SCHUSS-.04,SCHUSS,SCHLAG,STURZ,ZU,ZU+1.2,MANN,HELD,ZIEHT,UMFALL,SCHLUSS,DAUER),(.75,.75,1.,.7,1.,1.2,1.,1.05,.8,.75,1.2,1.15,1.,1.4,1.,1.,.8,.95,.95,1.,1.))[:,None]
M*=duck(GRIFF-.05,GRIFF-.004,.2)*duck(SCOOP-.05,SCOOP-.004,.10)*duck(SCHUSS-.10,SCHUSS-.004,.06)*duck(SCHLAG-.05,SCHLAG-.004,.10)*duck(ZU-.11,ZU-.004,.03)*duck(ZIEHT-.10,ZIEHT-.004,.05)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/hoellenexpress.mp3"],check=True); os.remove(w)
    print("Griff",round(GRIFF,2),"Zug",round(SCOOP,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
