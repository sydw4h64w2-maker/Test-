# Erzeugt den Soundtrack sound/mondschnitter.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
R=44100; CUT,KLICK,DAUER=(echt(zahl(n)) for n in("ERSTARREN","EINSCHLAG","DAUER"))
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
INSEN=[0,1,5,7,10,12,13,17,19,22,24,25,29]; note=lambda i,b=146.8: b*2**(INSEN[i]/12)                          # japanische Tonleiter In-sen
def stahl(d=1.2,f=2100,g=1.):                              # Klinge, die nachklingt
    t=T(d); return sum(np.sin(2*np.pi*f*r*t+p)*np.exp(-t*(3+r*1.6)) for r,p in((1,0),(1.007,1),(1.83,2),(2.71,.5),(3.94,1.4),(5.2,.2)))/4*g+filt(rausch(d),[3500,11000],"band")*np.exp(-t*30)*1.2
def schaben(d,lo,hi,g=1.):                                 # Stahl gleitet in der Scheide
    t=T(d)/d; n=rausch(d); p=t*3; b=[filt(n,[f,f*1.35],"band",3) for f in np.geomspace(lo,hi,4)]; return sum(x*np.clip(1-np.abs(p-i),0,1) for i,x in enumerate(b))*4*g*np.minimum(t*8,1)*np.minimum((1-t)*12,1)
def klick(): t=T(.25); return filt(rausch(.25),[1500,7000],"band")*np.exp(-t*160)*4+sum(np.sin(2*np.pi*f*t)*np.exp(-t*q) for f,q in((820,60),(1730,45),(3900,30)))*.8
def schnitt(d=.28,lo=1500,hi=9000): return rand(zisch(d,lo,hi,.35),.001,.05)*1.3+np.pad(stahl(d*.9,rg.uniform(2400,4200),.35),(0,int(d*R)-int(d*.9*R)))
def tropfen(f=900): t=T(.35); return np.sin(2*np.pi*np.cumsum(f*(1+1.2*np.exp(-t*60)*0+.9*t/.35))/R)*np.exp(-t*22)
def floete(f,d):                                           # Shakuhachi: Hauch und Ton
    t=T(d); v=1+.012*np.sin(2*np.pi*5.2*t)*np.clip(t*2-.4,0,1)-.05*np.exp(-t*14); h=np.minimum(t/.09,1)*np.minimum((d-t)/(d*.4),1); x=ton(f*v,d)+.35*ton(2*f*v,d)+.12*ton(3*f*v,d); return (x*(.8+.2*np.sin(2*np.pi*5.2*t))+filt(rausch(d),[f*1.5,f*5],"band")*.9)*h*.5
def trommeln(a,b,s0,s1,g):
    q=a; n=0
    while q<b-.05:
        x=(q-a)/(b-a); dazu(q,taiko(56 if n%4==0 else 80,.7),g*(.5+.5*x)*(1 if n%4==0 else .6),(-1)**n*.35,.4); q+=s0+(s1-s0)*x; n+=1
