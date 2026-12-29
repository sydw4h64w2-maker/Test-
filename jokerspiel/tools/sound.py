# Erzeugt den Soundtrack sound/jokerspiel.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
FONT,STAB,WURF,HAUS,RAD,KUGEL,HAND,FACH,PIK,KARO,HERZ,KREUZ,JOKER,LACHEN,SPREIZ,ZURUECK,FAECHER,HUTAB,VORHANG,KARTE,GLANZ=(echt(x) for x in(2.1,3.22,4.2,4.85,6.3,7.62,8.0,8.28,8.98,9.5,10.15,10.8,11.2,11.76,12.2,14.35,15.1,16.4,17.75,18.12,18.66))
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
B=60/152                                                   # Swing: Achtel im Verhältnis zwei zu eins
GANG=[(0,2,4,5),(4,3,1,-1),(0,2,4,7),(3,2,1,4)]
def swing(a,b,g=1.,voll=True,melodie=None,mg=.8,okt=220.):
    q=a; i=0
    while q<b-.05:
        n=GANG[(i//4)%4][i%4]; dazu(q,kontra(hm(n,55.),B*.95),1.35*g,-.05,.12); dazu(q,ride(),.55*g,.3,.25)
        if voll: dazu(q,kick(),.80*g,0,.06)
        if i%2==1: dazu(q,snare() if voll else besen(),(.72 if voll else 1.1)*g,.05,.45); q+B*.667<b and dazu(q+B*.667,ride(.3),.42*g,.3,.25)
        if voll and i%2==1: dazu(q,satz(.13,[(0,2,4),(1,4,6),(0,2,4),(3,5,7)][(i//4)%4],220.,.3),.50*g,-.35,.5)
        q+=B; i+=1
    for s_,n,l in(melodie or ()):
        z=a+(int(s_)+(.667 if s_%1 else 0))*B
        if z+l*B*.6<b: dazu(z,blech(hm(n,okt),l*B*.92),mg*g,.12,.7); dazu(z,orgel(hm(n,okt*2),l*B*.8),.30*mg*g,-.3,.7)
# Vorhang auf: Orchester, dann allein im Licht
dazu(0,rand(zisch(1.05,200,2400,.45)),2.2,0,.5); wirbel(0,.92,.30,.75); treffer(.98,(110,220,261.6,329.6),1.0,1.1); dazu(.98,filt(rausch(1.2),4500,"high")*np.exp(-T(1.2)*3.5),.6,0,.6)
for i,n in enumerate((0,2,4,6)): dazu(.12+.2*i,orgel(hm(n,440.),.17),.6,-.4+.25*i,.7)
swing(1.02,GRIFF-.03,.62,False,((.0,4,.6),(.5,5,.4),(1,4,1.)),.9)
# Fingerschnippen: alles steht still
dazu(GRIFF,schnipp(),2.4,0,1.5); dazu(GRIFF,bumm(110,36,1.1,.3,1.8),.95,0,.5); dazu(GRIFF+.04,fallen(.3,1500,60),.45,0,.6); dazu(GRIFF,pad(STAB-GRIFF,(110,130.8,164.8,207.7),900),1.2,0,1.)
# Kartenfontäne
riffeln(FONT-.03,FONT+.95,92,.95); dazu(FONT-.05,rand(zisch(1.0,300,4200,.35)),1.6,0,.5)
for i in range(16): dazu(FONT+.055*i,celesta(hm([0,2,4,6][i%4]+7*(i//4),440.),1.1),.34,np.sin(i)*.8,1.4)
dazu(FONT+.45,blech(hm(4,220.),.5),.8,.1,.9); dazu(FONT+.95,blech(hm(6,220.),.18),.7,.1,.9)
# Zauberstab
dazu(STAB,rand(zisch(.28,600,7000,.4)),1.8,0,.5); dazu(STAB+.18,stahl(1.6,2600,.8),.7,0,1.5); treffer(STAB+.2,(146.8,220,261.6,349.2),.85,1.); [dazu(STAB+.2+.05*i,glocke(hm(7+2*i,440.),1.2),.28,(-1)**i*.6,1.3) for i in range(7)]; wirbel(STAB+.35,WURF-.02,.12,.55)
# Wurf und Kartenhaus: die Kapelle legt los
dazu(WURF,rand(zisch(.5,500,6500,.3)),2.4,0,.4); treffer(WURF+.1,(110,220,261.6,329.6),1.1,1.); swing(WURF+.12,RAD-.05,1.05,True,((.0,7,.6),(.5,8,.4),(1,9,.6),(1.5,8,.4),(2,7,1.),(3,4,1.),(4,5,.6),(4.5,6,.4),(5,7,1.),(6,8,1.)))
riffeln(HAUS,HAUS+1.3,92,.85,1.0); [dazu(HAUS+.1+.24*i,taiko(70+14*i,.4),.55,(-1)**i*.3,.4) for i in range(5)]
# Roulette: Kugel rollt, wird langsamer, klackert, fällt
d=KUGEL-RAD; t=T(d); x=t/d; roll=filt(rausch(d),[500,2600],"band")*(1+.8*np.sin(2*np.pi*np.cumsum(15*(1-x)**1.1+2.4)/R))*(.9-.45*x); dazu(RAD,rand(roll,.05,.02),1.25,0,.45); treffer(RAD,(98,146.8,196,246.9),.8,.9)
q=RAD; i=0
while q<KUGEL-.28: x=(q-RAD)/d; dazu(q,klick()*.5,.34,np.sin(i*1.1)*.8,.3); q+=.05+.10*x**2; i+=1
wirbel(RAD+.1,KUGEL+.02,.10,.62); dazu(RAD+.05,rand(steigen(d-.05,110,880)),.55,0,.5); dazu(RAD,pad(d,(82.4,103.8,123.5,146.8),1200),1.3,0,.8)
for i,z in enumerate((-.27,-.17,-.09,-.03,.05,.12)): dazu(KUGEL+z,klick(),1.5,(-1)**i*.35,.8); dazu(KUGEL+z,glocke(1800-120*i,.3),.25,0,.8)
F=echt(7.80); dazu(F,klick(),2.2,0,1.); dazu(F,glocke(1318.5,2.),.9,0,1.5); dazu(F+.02,glocke(1975.5,2.),.55,0,1.5); treffer(F,(110,220,277.2,329.6),.7,1.1)
# Fünf Riesenkarten: Fächer und Umschlag
dazu(HAND,rand(zisch(.5,120,1800,.5)),2.6,0,.5); dazu(HAND,bumm(90,30,1.,.6,2.4),1.3,0,.5)
for i in range(5): q=echt(8.27+.04*i); dazu(q,flapp(),1.8,-.6+.3*i,.7); dazu(q+.06,satz(.16 if i<4 else .7,(i,i+2,i+4),220.),.75,-.4+.2*i,.8); dazu(q+.06,taiko(60+8*i,.6),.8,0,.4)
# Vier Farben, vier Schläge
def schlag(z,noten,g,f0): dazu(z,bumm(f0,30,1.,1.6,3.2),1.45*g,0,.45); dazu(z,snare(),.8*g,0,.7); dazu(z,satz(.34,noten,220.),1.05*g,0,.8)
schlag(PIK,(0,2,4,7),.9,170); [dazu(PIK-.15+.0165*i,stahl(.5,rg.uniform(1700,3400),.8),.42,rg.uniform(-.8,.8),.7) for i in range(24)]; dazu(PIK-.24,rand(zisch(.3,900,8000,.7)),2.2,0,.4)
schlag(KARO,(1,3,5,8),.9,190); dazu(KARO,eis(.9,90),1.25,.1,.8); dazu(KARO,knirsch(.5,110,(400,5200)),1.,0,.4)
schlag(HERZ,(2,4,6,9),1.,130); [dazu(HERZ+z,bumm(95,42,.3,.2,2.),1.3,0,.2) for z in(-.10,.04,.22,.36)]; dazu(HERZ,rand(filt(rausch(.6),[150,1400],"band"),.04,.3),1.3,0,.4)
dazu(KREUZ-.2,fallen(.24,1400,120),.9,0,.3); schlag(KREUZ,(4,6,8,11),1.15,210); knall(KREUZ,.75,1.4); riffeln(KREUZ,KREUZ+.5,80,1.1,1.5)
for a_,b_ in((PIK,KARO),(KARO,HERZ),(HERZ,KREUZ)): swing(a_,b_-.02,.75)
# Der Joker: verstimmte Zirkusorgel, Lachen
dazu(JOKER-.02,rand(steigen(echt(11.62)-JOKER,60,900)),1.2,0,.4); K_=echt(11.62); knall(K_,.75,1.6); dazu(K_,gong(82,2.6),.9,0,.9); d=SPREIZ-K_; dazu(K_,pad(d+.4,(55,58.3,82.4,116.5),1500),1.7,0,.7)
q=K_+.05; i=0
while q<ZU-.55: n=(0,4,4,1,5,5,0,6,4,1,3,3)[i%12]; dazu(q,orgel(hm(n,(110. if i%3==0 else 440.))*(1+.012*np.sin(i*1.7)),.15),(.95 if i%3==0 else .6),(-1)**i*.45,.7); q+=.19; i+=1
lachen(echt(11.80),9,1.75); lachen(echt(12.35),4,1.0,130.)
d=ZU-SPREIZ; dazu(SPREIZ-.1,rand(zisch(.6,80,1300,.5)),2.4,0,.5); dazu(SPREIZ,bumm(80,28,1.2,.6,2.2),1.2,0,.5); wirbel(SPREIZ+.1,ZU-.06,.15,.95); dazu(SPREIZ,rand(steigen(d-.05,90,2400,1.3)),1.4,0,.3); trommeln(SPREIZ+.1,ZU-.05,.20,.07,.9)
# KLATSCH
knall(ZU,1.4,2.8); t=T(.5); dazu(ZU,np.tanh(filt(rausch(.5),[500,4200],"band")*np.exp(-t*24)*7),1.7,0,1.3); treffer(ZU+.01,(110,164.8,220,277.2,329.6,440),1.25,1.8); riffeln(ZU+.05,ZU+1.0,70,.8,1.3); [dazu(ZU+.25+.045*i,glocke(rg.uniform(2200,5200),.5),.20,rg.uniform(-.9,.9),.9) for i in range(26)]
for i,z in enumerate((.10,.32,.55,.80,1.0)): q=echt(13.3+z); dazu(q,bumm(140,40,.6,1.2,2.4),.6,(-1)**i*.6,.9); dazu(q+.04,knirsch(.5,70,(1500,8000)),.6,(-1)**i*.6,.9)
A=ZU+.55; applaus(A,FAECHER+.4,.95); swing(A,FAECHER,1.1,True,((.0,7,.6),(.5,9,.4),(1,11,1.),(2,9,.6),(2.5,8,.4),(3,7,1.),(4,6,.6),(4.5,7,.4),(5,8,1.),(6,4,1.)),.95)
# Karten kommen zurück, Fächer, ab in den Hut
[dazu(echt(14.15+.045*i),rand(zisch(.5,500,4000,.7)),.7,-.6+.2*i,.5) for i in range(7)]; dazu(ZURUECK,rand(zisch(.8,250,3000,.8)),1.5,0,.5); riffeln(FAECHER+.1,FAECHER+.45,14,1.7); dazu(FAECHER+.42,glocke(1760,1.4),.5,.3,1.3)
swing(FAECHER+.02,VORHANG-.15,.62,False,((1,4,.6),(1.5,5,.4),(2,7,1.),(3,6,.6),(3.5,5,.4),(4,4,1.5),(6,2,.6),(6.5,3,.4),(7,4,1.)),.75)
for i in range(7): dazu(echt(16.5+.055*(i+1)+.24),flapp(),1.6,.3,.4); dazu(echt(16.5+.055*(i+1)+.26),tropfton(500+90*i,.3),.7,.3,.8)
applaus(echt(17.15),DAUER-.35,.85)
# Vorhang zu, Jokerkarte, Schlussakkord
dazu(VORHANG-.05,rand(zisch(.75,180,2200,.6)),2.2,0,.5); dazu(echt(18.33),bumm(100,36,.7,.7,2.),1.1,0,.4); dazu(KARTE,rand(zisch(.42,500,5000,.7)),1.7,-.3,.5); riffeln(KARTE,KARTE+.38,16,1.1); wirbel(VORHANG+.15,GLANZ-.28,.15,.5)
treffer(echt(18.5),(110,220,261.6,329.6,392),1.2,1.); dazu(echt(18.5),satz(.5,(0,2,4,7,9),220.),1.,0,.9); dazu(GLANZ,glocke(2637,1.6),.7,.3,1.6); dazu(GLANZ+.05,glocke(3520,1.4),.4,-.3,1.6); lachen(GLANZ+.12,4,.8,185.); treffer(echt(19.22),(110,164.8,220,261.6),.9,.6); dazu(echt(19.22),kontra(55,.5),1.2,0,.2)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=duck(GRIFF-.05,GRIFF-.004,.25)*duck(WURF-.03,WURF-.004,.3)*duck(F-.05,F-.004,.35)*duck(KREUZ-.05,KREUZ-.004,.25)*duck(ZU-.07,ZU-.004,.08)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/jokerspiel.mp3"],check=True); os.remove(w)
    print("Griff",round(GRIFF,2),"Rad",round(RAD,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
