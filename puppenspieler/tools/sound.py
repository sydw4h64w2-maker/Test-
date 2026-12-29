# Erzeugt den Soundtrack sound/puppenspieler.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
R=44100; SCHNIPP,ZU,DAUER=(echt(zahl(n)) for n in("ERSTARREN","EINSCHLAG","DAUER"))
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
TAKT=.42; SPOT,SCHNITT,TANZ,AUS=echt(7.95),echt(12.5),echt(9.3),echt(18.3)
def orgel(f,d,a=.012):                                     # Jahrmarktorgel: Pfeifen mit Tremolo
    t=T(d); v=1+.006*np.sin(2*np.pi*6.2*t); x=sum(g*np.sin(2*np.pi*np.cumsum(f*k*v)/R+k) for k,g in((1,1),(2,.55),(3,.42),(4,.2),(6,.14),(8,.08))); return rand(x*(1+.18*np.sin(2*np.pi*6.2*t))/2,a,.05)
def tuba(f,d=.34): t=T(d); return rand(np.tanh((saege(f,d,3,.004)*.8+np.sin(2*np.pi*f*t)*1.4)*1.2)*np.exp(-t*4),.008,.05)
def schelle(g=1.): t=T(.5); return sum(np.sin(2*np.pi*f*t+p)*np.exp(-t*q) for f,p,q in((3150,0,9),(4420,1,12),(5870,2,15),(7340,.5,19)))/3*(1+.8*np.sin(2*np.pi*31*t)*np.exp(-t*8))*g
def rassel(d,dicht=16):                                    # viele Schellen der Narrenkappe
    x=np.zeros(int(d*R)+R)
    for q in rg.uniform(0,d,int(dicht*d)+1): k=schelle(rg.uniform(.3,1)); i=int(q*R); x[i:i+len(k)]+=k
    return x
def lachen(n=5,f=150,d=.135):                              # hämisches Kichern: Kehlton mit Formanten, Silbe für Silbe tiefer
    x=[]
    for i in range(n):
        t=T(d); p=f*(1.35-.09*i)*(1+.25*np.exp(-t*30)-.6*t); s=2*((np.cumsum(p)/R)%1)-1; s=s+rausch(d)*.25; h=np.minimum(t/.012,1)*np.exp(-t*17); x.append(np.tanh((filt(s,[650,1150],"band")*2+filt(s,[1500,2500],"band")*1.2+filt(s,300)*.6)*2.2)*h)
    return np.concatenate(x)