# Nacht am See: Wind, Tropfen, Flöte, Koto
dazu(0,rand(filt(rausch(3.2),[180,700],"band")*(.5+.5*np.sin(2*np.pi*.35*T(3.2))**2),.3,.8),.5,-.2,.4)
dazu(.1,floete(note(5),1.25),.5,.15,1.0); dazu(1.15,floete(note(6),.5),.35,.15,1.0)
for q,n in((.15,0),(.6,3),(1.02,4),(1.38,2)): dazu(q,zupf(note(n),2,.45),.55,-.3,.8)
for q,f in((.1,700),(.9,980),(1.4,820)): dazu(q,tropfen(f),.3,.5,1.0)
dazu(1.55,taiko(50,1.1),.8,0,.5); dazu(2.0,taiko(50,1.1),.7,0,.5)
# Daumen drückt das Schwert auf
dazu(2.5,klick(),1.0,0,.8); dazu(2.5,stahl(1.6,2350),.5,.1,1.0); dazu(2.52,bumm(70,38,.9,.2),.7)
dazu(2.6,rand(filt(rausch(.6),80)*np.linspace(.2,1.6,int(.6*R)),.05,.02),2.0)
# Der Samurai steigt aus dem See
dazu(3.1,bumm(150,26,2.6,2,3.5),1.3,0,.5); dazu(3.1,rand(zisch(2.2,220,3200,.25)),1.1,-.2,.5); dazu(3.2,rand(zisch(1.9,300,4200,.3)),.9,.3,.5); dazu(3.12,gong(55,5),.6,0,.8)
dazu(3.5,bruell(1.6,48),.75,0,.6); trommeln(3.3,5.1,.3,.2,.75); d=2.0; dazu(3.1,rand(filt(rausch(d),90)*np.exp(-T(d)*.9),.05,.4),2.0)
for i,f in enumerate((73.4,77.8,110)): dazu(3.3,rand(filt(saege(f,2.2),700)*np.linspace(.2,1,int(2.2*R)),.3,.3),.35,(i-1)*.5,.6)
# Augen
dazu(5.15,rand(filt(rausch(.35),70),.1,.02),.8); dazu(5.5,bumm(190,30,1.8,1.6,3),1.15,0,.5); dazu(5.5,gong(73.4,3.6),.7,0,.8); dazu(5.5,rand(saege(146.8,.9,7,.02)*np.exp(-T(.9)*3),.005,.1),.3,0,.7)
dazu(5.75,rand(zisch(.8,300,1500,.3)),.75,0,.4); dazu(5.8,bruell(.8,40),.5,0,.4)
# Ziehen: Stahl schabt, Trommeln und Koto werden dichter
a0=6.55; ende=8.84; d=ende-a0; t=T(d); auf=(t/d)**1.5; akk=sum(saege(f,d) for f in(73.4,110,146.8,155.6,220,293.7))/3.2; dazu(a0,rand((filt(akk,300)*(1-auf)+filt(akk,3000)*auf)*(.3+.7*auf),.3,.01),.5,0,.5)
trommeln(6.6,ende,.26,.085,.95)
for i in range(20): dazu(6.65+i*.108,zupf(note([0,2,3,4,5,3,4,5,7,5,6,7,8,7,8,9,8,9,10,11][i]),1.2,.6),.24+.014*i,np.sin(i)*.6,.6)
dazu(7.05,schaben(1.0,1200,5200),.5,-.4,.7); dazu(7.35,stahl(1.6,1900),.3,-.3,1.0); dazu(8.0,rand(zisch(.86,250,9000,.97)),1.1)
# Der Schnitt
dazu(CUT-.05,schnitt(.42,1800,11000),1.7,0,.9); dazu(CUT-.02,stahl(3.6,2640),1.0,.1,1.2); dazu(CUT,bumm(260,24,2.4,2.4,4),1.5,0,.6); dazu(CUT+.03,rand(zisch(1.0,300,5000,.12)),1.0,0,.6); dazu(CUT+.02,filt(rausch(1.4),80)*np.exp(-T(1.4)*2),2.2)
# Stille: nur Herzschlag und Tropfen
MOND=echt(10.0)
for q in(1.42,1.62): dazu(CUT+q,bumm(62,40,.4,.2,1.2),.7,0,.3)
dazu(CUT+1.3,tropfen(760),.4,.4,1.2); dazu(MOND-.42,floete(note(6),.4),.28,0,1.2)
# Der Mond gleitet auseinander
dazu(MOND,gong(49,6),1.2,0,.9); dazu(MOND+.02,bumm(110,22,3.0,1.4,3.5),1.35,0,.6); dazu(MOND,knirsch(2.0,110,(160,3200))*np.linspace(1,.35,int(2.0*R)),1.0,0,.6); d=2.3; t=T(d)
dazu(MOND,rand(filt(rausch(d),70),.1,.7),2.4); chor=sum(filt(saege(f,d,7,.009),[f*1.5,f*7],"band") for f in(146.8,220,293.7,349.2,440))/2.2; dazu(MOND+.1,rand(chor*(.5+.5*t/d),.5,.5),.6,0,1.1)
q=echt(10.51); dazu(q,knirsch(.8,120,(200,3000)),.9,.1,.5); q=echt(11.45); dazu(q,rand(zisch(.8,250,3500,.12)),.8,0,.6); dazu(q,bumm(90,30,1.0,1),.7)
# Klinge abschlagen, einstecken
q=echt(11.1); dazu(q,schnitt(.35,900,6000),.8,.2,.6); dazu(echt(11.4),stahl(1.3,2200),.25,.2,1.0)
for i,(a,n) in enumerate(((11.55,5),(11.85,6),(12.15,3),(12.5,1))): dazu(echt(a),zupf(note(n),1.7,.4),.5,-.2,.9)
dazu(echt(12.15),schaben(.72,3600,1300),.42,-.1,.6)
# Klick, unzählige Schnitte, Blütenexplosion
KNALL=echt(zahl("EINSCHLAG")+.16); dazu(KLICK,klick(),1.9,0,.8); dazu(KLICK,stahl(.9,2350),.4,0,.9)
for i in range(16): dazu(KLICK+.05+(KNALL-KLICK-.08)*i/16,schnitt(.16,1600,9500),.55+.02*i,np.sin(i*2.3)*.8,.5)
dazu(KNALL,bumm(260,23,3.2,2.3,4),1.55,0,.6); t=T(3.2); dazu(KNALL+.01,np.tanh(filt(rausch(3.2),2600)*np.exp(-t*2.2)*3)*.75,1.0,0,.5); dazu(KNALL,filt(rausch(3.2),100)*np.exp(-t),2.6,0,.2); dazu(KNALL+.01,gong(73.4,5),.8,0,.8); dazu(KNALL+.05,eis(2.6,70),.5,0,.9)
dazu(KNALL+.25,rand(zisch(2.6,300,3500,.15)),.6,.2,.6)
# Blüten treiben, Ruhe
a0=KNALL+.7; d=DAUER-a0; t=T(d); akk=sum(saege(f,d) for f in(73.4,110,146.8,220,261.6,293.7))/3.4; dazu(a0,rand(filt(akk,900)*np.exp(-t*.18),1.0,1.4),.4,0,.9)
for i,n in enumerate((10,8,7,5,4,3,5,7)): dazu(a0+.55+i*.3,zupf(note(n),2.0,.55),.5,np.sin(i)*.5,.9)
dazu(a0+1.0,floete(note(7),1.3),.42,.15,1.1); dazu(a0+2.25,floete(note(5),max(d-2.6,.9)),.42,.15,1.1)
for q in(1.1,2.3): dazu(a0+q,tropfen(880),.25,-.5,1.2)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=duck(0,2.44,.55)*duck(CUT+1.05,MOND-.06,.3)*duck(echt(11.5),KLICK-.23,.6)*duck(ende+.02,CUT-.055,.04)*duck(MOND-.05,MOND-.005,.1)*duck(KLICK-.22,KLICK-.004,.12)*duck(KNALL-.03,KNALL-.004,.1)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.65; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/mondschnitter.mp3"],check=True); os.remove(w)
    print("Schnitt",round(CUT,2),"Mond",round(MOND,2),"Klick",round(KLICK,2),"Knall",round(KNALL,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
