# Erzeugt den Soundtrack sound/kosmosfaust.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
R=44100; AUF,EIN,DAUER=echt(zahl("AUFPRALL")),echt(zahl("EINSCHLAG")),echt(zahl("DAUER"))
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

# Aufladen
dazu(.35,rand(zisch(1.45,200,4000,.93)),.35); dazu(.4,rand(ton(np.geomspace(45,130,int(1.35*R)),1.35)*T(1.35)/1.35),.35)
dazu(.6,knirsch(1.1,25)*np.linspace(.2,1,int(1.1*R)),.25)
# Portal und Hand
dazu(1.68,bumm(90,30,2.0,.5),.75,0,.5); dazu(1.6,rand(zisch(1.3,120,1500,.3)),.4,0,.5); dazu(2.3,rand(zisch(.8,300,2500,.5)),.4); dazu(2.75,bumm(110,40,.9,.9),.55)
# Klangteppich bis zum Knall: düsterer Akkord, der immer heller wird
kn=echt(10.55); d=kn-1.7; t=T(d); akk=sum(saege(f,d) for f in(55,82.4,110,130.8,164.8))/3
auf=(t/d)**1.6; dunkel,hell=filt(akk,260),filt(akk,1500); dazu(1.7,rand((dunkel*(1-auf)+hell*auf*.8)*(.35+.65*auf),1.,.02),.3,0,.6)
# Puls, der schneller wird
q=echt(3.8); schritt=.5
while q<echt(9.3): dazu(q,bumm(85,42,.35,.35,1.3),.28+.12*(q-3.8)/6); q+=schritt; schritt=max(schritt*.975,.27)
# Planeten erscheinen
for i in range(1,8): dazu(echt(2.7+i*.09),glocke(440*2**([0,3,7,10,12,15,19][i-1]/12)),.09,(-1)**i*.6,.8)
# Greifen und Zusammenrammen
for i,(g,r) in enumerate(((4.62,5.25),(6.27,6.85),(7.8,8.3))):
    p=(.5,-.5,0)[i]
    dazu(g-.42,rand(zisch(.5,250,3000,.8)),.45,p); dazu(g-.05,bumm(150,55,.45,1.2),.55,p); dazu(g,knirsch(.55,90),.55,p)
    dazu(r-.4,rand(zisch(.45,300,5000,.88)),.6,p*.5); dazu(r,bumm(130+25*i,36,1.3,1.1,2+.4*i),.85+.08*i,0,.45); dazu(r,knirsch(.7,110,(300,5000)),.6); dazu(r,glocke(98*(1+i*.12),1.8),.2,0,.6)
for i in range(4): dazu(8.7+i*.12,rand(zisch(.35,500,5000,.85)),.25,(-1)**i*.7); dazu(8.86+i*.12,bumm(170,70,.3,1),.3)
# Zerquetschen, Schwarzes Loch in Zeitlupe
dazu(9.3,bumm(120,40,.7,1.2),.7); x=.65; dazu(9.32,knirsch(x,220,(200,6000))*np.linspace(.4,1.3,int(x*R)),.8); dazu(9.3,rand(ton(np.geomspace(60,420,int(x*R)),x))*np.linspace(0,1,int(x*R)),.3)
lo=echt(9.95); d=kn-lo; t=T(d); br=np.tanh(filt(saege(36.7,d,7,.01)+saege(55,d,7,.01),np.array(420))*3)*np.exp(-t*.5)
dazu(lo,bumm(200,26,1.6,1,2.4),.95,0,.6); dazu(lo,rand(br,.02,.05),.55,0,.5); dazu(lo,rand(filt(rausch(d),[90,300],"band")*(1+.7*np.sin(2*np.pi*7*t)),.1,.05),.6)
dazu(kn-.7,rand(zisch(.72,300,7000,.96)),.7)
# Faust geballt
dazu(kn,bumm(180,30,2.0,1.6,3),1.1,0,.6); dazu(kn,knirsch(.5,120),.5); dazu(kn,glocke(73.4,2.4),.3,0,.7)
# Ausholen und Schlag
sch=echt(11.8); dazu(sch-.75,rand(zisch(.8,150,1200,.9)),.4); dazu(sch-.45,bumm(70,38,.4,.2),.5); dazu(sch-.2,bumm(70,38,.4,.2),.55)
dazu(sch-.05,rand(zisch(AUF-sch+.08,400,7000,.9)),1.1)
# Aufprall, dann fast Stille: nur Grollen, Knirschen und ein Sog
dazu(AUF,bumm(160,32,1.0,1.8,3),1.05,0,.3); dazu(AUF,knirsch(1.0,130,(150,3500))*np.exp(-T(1.)*2),.8)
d=EIN-AUF; dazu(AUF,rand(filt(rausch(d),70)*np.linspace(.3,1,int(d*R)),.1,.03),1.6); dazu(AUF+.1,rand(ton(np.geomspace(1900,2300,int((d-.12)*R)),d-.12),.5,.02),.035); dazu(EIN-.8,rand(zisch(.76,200,6000,.97)),.75)
# Explosion
t=T(4.6); dazu(EIN,bumm(240,24,3.2,2.2,4),1.5,0,.6); dazu(EIN+.02,np.tanh(filt(rausch(4.6),2600)*np.exp(-t*1.9)*3)*.8,1.0,0,.4); dazu(EIN,filt(rausch(4.6),110)*np.exp(-t*.8),3.2,0,.2); dazu(EIN,rand(np.tanh(saege(27.5,2.4,7,.012)*2)*np.exp(-T(2.4)*1.6)),.45,0,.5)
dazu(EIN+echt(zahl("EINSCHLAG")+.3)-EIN,bumm(140,30,1.6,1.4,2.5),.9,0,.5)                       # Riesendornen
for i in range(7): dazu(EIN+.5+i*.13,knirsch(.4,60,(200,4000)),.45*(1-i*.1),(-1)**i*.6)
for q in rg.uniform(.9,3.4,38): dazu(EIN+q,bumm(rg.uniform(120,260),70,.16,1.4),.2*(1-q/4.2),rg.uniform(-.9,.9))   # Brocken fallen
d=DAUER-echt(13.6); dazu(echt(13.6),rand(sum(ton(f,d) for f in(55,110,164.8,220))/4,1.2,1.4),.2,0,.8)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=duck(AUF+.35,EIN-.75,.3)*duck(EIN-.05,EIN-.005,.05)
M=np.tanh(filt(M.T,28,"high").T*.8); M/=np.abs(M).max()/.95; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/kosmosfaust.mp3"],check=True); os.remove(w)
    print("Aufprall",round(AUF,2),"Explosion",round(EIN,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