def beifall(d,dicht=420):                                  # Publikum klatscht
    x=np.zeros(int(d*R)+R//10)
    for q in rg.uniform(0,d,int(dicht*d)):
        m=int(rg.uniform(.004,.012)*R); i=int(q*R); k=rg.normal(size=m)*np.exp(-np.arange(m)/m*4)*rg.uniform(.2,1); x[i:i+m]+=k
    return filt(x,[700,4200],"band")*1.4
def ruck(f): t=T(.9); return np.sin(2*np.pi*np.cumsum(f*(1+.5*np.exp(-t*40)))/R)*np.exp(-t*7)+zupf(f,.9,.9)*.8
def treffer(t0,fs,g,lang=1.3):                             # Orchesterschlag
    t=T(lang); x=sum(saege(f,lang,5,.007) for f in fs)/len(fs)*2.6; dazu(t0,rand(filt(x,4200)*np.exp(-t*2.6),.004,.2),g,0,.7); dazu(t0,taiko(50,1.),g*1.1,0,.5); dazu(t0,filt(rausch(.9),3000,"high")*np.exp(-T(.9)*5),.35*g,0,.8)
# Dunkler Saal: Spieluhr allein, der Scheinwerfer klackt an
dazu(.04,klick(),.8,0,.9); dazu(.05,rand(filt(saege(110,1.2),240),.2,.1),.25,0,.6)
for q,n in((.10,4),(.38,7),(.66,9),(.94,8)): dazu(q,spieluhr(n),.5,-.3+.07*n-.2,1.)
# Fingerschnippen, die Rampenlichter schlagen reihum an
dazu(SCHNIPP,klick(),1.9,.2,1.); dazu(SCHNIPP,filt(rausch(.08),[1800,6500],"band")*np.exp(-T(.08)*90),2.4,.2,.9)
for i in range(9):
    q=SCHNIPP+.10+i*.075; dazu(q,klick(),.6,-.1*i,.6); dazu(q,klick(),.5,.1*i,.6); dazu(q,bumm(130+9*i,60,.3,.4),.35,0,.4)
trommeln(SCHNIPP+.25,echt(2.46),.13,.045,.55); d=1.0; dazu(echt(1.48),rand(filt(sum(saege(f,d) for f in(110,164.8,220))/2,2600)*np.linspace(0,1,int(d*R))**2,.02,.01),.5,0,.4)
# Vorhang auf: Tusch, die Papierwelt klappt hoch, Walzer
AUF=echt(2.5); treffer(AUF,(110,164.8,220,261.6,329.6,440),1.0,1.6); dazu(AUF-.03,rand(zisch(.8,300,3800,.25)),1.5,0,.5); dazu(AUF,rand(filt(rausch(.7),[200,1600],"band"),.02,.4),.7,0,.4)
for i,a in enumerate((2.86,2.98,3.02,3.12,3.16,3.2,3.26,3.3,3.32,3.34,3.40,3.45)): dazu(echt(a),filt(rausch(.16),[300+60*i,2400+200*i],"band")*np.exp(-T(.16)*26)*2.2,.7,np.sin(i*2.2)*.8,.4); dazu(echt(a)+.22,taiko(110+8*i,.25),.28,np.sin(i*2.2)*.8,.3)
for i in range(11): dazu(echt(3.2)+i*.05,schelle(.7),.16,np.sin(i*1.7)*.8,.8)
BASS=[0,4,0,3,4,0]
q=echt(2.86)
for i in range(4):
    dazu(q,tuba(note(BASS[i],55),.3),.75,0,.3)
    for k in(1,2): [dazu(q+k*.17,orgel(note(BASS[i]+j,220),.12),.13,.3*(-1)**k,.4) for j in(0,2,4)]
    q+=.51
for i,n in enumerate((11,9,8,9,7,8,4,6,7)): dazu(echt(2.86)+i*.17,orgel(note(n,440),.16),.17,-.2,.5); dazu(echt(2.86)+i*.17,spieluhr(n,.9),.24,.3,.6)
# Fäden fallen, Ruck, das Licht sinkt
F=echt(4.35); dazu(echt(4.05),rand(zisch(.34,2000,9000,.95)),.6,0,.6)
for i in range(16): dazu(F+i*.022,zupf(note(18-i,220)*2,1.1,.95),.24,np.sin(i*2.3)*.8,.8)
for i in range(7): dazu(F+.02+i*.04,rand(zisch(.12,2500,9000,.8)),.4,np.sin(i*2)*.8,.4)
Z=echt(4.95); treffer(Z,(82.4,123.5,164.8,233.1),.75,1.3); [dazu(Z+i*.012,ruck(110*1.26**i),.3,-.6+.3*i,.7) for i in range(5)]; dazu(Z,knirsch(.5,45,(200,1500)),.8,.2,.6)
# Der Blick wandert nach oben: Knarren, tiefer Chor
a0=echt(5.1); d=SPOT-a0-.02; auf=np.linspace(0,1,int(d*R)); dazu(a0,rand(chor(d,(55,82.4,110,116.5),4)*(.25+.75*auf**1.6),.4,.02),1.0,0,.9); dazu(a0,rand(filt(saege(41.2,d,5,.01),200)*(.4+.6*auf),.4,.02),.8,0,.3)
for i in range(6): dazu(a0+.1+i*.27,knirsch(.24,30,(250,1300))*np.linspace(1,.2,int(.24*R)),.7,-.5+.2*i,.8); dazu(a0+.05+i*.27,zupf(note(i*2,110),1.2,.4),.35,.5-.2*i,.9)
for i,n in enumerate((4,7,9,8,11,10)): dazu(a0+.2+i*.27,spieluhr(n,1.6),.24,np.sin(i)*.6,1.1)
# Augen auf, das Grinsen, Kichern
A=echt(7.05); dazu(A,bumm(160,28,1.4,1.2,3),1.0,0,.6); dazu(A,glocke(932,2.4),.4,.2,1.1); dazu(A,glocke(659,2.6),.35,-.2,1.1); dazu(A+.32,stahl(.7,2700,.8),.4,0,.9); dazu(A+.40,lachen(3,120,.13),.8,0,1.)
d=SPOT-A-.3; dazu(A+.3,rand(zisch(d,200,7000,.97)),.9,0,.3); dazu(A+.3,rand(filt(sum(saege(f,d) for f in(110,155.6,220,311))/2,3000)*np.linspace(0,1,int(d*R))**2.4,.02,.005),.7,0,.4)
# Alle Scheinwerfer an
for i in range(4): dazu(SPOT+i*.045,klick(),1.1,(-1)**i*.6,.6)
treffer(SPOT,(55,110,164.8,207.7,261.6,329.6,415.3),1.35,2.2); dazu(SPOT,bumm(210,26,2.,2,3.6),1.2,0,.5); dazu(SPOT+.02,rassel(1.0,22),.5,0,.8); dazu(SPOT+.28,lachen(6,170,.14),1.25,.1,.9)
def marsch(q0,takte,mel,g=1.):                             # Zirkusmarsch im Takt der Marionetten
    for i in range(takte):
        q=q0+i*TAKT; b=(0,4,3,4,0,4)[i%6]; dazu(q,tuba(note(b,55),.2),1.15*g,0,.3); dazu(q,taiko(64,.4),.9*g,0,.3); dazu(q+TAKT/2,filt(rausch(.1),[2500,9000],"band")*np.exp(-T(.1)*45),.9*g,.1,.3)
        for j in((0,2,4) if b!=4 else (1,3,6)): dazu(q+TAKT/2,orgel(note(j+(4 if b==4 else 0),220),.13),.20*g,.35,.4)
        dazu(q,rassel(.05,20),.18*g,-.4,.5)
    for k,n in enumerate(mel):
        if n is not None: dazu(q0+k*TAKT/4,orgel(note(n,440),TAKT/4*.95),.36*g,-.15,.5); dazu(q0+k*TAKT/4,spieluhr(n+7,.5),.16*g,.3,.6)
marsch(echt(8.46),2,(7,6,7,8,9,8,7,6),.8); marsch(TANZ,5,(11,10,11,9,7,None,7,8,9,8,7,6,4,None,4,None,11,10,11,12,14,None,11,None),1.05)
for i in range(6): dazu(TANZ+i*TAKT-.02,knirsch(.10,50,(500,2600)),.5,(-1)**i*.5,.4)
# Hochziehen, die Schere kommt
a0=echt(11.45); d=echt(12.12)-a0; dazu(a0,rand(filt(sum(saege(f*np.linspace(1,1.5,int(d*R)).mean(),d) for f in(110,164.8,233.1))/2,3600)*np.linspace(.2,1,int(d*R)),.03,.05),.6,0,.5); trommeln(a0,a0+d,.12,.05,.6)
for i in range(8): dazu(a0+i*.07,zupf(note(i+4,220),.8,.7),.3,np.sin(i)*.6,.5)
S_=echt(11.62); dazu(S_,rand(zisch(.45,500,5000,.6)),1.1,.5,.4); dazu(S_+.12,stahl(1.8,1450,1.4),.8,.4,.9); dazu(echt(11.8),rand(filt(rausch(.34),[4200,10500],"band")*np.linspace(.2,1,int(.34*R)),.03,.03),.9,.3,.7); dazu(echt(12.08),stahl(1.2,2350,1.),.5,.1,1.)
q=echt(12.14); d=SCHNITT-q; dazu(q,rand(chor(d,(116.5,164.8,233.1),4)*np.linspace(.3,1,int(d*R)),.1,.004),.9,0,.8); [dazu(q+.05+i*d/4,bumm(62,40,.3,.1,1.2),1.3,0,.2) for i in range(4)]
# SCHNIPP: alle Fäden reißen
dazu(SCHNITT-.05,filt(rausch(.055),[3000,11000],"band")*np.linspace(.2,1,int(.055*R))*2,1.4,0,.3); dazu(SCHNITT,stahl(2.2,1750,2.),1.5,0,1.); dazu(SCHNITT+.004,klick(),2.4,0,.6); dazu(SCHNITT,bumm(190,30,1.5,2.,4),1.3,0,.5)
for i in range(14): t=T(1.0); f=note(16-i%9,220)*(1+.02*i); dazu(SCHNITT+.02+i*.035,zupf(f,1.0,.95)*1.0+.5*np.sin(2*np.pi*np.cumsum(f*2*np.exp(-t*2.2))/R)*np.exp(-t*6),.34,np.sin(i*2.1)*.9,.8)
d=echt(13.12)-SCHNITT-.35; t=T(d); dazu(SCHNITT+.35,rand(np.sin(2*np.pi*np.cumsum(900*np.exp(-t*2.6))/R)*.7,.05,.05),.3,0,.6)       # alles sackt ab
for i in range(5): dazu(echt(13.05+.018*i),taiko(70+7*i,.5),.9,-.6+.3*i,.4); dazu(echt(13.05+.018*i),filt(rausch(.2),[200,1500],"band")*np.exp(-T(.2)*20)*2,.7,-.6+.3*i,.3)
for i,a in enumerate((12.98,13.06,13.12,13.2,13.24,13.3,13.34)): dazu(echt(a),filt(rausch(.25),[250,2600],"band")*np.exp(-T(.25)*16)*2,.7,np.sin(i*2)*.8,.4)
dazu(echt(12.85),lachen(4,190,.13),.8,.2,1.)
# Hebebühne, das Buch schließt sich
H_=echt(13.0); dazu(H_,rand(filt(saege(48,.5,5,.02),500)*np.linspace(.6,1,int(.5*R)),.02,.03),.9,0,.3); dazu(H_,ratsche(.42,14),.7,0,.4); dazu(H_+.42,taiko(44,1.),1.2,0,.5)
K=echt(13.72); d=ZU-K; dazu(K-.35,rand(filt(sum(saege(f,.35+d) for f in(82.4,123.5,164.8,246.9))/2,2800)*np.linspace(0,1,int((.35+d)*R))**2,.02,.004),.9,0,.4); dazu(K-.05,rand(zisch(d+.05,90,1500,.97)),2.6,0,.2); dazu(K,knirsch(d,60,(120,900)),1.1,0,.4)
knall(ZU,1.25,3.2); dazu(ZU,filt(rausch(.12),[900,5000],"band")*np.exp(-T(.12)*50)*3,1.6,0,.6); treffer(ZU+.01,(41.2,55,82.4,110,164.8),1.1,2.4); dazu(ZU+.03,gong(55,4.5),.8,0,.8)
for i in range(16): dazu(ZU+.35+i*.07,filt(rausch(.10),[1800,7000],"band")*np.exp(-T(.10)*30),.35*np.exp(-i*.1),np.sin(i*2.7)*.9,.5)    # Papierschnipsel
# ENDE: aus Moll wird Dur, das Publikum klatscht
DUR=[0,2,4,5,7,9,11]; dn=lambda i,b=440.: b*2**((DUR[i%7]+12*(i//7))/12); a0=ZU+1.05; q=a0
for i,n in enumerate((4,2,4,7,6,4,5,3,5,8,7,5,4,2,1,0)):
    if q+.2>AUS: break
    dazu(q,orgel(dn(n),.22),.17,-.2,.6); t=T(1.4); f=dn(n)*2; dazu(q,(np.sin(2*np.pi*f*t)+.3*np.sin(2*np.pi*3.01*f*t)*np.exp(-t*9))*np.exp(-t*3.4),.30,.25,.9)
    if i%3==0: dazu(q,tuba([110,82.4,73.4,82.4,110,82.4][i//3%6]*.5*2,.3),.6,0,.3)
    else: [dazu(q,orgel(dn(j,220),.10),.10,.3,.4) for j in(0,2,4)]
    q+=.215
F2=echt(15.2); dazu(F2,rand(zisch(.74,5000,500,.75)),1.0,-.2,.5); dazu(echt(15.92),klick(),1.0,.1,.6); dazu(echt(15.92),taiko(88,.4),.8,.1,.4); dazu(echt(15.92),glocke(1320,1.6),.35,.1,1.)
q=echt(16.35); d=AUS-q; dazu(q,rand(beifall(d)[:int(d*R)]*np.interp(np.linspace(0,1,int(d*R)),[0,.25,.8,1],[0,.9,1,.7]),.05,.02),.75,-.3,.7); dazu(q+.05,rand(beifall(d-.05)[:int((d-.05)*R)]*np.interp(np.linspace(0,1,int((d-.05)*R)),[0,.3,.8,1],[0,.8,1,.7]),.05,.02),.75,.3,.7)
dazu(echt(17.05),rassel(.5,16),.4,0,.8); dazu(echt(16.95),rand(zisch(.8,300,3000,.6)),1.1,0,.4); dazu(echt(17.72),bumm(110,40,.6,.6),.6,0,.4)
# Licht aus. Zwei Augen.
dazu(AUS,klick(),2.2,0,1.2); dazu(AUS,bumm(90,30,.8,.5),.9,0,.6); dazu(AUS+.10,lachen(3,105,.12),1.3,0,1.1); dazu(AUS+.12,schelle(1.),.35,.3,1.)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=duck(0,SCHNIPP-.01,.45)*duck(echt(5.1),echt(7.0),.6)*duck(echt(12.2),SCHNITT-.004,.30)*duck(ZU-.05,ZU-.004,.12)*duck(AUS+.03,DAUER,.8)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/puppenspieler.mp3"],check=True); os.remove(w)
    print("Schnipp",round(SCHNIPP,2),"Schnitt",round(SCHNITT,2),"Zu",round(ZU,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
