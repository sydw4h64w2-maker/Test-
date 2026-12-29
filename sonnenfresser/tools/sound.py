# Erzeugt den Soundtrack sound/sonnenfresser.mp3, passend zum Zeitplan in src/Einstellungen.luau.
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
R=44100; BISS,EIS,EIN,DAUER=(echt(zahl(n)) for n in("BISS","ERSTARREN","EINSCHLAG","DAUER"))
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
PENTA=[0,2,4,7,9,12,14,16,19,21,24]; note=lambda i,b=146.8: b*2**(PENTA[i]/12)

# Faust lädt auf, rammt in den Boden
dazu(.15,rand(zisch(.82,200,5000,.94)),.5); dazu(.2,rand(ton(np.geomspace(50,160,int(.75*R)),.75)*T(.75)/.75),.35)
dazu(.95,bumm(170,32,1.5,1.7,3),1.1,0,.45); dazu(.95,knirsch(.65,120),.7); dazu(.97,gong(73.4,4),.35,0,.7)
dazu(1.0,rand(filt(rausch(.62),90)*np.linspace(.3,1.6,int(.62*R)),.05,.02),1.8)                                  # Beben unter der Erde
# Der Drache bricht aus
dazu(1.62,bumm(140,28,2.2,2,3.5),1.25,0,.5); dazu(1.62,knirsch(1.3,130,(200,4500))*np.linspace(1,.2,int(1.3*R)),.85); dazu(1.75,bruell(1.3,62),.5,-.2,.5)
for i,q in enumerate((2.1,2.55,2.95,3.3)): dazu(q,rand(zisch(.5,250,2600,.5)),.5,(-1)**i*.75)                   # windet sich um die Figur
# Trommeln: bis zum Biss immer dichter
def trommeln(a,b,s0,s1,g):
    q=a; n=0
    while q<b-.05:
        x=(q-a)/(b-a); dazu(q,taiko(58 if n%4==0 else 82,.7),g*(.55+.45*x)*(1 if n%4==0 else .6),(-1)**n*.35,.4); q+=s0+(s1-s0)*x; n+=1
