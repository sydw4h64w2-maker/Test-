# Erzeugt den Soundtrack sound/weltenbogen.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
SEHNE,ZIEHT,SCHUSS,W1,W2,W3,W4,HEIM,RISS,VOGEL,ROLLE,STURZ,BAUM,WEIT,RUHE,SCHLUSS=(echt(x) for x in(2.95,3.35,4.6,5.10,6.45,7.95,9.15,10.55,11.05,12.0,12.38,13.06,13.62,14.75,15.8,17.2))
LYD=[0,2,4,6,7,9,11]; ln=lambda i,b=146.83: b*2**((LYD[i%7]+12*(i//7))/12)                    # lydisch auf D: Märchenwald
ORI=[0,1,4,5,7,8,10]; on=lambda i,b=146.83: b*2**((ORI[i%7]+12*(i//7))/12)                     # phrygisch-dur auf D: Wüste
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
def walgesang(d,f=150):                                    # langer, gleitender Ruf unter Wasser
    t=T(d); p=f*(1+.55*np.sin(np.pi*(t/d)**.7)+.12*np.sin(2*np.pi*2.1*t)*t/d); c=2*np.pi*np.cumsum(p)/R; h=np.sin(np.pi*np.clip(t/d,0,1))**.6
    return (np.sin(c)+.45*np.sin(2*c+.4)+.3*np.sin(3*c)+.12*np.sin(5*c))*h*(1+.25*np.sin(2*np.pi*11*t))*.6
def adler(d,f=1300):                                       # Schrei des Vogels: Greif und Chor zugleich
    t=T(d); p=f*(1.25-.5*(t/d))*(1+.03*np.sin(2*np.pi*31*t)); c=2*np.pi*np.cumsum(p)/R; h=np.minimum(t/.03,1)*(1-t/d)**.8
    return np.tanh((np.sin(c)+.6*np.sin(1.5*c)+.5*np.sin(2*c)+filt(rausch(d),[1500,6000],"band")*.7)*1.5)*h*.6
def knarz(d):                                              # Holz, das wächst und sich biegt
    t=T(d); p=70+50*np.sin(2*np.pi*.9*t+1)+90*t/d; s=(np.cumsum(p)/R)%1; x=np.where(s<.06,1.,0.)*(.6+.4*rg.uniform(size=len(t))); return filt(x,[180,2600],"band")*2.2
def ud(i,d=.9,b=146.83): return zupf(on(i,b),d,.45)+.4*zupf(on(i,b)*1.004,d,.5)
def tor(t0,g):                                             # durch ein Tor
    dazu(t0-.16,rand(zisch(.36,400,6500,.5)),2.4*g,0,.4); dazu(t0,bumm(170,34,.9,1.2,2.8),1.25*g,0,.5); dazu(t0,celesta(ln(14),1.5),.4*g,.2,1.4)
# Wald: Vögel, Harfe, leiser Wind
d=GRIFF; dazu(0,rand(filt(rausch(d+.1),[300,1600],"band")*.35,.2,.1),.8,0,.3)
for q,f,p in((.10,3100,-.7),(.55,3900,.6),(.95,2700,.2),(1.30,3500,-.4)): dazu(echt(q),vogelruf(f,3+int(q*3)%3),.28,p,1.)
for i,n in enumerate((0,4,7,8,11,14,11,8,7)): dazu(.05+i*.21,harfe(n),.42,np.sin(i)*.5,.9)
dazu(.25,floe(ln(11,293.66),.62),.55,.2,1.1); dazu(.88,floe(ln(10,293.66),.3),.5,.2,1.1); dazu(1.18,floe(ln(9,293.66),.75),.55,.2,1.1); dazu(0,streich(GRIFF+.2,(146.8,220,277.2,370),.5,1800),.7,0,1.)
# Alles hält inne, der Bogen wächst
dazu(GRIFF,bumm(110,40,1.,.4,1.8),1.0,0,.6); dazu(GRIFF,celesta(ln(18),2.4),.6,0,1.6); d=SEHNE-GRIFF; dazu(GRIFF+.05,knarz(d),1.3,-.1,.5)
for i in range(18): q=GRIFF+.08+i/18*d*.95; dazu(q,celesta(ln(i,293.66),1.3),.20+.012*i,-.8+.09*i,1.4); dazu(q,harfe(i%14,.9),.20,.8-.09*i,.9)
dazu(GRIFF+.1,streich(d,(146.8,220,277.2,329.6),1.,2600)*np.linspace(.2,1,int(d*R)),1.2,0,1.); dazu(SEHNE,zupf(73.4,2.2,.9),1.6,0,.9); dazu(SEHNE,zupf(146.8,2.,.9),1.1,0,.9); dazu(SEHNE,stahl(1.6,2350,.7),.4,0,1.5)
# Spannen: Sehne ächzt, vier Elemente klingen an, Trommel steigert
d=SCHUSS-ZIEHT; x=np.linspace(0,1,int(d*R)); dazu(ZIEHT,rand(knarz(d)[:len(x)]*(.4+x),.02,.01),1.3,0,.3); dazu(ZIEHT,rand(filt(saege(73.4*2**(x*1.0),len(x)/R)[:len(x)],2200)*x**1.5,.05,.01),1.4,0,.4); dazu(ZIEHT,rand(filt(rausch(len(x)/R)[:len(x)],[2000,9000],"band")*x**2,.05,.004),.7,0,.4)
trommeln(ZIEHT+.1,SCHUSS-.12,.24,.06,.95); dazu(ZIEHT,streich(d,(146.8,185,220,277.2),1.,3200)*np.linspace(.3,1,int(d*R)),1.2,0,.9)
for i in range(4): dazu(ZIEHT+.2+i*.23,glocke(ln(4+2*i,293.66),1.8),.45,-.6+.4*i,1.3)
# Schuss: Zeitlupe, der Pfeil singt davon
dazu(SCHUSS,zupf(98,1.8,1.),2.0,0,.7); knall(SCHUSS,1.0,2.2); treffer(SCHUSS,(73.4,146.8,220,277.2,370),1.0,1.6); d=W1-SCHUSS; x=np.linspace(0,1,int(d*R))
dazu(SCHUSS+.03,rand(zisch(d,200,3800,.9)),2.4,0,.5); dazu(SCHUSS+.05,rand(np.sin(2*np.pi*np.cumsum(900+900*x**2)/R)*(.35-.1*x),.02,.05),.5,0,1.2); dazu(SCHUSS+.1,stimmen(d,(220,277.2,370,554.4),4),1.1,0,1.2)
# Die Reise: ein Puls, vier Farben
def puls(a,b,muster,g,s=.105):
    q=a; i=0
    while q<b-.04: f=muster[i%len(muster)]; (f and dazu(q,taiko(f,.5 if f>60 else .8),g*(1 if f<60 else .6),(-1)**i*.25,.35)); q+=s; i+=1
# 1 Lava: Blechbläser, Glut, schwere Trommeln
tor(W1,1.1); d=W2-W1; dazu(W1,rand(filt(rausch(d),[40,240],"band"),.05,.1),3.4,0,.2); puls(W1,W2,(50,0,70,50,0,70,50,70),1.2)
for q,n,l in((0,73.4,.42),(.42,87.3,.21),(.63,98,.42),(1.05,82.4,.3)): dazu(W1+q,horn(n*2,l+.1),1.0,-.2,.6); dazu(W1+q,horn(n*3,l+.1),.6,.3,.6)
for q in(.10,.38,.66,.94,1.2): dazu(W1+q,rand(filt(rausch(.5),[300,3500],"band")*np.exp(-T(.5)*7),.01,.1),1.5,(-1)**int(q*10)*.6,.5); dazu(W1+q,bumm(120,40,.5,1.,2.5),.8,(-1)**int(q*10)*.5,.4)
dazu(W1,rand(knirsch(d,45,(150,2600)),.02,.1),.9,0,.3)
# 2 Tiefsee: alles gedämpft, der Wal singt
tor(W2,1.); d=W3-W2; dazu(W2,rand(filt(rausch(d),[60,420],"band"),.05,.1),2.6,0,.3); puls(W2,W3,(46,0,0,46,0,0,46,0),1.0); dazu(W2+.25,walgesang(1.15,165),1.35,.5,1.8); dazu(W2+.75,walgesang(.8,250),.6,-.4,1.8)
for i in range(16): dazu(W2+rg.uniform(.02,d-.2),tropfton(rg.uniform(350,1100),.35),.32,rg.uniform(-.9,.9),.9)
for i in range(14): dazu(W2+i*.105,harfe((0,4,7,11,9,7,4,2)[i%8],1.4,146.83*2),.40,np.sin(i*1.3)*.7,1.2)
dazu(W2,streich(d,(110,164.8,220,277.2),1.,1300),1.5,0,1.2)
# 3 Eis: Glas, helle Glocken, hohe Stimmen
tor(W3,1.); d=W4-W3; dazu(W3,eis(d,60),1.2,0,.9); puls(W3,W4,(54,0,90,0,90,54,0,90),.85); dazu(W3,stimmen(d+.05,(440,554.4,659.3,830.6),4),1.2,0,1.4)
for i in range(12): dazu(W3+i*.1,celesta(ln((7,11,14,18,16,14,11,9)[i%8],293.66),1.4),.45,-.8+.14*i,1.4)
for i in range(6): dazu(W3+.05+i*.19,knirsch(.2,150,(1800,9000)),.9,(-1)**i*.7,.6)
# 4 Wüste: Laute, Handtrommeln, der Wurm bricht hervor
tor(W4,1.); d=HEIM-W4; puls(W4,HEIM,(56,0,84,84,0,56,84,0),1.25)
for i,n in enumerate((7,8,9,8,7,5,4,5,7,4,2,1,0)): dazu(W4+i*.105,ud(n,.8,293.66),.85,np.sin(i)*.3,.6)
for q,n,l in((.0,7,.5),(.5,8,.2),(.72,9,.6)): dazu(W4+q,geige(on(n,293.66),l+.1),.6,.2,.9)
WU=echt(9.35); dazu(WU,bumm(110,26,1.3,1.4,3),1.3,0,.4); dazu(WU,bruell(1.0,52),1.25,-.2,.8); dazu(WU,filt(rausch(1.),[200,2600],"band")*np.exp(-T(1.)*3),1.5,0,.5)
# Heim: Stille im Wald, die Gegner lauschen
knall(HEIM,.65,1.4); d=RISS-HEIM; dazu(HEIM+.1,rand(filt(rausch(d+.3),[300,1600],"band")*.3,.1,.2),.8,0,.3); dazu(HEIM+.15,vogelruf(3300,3),.3,-.6,1.2)
# Das Tor am Himmel geht auf
dazu(RISS,gong(73.4,4.),1.0,0,.9); d=ROLLE-RISS; x=np.linspace(0,1,int(d*R)); dazu(RISS,stimmen(d+.1,(146.8,220,293.7,370,440),4)[:len(x)]*(.4+.8*x),1.7,0,1.3); dazu(RISS+.05,rand(filt(rausch(len(x)/R)[:len(x)],[200,3000],"band")*x**2,.05,.02),1.2,0,.4); trommeln(RISS+.3,ROLLE-.05,.2,.07,.85)
[dazu(RISS+.1+i*.07,celesta(ln(i,293.66),1.5),.28,-.8+.09*i,1.4) for i in range(18)]
# Der Vogel: Schrei, Flügelschläge, Jagdmotiv
dazu(VOGEL+.12,adler(1.1),1.1,.2,1.6); knall(VOGEL+.1,.6,1.4)
for i in range(8): q=VOGEL+.2+i*.19; q<STURZ and (dazu(q,rand(zisch(.2,120,900,.35)),2.2,(-1)**i*.3,.3),dazu(q+.03,bumm(90,40,.25,.5,1.8),.8,0,.2))
for q,n,l in((0,7,.2),(.2,9,.2),(.4,11,.34)): dazu(ROLLE+q,geige(ln(n,293.66),l+.08),.8,-.1,.9); dazu(ROLLE+q,horn(ln(n,73.4),l+.08),.8,.2,.8)
d=ZU-STURZ; x=np.linspace(0,1,int(d*R)); dazu(STURZ-.05,adler(.5,1700),.9,-.2,1.2); dazu(STURZ,rand(np.sin(2*np.pi*np.cumsum(1700*2**(-x*2.6))/R)*x*.6+filt(rausch(len(x)/R)[:len(x)],[300,3200],"band")*x**1.5*2.6,.02,.004),1.5,0,.3)
# Einschlag aller Elemente
knall(ZU,1.35,3.2); treffer(ZU+.01,(73.4,110,146.8,220,277.2,370),1.2,2.2); dazu(ZU+.02,eis(1.4,70),1.3,.4,.8); dazu(ZU+.05,platsch(1.8),1.6,-.5,.6); dazu(ZU+.05,rand(filt(rausch(1.6),[80,700],"band")*np.exp(-T(1.6)*1.6),.01,.3),2.6,0,.3)
# Der Weltenbaum bricht hervor: das große Thema
dazu(BAUM,bumm(130,24,2.4,1.8,3.2),1.6,0,.5); dazu(BAUM,knirsch(1.6,120,(70,1700)),1.8,0,.5); dazu(BAUM+.05,knarz(1.6)*np.linspace(1,.3,int(1.6*R)),1.5,.2,.6)
d=RUHE-BAUM; dazu(BAUM+.1,stimmen(d,(146.8,220,293.7,370,440),4),2.0,0,1.3); dazu(BAUM+.1,horn(146.8,d-.1),1.0,-.3,1.); dazu(BAUM+.1,horn(220,d-.1),.8,.3,1.)
THEMA=((0,7,.42),(.42,8,.21),(.63,11,.63),(1.26,10,.21),(1.47,9,.42),(1.89,11,.21),(2.1,14,.7))
for q,n,l in THEMA: dazu(BAUM+.1+q,geige(ln(n,293.66),l+.1),1.0,-.2,1.); dazu(BAUM+.1+q,geige(ln(n,146.83),l+.1),.8,.2,1.); dazu(BAUM+.1+q,horn(ln(n,73.42),l+.1),.7,0,.9)
puls(BAUM+.1,RUHE-.1,(50,0,78,0,50,78,0,78),1.1); [dazu(BAUM+.2+i*.05,harfe(i%18,1.5),.22,np.sin(i*.7)*.8,1.) for i in range(36)]
for i in range(30): dazu(BAUM+.8+rg.uniform(0,1.4),celesta(ln(int(rg.integers(7,21)),293.66),1.2),.16,rg.uniform(-.9,.9),1.4)
# Blütenregen: die Flöte vom Anfang, Harfe, Streicher
A=RUHE-.1; d=DAUER-A; dazu(A,streich(d,(146.8,220,277.2,370),1.,1700),1.0,0,1.2); dazu(A,stimmen(d,(220,293.7,440),3),.7,0,1.3); dazu(A,rand(filt(rausch(d),[300,1600],"band")*.3,.3,.4),.7,0,.3)
for i,n in enumerate((0,4,7,8,11,14,11,8,9,13,16,13,9,7,4,7,11,14)): dazu(A+.05+i*.17,harfe(n),.46,np.sin(i)*.6,1.)
for q,n,l in((.1,11,.5),(.6,10,.25),(.85,9,.7),(1.6,8,.3),(1.9,7,1.1)): dazu(A+q,floe(ln(n,293.66),l+.05),.62,.15,1.2)
for q,f,p in((.5,3000,-.6),(1.7,3700,.6),(2.6,2800,-.2)): dazu(A+q,vogelruf(f,4),.24,p,1.1)
B=echt(18.35); dazu(B,celesta(ln(14,293.66),2.),.8,-.1,1.6); dazu(B+.08,celesta(ln(18,293.66),2.),.6,.1,1.6); d=DAUER-echt(17.95); dazu(echt(17.95),rand(zisch(d,300,4200,.85)),1.4,0,.5)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=duck(ZIEHT-.05,ZIEHT+.3,.7)*duck(SCHUSS-.06,SCHUSS-.004,.12)*duck(W2,W3,.8)*duck(HEIM+.25,RISS-.02,.5)*duck(ZU-.05,ZU-.004,.12)*duck(RUHE,DAUER,.72)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/weltenbogen.mp3"],check=True); os.remove(w)
    print("Griff",round(GRIFF,2),"Schuss",round(SCHUSS,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
