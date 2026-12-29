# Erzeugt den Soundtrack sound/maerchenfalle.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
WURF,LIEGT,AUF,PAPIER,WALD,WOLF,SCHNAPP,BLATT,SCHLOSS,KRAN,REITEN,WIRBEL,ENDE,KLEIN,HAND,BORD,SCHLUSS=(echt(x) for x in(2.40,3.00,3.32,3.95,4.18,5.20,5.95,6.55,7.15,8.35,8.75,9.55,10.75,12.55,13.35,14.45,15.75))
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
gd=lambda i,b=196.: b*2**(((0,2,4,5,7,9,11)[i%7]+12*(i//7))/12)                              # G-Dur
em=lambda i,b=164.81: b*2**(((0,2,3,5,7,8,11)[i%7]+12*(i//7))/12)                            # e-Moll, harmonisch
WALZER=((0,4,1.),(1,7,.5),(1.5,6,.5),(2,7,1.),(3,9,2.),(5,8,1.),(6,7,1.),(7,5,.5),(7.5,6,.5),(8,7,1.),(9,4,3.))   # eigene Weise im Dreivierteltakt
WALZ2=((0,4,1.),(1,7,.5),(1.5,8,.5),(2,9,1.),(3,11,2.),(5,10,1.),(6,9,1.),(7,8,1.),(8,6,1.),(9,7,3.))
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
def papier(d,g=1.,lo=900,hi=8000):                         # Pappe und Papier: Reiben mit Knicken
    t=T(d); x=filt(rausch(d),[lo,hi],"band")*(.35+.65*np.abs(filt(rausch(d),24))/.02).clip(0,1.6)
    return rand(x*g,.01,.06)
def plopp(z,g=1.,p=0.,f=300):                              # eine Klappfigur schnellt hoch
    dazu(z,rand(papier(.16,1.4),.004,.05),g,p,.4); dazu(z+.10,np.sin(2*np.pi*np.cumsum(f*(1+1.3*np.minimum(T(.12)/.09,1)))/R)*np.exp(-T(.12)*22),.7*g,p,.5); dazu(z+.13,filt(rausch(.06),[300,2600],"band")*np.exp(-T(.06)*60),1.5*g,p,.5)
def walzer(a,b,B,ak,g=1.):                                 # Hm-ta-ta
    q=a; i=0
    while q<b-.04: k=ak[(i//3)%len(ak)]; (dazu(q,kontra(gd(k[0],98.),B*1.3),g*1.1,0,.4) if i%3==0 else [dazu(q,zupf(gd(n,196.),.5,.4),g*.42,.25*(-1)**i,.6) for n in k]); q+=B; i+=1
# Die Bibliothek: Spieluhr, warmer Klang, eine Standuhr
dazu(0,pad(GRIFF+.2,(98.,196.,246.94,293.66,392.),1700),.9,0,1.3); weise(-.10,.21,WALZER[:9],lambda n,l: celesta(gd(n,392.),1.7),.95,.1,1.5); weise(-.10,.21,WALZER[:9],lambda n,l: zupf(gd(n,196.),1.4,.5),.35,-.3,1.2)
[dazu(.05+.42*i,tick(i%2),.8,.5,.8) for i in range(5)]; [dazu(q,celesta(gd(int(rg.integers(7,18)),784.),.7),.10,rg.uniform(-.8,.8),2.) for q in np.linspace(.2,GRIFF,14)]
dazu(1.18,papier(.30),.9,-.2,.4); [dazu(1.30+.045*i,celesta(gd(4+2*i,392.),1.),.28+.04*i,.4,1.4) for i in range(int((GRIFF-1.35)/.045))]
# Der Stab tippt auf die Seite
knall(GRIFF,.55,1.6); treffer(GRIFF,(98.,196.,246.94,293.66,392.),.8,1.1); dazu(GRIFF,glocke(1568.,2.),1.,0,1.6); [dazu(GRIFF+.03*i,celesta(gd((0,2,4,7,9,11,14,16,18,21)[i],392.),1.6),.55,.08*i-.4,1.5) for i in range(10)]
# Wurf, Flug, das Buch liegt da
dazu(WURF-.22,papier(.2,1.2),1.2,-.3,.3); dazu(WURF-.03,rand(zisch(.30,400,3600,.4)),1.8,.1,.4); d=LIEGT-WURF
for i in range(6): dazu(WURF+.04+d*i/6.2,rand(zisch(.10,500,2600,.5)),.9+.12*i,(-1)**i*.4,.4)
dazu(LIEGT,bumm(170,70,.35,1.2,1.4),1.3,0,.6); dazu(LIEGT,papier(.14),1.2,0,.4); d=AUF-LIEGT; [dazu(q,filt(rausch(.03),[400,2400],"band")*np.exp(-T(.03)*90),1.6*(.4+(q-LIEGT)),.3*(-1)**i,.5) for i,q in enumerate(np.linspace(LIEGT+d*.45,AUF-.03,9))]; dazu(LIEGT+.1,rand(steigen(d-.14,120,1500,1.5)),.9,0,.5)
# Es springt riesengroß auf
knall(AUF,1.2,2.6); dazu(AUF,papier(1.,2.,250,6000),1.9,0,.6); dazu(AUF+.02,knirsch(.5,40,(90,900)),1.,0,.5); treffer(AUF+.03,(98.,146.83,196.,246.94,293.66,392.),1.15,1.6); [dazu(AUF+.05+.028*i,zupf(gd(i,196.),1.6,.75),.5,-.7+.07*i,1.2) for i in range(21)]
d=PAPIER-AUF; dazu(AUF+.1,rand(fallen(d-.1,1700,500)),.45,0,.8); [dazu(PAPIER+.05*i,papier(.12,1.4),1.1,(-1)**i*.5,.4) for i in range(5)]; [dazu(PAPIER+.05*i,celesta(gd(9-2*i,392.),.5),.6,(-1)**i*.5,.8) for i in range(5)]
# Erste Seite: der Wald klappt auf, dann wird es finster
[plopp(WALD+q,.9,p,f) for q,p,f in((.02,0,160),(.12,.6,300),(.16,-.6,260),(.20,.3,340),(.26,-.2,330),(.32,.6,280),(.36,-.8,300),(.42,.8,420),(.46,-.6,520),(.48,.4,440),(.52,.5,600))]
d=WOLF-WALD; walzer(WALD+.08,WOLF-.1,.17,((0,2,4),(3,5,7)),.95); [dazu(WALD+.42+z,floe(gd(n,392.),l,.25),.85,.3,1.2) for z,n,l in((0,7,.16),(.17,9,.12),(.26,8,.10),(.34,4,.26))]
# Der Wolf
dazu(WOLF-.02,papier(.5,2.2,200,4000),1.7,0,.6); knall(WOLF+.12,.8,1.6); dazu(WOLF+.16,bruell(SCHNAPP-WOLF-.10,58),1.9,0,.8); treffer(WOLF+.03,(82.41,164.81,196.,233.08,329.63),1.2,1.3); trommeln(WOLF+.10,SCHNAPP-.05,.075,.05,.8)
q=WOLF+.08; n=0
while q<SCHNAPP-.06: dazu(q,rand(streich(.075,(em((0,1,0,2)[n%4],82.41),em((0,1,0,2)[n%4],164.81)),1.,2600),.004,.02),1.2+.5*n/9,.3*(-1)**n,.4); q+=.082; n+=1
z=SCHNAPP+.11; knall(z,1.25,1.7); dazu(z,filt(rausch(.12),[700,5200],"band")*np.exp(-T(.12)*55),3.2,0,.6); dazu(z,taiko(50,.8),1.7,0,.5); [dazu(z+.20+.075*i,filt(rausch(.05),[300,1800],"band")*np.exp(-T(.05)*70),2.2,(-1)**i*.3,.3) for i in range(4)]; dazu(z+.50,np.sin(2*np.pi*np.cumsum(np.geomspace(170,75,int(.20*R)))/R)*np.exp(-T(.20)*8)[:int(.20*R)],1.3,0,.5)   # Schlucken
# Umblättern
d=SCHLOSS-BLATT; dazu(BLATT-.02,papier(d+.05,1.8,400,7000)*np.sin(np.pi*np.linspace(0,1,int((d+.05)*R)))**.6,2.2,.1,.6); dazu(BLATT,rand(zisch(d,200,2200,.55)),1.5,0,.5); [dazu(BLATT+.05+.05*i,zupf(gd(4+i,196.),1.4,.7),.5,.6-.12*i,1.2) for i in range(int((d-.06)/.05))]; dazu(SCHLOSS-.04,bumm(130,50,.5,1.2,1.4),1.2,-.2,.5)
# Zweite Seite: das Schloss, Fanfare
[plopp(SCHLOSS+q,1.05,p,f) for q,p,f in((.02,0,150),(.10,0,200),(.22,0,260),(.30,-.4,320),(.36,.4,320),(.42,-.7,380),(.48,.7,380),(.52,.5,560))]; treffer(SCHLOSS+.05,(98.,196.,246.94,293.66),1.,1.2)
F=(KRAN-SCHLOSS-.12)/8.; [(dazu(SCHLOSS+.10+z*F,blech(gd(n,392.),l*F),1.15,.2,1.),dazu(SCHLOSS+.10+z*F,horn(gd(n,196.),l*F,1.),1.,-.2,.9)) for z,n,l in((0,0,.6),(.75,0,.25),(1,2,.6),(1.75,2,.25),(2,4,1.),(3,7,2.4))]; wirbel(SCHLOSS+.10,SCHLOSS+F*3.1,.10,.45); dazu(SCHLOSS+.10+3*F,streich(F*3,(196.,293.66,392.,493.88),1.,3400),1.1,0,.9)
[dazu(KRAN-.42+.075*i,celesta(gd((9,8,9,8,7)[i],784.),.4),.55,(-1)**i*.4,.7) for i in range(5)]; lachen(KRAN-.40,3,.55,210.)
# Papier faltet sich, der Kranich hebt ab
riffeln(KRAN,REITEN+.25,42,1.,.8); [dazu(KRAN+.03+.07*i,papier(.08,1.8),1.5,(-1)**i*.5,.4) for i in range(6)]; dazu(KRAN,rand(steigen(REITEN-KRAN,200,2200,1.4)),.9,0,.6); wirbel(KRAN+.1,REITEN-.02,.1,.6); knall(REITEN,.7,1.8); treffer(REITEN,(98.,196.,293.66,392.,493.88),1.1,1.6)
q=REITEN
while q<KLEIN: dazu(q,rand(zisch(.24,150,900,.4)),1.2 if q<ENDE else .7,.2,.4); q+=.739
# Der Flug: die Weise im vollen Orchester, im Wirbel eine Stufe höher
A=REITEN+.02; Q=(ENDE-A)/21.; AK=((0,2,4),(3,5,7),(1,3,5),(0,2,4),(5,7,9),(3,5,7),(4,6,8))
walzer(A,ENDE-.06,Q,AK,1.15); weise(A-Q,Q,WALZER[:-1]+((9,4,2.8),),lambda n,l: geige(gd(n,392.),l*1.08,4200),1.15,-.2,1.); weise(A-Q,Q,WALZER,lambda n,l: horn(gd(n,196.),l*1.05,1.),1.05,.3,.9); weise(A+11*Q,Q,tuple(n for n in WALZ2 if n[0]<9),lambda n,l: geige(gd(n,392.),l*1.08,4600),1.25,-.2,1.); weise(A+11*Q,Q,tuple(n for n in WALZ2 if n[0]<9),lambda n,l: blech(gd(n,392.),l),.95,.2,.9); weise(A+11*Q,Q,tuple(n for n in WALZ2 if n[0]<9),lambda n,l: stimmen(l*1.1,(gd(n,392.),gd(n,784.)),7.),1.1,0,1.2)
for i,k in enumerate(AK): dazu(A+3*Q*i,streich(3*Q,[gd(n,196.) for n in k]+[gd(k[0],98.)],1.,3200),1.15,0,.9); dazu(A+3*Q*i,taiko(58,.6),1.1,0,.4)
d=ENDE-WIRBEL; dazu(WIRBEL-.05,rand(filt(rausch(d+.3),[250,2600],"band")*(1+.6*np.sin(2*np.pi*4.5*T(d+.3))),.15,.2),1.1,0,.7); riffeln(WIRBEL,ENDE,50,.7); [dazu(WIRBEL+.075*i,celesta(gd((i*3)%16,784.),.8),.22,np.sin(i),1.4) for i in range(int(d/.075))]
# Das Buch klappt zu
d=ZU-ENDE; dazu(ENDE,knirsch(d-.12,38,(70,700)),1.3,0,.7); dazu(ENDE,rand(filt(saege(49.,d-.10,7,.02),420)*np.linspace(.5,1.6,int((d-.10)*R))),1.5,0,.5); dazu(ENDE+.05,rand(steigen(d-.17,70,2400,1.7)),1.4,0,.6); wirbel(ENDE+.1,ZU-.11,.08,.95); dazu(ENDE,stimmen(d-.11,(196.,293.66,311.13,392.),6.),1.5,0,1.1); [dazu(ENDE+(d-.12)*x,taiko(44,.9),1.5+.4*i,0,.6) for i,x in enumerate((0,.3,.55,.74,.88))]
knall(ZU,1.9,3.6); dazu(ZU,bumm(70,16,3.2,1.3,1.4),2.6,0,.8); dazu(ZU,filt(rausch(1.8),[90,1900],"band")*np.exp(-T(1.8)*2.4),2.2,0,1.3); dazu(ZU,papier(.3,2.,200,5000),2.4,0,.8); treffer(ZU+.01,(49.,98.,146.83,196.,293.66,392.,493.88),1.4,2.4); dazu(ZU,gong(98.,3.),1.,0,1.2)
[(dazu(ZU+z,klick(),2.6,p,.8),dazu(ZU+z,stahl(.9,1100+260*i,1.),1.2,p,1.)) for i,(z,p) in enumerate(((.52,-.3),(.62,.3)))]; [dazu(ZU+.25+.09*i,celesta(gd(18-2*i,392.),1.5),.35,(-1)**i*.6,1.6) for i in range(8)]
# Es schrumpft in die Hand
d=HAND-KLEIN; dazu(KLEIN,rand(fallen(d*.4,900,300)),.4,0,.6); dazu(KLEIN,rand(zisch(d,260,3600,.8)),1.6,0,.6); [dazu(KLEIN+d*i/16,celesta(gd(i,392.),1.),.34,-.6+.08*i,1.3) for i in range(16)]; dazu(HAND,bumm(200,90,.3,1.,1.3),1.1,.2,.4); dazu(HAND,papier(.1),1.1,.2,.3)
# Titelbild, Regal, weiße Fahne
walzer(HAND+.10,BORD-.05,.21,((0,2,4),(4,6,8)),.55); weise(HAND-.11,.21,((0,4,1.),(1,7,.5),(1.5,6,.5),(2,7,1.)),lambda n,l: celesta(gd(n,392.),1.3),.75,.1,1.3); [dazu(HAND+.25+.17*i,pieps(1900+240*(i%3),.05),.28,(-1)**i*.5,.6) for i in range(5)]
dazu(BORD+.10,rand(zisch(.48,300,2600,.7)),1.1,.2,.5); dazu(BORD+.35,papier(.25,1.2,300,3000),1.3,0,.4); dazu(BORD+.60,bumm(190,75,.35,1.4,1.4),1.6,0,.5); dazu(BORD+.60,filt(rausch(.06),[300,2400],"band")*np.exp(-T(.06)*60),2.,0,.5); plopp(BORD+.86,1.1,0,420); [dazu(BORD+.92+z,floe(f,l,.2),.8,0,1.) for z,f,l in((0,587.33,.10),(.13,523.25,.10),(.26,392.,.24))]
# Hut ab: letzter Walzerschritt
E=SCHLUSS+.02; Q2=(DAUER-.55-E)/6.; walzer(E,DAUER-.6,Q2,((0,2,4),(4,6,8)),.8); weise(E-Q2,Q2,((0,9,1.),(1,8,.5),(1.5,7,.5),(2,6,1.),(3,5,1.),(4,6,2.)),lambda n,l: celesta(gd(n,392.),1.5),.95,.1,1.4); weise(E-Q2,Q2,((0,9,1.),(1,8,.5),(1.5,7,.5),(2,6,1.),(3,5,1.),(4,6,2.)),lambda n,l: floe(gd(n,392.),l*.95,.25),.8,-.2,1.2); dazu(E,pad(DAUER-E-.4,(98.,196.,246.94,293.66),2200),.9,0,1.1); riffeln(E+.05,E+1.1,12,.8)
treffer(DAUER-.48,(98.,196.,246.94,293.66,392.),1.15,.45); dazu(DAUER-.48,taiko(56,.45),1.4,0,.5); dazu(DAUER-.48,glocke(1568.,.45),.9,0,.8)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=np.interp(np.arange(N)/R,(0,GRIFF-.05,GRIFF,AUF-.03,AUF,WALD+.2,WOLF,SCHNAPP+.5,BLATT,SCHLOSS,REITEN,WIRBEL,ZU,ZU+1.2,HAND,DAUER-.55,DAUER),(.50,.62,.85,.72,1.05,.78,.95,1.,.75,.9,1.,1.05,1.25,.95,.60,.68,.75))[:,None]
M*=duck(GRIFF-.05,GRIFF-.004,.25)*duck(AUF-.05,AUF-.004,.12)*duck(SCHNAPP+.05,SCHNAPP+.106,.3)*duck(ZU-.10,ZU-.004,.03)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/maerchenfalle.mp3"],check=True); os.remove(w)
    print("Griff",round(GRIFF,2),"Auf",round(AUF,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