trommeln(2.1,3.5,.3,.22,.5)
# Brüllen
dazu(3.7,bruell(1.15,82),1.25,0,.55); dazu(3.72,bumm(110,36,1.1,1),.8,0,.4)
# Klangteppich: heller, feierlicher Akkord wächst bis zum Biss
kn=echt(7.9); a0=4.4; d=kn-a0; t=T(d); akk=sum(saege(f,d) for f in(73.4,110,146.8,185,220,293.7))/3.4; auf=(t/d)**1.3
dazu(a0,rand((filt(akk,320)*(1-auf)+filt(akk,2600)*auf)*(.3+.7*auf),.5,.04),.5,0,.6); trommeln(4.65,7.3,.3,.2,.75)
for i in range(22): dazu(4.7+i*.115,zupf(note((i*2)%11 if i%4<3 else 10-i%5),1.3),.2+.012*i,np.sin(i)*.6,.6)      # Lauf auf der Zither
dazu(4.62,rand(zisch(1.2,200,4500,.35)),.7,.3); dazu(5.6,rand(zisch(1.3,200,2500,.5)),.35,-.4)
# Biss: Sog, Zuschnappen, Stille, Gong
dazu(BISS-1.15,rand(zisch(1.14,250,8000,.96)),1.0); dazu(7.2,bruell(BISS-7.25,50),.45,0,.4)
dazu(BISS,bumm(220,24,2.6,2.2,4),1.5,0,.6); dazu(BISS,knirsch(.25,300,(700,6000)),1.0); dazu(BISS+.02,gong(55,5.5),.95,0,.8)
q=echt(8.12); dazu(q,rand(filt(rausch(1.6),70),.3,.6),1.3)
# Nacht: dunkler, weiter Klang mit einzelnen Saiten; der Sonnenball wandert durch den Bauch
d=EIS-q; akk=sum(saege(f,d,5,.004) for f in(73.4,110,130.8,174.6,220))/3; t=T(d); dazu(q,rand(filt(akk,520)*(.6+.4*np.sin(2*np.pi*.4*t)),.8,.03),.5,0,.8)
for i,n in enumerate((8,6,5,3,6,8,10)): dazu(q+.2+i*.27,zupf(note(n)*(1 if n!=6 else .944),1.8,.4),.4,(-1)**i*.5,.9)
for i in range(4): dazu(echt(8.3+i*.36),bumm(75,40,.4,.25,1.3),.5)
# Sturzflug
dazu(echt(9.75),rand(zisch(1.2,200,3500,.55)),.8,-.3); dazu(echt(10.5),bruell(1.2,74),.8,.3,.5); trommeln(echt(10.0),EIS-.1,.24,.13,.8)
dazu(EIS-1.1,rand(zisch(1.02,300,8000,.95)),1.0); dazu(EIS-1.1,rand(ton(np.geomspace(900,240,int(1.0*R)),1.0),.2,.02),.12)
# Einschlag und Erstarren
dazu(EIS-.12,bumm(200,28,2.2,2.2,3.5),1.3,0,.5); dazu(EIS-.05,eis(1.2,110),.8,0,.6); dazu(EIS,knirsch(1.1,90,(1500,9000))*np.linspace(1,.3,int(1.1*R)),.6)
for i in range(9): dazu(EIS+.05+i*.09,glocke(note(i+1,587.3),1.4),.16,(-1)**i*.6,.9)
d=EIN-EIS-.5; dazu(EIS+.4,rand(sum(ton(f*(1+.002*np.sin(2*np.pi*5*T(d))),d) for f in(587.3,880,1318.5))/3,.6,.05),.1,0,.9); dazu(EIS+.4,rand(filt(rausch(d),60),.4,.05),1.0)
for q in(1.15,1.6): dazu(EIS+q,bumm(66,40,.35,.2,1.2),.5)                                                          # Herzschlag in der Stille
# Fingerschnippen und Zerspringen
n=filt(rausch(.05),[1200,5200],"band")*np.exp(-T(.05)*110); dazu(EIN-.075,n*3.2,1.6,.1,.5)
dazu(EIN,bumm(260,24,3.2,2.2,4),1.5,0,.6); t=T(3.6); dazu(EIN+.02,np.tanh(filt(rausch(3.6),2800)*np.exp(-t*2.3)*3)*.7,1.0,0,.4); dazu(EIN,filt(rausch(3.6),110)*np.exp(-t),2.8,0,.2)
dazu(EIN,eis(2.8,170),1.3,0,.7); dazu(EIN+.01,gong(73.4,4),.6,0,.7)
# Die Sonne kehrt zurück: Dur-Akkord und Glitzern
a0=EIN+.5; d=DAUER-a0; t=T(d); akk=sum(saege(f,d) for f in(73.4,146.8,185,220,293.7,370))/3.4; dazu(a0,rand(filt(akk,1500)*np.exp(-t*.25),1.0,1.3),.42,0,.8)
for i in range(11): dazu(a0+.5+i*.16,zupf(note(i),1.6,.8),.38,np.sin(i)*.6,.8)
dazu(a0+.5+11*.16,glocke(note(10)*2,2),.12,0,.9)
# Hall, Lautheit
t=T(2.2); ir=np.stack([filt(rg.normal(size=len(t)),4200)*np.exp(-t*3.2) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0))
M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.9
def duck(a,b,g):                                           # Stille vor dem großen Knall
    h=np.ones(N); i,j=int(a*R),int(b*R); h[i:j]=g; k=int(.05*R); return np.convolve(np.pad(h,k,mode="edge"),np.ones(k)/k,"same")[k:-k,None]
M+=.7*np.tanh(filt(M.T,[180,3500],"band").T*1.5)                                 # Mitten, damit es auch am Handy knallt
M*=duck(BISS-.06,BISS-.005,.05)*duck(echt(13.1),EIN-.14,.35)*duck(EIN-.05,EIN-.005,.05)
M=np.tanh(filt(M.T,28,"high").T*.24); M/=np.abs(M).max()/.80; M[-int(.4*R):]*=np.linspace(1,0,int(.4*R))[:,None]
if __name__=="__main__":
    os.makedirs(HIER+"/sound",exist_ok=True); w=HIER+"/sound/tmp.wav"
    with wave.open(w,"wb") as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((M*32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg","-v","error","-y","-i",w,"-b:a","256k",HIER+"/sound/sonnenfresser.mp3"],check=True); os.remove(w)
    print("Biss",round(BISS,2),"Eis",round(EIS,2),"Explosion",round(EIN,2),"Dauer",round(DAUER,2))
    e=np.sqrt((M**2).mean(1)); print("Lautstärke je halbe Sekunde:",[round(float(20*np.log10(np.sqrt((e[i:i+R//2]**2).mean())+1e-6))) for i in range(0,N,R//2)])
