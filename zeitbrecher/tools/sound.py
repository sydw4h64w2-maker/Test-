# Erzeugt den Soundtrack sound/zeitbrecher.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
R=44100; KLICK,HIEB,DAUER=(echt(zahl(n)) for n in("ERSTARREN","EINSCHLAG","DAUER"))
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
WURF=echt(8.95); BRUCH=echt(zahl("EINSCHLAG")+.42); ZU=echt(15.55)
def spieluhr(n,d=1.8): t=T(d); f=note(n)*2; return (np.sin(2*np.pi*f*t)+.35*np.sin(2*np.pi*f*3.01*t)*np.exp(-t*9)+.2*np.sin(2*np.pi*f*5.4*t)*np.exp(-t*20))*np.exp(-t*3.2)
def tick(hoch): t=T(.12); f=2300 if hoch else 1700; return (np.sin(2*np.pi*f*t)*np.exp(-t*90)+filt(rausch(.12),[2500,9000],"band")*np.exp(-t*260)*2.5+np.sin(2*np.pi*f*.31*t)*np.exp(-t*60)*.7)
def ratsche(d,n,g=1.): # Zahnräder greifen
    x=np.zeros(int(d*R)); 
    for i in range(n): k=tick(i%2)*rg.uniform(.6,1); a=int(d*R*(i/n)**1.15); k=k[:len(x)-a]; x[a:a+len(k)]+=k
    return x*g
def chor(d,fs,hell=5.): return sum(filt(saege(f,d,7,.009),[f*1.5,f*hell],"band") for f in fs)/len(fs)*2.4
def knall(t0,g,lang=2.6): 
    dazu(t0,bumm(240,24,lang,2.2,4),1.45*g,0,.55); t=T(lang); dazu(t0+.005,np.tanh(filt(rausch(lang),2600)*np.exp(-t*2.6)*3)*.75,.95*g,0,.45); dazu(t0,filt(rausch(lang),100)*np.exp(-t*1.2),2.3*g,0,.2); dazu(t0+.03,knirsch(min(lang,1.4),90,(200,3200)),.9*g,.1,.5)
# Blaue Stunde: Spieluhr, Ticken, leises Räderwerk
dazu(0,gong(55,4),.55,0,.9); d=KLICK; dazu(0,rand(chor(d,(110,165,220),3),.5,.02),.30,0,.9); dazu(0,rand(filt(rausch(d),[200,800],"band"),.3,.02),.25,-.2,.4)
for i in range(5): dazu(.05+i*.5,tick(i%2),.75,.25*(-1)**i,.6)
for q,n in((.12,4),(.42,9),(.72,8),(1.02,7),(1.32,4),(1.62,6),(1.92,7),(2.22,8)): dazu(q,spieluhr(n),.42,-.2+.08*n-.4,.9)
dazu(1.62,klick(),.45,.2,.5); dazu(1.64,stahl(.6,3100,.5),.18,.2,.7)
# Klick: die Zeit bleibt stehen, der Ton sackt ab
dazu(KLICK,klick(),1.7,0,.8); dazu(KLICK,stahl(1.8,2100),.4,0,1.); dazu(KLICK+.01,bumm(110,26,1.6,.7,2.4),1.1,0,.6); t=T(.9); dazu(KLICK+.02,rand(saege(220*np.exp(-0*t[0]),.9,5)*0+np.sin(2*np.pi*np.cumsum(660*np.exp(-t*4.2)+30)/R)+.5*np.sin(2*np.pi*np.cumsum(990*np.exp(-t*4.4)+44)/R),.003,.3),.45,0,.8)
dazu(KLICK+.03,rand(zisch(.9,5000,300,.12)),.8,0,.7); d=echt(5.2)-KLICK-.5; dazu(KLICK+.5,rand(filt(saege(55,d,7,.004),240),.6,.4),.5,0,.5)
# Chronos setzt sich zusammen
BAU=[3.45,3.6,3.72,3.8,3.9,4.02,4.12,4.2,4.24,4.32,4.36,4.44,4.48,4.55,4.6,4.78,4.9,4.95,5.02]
for i,a in enumerate(BAU):
    p=np.sin(i*2.1)*.7; dazu(echt(a)-.22,rand(zisch(.26,400,4200,.85)),.45,p,.4); dazu(echt(a),klick(),.55,p,.5); dazu(echt(a),stahl(.7,900+90*i,.8),.30,p,.8); dazu(echt(a),taiko(52+i*1.5,.6),.55+.02*i,p*.4,.4)
