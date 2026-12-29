# Erzeugt den Soundtrack sound/neonklinge.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
GLIEDER,SCAN,SCANENDE,LOS,WAND,GIPFEL,HIEB,LANDUNG,GLEITEN,LOESEN,MASKE,STURZ,AUSFALL,RUHE,KLICK=(echt(x) for x in(2.3,3.2,4.25,4.55,5.62,6.45,7.35,8.42,8.62,10.25,11.55,12.68,14.55,15.75,16.75))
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
S16=60/128/4                                               # Sechzehntel bei 128 Schlägen
def takt(a,b,folge,g=1.,voll=True,offen=1.):               # Schlagzeug und Bass
    q=a; i=0
    while q<b-.03:
        if voll and i%4==0: dazu(q,kick(),1.25*g,0,.08)
        if voll and i%8==4: dazu(q,snare(),.85*g,.05,.5)
        dazu(q,hat(.09 if i%4==2 else .03),(.38 if i%4==2 else .22)*g,(-1)**i*.35,.15)
        n=folge[(i//8)%len(folge)]; dazu(q,bass(mn(n,55.),S16*.92,offen)*(.55 if i%4==0 else 1),.95*g,0,.06); q+=S16; i+=1
def lauf(a,b,noten,g,okt=440.,s=S16):
    q=a; i=0
    while q<b-.03: x=lead(mn(noten[i%len(noten)],okt),s*.9,4200); dazu(q,x*np.exp(-T(s*.9)[:len(x)]*8),g,np.sin(i*.9)*.7,.7); q+=s; i+=1
# Regennacht: Prasseln, ferner Verkehr, eine einsame Stimme
def regen(a,b,g):
    d=b-a; dazu(a,rand(filt(rausch(d),[1800,9000],"band")*.5+filt(rausch(d),[200,700],"band")*.4,.08,.02),g,0,.25)
    for q in rg.uniform(a,b-.05,int(26*d)): dazu(q,tropfton(rg.uniform(900,2600),.12),.10*g*1.6,rg.uniform(-.9,.9),.5)
regen(0,GRIFF,.55); dazu(0,pad(GRIFF+.1,(110,164.8,220,261.6),1300),1.3,0,1.); takt(.0,GRIFF-.02,(0,5),.42,False,.5)
for q,n,l in((.25,7,.45),(.72,9,.22),(.95,8,.22),(1.2,4,.65)): dazu(q,lead(mn(n,220.),l+.08,2600),.62,.15,1.3)
dazu(.05,rand(zisch(1.1,150,900,.5)),1.3,-.7,.6); dazu(.35,summen(.5,120)*np.linspace(1,0,int(.5*R)),.25,.8,.8)
# Griff: der Regen steht still
dazu(GRIFF,fallen(.35,2400,40),.9,0,.6); dazu(GRIFF,bumm(120,36,1.1,.5,2.),1.2,0,.5); dazu(GRIFF+.12,stahl(1.2,1900,.6),.55,.2,1.2); dazu(GRIFF,pad(SCAN-GRIFF,(55,110,164.8),700),1.4,0,.8)
for i in range(8): q=echt(2.3+i*.075+.09); dazu(q,einrasten(520*2**(MO[i%7]/12+i//7)),.95,-.5+.14*i,.5); dazu(q,stoer(.06,40),.35,.5-.14*i,.4)
Z=echt(2.95); dazu(Z,bumm(170,46,.7,.9,2.6),1.1,0,.5); dazu(Z,stahl(1.6,2500,.9),.75,0,1.4); dazu(Z,rand(zisch(.3,600,6500,.3)),1.6,0,.5); dazu(Z,rand(summen(LOS-Z,110),.02,.05),.75,.2,.3)
# Scan: Sonar und Zielerfassung
dazu(SCAN,ton(np.geomspace(1500,420,int(.9*R)),.9)*np.exp(-T(.9)*3.5),.9,0,1.6); dazu(SCAN,stoer(.14,60),.8,0,.4); dazu(SCAN,pad(SCANENDE-SCAN,(55,82.4,110),500),1.6,0,.6)
for i in range(5): q=echt(3.2+.30+.09*(i+1)); [dazu(q+k*.055,pieps(1760 if k else 1320,.045),.42,-.6+.3*i,.6) for k in(0,1)]
dazu(SCANENDE-.02,stoer(.16,70),.9,0,.4); dazu(SCANENDE,rand(steigen(LOS-SCANENDE,120,1800)),1.5,0,.3)
# Spurt: der Beat setzt ein
knall(LOS,1.05,2.0); takt(LOS,GIPFEL,(0,5,2,6),1.1); lauf(LOS,GIPFEL,(0,4,7,9,7,4,2,4),.55); dazu(LOS,rand(zisch(WAND-LOS,300,3000,.3)),1.7,0,.4)
for q in(4.96,5.22,5.44,5.62,5.78,5.94,6.10,6.26): dazu(echt(q),bumm(150,55,.2,1.4,2.6),.85,(-1)**int(q*50)*.5,.4); dazu(echt(q),einrasten(880),.35,(-1)**int(q*50)*.6,.6); dazu(echt(q),rand(zisch(.2,500,5000,.3)),1.1,(-1)**int(q*50)*.7,.5)
for q,n,l in((0,7,.44),(.47,9,.22),(.7,11,.66)): dazu(WAND+q,lead(mn(n,220.),l+.05),.95,0,.9); dazu(WAND+q,lead(mn(n-3,220.),l+.05),.6,.3,.9)
# Gipfel: alles schwebt
d=HIEB-GIPFEL; dazu(GIPFEL,pad(d,(220,261.6,329.6,440,523.3),3000),1.5,0,1.5); dazu(GIPFEL,stimmen(d,(440,523.3,659.3),4),1.1,0,1.5); dazu(HIEB-.55,rand(steigen(.52,300,4200)),1.1,0,.4); dazu(GIPFEL+.1,rand(filt(rausch(d),[200,900],"band"),.2,.1),1.1,0,.4)
# Hieb, Fall, Landung
dazu(HIEB,rand(zisch(.35,900,9000,.25)),3.4,0,.6); dazu(HIEB,stahl(2.4,2300,1.2),1.6,0,1.6); knall(HIEB+.04,.85,1.8); dazu(HIEB+.45,rand(zisch(LANDUNG-HIEB-.42,2600,300,.9)),1.9,0,.4); dazu(HIEB+.35,stoer(LANDUNG-HIEB-.45,20),.4,.3,.5)
dazu(LANDUNG,bumm(160,34,1.2,1.4,3.),1.7,0,.5); dazu(LANDUNG,snare(),.8,0,1.2)
# Der Turm rutscht: Stahl ächzt, tiefer Halbtakt
d=LOESEN-GLEITEN; x=np.linspace(0,1,int(d*R)); dazu(GLEITEN,rand(filt(sum(2*((np.cumsum((58+34*np.sin(2*np.pi*.8*x*d)+20*x)*r)/R)%1)-1 for r in(1,1.51,2.77)),[90,1500],"band"),.1,.1)*(.5+x),1.5,-.2,.9); dazu(GLEITEN,knirsch(d,90,(120,3000)),1.2,.2,.5); dazu(GLEITEN,rand(filt(rausch(d),[35,150],"band"),.1,.1)*(.5+x),4.0,0,.2)
for i in range(4): q=GLEITEN+i*.47; q<LOESEN-.1 and (dazu(q,kick(),1.2,0,.1),i%2==1 and dazu(q,snare(),1.0,0,1.),dazu(q,bass(mn((0,0,5,4)[i],55.),.42,1.4),1.3,0,.2))
for q,n,l in((.1,7,.7),(.94,5,.4),(1.35,4,.55)): dazu(GLEITEN+q,lead(mn(n,110.),l,2400),.8,0,1.1)
# Zerfall in Würfel, die Maske setzt sich zusammen
d=MASKE-LOESEN; dazu(LOESEN,bumm(130,30,1.2,1.2,3.),1.2,0,.4); dazu(LOESEN,stoer(d,46)*np.linspace(.3,1,int(d*R)),.65,0,.5); dazu(LOESEN,rand(steigen(d,70,1400)),1.5,0,.4); trommeln(LOESEN+.25,MASKE-.04,.234,.06,.9)
for i in range(44): dazu(LOESEN+.1+d*.85*(i/44)**.8,pieps(mn(i%15,440.),.04),.20,rg.uniform(-.9,.9),.7)
for i in range(7): dazu(echt(11.05+i*.065+.1),einrasten(300+60*i),1.0,(-1)**i*.6,.5)
# Gebrüll
knall(MASKE,.8,1.6); dazu(MASKE+.12,np.tanh(bruell(1.25,46)*1.6+.5*bruell(1.25,93)),1.7,0,.9); dazu(MASKE+.12,pad(1.1,(55,58.3,82.4,116.5),2600),1.6,0,.7); [dazu(MASKE+q,kick(),1.1,0,.1) for q in(.0,.234,.469,.70,.82,.94)]; dazu(MASKE+.1,stoer(.9,24),.45,.4,.5)
d=ZU-STURZ; dazu(STURZ-.05,np.tanh(bruell(d+.02,70)*1.8),1.2,0,.6); dazu(STURZ,rand(steigen(d-.03,160,3000,1.2)),1.6,0,.3)
# Einschlag: der volle Drop
knall(ZU,1.35,3.0); dazu(ZU+.02,fallen(.8,3000,45),1.1,0,.6); dazu(ZU+.02,eis(1.2,60),.8,.3,.8); dazu(ZU,stoer(.3,60),.9,0,.4)
takt(ZU+.12,AUSFALL-.02,(0,5,2),1.35,True,1.6); lauf(ZU+.12,AUSFALL,(7,11,14,11,9,11,16,14),.6)
for q,n,l in((.12,7,.34),(.47,9,.22),(.70,11,.45)): dazu(ZU+q,lead(mn(n,220.),l+.05),1.0,-.1,.9); dazu(ZU+q,lead(mn(n,440.),l+.05),.55,.2,.9)
# Stromausfall: alles läuft herunter
dazu(AUSFALL-.03,fallen(1.1,900,24),1.5,0,.7); dazu(AUSFALL,bumm(90,26,1.4,.4,2.),1.3,0,.6); regen(AUSFALL+.4,DAUER-.25,.42)
for i in range(6): dazu(AUSFALL+.08+i*.13,klick(),.45-.05*i,(-1)**i*.7,.9)
d=KLICK-AUSFALL; dazu(AUSFALL+.5,pad(d-.55,(110,164.8,220,329.6),900),1.1,0,1.3)
for q,n,l in((.75,7,.5),(1.3,9,.3),(1.62,8,.3),(1.95,4,.5)): AUSFALL+q+l<KLICK and dazu(AUSFALL+q,celesta(mn(n,440.),1.6),.6,-.2,1.5)
for i in range(8): dazu(echt(16.1+.47*i/8),einrasten(900-60*i),.42,.4-.1*i,.6)
# Klick: die Gegner zerspringen, die Stadt geht wieder an
dazu(KLICK,klick(),2.2,0,1.2); dazu(KLICK,stahl(1.8,3100,.8),.9,0,1.6); dazu(KLICK,bumm(120,40,.8,.7,2.4),1.0,0,.6)
for i in range(5): dazu(KLICK+.07*(i+1),stoer(.22,70),.6,.1+.18*i,.7); dazu(KLICK+.07*(i+1),eis(.6,40),.45,.1+.18*i,1.)
A=echt(17.55); takt(A,DAUER-.32,(0,5,2),.95); dazu(A-.35,rand(steigen(.34,200,2600)),.9,0,.4); dazu(A,pad(DAUER-A-.3,(110,164.8,220,261.6,329.6),2400),1.2,0,.9); [dazu(A-.3+.09*i,summen(.08,110+20*i),.5,(-1)**i*.7,.5) for i in range(6)]
for q,n,l in((.0,7,.22),(.234,9,.22),(.469,11,.55)): dazu(A+q,lead(mn(n,220.),l+.05),.9,0,1.)
E_=DAUER-.32; dazu(E_,fallen(.16,4000,120),.9,0,.3); dazu(E_+.02,klick(),1.2,0,.4)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=duck(GRIFF+.05,GLIEDER,.8)*duck(LOS-.06,LOS-.004,.1)*duck(HIEB-.05,HIEB-.004,.12)*duck(MASKE-.05,MASKE-.004,.2)*duck(ZU-.05,ZU-.004,.1)*duck(AUSFALL+.3,KLICK-.004,.62)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/neonklinge.mp3"],check=True); os.remove(w)
    print("Griff",round(GRIFF,2),"Los",round(LOS,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
