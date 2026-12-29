# Erzeugt den Soundtrack sound/himmelsspalter.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
N=int((DAUER+.3)*R); L=np.zeros((N,2)); H=np.zeros((N,2)); rg=np.random.default_rng(5)   # L: trocken, H: Hallanteil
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
ZIEHEN,BLITZ,WACHS,WOLKE,WEIT,HOLT,HIEB,SCHNITT,SPALT,RINGE,REGEN,GROSS,RUHE,SCHLUSS=(echt(x) for x in(3.0,3.9,4.65,5.3,6.4,7.3,7.7,8.1,8.75,11.0,12.3,13.45,15.9,17.3))
DOR=[0,2,3,5,7,9,10]; dn=lambda i,b=146.83: b*2**((DOR[i%7]+12*(i//7))/12)                     # dorisch auf D, klingt nordisch
def horn(f,d,g=1.):                                        # tiefes Kriegshorn
    t=T(d); h=np.minimum(t/.12,1)*np.minimum((d-t)/(d*.35),1); x=saege(f*(1-.03*np.exp(-t*9)),d,5,.004)+.6*saege(f*1.5,d,3,.004)*.5
    return np.tanh(filt(x,500+1500*1,"low")*(1+.8*h)*1.8)*h*g
def donner(d,g=1.):                                        # Blitz mit rollendem Nachhall
    t=T(d); r=1+.8*filt(rausch(d),7)/.02*.012; x=filt(rausch(d),[1500,9000],"band")*np.exp(-t*20)*2.6+filt(rausch(d),420)*np.exp(-t*(3.4/d))*3.2*np.clip(1+.7*np.sin(2*np.pi*3.1*t+1)*np.sin(2*np.pi*1.7*t),.2,2)
    for q in(.0,.05,.11): i=int(q*R); m=int(.03*R); x[i:i+m]+=rg.normal(size=m)*np.exp(-np.arange(m)/m*6)*3
    return np.tanh(x*1.3)*np.linspace(1,0,len(t))**.6*g
def strom(d): t=T(d); return filt(np.sign(np.sin(2*np.pi*50*t+3*np.sin(2*np.pi*7*t)))*(rg.uniform(size=len(t))>.5)*.4+filt(rausch(d),[2500,9000],"band")*(np.sin(2*np.pi*31*t)>.3),[200,9000],"band")
def leier(i,d=1.6,b=146.83): return zupf(dn(i,b),d,.55)+.6*zupf(dn(i,b)*1.003,d,.7)
def stimmen(d,fs,hell=4.): t=T(d); h=np.minimum(t/.25,1)*np.minimum((d-t)/(.3*d),1); return chor(d,fs,hell)*h
def meeres(d): t=T(d); return filt(rausch(d),[90,900],"band")*(.6+.4*np.sin(2*np.pi*.45*t))
# Sturm: Regen, Wellen, ferner Donner, dann friert alles ein
d=GRIFF; dazu(0,rand(filt(rausch(d+.05),[2500,9000],"band")*.30+meeres(d+.05)*.9,.05,.03),.95,0,.15); dazu(echt(.35),donner(1.7,1.),1.25,-.4,.7); dazu(echt(1.30),donner(1.2,1.),.7,.5,.8); dazu(.1,horn(73.4,1.5),.75,0,1.)
dazu(GRIFF,klick(),1.1,0,.8); dazu(GRIFF,bumm(120,38,1.2,.7,2),1.2,0,.6); dazu(GRIFF+.02,rand(np.sin(2*np.pi*np.cumsum(np.linspace(1200,300,int(.35*R)))/R)*.4,.005,.2),.35,0,1.2)
# Stille, neun Runen zünden, von der Spitze zum Griff
for i in range(9): q=echt(1.9+.10+i*.055); dazu(q,glocke(dn(i+3,587.3),1.6),.26+.02*i,-.4+.1*i,1.2); dazu(q,taiko(60+i*3,.35),.55,0,.3); dazu(q,rand(strom(.09),.002,.04),.25,0,.3)
d=ZIEHEN-echt(2.5); x=np.linspace(0,1,int(d*R)); dazu(echt(2.5),knirsch(d,120,(120,1800))*(.3+.9*x[:int(d*R)]),1.4,0,.3); dazu(echt(2.5),rand(filt(saege(55*2**(x*.8),len(x)/R)[:len(x)],900)*x,.05,.01),1.2,0,.3)
# Raus aus dem Fels
dazu(ZIEHEN,stahl(2.2,1750,1.6),1.35,.1,1.); dazu(ZIEHEN+.01,stahl(1.6,2600,1.),.6,-.2,1.); knall(ZIEHEN,.8,1.6); treffer(ZIEHEN,(73.4,110,146.8,220,293.7),.8,1.4); dazu(ZIEHEN+.05,rand(zisch(.6,300,5000,.3)),1.6,0,.4)
trommeln(ZIEHEN+.35,BLITZ-.05,.18,.05,.8); d=BLITZ-ZIEHEN-.35; x=np.linspace(0,1,int(d*R)); dazu(ZIEHEN+.35,stimmen(d+.05,(146.8,174.6,220)),.8,0,.9)
# Der Blitz schlägt ein, die Klinge zerspringt und schwebt
knall(BLITZ,1.0,2.); dazu(BLITZ,donner(2.2,1.),1.7,.1,.6); dazu(BLITZ+.10,donner(1.2,1.),.8,-.5,.6); dazu(BLITZ+.05,rand(strom(WACHS-BLITZ),.01,.05),.75,.2,.3); dazu(BLITZ+.05,eis(.9,40),.7,0,.8); treffer(BLITZ,(73.4,146.8,174.6,220,293.7),.9,1.2)
# Die Klinge schießt in den Himmel
d=WOLKE-WACHS; x=np.linspace(0,1,int(d*R)); dazu(WACHS,bumm(200,28,1.4,1.6,3),1.3,0,.4); dazu(WACHS,rand(zisch(d+.15,90,5200,.93)),3.6,0,.3); dazu(WACHS,rand(np.sin(2*np.pi*np.cumsum(110*2**(x*3))/R)*(.2+.6*x)+filt(saege(73.4*2**(x*2),len(x)/R)[:len(x)],3000)*x,.02,.01),.7,0,.6); trommeln(WACHS,WOLKE-.03,.085,.045,.9)
# Über den Wolken: Weite, Glocken, Chor
knall(WOLKE,.7,1.6); d=WEIT-WOLKE; dazu(WOLKE+.02,stimmen(d+.15,(293.7,349.2,440,587.3),4),1.7,0,1.3); [dazu(WOLKE+.06+i*.12,glocke(dn((7,9,11,14,11,9,13,16)[i%8],293.7),2.2),.34,-.7+.18*i,1.4) for i in range(8)]; dazu(WOLKE,horn(146.8,d+.2),.7,0,1.2)
# Totale: Gewitter um die Klinge
d=HOLT-WEIT; dazu(WEIT,bumm(140,30,1.4,1.2,3),1.1,0,.5); dazu(WEIT,horn(73.4,d+.1),1.2,-.2,.9); dazu(WEIT,horn(110,d+.1),.8,.2,.9)
for i in range(5): dazu(WEIT+.05+(i+1)*.17,donner(.7,1.),.75,(-1)**i*.6,.6)
trommeln(WEIT,HOLT,.16,.10,1.1); dazu(WEIT,rand(strom(d),.05,.05),.35,0,.4)
# Ausholen, alles wird langsam, der Hieb
dazu(HOLT,rand(zisch(HIEB-HOLT,80,700,.95)),2.2,0,.5); dazu(HOLT,stimmen(HIEB-HOLT+.1,(73.4,146.8),3),.9,0,.8); d=SCHNITT-HIEB; dazu(HIEB+.06,rand(zisch(d-.05,60,2600,.55)),5.0,0,.4); dazu(HIEB+.05,rand(filt(rausch(d),140),.15,.05),4.0,0,.1); dazu(HIEB+.2,donner(1.2,.8),.9,0,.5)
[dazu(HIEB+i*d/3,bumm(56,36,.35,.1,1.2),1.6,0,.2) for i in range(3)]
# Der Schnitt: ein Ton, dann nichts
dazu(SCHNITT+.03,stahl(2.0,3100,1.5),1.2,0,1.8); dazu(SCHNITT+.03,rand(filt(rausch(.05),5000,"high"),.001,.03),1.2,0,.8); [dazu(SCHNITT+q,bumm(60,38,.3,.1,1.2),1.0,0,.2) for q in(.22,.48)]
# Der Himmel reißt auf
knall(SPALT,1.25,3.2); dazu(SPALT,donner(3.,1.),1.5,0,.6); dazu(SPALT+.02,knirsch(1.8,160,(80,2400))*np.linspace(1,.1,int(1.8*R)),1.7,0,.6); treffer(SPALT,(73.4,110,146.8,220,293.7,370),1.1,2.4)
d=RINGE-SPALT; dazu(SPALT+.15,platsch(2.0),1.7,-.5,.6); dazu(SPALT+.2,platsch(2.0),1.7,.5,.6); dazu(SPALT+.1,rand(filt(rausch(d),[70,600],"band")*np.linspace(1,.4,int(d*R)),.1,.2),2.4,0,.2)
DU=(146.8,185,220,293.7,370); dazu(SPALT+.35,stimmen(d-.35,DU,4),1.9,0,1.2); dazu(SPALT+.35,horn(146.8,d-.4),1.0,-.3,1.1); dazu(SPALT+.35,horn(220,d-.4),.7,.3,1.1)
MM=((0,.45,293.7),(.45,.22,329.6),(.67,.22,370),(.89,.55,440),(1.44,.4,392),(1.84,.3,370))
def geige(f0,l): t=T(l); v=1+.007*np.sin(2*np.pi*5.6*t)*np.clip(t/.2-.3,0,1); return rand(filt(sum(2*((np.cumsum(f0*v*(1+k))/R)%1)-1 for k in(-.004,-.001,.002,.005))/4,3800),.04,.09)
for q,l,f in MM: dazu(SPALT+.35+q,geige(f,l+.1),.75,-.15,1.); dazu(SPALT+.35+q,geige(f/2,l+.1),.5,.2,1.)
q=SPALT+.35
while q<RINGE-.1: dazu(q,taiko(50,.9),1.1,0,.5); dazu(q+.22,taiko(78,.5),.5,.3,.4); dazu(q+.335,taiko(78,.5),.5,-.3,.4); q+=.45
# Runenkreise drehen sich ein
for i in range(3): q=RINGE+i*.16; dazu(q,gong((73.4,110,146.8)[i],3.),.65,(-1)**i*.3,.9); dazu(q,rand(zisch(.5,300,3000,.3)),1.1,(-1)**i*.5,.6); dazu(q,ratsche(.5,8),.35,(-1)**i*.4,.6)
for i in range(20): dazu(RINGE+.35+i*.035,stahl(.7,2300+80*i,.7),.17,-.9+.09*i,1.)
d=REGEN-RINGE; x=np.linspace(0,1,int(d*R)); dazu(RINGE,rand(chor(d,(146.8,174.6,220,293.7),4)[:len(x)]*(.4+.8*x),.1,.02),1.5,0,1.); trommeln(RINGE+.5,REGEN,.15,.05,.9)
# Schwertregen
dazu(REGEN-.05,rand(zisch(.5,3000,500,.3)),2.0,0,.4)
for i in range(1,41):
    q=REGEN+.10+(i*17%40)/40*.95; p=np.sin(i*2.4)*.8; dazu(q-.1,rand(zisch(.12,4500,900,.8)),.7,p,.3); dazu(q,stahl(.6,1900+rg.uniform(-400,900),.8),.42,p,.7); dazu(q,bumm(190,46,.45,1.,2.6),.62,p,.35)
reiter_=[(REGEN+i*.112,(50,78,78,62,78,78)[i%6]) for i in range(int((GROSS-REGEN)/.112))]; [dazu(q,taiko(f,.6),.9 if f<70 else .5,0,.4) for q,f in reiter_]
# Das große Schwert
dazu(GROSS-.25,stimmen(ZU-GROSS+.25,(73.4,110,146.8,220),3),1.6,0,.9); d=ZU-GROSS; x=np.linspace(0,1,int(d*R)); dazu(GROSS,rand(np.sin(2*np.pi*np.cumsum(1300*2**(-x*3.2))/R)*x*.6+filt(rausch(len(x)/R)[:len(x)],[200,2200],"band")*x**2*2.8,.05,.004),1.3,0,.3); dazu(GROSS-.2,horn(98,.9),1.1,0,.8); trommeln(GROSS,ZU-.05,.10,.035,.9)
knall(ZU,1.35,3.4); dazu(ZU,donner(3.,1.),1.4,0,.6); dazu(ZU,stahl(3.,900,1.4),1.2,0,1.2); treffer(ZU+.01,(73.4,110,146.8,220,293.7,370),1.2,2.6); dazu(ZU+.03,gong(55,5.),1.,0,.8)
W=echt(14.95); dazu(W,bumm(150,26,1.8,1.6,3),1.6,0,.5); dazu(W,platsch(2.6),2.6,0,.6); dazu(W+.1,platsch(2.2),1.5,.6,.6); dazu(W+.15,platsch(2.2),1.5,-.6,.6); dazu(W,rand(filt(rausch(1.6),[60,500],"band"),.02,1.),3.0,0,.3)
# Ruhe: die Melodie kehrt leise zurück, das Meer atmet
A=RUHE-.15; d=DAUER-A; dazu(A,rand(meeres(d)*.8,.4,.4),.9,0,.2); dazu(A,stimmen(d,(146.8,220,293.7,370),3),.75,0,1.2)
for i,(q,n) in enumerate(((0,0),(.24,4),(.48,7),(.72,9),(.96,8),(1.2,7),(1.44,4),(1.68,7),(1.92,11),(2.2,9),(2.5,7),(2.75,14))): dazu(A+.1+q,zupf(293.7*2**((0,2,4,5,7,9,11)[n%7]/12+n//7)/2,2.2,.7),.50,np.sin(i*1.4)*.6,1.)
for q,l,f in MM[:4]: dazu(A+.15+q*1.25,geige(f,l*1.25+.1),.34,-.2,1.2)
P=echt(17.62); dazu(P-.2,rand(zisch(.22,400,3000,.9)),1.0,0,.3); dazu(P,stahl(2.,1600,1.3),1.0,0,1.2); dazu(P,bumm(120,34,1.2,1.2,2.6),1.5,0,.5); dazu(P,taiko(52,1.),1.1,0,.5)
for i in range(5): dazu(P+.25+i*.16,glocke(dn(7+2*i,293.7),1.8),.22,-.4+.2*i,1.3)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=duck(GRIFF+.10,echt(2.5),.55)*duck(BLITZ-.05,BLITZ-.004,.15)*duck(HOLT,HIEB,.6)*duck(SCHNITT-.02,SCHNITT+.02,.15)*duck(SCHNITT+.03,SPALT-.004,.42)*duck(ZU-.05,ZU-.004,.12)*duck(RUHE,DAUER,.72)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/himmelsspalter.mp3"],check=True); os.remove(w)
    print("Griff",round(GRIFF,2),"Schnitt",round(SCHNITT,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