dazu(echt(3.1),ratsche(2.1,64),.5,-.4,.5); dazu(echt(3.4),ratsche(1.7,38),.45,.5,.5); d=2.0; auf=np.linspace(0,1,int(d*R))**1.4; dazu(echt(3.1),rand(chor(d,(110,130.8,165,220,261.6))*auf,.1,.05),.75,0,.8); dazu(echt(3.1),rand(filt(rausch(d),80)*auf,.05,.05),2.2)
dazu(echt(4.78),bumm(150,30,1.6,1.5,3),.9,0,.5); dazu(echt(5.02),gong(82.4,4),.75,0,.9)
# Augen gehen an
dazu(echt(5.42),bumm(180,28,1.8,1.5,3),1.05,0,.5); dazu(echt(5.42),glocke(880,3),.5,.1,1.); dazu(echt(5.42),glocke(1318,2.4),.3,-.2,1.); dazu(echt(5.45),rand(chor(1.3,(110,164.8,207.7,261.6))*np.exp(-T(1.3)*1.1),.02,.3),.8,0,.9)
for i in range(5): dazu(echt(5.6)+i*.25,tick(i%2),.5,.3*(-1)**i,.8)
# Der Stundenzeiger reißt ab und fliegt in die Hand
dazu(echt(6.4),knirsch(.5,70,(150,1800))*np.linspace(.2,1,int(.5*R)),1.0,-.3,.6); dazu(echt(6.86),stahl(1.4,760,1.6),.75,-.3,.9); dazu(echt(6.86),bumm(140,40,.9,1.5),.8,-.2,.5)
q=echt(6.86); n=9
for i in range(n): dazu(q+.5*i/n,rand(zisch(.1,700,5200,.5)),.55+.05*i,-.6+1.2*i/n,.4)      # der Speer wirbelt
dazu(echt(7.36),taiko(48,1.2),1.3,.2,.6); dazu(echt(7.36),stahl(1.8,620,1.5),.6,.2,.9); dazu(echt(7.36),gong(65.4,4),.6,0,.8)
# Ausholen: Trommeln, zwölf Glocken, alles zieht sich zusammen
a0=echt(7.6); ende=echt(8.74); d=ende-a0; auf=np.linspace(0,1,int(d*R))**1.6; akk=sum(saege(f,d) for f in(55,110,164.8,207.7,261.6,329.6))/3.2
dazu(a0,rand((filt(akk,280)*(1-auf)+filt(akk,3400)*auf)*(.3+.7*auf),.2,.01),.55,0,.5); trommeln(a0,ende,.2,.07,.95); dazu(a0,rand(zisch(d,200,8000,.97)),.9)
for i in range(12): dazu(echt(8.02+(i+1)*.055),glocke(note(i+3)*2,1.2),.34,np.sin(i)*.6,.7); dazu(echt(8.02+(i+1)*.055),tick(i%2),.5,-np.sin(i)*.6,.4)
# Erster Wurf, Explosion, Standbild
dazu(echt(8.80),rand(zisch(WURF-echt(8.80)+.03,900,9000,.9)),1.7,.2,.3); knall(WURF,1.0,1.5); dazu(WURF,stahl(1.0,700,1.2),.4,0,.7)
s0=WURF+.42; d=echt(10.35)-s0; t=T(d); dazu(s0,rand(np.sin(2*np.pi*np.cumsum(180*np.exp(-t*7)+36)/R),.01,.2),.9,0,.4)              # Zeit bremst ab
dazu(s0,rand(chor(d,(220,329.6,440,493.9),4)*(.6+.4*np.sin(2*np.pi*.8*t)),.5,.05),.32,0,1.1); dazu(s0+.1,eis(d-.1,14),.35,.2,1.)
for i in range(3): dazu(s0+.15+i*.38,bumm(62,40,.35,.1,1.2),.6,0,.2); dazu(s0+.3+i*.38,spieluhr((11,9,8)[i],1.2),.3,-.3+.3*i,1.1)
# Rückwärts: das eben Gehörte läuft wirklich verkehrt herum
def zurueck(a,b,ziel,dauer,g):
    x=(L+.5*H)[int(a*R):int(b*R)][::-1]; i=np.linspace(0,len(x)-1,int(dauer*R)); i=np.cumsum(np.linspace(.35,1.65,len(i))); i=i/i[-1]*(len(x)-1)
    y=np.stack([np.interp(i,np.arange(len(x)),x[:,c]) for c in(0,1)],1)*np.linspace(.6,1.1,len(i))[:,None]; y[:300]*=np.linspace(0,1,300)[:,None]; y[-600:]*=np.linspace(1,0,600)[:,None]; k=int(ziel*R); L[k:k+len(y)]+=y*g; H[k:k+len(y)]+=y*g*.25
