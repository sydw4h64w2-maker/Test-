# Erzeugt den Soundtrack sound/sonnemond.mp3, passend zum Schnittplan in szene.js.
import re, subprocess, wave, os
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
HIER=os.path.dirname(os.path.abspath(__file__))+"/.."
PLAN={}; b_=0                                              # Szenenanfänge in Sekunden, aus szene.js gelesen
for n_,d_ in re.findall(r"name:'([a-z_]+)',d:([\d.]+)",open(HIER+"/tools/szene.js").read()): PLAN[n_]=b_/24; b_+=int(float(d_)*24+.5)
DAUER=b_/24; R=44100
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
dd=lambda i,b=82.41: b*2**(((0,1,3,5,7,8,10)[i%7]+12*(i//7))/12)                              # e-Phrygisch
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
def rassel(d,dicht=46,g=1.,a=1.):                                                                  # Kettenglieder schlagen aneinander
    x=np.zeros(int((d+.2)*R)); r=np.random.default_rng(int(d*977+dicht))
    for q in r.uniform(0,1,int(dicht*d))**a*d:
        m=r.uniform(.05,.16); t=T(m); f=r.uniform(1300,3900); y=(np.sin(2*np.pi*f*t)+.6*np.sin(2*np.pi*f*1.47*t+1)+.4*np.sin(2*np.pi*f*2.31*t))*np.exp(-t*r.uniform(26,60))*r.uniform(.15,.7)+filt(rausch(m),[2200,9000],"band")*np.exp(-t*170)*r.uniform(.4,1.5); k=int(q*R); y=y[:len(x)-k]; x[k:k+len(y)]+=y
    return np.tanh(x*.9)*g
def spann(f=210,d=.9): t=T(d); return (saege(f*(1-.35*np.exp(-t*20)),d,3,.004)*.5+stahl(d,f*7.3))*np.exp(-t*4.5)   # Kette strafft sich
def wind(d,a=260,b=1500,g=1.):                                                                     # Bergwind in Böen
    t=T(d); n=rausch(d); m=.5+.5*np.sin(2*np.pi*.33*t+1)*np.sin(2*np.pi*.13*t+.4); return rand(filt(n,[a,a*2.4],"band")*(1-m)*1.2+filt(n,[b*.6,b*1.5],"band")*m*.8,.05,.2)*g
def lawine(d,g0=.2,g1=1.):                                                                         # tiefes Rollen, Brocken, Schneerauschen
    t=T(d); u=t/d; h=g0+(g1-g0)*u**1.3; x=filt(rausch(d),75)*5.5+filt(rausch(d),[90,320],"band")*1.6*(1+.5*np.sin(2*np.pi*3.1*t)*np.sin(2*np.pi*.7*t))+filt(rausch(d),[700,5200],"band")*.40+knirsch(d,38,(120,1100))[:len(t)]*.7; return np.tanh(x*.7)*h
def saus(z,d,g=1.,p0=-.8,p1=.8,lo=250,hi=4200):                                                    # etwas rauscht von links nach rechts vorbei
    x=rand(zisch(d,lo,hi,.5)); n=6; w=np.linspace(0,n-1,len(x))
    for k in range(n): dazu(z,x*np.clip(1-np.abs(w-k),0,1),g,p0+(p1-p0)*k/(n-1),.35)
def hieb(z,g=1.,f=150): dazu(z,bumm(f,38,.55,1.8,2.6),1.9*g,0,.35); dazu(z,klatsch_(),1.9*g,.05,.3); dazu(z,filt(rausch(.5),[120,900],"band")*np.exp(-T(.5)*12)*2,1.1*g,0,.4)
def klatsch_(): t=T(.2); return filt(rausch(.2),[700,5200],"band")*np.exp(-t*38)*2.2
def stakkato(a,b,akk,g=1.,sch=.10,okt=1.):                                                         # tiefe Streicher treiben (echte Zeit)
    q=a; k=0
    while q<b-.02:
        n=akk[int((q-a)/.8)%len(akk)]; w=1. if k%4==0 else .62 if k%2==0 else .45
        dazu(q,geige(dd(n)*okt,min(.11,b-q),2600),1.15*g*w,-.4,.3); dazu(q,geige(dd(n)*2*okt,min(.10,b-q),3400),.8*g*w,.4,.3); q+=sch; k+=1
def pauken(a,b,g=1.,sch=.10,muster=(3,0,1,1,2,0,1,0,3,0,1,1,2,1,1,2)):
    q=a; k=0
    while q<b-.02:
        m=muster[k%len(muster)]
        if m: dazu(q,taiko((92,70,50)[m-1],.55),g*(.55,.9,1.5)[m-1],(-1)**k*.35 if m<3 else 0,.4)
        q+=sch; k+=1
def ruf(liste,g=1.,okt=1.):                                                                        # Hornmelodie: (Zeit, Ton, Dauer)
    for z,n,d in liste: dazu(z,horn(dd(n)*2*okt,d),1.35*g,-.12,.9); dazu(z,horn(dd(n)*4*okt,d),.8*g,.18,.9); dazu(z,horn(dd(n-3)*2*okt,d),.6*g,.3,.9)
def klang(z,d,ns,g=1.): dazu(z,stimmen(d,[dd(n)*2 for n in ns]),1.3*g,0,1.2); dazu(z,streich(d,[dd(n)*2 for n in ns]),1.2*g,0,.8)

def gitarre(f,d,palm=0.):                                  # verzerrte E-Gitarre: Quinte und Oktave, palm = abgedämpft
    t=T(d); x=sum((2*((np.cumsum(np.full(len(t),f*r*(1+k)))/R+k*50)%1)-1)*g for r,g in((1,1.),(1.498,.8),(2.,.55)) for k in(-.003,.002)); x=x*(np.exp(-t*(6+16*palm))+(1-palm)*.55)+filt(rausch(d),[1500,5000],"band")*np.exp(-t*160)*1.5
    y=np.tanh(filt(x,140,"high")*3.2); return rand(filt(filt(y,3900,"low",4),[90,3900],"band")*1.05,.003,.02)
def riff(a,b,B,muster,g=1.):                               # Achtelriff: (Ton, abgedämpft) oder None, links und rechts gedoppelt
    q=a; k=0
    while q<b-.03:
        m=muster[k%len(muster)]
        if m: n,p=m; l=min(B*(.95 if p else 1.),b-q); [dazu(q+.004*(c>0),gitarre(dd(n)*(1+.002*c),l,p),.95*g,c*.75,.15) for c in(-1,1)]; dazu(q,bass(dd(n)/1.,l),.55*g,0,.05)
        q+=B; k+=1
def schlagzeug(a,b,B,g=1.,dopp=0):                         # Rockbeat in Achteln; dopp: Doppelfußtrommel
    q=a; k=0
    while q<b-.03:
        m=k%8; (m in(0,3,5)) and dazu(q,kick(),1.35*g,0,.1); (m in(2,6)) and dazu(q,snare(),1.25*g,.05,.35); dazu(q,hat(.04 if k%2 else .09),.55*g,.4,.1)
        if dopp: dazu(q,kick(),.8*g,0,.05); dazu(q+B/2,kick(),.8*g,0,.05)
        q+=B; k+=1
def becken(z,g=1.): t=T(2.2); [dazu(z,filt(rausch(2.2),[3200,14000],"band")*np.exp(-t*2.1)*(1-np.exp(-t*400)),.75*g,p,.5) for p in(-.6,.6)]
def melodie(l,g=1.,okt=4.): [ (dazu(z,lead(dd(n)*okt,d),.85*g,-.15,.7), dazu(z,geige(dd(n)*okt,d,4200),.75*g,.25,.8), dazu(z,geige(dd(n)*okt/2,d,3000),.6*g,-.3,.6)) for z,n,d in l]
def donner(z,g=1.): t=T(2.4); dazu(z,filt(rausch(.35),[900,9000],"band")*np.exp(-T(.35)*16)*2.,1.4*g,.2,.8); dazu(z+.02,np.tanh(filt(rausch(2.4),[45,480],"band")*5*(1+.6*np.sin(2*np.pi*7*t)*np.sin(2*np.pi*2.3*t)))*np.exp(-t*1.7),1.6*g,-.1,.6); [dazu(z+q,filt(rausch(.05),[2500,12000],"band")*np.exp(-T(.05)*70)*3,.6*g,rg.uniform(-.8,.8),.4) for q in rg.uniform(0,.7,16)]
def feuer(d,g=1.): t=T(d); return np.tanh((filt(rausch(d),[60,420],"band")*3.2+filt(rausch(d),[600,3600],"band")*.7*(1+.6*np.sin(2*np.pi*13*t)*np.sin(2*np.pi*5.1*t))))*np.minimum(t/.03,1)*np.minimum((d-t)/(.3*d),1)*g
def regenton(d,g=1.): return (filt(rausch(d),[2500,12000],"band")*.35+filt(rausch(d),[500,2200],"band")*.12)*g
def faust(z,g=1.,p=0.,f=170): hieb(z,g,f); dazu(z,filt(rausch(.09),[1500,8000],"band")*np.exp(-T(.09)*60)*2.4,.9*g,p,.3); saus(z-.13,.15,1.3*g,-.6 if p>=0 else .6,p,400,5600)
P=PLAN; D=lambda n:82.41*2**(n/12); A8=.18                # ein Achtel = 0,18 s (167 Schläge je Minute)
def klinge(z,g=1.,p=0.): saus(z-.10,.20,1.9*g,-.7+p,.7+p,900,9000); dazu(z-.03,stahl(.7,2600),.55*g,p,.7)     # Schwerthieb durch die Luft
def klirr(z,g=1.,p=0.,f=1900): dazu(z,stahl(1.3,f),1.5*g,p,.9); dazu(z,stahl(.9,f*1.37),.9*g,-p,.7); dazu(z,filt(rausch(.12),[2500,12000],"band")*np.exp(-T(.12)*45)*2.5,1.2*g,p,.4); dazu(z,bumm(210,60,.4,1.6,2.2),1.2*g,p,.3)
def kotolauf(a,b,n0,n1,g=.8):                                                                      # rasender Lauf auf der Koto
    n=abs(n1-n0)+1; [dazu(a+(b-a)*i/n,koto(int(n0+(n1-n0)*i/(n-1)),1.2,164.8),g*(.6+.4*i/n),-.6+1.2*i/n,.8) for i in range(n)]
def kotoriff(a,b,B,muster,g=.8,okt=164.8):
    q=a; k=0
    while q<b-.03: m=muster[k%len(muster)]; (m is not None) and dazu(q,koto(m,.9,okt),g*(1. if k%4==0 else .75),.45*(-1)**k,.6); q+=B; k+=1
def taikos(a,b,B,g=1.): pauken(a,b,g,B,(3,0,1,2,0,1,3,1,3,0,2,1,0,2,3,3))
# Weite: Wind, Gong, Bambusflöte über einem tiefen Ton
b=P["lauf_s"]; dazu(0,wind(b+.2,190,1100),.6,0,.4); dazu(0,streich(b,(D(-12),D(0),D(7))),.60,0,.9); dazu(.05,gong(82.4,4.5),.95,0,1.); dazu(.05,taiko(42,1.7),1.9,0,.9)
[dazu(z,floete(n,d,329.6),.85,.1,1.3) for z,n,d in((.45,3,.70),(1.18,4,.26),(1.46,5,.95),(2.50,4,.24),(2.78,3,.80))]; [dazu(z,koto(n,2.,164.8),.75,p,1.) for z,n,p in((.10,0,-.4),(.28,2,-.2),(1.9,1,.4),(2.06,3,.5),(2.22,5,.3))]; [dazu(z,taiko(50,1.),g,p,.8) for z,g,p in((1.8,1.1,-.3),(2.7,1.3,.3),(3.15,1.,-.2),(3.38,1.3,.2))]
# Blicke
z=P["blicke"]; klirr(z,.7); dazu(z,taiko(46,1.2),2.2,0,.8); saus(z-.08,.3,1.6); [dazu(z+q,bumm(66,38,.3,.1,1.2),g,0,.3) for q,g in((.45,1.6),(.60,1.1),(1.30,1.8),(1.45,1.3))]; dazu(z+.75,zisch(.4,300,1800),.6,.4,.4); dazu(z+1.14,taiko(46,1.1),1.9,0,.8); dazu(z+1.14,koto(0,2.,82.4),1.1,0,1.); dazu(z+1.14,stahl(1.,3000),.5,.4,1.)
d=P["lauf_s"]-z; t=T(d); [dazu(z,filt(saege(dd(n)*4,d,5,.004)*(.55+.45*np.sign(np.sin(2*np.pi*13.9*t))),4000)*(t/d)**1.7,.75,p,.7) for n,p in((7,-.3),(8,.3))]
# Klick, dann fängt die Faust Feuer
z=P["klick"]; dazu(z+.42,klick(),2.6,.1,1.); dazu(z+.42,stahl(1.4,3300),1.1,.2,1.2); dazu(z+.44,taiko(48,1.),1.6,0,.7); dazu(z+.62,zisch(.25,500,2600),.7,0,.3)
z=P["faust"]; dazu(z+.02,zisch(.38,200,2600,.95),1.2,0,.3); dazu(z+.42,bumm(150,40,.9,1.5,2.4),1.9,0,.5); dazu(z+.42,feuer(1.0,1.5),1.5,-.1,.3); knister(z+.42,.6,.6); treffer(z+.42,(dd(0),dd(4),dd(7)),1.2,.7); dazu(z,steigen(P["lauf_s"]-z,130,1700,1.7),.8,0,.5)
# Sturmlauf
a=P["lauf_s"]; b=P["prall"]+.25; [dazu(a+.09*k,kick(),.8+.03*k,0,.1) for k in range(int((b-a)/.09))]; [dazu(a+.18*k,taiko(70 if k%2 else 54,.6),.7+.09*k,(-1)**k*.4,.4) for k in range(int((b-a)/.18))]; dazu(a,steigen(b-a-.03,110,2800,1.3),1.2,0,.5); saus(a,.65,2.3,-.9,.7); saus(P["lauf_m"],.65,2.3,.9,-.7); dazu(a,feuer(.7),1.2,-.5,.3); dazu(P["lauf_m"],summen(.68,82),.9,.4,.4); [dazu(q,platsch(.7),.9,p,.3) for q,p in((a,-.5),(P["lauf_m"],.5))]; becken(a,.8); kotolauf(a,b-.05,0,14,.9)
# Faust gegen Klinge
knall(b,1.8,2.6); klirr(b,1.7,0,1500); treffer(b,(dd(0),dd(4),dd(7),dd(8)),2.1,2.); becken(b,1.3); z=P["prall"]+2.02; d=z-b; [dazu(b+.1,gitarre(dd(0)*(1+.003*(c>0)),d-.1),1.15,c*.7,.3) for c in(-1,1)]; dazu(b+.1,summen(d-.1,164),.9,0,.4); [donner(b+q,.4) for q in(.4,.95,1.4)]; dazu(b+.2,knirsch(d-.3,46,(140,2200)),1.,0,.4); melodie([(b+.36,7,.34),(b+.72,8,.16),(b+.90,10,.34),(b+1.26,11,.44)],1.); dazu(b+.6,steigen(d-.65,150,2200,1.6),.8,0,.4); knall(z,1.3,1.5); klirr(z,1.); saus(z,.5,2.2,0,-.9,200,5200); saus(z,.5,2.2,0,.9,200,5200)
# Schlagabtausch: Koto, Taiko und verzerrte Gitarre
a=P["abtausch"]; e=P["hagel"]; schlagzeug(a,e,A8,1.05); taikos(a,e,A8,.75); riff(a,e,A8,((0,0),(0,1.),(0,1.),(1,0),(0,1.),(3,0),(1,0),(0,1.)),.95); kotoriff(a,e,A8/2,(5,None,7,5,8,7,5,3,5,None,3,5,2,3,0,2),.75)
melodie([(a+q*A8,n,l*A8*.95) for q,n,l in((0,7,3),(3,8,1),(4,10,2),(6,8,2),(8,7,4),(12,11,2),(14,10,2),(16,8,3),(19,7,1),(20,8,2),(22,10,2),(24,14,4))],.95)
[klinge(a+q,g,p) for q,g,p in((.33,1.,.2),(.99,1.,.1),(1.97,1.3,0),(2.92,1.1,-.1),(4.34,1.4,.2))]; klirr(a+1.05,1.3,.1,2100); faust(a+1.38,1.3,.2,170); klirr(a+1.38,.9,.2,1700); faust(a+.70,.6,-.2,200); z=a+2.45; knall(z,1.0,1.4); hieb(z,1.6,110); z=a+3.21; hieb(z,2.,130); treffer(z,(dd(0),dd(4),dd(7)),1.5,.6); saus(z,.4,2.,.1,.8); saus(a+3.70,.25,1.4,-.4,.3); z=a+4.58; klirr(z,1.5,-.1,2500); dazu(z,eis(.8,60),.8,-.2,.6); dazu(z,bumm(140,40,.7,1.4,2.2),1.6,0,.4)
# Hagel
a=P["hagel"]; e=P["schnitt"]; schlagzeug(a,e,A8,1.15,1); riff(a,e,A8/2,((4,1.),(4,1.),(4,0),(4,1.),(5,1.),(5,1.),(5,0),(5,1.)),.95); [ (faust(a+k*.0815,.55+.02*k,(-1)**k*.5,190+25*(k%3)) if k%2 else klirr(a+k*.0815,.55+.02*k,(-1)**(k//2)*.5,1700+260*(k%4))) for k in range(20)]; dazu(a,steigen(e-a,180,3200,1.5),1.2,0,.5); melodie([(a,11,.34),(a+.36,12,.34),(a+.72,14,.9)],1.); kotolauf(a+.7,e-.03,3,16,.8)
# Ein Schnitt: Stille, Klick, dann bricht es los
a=P["schnitt"]; dazu(a,gong(82.4,2.6),.5,0,1.); dazu(a,wind(1.7,200,1100),.6,0,.4); [dazu(a+q,bumm(62,36,.34,.05,1.2),g,0,.5) for q,g in((.10,3.),(.30,2.4))]; dazu(a+.1,summen(.43,220)*np.linspace(0,1,int(.43*R)),.6,0,.6); z=a+.55; saus(z-.03,.32,3.4,.9,-.9,900,10000); dazu(z,stahl(2.,3000),1.7,-.2,1.4); dazu(z,bumm(90,30,1.2,.4,1.4),1.6,0,.6); [dazu(a+q,koto(n,1.6,164.8),.6,p,1.3) for q,n,p in((.95,5,-.3),(1.15,3,0),(1.35,1,.3))]; dazu(a+1.40,zisch(.2,900,4000),.6,-.4,.5); z=a+1.63; dazu(z-.02,klick(),2.8,-.3,.9); knall(z,1.6,1.8); [klinge(z+.05*i,.9,(-1)**i*.3) for i in range(6)]; treffer(z,(dd(0)/2,dd(0),dd(4),dd(7)),1.8,1.1); becken(z,1.); saus(z+.1,.8,2.,.2,-.9)
# Übers Wasser, gebremst, Grinsen
a=P["steinwurf"]; saus(a-.05,1.4,2.2,.8,-.8,200,3600); [ (dazu(a+q,platsch(.7),1.8,p,.4), dazu(a+q,bumm(150,45,.45,1.4,2.),1.6,p,.3)) for q,p in((.32,.3),(.66,0.),(.98,-.3))]; schlagzeug(a,P["fangen"],A8,.8); riff(a,P["fangen"],A8,((3,0),(3,1.),(3,1.),(1,0),(1,1.),(1,1.)),.8); taikos(a,P["fangen"],A8,.6)
a=P["fangen"]; z=a+.10; hieb(z,1.5,130); dazu(z,platsch(1.2),1.7,-.3,.4); dazu(z,filt(rausch(.7),[600,4200],"band")*(1-T(.7)/.7)**1.2,1.3,-.2,.3); [dazu(z+.05,gitarre(dd(0)*(1+.003*(c>0)),1.4),.7,c*.6,.4) for c in(-1,1)]; [dazu(a+q,bumm(66,38,.3,.1,1.2),1.7,0,.3) for q in(.95,1.10,1.5)]; dazu(a+1.25,feuer(.55),1.3,0,.3); dazu(a+1.25,koto(0,1.4,82.4),1.2,0,1.); dazu(a+1.25,taiko(48,1.),1.7,0,.7)
# Mondkraft
a=P["mond"]; z=a+.55; dazu(a,glocke(dd(7)*4,1.8),.5,.2,1.6); dazu(a+.05,steigen(.48,90,1500,1.6),1.1,0,.4); dazu(a+.2,stahl(1.,2200),.7,.2,1.); knall(z,1.2,1.8); donner(z,.8); dazu(z,summen(1.4,164),1.1,.1,.5); klang(z,1.42,(0,3,7,8),1.4); treffer(z,(dd(0),dd(3),dd(7)),1.4,1.); becken(z,1.); [dazu(z+q,koto(n,1.4,329.6),.7,p,1.2) for q,n,p in((.2,5,-.4),(.38,7,.3),(.56,8,-.2),(.74,10,.4))]
# Sonnenkraft
a=P["sonne"]; [dazu(a+q,bumm(66,38,.3,.1,1.2),1.9,0,.3) for q in(.05,.25)]; dazu(a,steigen(.53,120,1200,2.),1.1,0,.4); z=a+.55; knall(z,1.4,2.); dazu(z,feuer(1.6,1.5),1.7,0,.3); knister(z,1.4,.6); treffer(z,(dd(0),dd(2),dd(4),dd(7)),1.8,1.2); becken(z,1.1); schlagzeug(z+.17,P["himmelsjagd"],A8,1.); melodie([(z+.2,7,.34),(z+.56,10,.34),(z+.92,11,.5)],1.1); [horn_ for horn_ in[dazu(z,horn(dd(0)*2,1.4),1.,0,1.)]]
# Himmelsjagd
a=P["himmelsjagd"]; e=P["luft"]; dazu(a,bumm(170,34,.9,1.6,2.4),1.8,0,.4); schlagzeug(a,e,A8,1.2,1); riff(a,e,A8,((4,0),(4,1.),(4,1.),(5,0),(5,1.),(5,1.),(7,0),(7,1.),(5,0),(5,1.),(8,0),(8,1.)),1.); kotoriff(a,e,A8/2,(10,8,7,5,7,8,10,12),.7); melodie([(a+q*A8,n,l*A8*.95) for q,n,l in((0,14,3),(3,12,1),(4,11,2),(6,12,2),(8,14,3),(11,15,1),(12,14,4))],1.1)
h0=0.
for k,q in enumerate((.55,1.05,1.55,2.05,2.60)): p=(-.5,.5,-.3,.4,0)[k]; dazu(a+q,bumm(170,36,.8,1.5,2.2),1.8,p,.7); klirr(a+q,.9,p,1500+150*k); treffer(a+q,(dd(k),dd(k+4)),1.,.4); saus(a+h0,q-h0,1.8,(-1)**k*.9,-(-1)**k*.7,300,5600); h0=q
# Luftkampf
a=P["luft"]; dazu(a,wind(2.7,500,2600),1.1,0,.2); stakkato(a,a+1.9,(0,1),1.2,A8/2); taikos(a,a+1.9,A8/2,1.); klinge(a+.2,.9); klirr(a+.30,1.2,.1,1700); faust(a+.30,1.1,-.1,180); z=a+.86; hieb(z,1.9,140); treffer(z,(dd(0),dd(4)),1.2,.5); klinge(a+1.55,1.4,.2); saus(a+1.3,.5,1.6,-.4,.2); dazu(a+1.1,steigen(.85,200,2800,1.5),1.2,0,.5); z=a+1.99; knall(z,1.8,2.); klirr(z,1.4,0,1400); hieb(z,2.,110); treffer(z,(dd(0)/2,dd(0),dd(4),dd(8)),2.,1.2); becken(z,1.); dazu(z+.05,fallen(P["einschlag"]+.28-z,2800,120),1.3,0,.5)
# Einschlag
z=P["einschlag"]+.30; knall(z,2.2,2.8); dazu(z,lawine(1.8,1.,.1),1.6,0,.4); dazu(z+.05,knirsch(1.6,80,(90,2400)),1.5,0,.5); treffer(z,(dd(0)/2,dd(0),dd(4),dd(7)),2.,1.8); becken(z,1.2); hieb(P["einschlag"]+.98,1.2,120); dazu(P["einschlag"]+1.0,gitarre(dd(0),1.1),.6,-.5,.5); [dazu(P["einschlag"]+q,taiko(48,1.),1.6,0,.7) for q in(1.45,1.8,1.98)]
# Der Drache erwacht
a=P["drache"]; dazu(a,lawine(1.7,.5,1.),1.5,-.3,.4); dazu(a,platsch(1.7),1.8,-.5,.5); dazu(a,feuer(2.3),1.1,0,.3); klang(a,2.3,(0,2,4,7),1.5); dazu(a,streich(2.3,(dd(0),dd(4),dd(7))),1.2,0,.9); taikos(a,a+1.6,A8,1.3); ruf([(a+.1,4,.50),(a+.65,5,.30),(a+1.,7,.65)],1.1); z=a+1.70; dazu(z,bruell(1.5,62),2.6,-.3,1.1); dazu(z+.03,bruell(1.3,94),1.5,.2,1.1); dazu(z,bumm(90,28,1.4,.8,2.),2.,0,.5); becken(z,.9)
# Der Riese steht auf
a=P["riese"]; dazu(a,lawine(1.7,.5,1.),1.6,.3,.4); dazu(a,platsch(1.7),1.8,.5,.5); dazu(a,summen(2.2,82),1.,.1,.4); klang(a,2.3,(1,3,5,8),1.5); taikos(a,a+1.5,A8,1.4); ruf([(a+.1,5,.50),(a+.65,7,.30),(a+1.,8,.65)],1.1); z=a+1.52; dazu(z,gong(61.7,3.4),1.8,.2,1.1); dazu(z,horn(dd(0),1.1),1.9,.3,1.); dazu(z,bumm(80,26,1.4,.8,2.),2.1,0,.5); becken(z,.9); dazu(z+.2,stahl(1.4,900),1.1,.3,1.)
# Drache gegen Riese
a=P["titanen"]; schlagzeug(a,a+1.44,A8,1.1,1); riff(a,a+1.44,A8,((0,0),(0,1.),(1,0),(1,1.),(3,0),(3,1.),(4,0),(5,0)),1.05); taikos(a,a+1.44,A8,1.2); melodie([(a,11,.5),(a+.54,12,.34),(a+.9,14,.5)],1.1); dazu(a+.9,bruell(.8,70),2.2,-.4,.9); saus(a+1.10,.42,3.6,.8,-.2,90,2600); dazu(a+.6,steigen(.9,90,2400,1.5),1.3,0,.5); z=a+1.52; knall(z,2.3,3.); klirr(z,2.,0,900); klirr(z,1.4,.2,1300); dazu(z,gong(82.4,3.),1.2,0,1.); treffer(z,(dd(0)/2,dd(0),dd(4),dd(7),dd(8)),2.2,1.6); [donner(z+q,.8) for q in(.15,.6)]; dazu(z+.1,summen(1.2,123),1.2,0,.5); dazu(z+.1,bruell(1.2,58),1.6,-.3,1.); klang(z+.1,1.25,(0,4,7,8),1.4); becken(z,1.3)
# Letzter Anlauf
a=P["anlauf"]; e=P["kreuz"]+.23; [ (dazu(a+.09*k,kick(),1.,0,.1), k%2==0 and dazu(a+.09*k,snare(),.65+.03*k,0,.3), dazu(a+.09*k,taiko(56 if k%4==0 else 78,.5),.9,(-1)**k*.4,.3)) for k in range(int((e-a)/.09))]; riff(a,e,.09,((0,0),(0,1.),(0,1.),(0,1.),(1,0),(1,1.),(3,0),(3,1.),(4,0),(4,1.),(5,0),(5,1.)),1.1); dazu(a,feuer(1.4),1.4,-.4,.3); dazu(a,summen(1.4,164),1.1,.4,.4); melodie([(a,14,.34),(a+.36,15,.34),(a+.72,17,.7)],1.2); dazu(a,steigen(e-a-.02,120,3600,1.3),1.7,0,.6); becken(a,1.1); saus(a,1.3,2.,-.8,.4); saus(P["kreuz"],.23,2.5,.8,0)
# Faust gegen Klinge, das zweite Mal: Zeitlupe
knall(e,2.,1.6); klirr(e,1.9,0,1300); becken(e,1.2); treffer(e,(dd(0),dd(4),dd(7),dd(8)),2.,1.); z=P["kreuz"]+2.04; d=z-e; dazu(e+.2,summen(d-.2,123)*np.linspace(.3,1.2,int((d-.2)*R)),1.1,0,.5); [dazu(e+q,bumm(62,36,.34,.05,1.2),g,0,.5) for q,g in((.45,3.),(.60,2.2),(1.0,3.4),(1.15,2.6),(1.45,3.8),(1.58,3.))]; klang(e+.2,d-.2,(0,3,7,8),1.2); [ (dazu(e+q,klick(),1.2+q*.5,p,.8), dazu(e+q,stahl(.4,3600+400*k),.7,p,.8), dazu(e+q,eis(.2,40),.6,p,.6)) for k,(q,p) in enumerate(((.80,-.2),(1.02,.2),(1.20,-.1),(1.34,.3),(1.46,-.3),(1.56,.1),(1.66,.2)))]; dazu(e+.5,steigen(d-.55,100,3000,1.6),1.2,0,.6)
knall(z,2.,1.4); dazu(z,eis(1.5,110),2.2,0,1.); klirr(z,1.8,0,2300); hieb(z,2.2,110); treffer(z,(dd(0)/2,dd(0),dd(4),dd(7)),2.2,1.1); dazu(z+.2,floete(7,.7,329.6),.5,0,1.8)
# Licht: Gold und Violett reißen die Grenze auf
z=P["licht"]-.02; knall(z,2.5,3.4); dazu(z,bumm(66,20,2.8,1.6,1.6),2.8,0,.6); treffer(z,(D(0)/2,D(0),D(7),D(12),D(16)),2.2,2.2); dazu(z,lawine(2.,1.,.05),1.7,0,.4); becken(z,1.4); dazu(z+.15,stimmen(2.6,[D(n)*2 for n in(0,7,12,16)]),1.7,0,1.4); dazu(z+.15,streich(2.6,[D(n)*2 for n in(0,4,7,12)]),1.4,0,1.); melodie([(z+.5,11,.34),(z+.9,10,.34)],.6); dazu(z+1.3,streich(1.5,[D(n)*4 for n in(12,16,19)]),.8,0,1.)
# Ruhe (E-Dur): Koto, Flöte, Lachen
a=P["ende"]; e=DAUER; dazu(a-.3,wind(e-a+.2,240,1300),.35,0,.4)
[dazu(a+q,streich(l,[D(n)*2 for n in c]),1.0,0,1.1) for q,l,c in((0,1.65,(0,7,16)),(1.55,1.65,(-4,3,12)),(3.1,1.65,(5,12,21)),(4.6,1.6,(0,7,16,24)))]
B=.31; [(dazu(a+.05+k*B,zupf(D(n)*2,1.7,.75),.95,.35*(-1)**k,.9), k%2==0 and dazu(a+.05+k*B,celesta(D(n)*4,1.4),.35,-.3*(-1)**k,1.2)) for k,n in enumerate((0,7,12,16,19,-4,3,8,12,15,5,12,17,21,24,0,7,16,19))]
[dazu(a+q,floe(D(n)*4,l),.8,.05,1.3) for q,n,l in((.35,16,.55),(.98,19,.28),(1.30,21,.90),(3.05,17,.40),(3.5,16,.24),(3.78,12,.70),(4.65,16,1.2))]
dazu(a+2.60,plopp(300,.18),1.1,-.1,.4); dazu(a+2.60,filt(rausch(.2),[900,5000],"band")*np.exp(-T(.2)*30),.7,-.1,.4); lachen(a+3.35,5,.40,150.); lachen(a+3.62,5,.34,190.); dazu(a+4.12,gong(82.4,2.2),.7,0,1.1); dazu(a+4.12,taiko(48,1.3),1.5,0,.8); dazu(a+4.12,glocke(D(24)*4,1.8),.45,.3,1.4)

# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
X=[(0,.80),(P["blicke"],.9),(P["lauf_s"],1.),(P["prall"]+.25,1.2),(P["abtausch"],1.),(P["schnitt"],.85),(P["schnitt"]+1.62,1.25),(P["steinwurf"],1.),(P["fangen"]+1.,.9),(P["mond"]+.55,1.15),(P["himmelsjagd"],1.),(P["luft"]+1.99,1.2),(P["einschlag"]+.3,1.3),(P["drache"],1.1),(P["titanen"]+1.52,1.35),(P["anlauf"],1.05),(P["kreuz"]+.5,1.),(P["kreuz"]+2.04,1.35),(P["licht"],1.4),(P["ende"]-.3,1.),(P["ende"]+.5,.9),(DAUER,.9)]; M*=np.interp(np.arange(N)/R,*zip(*X))[:,None]
for z,v,g in((P["prall"]+.25,.05,.1),(P["schnitt"]+.55,.10,.06),(P["schnitt"]+1.63,.08,.05),(P["mond"]+.55,.05,.12),(P["sonne"]+.55,.05,.12),(P["luft"]+1.99,.05,.1),(P["einschlag"]+.30,.05,.1),(P["titanen"]+1.52,.07,.08),(P["kreuz"]+.23,.05,.1),(P["kreuz"]+2.04,.11,.03),(P["licht"]-.02,.08,.06)): M*=duck(z-v,z-.004,g)
M=np.tanh(filt(M.T,28,"high").T*.165); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/sonnemond.mp3"],check=True); os.remove(w)
    print("Dauer",round(DAUER,3),{k:round(v,2) for k,v in P.items()})
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])