r1=echt(10.35); zurueck(echt(8.2),WURF+.75,r1,echt(10.95)-r1,.85); dazu(r1,rand(zisch(.6,400,7000,.9)),.7); dazu(r1,ratsche(.6,26),.5,.3,.3); dazu(echt(10.95),klick(),1.,0,.5); dazu(echt(10.97),taiko(60,.5),.6)
# Zweiter Wurf, wieder zurück
q=echt(11.36); dazu(echt(11.2),rand(zisch(q-echt(11.2)+.03,700,9000,.9)),1.5,.1,.3); knall(q,.9,.75); r2=echt(11.90); zurueck(q-.1,q+.5,r2,echt(12.24)-r2,.9); dazu(r2,rand(zisch(.34,500,8000,.9)),.7); dazu(echt(12.24),klick(),1.,0,.5)
# Zwölf Zeiger, zwölf Schläge der Uhr
for i in range(12): q=echt(12.27+i*.036); dazu(q,glocke(note(i+2)*2,1.4),.42,-.8+1.6*i/11,.7); dazu(q,klick(),.35,-.8+1.6*i/11,.3); dazu(q,taiko(60+i*4,.4),.4,0,.3)
a0=echt(12.25); d=echt(12.78)-a0; dazu(a0,rand(zisch(d,300,10000,.98)),1.0); dazu(a0,rand(filt(saege(110,d),2500)*np.linspace(.1,1,int(d*R))**2,.02,.01),.45)
for i in range(12): dazu(HIEB-.07+i*.009,stahl(.5,900+130*i,1.),.35,np.sin(i*2.3)*.8,.4)
knall(HIEB,1.15,3.0); dazu(HIEB+.02,gong(55,5),.9,0,.8); d=BRUCH-HIEB-.12; dazu(HIEB+.12,rand(saege(41.2,d,7,.02),.2,.02),.5,0,.4)
# Die Wirklichkeit bekommt Sprünge ... und zerspringt
for i in range(9): q=HIEB+.4+(BRUCH-HIEB-.45)*(i/9)**.8; dazu(q,eis(.35,60),.45+.05*i,np.sin(i*2)*.7,.5); dazu(q,knirsch(.2,140,(1500,9000)),.6+.05*i,np.sin(i*2)*.7,.4)
knall(BRUCH,.8,2.4); dazu(BRUCH,eis(3.2,120),1.35,-.3,.9); dazu(BRUCH+.02,eis(2.6,90),1.15,.4,.9); dazu(BRUCH,filt(rausch(.5),3500,"high")*np.exp(-T(.5)*9),1.1,0,.6)
# Morgen: aus Moll wird Dur, die Spieluhr und das Ticken kommen zurück
a0=BRUCH+.25; d=DAUER-a0; t=T(d); dazu(a0,rand(chor(d,(110,164.8,220,277.2,329.6,440),4)*np.exp(-t*.16),.8,1.2),.62,0,1.); dazu(a0,rand(filt(sum(saege(f,d) for f in(55,110,164.8))/3,500)*np.exp(-t*.2),.5,1.),.4,0,.5)
DUR=[0,2,4,5,7,9,11]; dn=lambda i: 440*2**((DUR[i%7]+12*(i//7))/12)
for i,n in enumerate((4,9,8,7,4,6,7,9,11,9,7)): q=a0+.55+i*.3; dazu(q,(lambda f,t:(np.sin(2*np.pi*f*t)+.35*np.sin(2*np.pi*f*3.01*t)*np.exp(-t*9))*np.exp(-t*2.8))(dn(n),T(2.0)),.36,np.sin(i)*.5,.9)
# Deckel zu: klack. Chronos zerfällt zu Sand
dazu(ZU,klick(),1.9,.1,.8); dazu(ZU,stahl(1.6,2600),.4,.1,1.); dazu(ZU+.01,taiko(46,1.1),1.0,0,.6); dazu(ZU+.02,gong(110,3),.4,0,.9)
d=1.6; t=T(d); dazu(ZU+.08,rand(filt(rausch(d),[2500,11000],"band")*np.exp(-t*1.4)*(1+.5*np.sin(2*np.pi*9*t)),.15,.3),.55,.2,.7); dazu(ZU+.08,rand(zisch(1.6,300,3000,.2)),.55,-.2,.6)
q=ZU+.55; i=0
while q<DAUER-.3: dazu(q,tick(i%2),.6,.25*(-1)**i,.6); q+=.5; i+=1
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=duck(0,KLICK-.01,.5)*duck(KLICK+.6,echt(3.2),.35)*duck(WURF+.5,echt(10.33),.6)*duck(BRUCH+1.2,ZU-.02,.7)*duck(echt(8.74),echt(8.79),.25)*duck(WURF-.03,WURF-.004,.1)*duck(echt(12.76),HIEB-.004,.12)*duck(echt(15.0),echt(15.5),.6)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.80; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/zeitbrecher.mp3"],check=True); os.remove(w)
    print("Klick",round(KLICK,2),"Wurf",round(WURF,2),"Hieb",round(HIEB,2),"Bruch",round(BRUCH,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
