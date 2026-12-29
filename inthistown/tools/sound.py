# Musik und Geräusche zu plan.json, gemischt mit der eingesprochenen Stimme -> ../sound/inthistown.mp3
import json,os,subprocess,wave,numpy as np
from scipy.signal import resample_poly
HIER=os.path.dirname(os.path.abspath(__file__)); PL=json.load(open(HIER+'/plan.json')); P={q['name']:q['a'] for q in PL}; E={q['name']:q['a']+q['d'] for q in PL}; DAUER=PL[-1]['a']+PL[-1]['d']
src=open(HIER+'/../../sonnemond/tools/sound.py').read(); a=src.index('R=44100'); i0=src.index('T=lambda d'); i1=src.index('P=PLAN; D=lambda')      # Klangbausteine von „Sonne gegen Mond“
R=44100; N=int((DAUER+.2)*R); L=np.zeros((N,2)); H=np.zeros((N,2)); rg=np.random.default_rng(5)
from scipy.signal import butter,sosfilt,fftconvolve
exec(src[i0:i1])
def nt(n): return 440*2**((n-69)/12)
def zup(z,n,d=.22,g=.5,p=0.): t=T(d); f=nt(n); dazu(z,rand((np.sin(2*np.pi*f*t)+.45*np.sin(4*np.pi*f*t)*np.exp(-t*14)+.25*np.sign(np.sin(2*np.pi*f*t))*np.exp(-t*20))*np.exp(-t*9),.003,.03),g,p,.25)
def boing(z,g=1.,f0=180,f1=520): t=T(.32); dazu(z,rand(np.sin(2*np.pi*np.cumsum(f0+(f1-f0)*(t/.32)**.5+40*np.sin(2*np.pi*22*t)*np.exp(-t*6))/R)*np.exp(-t*7),.003,.03),g,0,.2)
def pop(z,g=1.,f=500,p=0.): dazu(z,plopp(f),g,p,.15)
def acht(z,g=1.): t=T(.5); dazu(z,np.tanh(np.sin(2*np.pi*(46*t+90*(1-np.exp(-t*30))/30))*2.2)*np.exp(-t*5),g,0,.05)            # tiefer Bassstoß
def cow(z,n,g=1.): t=T(.24); f=nt(n); dazu(z,np.tanh((np.sign(np.sin(2*np.pi*f*t))+np.sign(np.sin(2*np.pi*f*1.482*t)))*.6*np.exp(-t*13)+filt(rausch(.24),[2000,6000],'band')*np.exp(-t*120))*.7,g,.1,.25)   # Kuhglocke wie im Phonk
def phonk(a,b,B,g=1.,mel=(64,None,64,67,None,64,62,60)):
    q=a; k=0
    while q<b-.03:
        if k%8 in(0,3,6): acht(q,1.15*g); dazu(q,kick(),1.0*g)
        if k%8==4: dazu(q,snare(),.85*g,0,.25)
        dazu(q,hat(.03),.35*g,.3); m=mel[k%8]; m and cow(q,m+12,.42*g); q+=B; k+=1
def leicht(a,b,B,g=1.,ak=((60,64,67),(57,60,64),(65,69,72),(67,71,74))):                                # fröhliches Gezupfe der Stadt
    q=a; k=0
    while q<b-.05:
        c=ak[(k//8)%4]; k%2==0 and zup(q,c[(k//2)%3]+12,.26,.34*g,(-1)**k*.3)
        k%4==0 and zup(q,c[0]-12,.3,.55*g); k%4==2 and [zup(q,n,.12,.20*g,.2) for n in c]; k%4==2 and dazu(q,schnipp(),.22*g,.2,.2); q+=B; k+=1
B=.18
# --- Stadt, Kräfte
leicht(0,P['ich']-.03,B); saus(0,.5,.8); boeller=None
z=P['regel']+3.32*.46+.45; [dazu(z+i*.05,celesta(nt(84+n),1.),.35,.2,.6) for i,n in enumerate((0,4,7,12,16))]; pop(z,1.)
z=P['feuer']; dazu(z,feuer(.9,1.3),1.1,0,.2); saus(z-.05,.3,1.2); z=P['blitz']; donner(z+.02,.75); [dazu(z+q,filt(rausch(.06),[2500,12000],'band')*np.exp(-T(.06)*50)*2.5,.6,p) for q,p in((.2,-.5),(.38,.5),(.52,0),(.7,.4))]
z=P['flug']; saus(z,1.1,2.,-.9,.9,260,3800); [pop(z+.3+i*.12,.5,620-60*i,-.3) for i in range(4)]
z=P['ich']; dazu(z-.02,stahl(.25,900)*.3,.4); dazu(z+.02,filt(rausch(.16),[600,5000],'band')*np.linspace(1,0,int(.16*R)),1.2); dazu(z+.35,wind(.5,400,1400),.3)            # Musik reißt ab
z=P['socken']; m=1.902*.5; [zup(z+i*.09,60+i*2,.14,.4) for i in range(8)]; pop(z+.42,1.3,380); boing(z+.44,.8); [dazu(z+m+.12+i*.26,blech(nt(n),.25 if i<2 else .55,1.,1800),.55,0,.3) for i,n in enumerate((58,57,55))]
z=P['lachen']; [lachen(z+q,5,g,f) for q,g,f in((.0,.45,150),(.12,.40,205),(.25,.36,260))]; w=lambda f:np.tanh(ton(f*(1+.5*np.exp(-T(.13)*22)),.13)*np.exp(-T(.13)*22)*3+filt(rausch(.13),[500,2200],'band')*np.exp(-T(.13)*30)); [dazu(z+.80+i*.17,w(430),.8,.1,.2) for i in range(3)]
z=P['hund']; [(dazu(z+q,fallen(.16,2600,500),.6,p,.4),pop(z+q+.02,.9,700,p),dazu(z+q,celesta(nt(88),.5),.3,p,.5)) for q,p in((.36,.5),(.70,0),(1.12,-.5))]; leicht(z,z+1.3,B,.7)
# --- Training
z=P['lauf']; saus(z,1.2,1.4,.7,-.7); phonk(z,E['lauf_h'],B,.62); [dazu(P['lauf_h']+i*.30,taiko(90,.25),.5,(-1)**i*.3) for i in range(5)]
z=P['party']; q=z; k=0
while q<E['party_h']-.05:                                              # Partymusik, gedämpft wie von nebenan
    k%2==0 and dazu(q,kick(),1.0); k%4==2 and dazu(q,klatsch(),.35,0,.4); k%2 and dazu(q,hat(.06),.4,.2); dazu(q,filt(lead(nt((69,72,76,74,72,69,67,71)[k%8]),.16),2600),.32,.2,.4); dazu(q,bass(nt((33,33,36,31)[k//4%4]),.16),.55); q+=B; k+=1
z=P['fels']; [dazu(z+i*.30,filt(rausch(.1),[300,1800],'band')*np.exp(-T(.1)*40),.7) for i in range(4)]; dazu(z,wind(1.8,300,1500),.3); [dazu(z+q,vogelruf(f,3),.22,p,.5) for q,f,p in((.2,2600,-.6),(1.1,3100,.5))]
hau=lambda z,g=1.: (hieb(z,.62*g,170),dazu(z,knirsch(.2,60,(400,3000)),.6*g,.1,.2)); phonk(P['fels_h'],E['fels_h'],B,.55); [hau(P['fels_h']+i*.33+.04) for i in range(4)]
z=P['fels_n']; dazu(z,wind(1.1,300,1300),.5); [dazu(z+.15+i*.09,filt(ton(4300,.05)*np.sign(np.sin(2*np.pi*60*T(.05))),3000,'high'),.12,.5,.4) for i in(0,1,5,6)]
z=P['jahre']; d=1.656/3; phonk(z,E['jahre'],B,.6); [(saus(z+i*d-.06,.22,1.5),hau(z+i*d+.1),hau(z+i*d+.40)) for i in range(3)]; z=P['jahre_n']; dazu(z,wind(.95,300,1700),.9); zup(z+.55,48,.5,.5)
# --- Monster
z=P['beben']; [(dazu(z+q,bumm(80,28,1.,.7,2.2),1.9*g,0,.6),dazu(z+q,knirsch(.5,40,(100,1600)),.6*g,.2,.3)) for q,g in((0,.7),(.625,.9),(1.25,1.1))]; dazu(z,streich(1.85,(nt(40),nt(46))),.6,0,.8)
z=P['monster']; [(dazu(z+q,bumm(90,24,1.2,1.2,2.8),2.4,0,.5),dazu(z+q,knirsch(.7,60,(90,2000)),1.,0,.4)) for q in(.04,.80)]; dazu(z,streich(3.3,(nt(33),nt(39),nt(45))),1.0,0,.8); dazu(z+1.6,bruell(1.6,58),1.7,0,.9); dazu(z+1.6,horn(nt(33),1.6),1.1,0,.8)
z=P['kraefte']; dazu(z,bruell(.9,75),1.3,0,.7); treffer(z,(nt(33),nt(39),nt(45)),1.1,.8)
for n,h in(('frisst_f',900),('frisst_b',1500),('frisst_g',1200)): z=P[n]; d=min(E[n]-z,.85); dazu(z,steigen(d,h*.3,h*2.2,1.5),.9,0,.4); dazu(z,zisch(d,300,4500,.9),1.4,0,.3); dazu(z+d-.06,ton(150-60*T(.18)/.18,.18)*np.exp(-T(.18)*14),1.6); dazu(z+d-.05,plopp(180,.2),1.2)
z=P['frisst_g']; m=2.344/2.6; dazu(z+.9*m+.05,wind(.6,400,1500),.3); zup(z+.9*m+.35,84,.3,.4); z2=z+1.65*m; dazu(z2-.03,fallen(.36,1800,300),.9,0,.3); knall(z2+.36,.75,1.2); dazu(z2+.36,klatsch(),.8); [pop(z2+.46+i*.07,.6,420+60*i) for i in range(3)]
z=P['weg']; dazu(z,filt(rausch(1.2),[1800,5000],'band')*(np.sin(2*np.pi*13*T(1.2))>.4),.25,-.2,.2); [dazu(z+q,bumm(66,38,.3,.1,1.2),1.5,0,.2) for q in(.1,.26,.7,.86)]; [dazu(z+q,bumm(80,26,1.,1.,2.4),1.8,0,.5) for q in(1.3,2.05)]; dazu(z,streich(2.3,(nt(38),nt(41))),.6,0,.8)
z=P['riecht']; dazu(z,knirsch(.8,30,(100,900)),.8); dazu(z+.5,horn(nt(31),.6)*.7,.7); s=1.813*.526; [dazu(z+s+q,filt(rausch(.26),[350,1900],'band')*np.sin(np.pi*T(.26)/.26)**1.5,1.9,0,.3) for q in(.05,.36,.62)]
z=P['nichts']; boing(z+.42,.7,240,620)
z=P['anziehen']; pop(z+.05,1.2,330); dazu(z+.05,klatsch(),.5); pop(z+.35,1.3,420); dazu(z+.35,klatsch(),.6); dazu(z+.5,steigen(.75,110,1600,1.6),.9,0,.4); dazu(z+.55,horn(nt(40),.7),.8,0,.7)
z=P['anlauf']; phonk(z,P['schlag']+.27,B/2*1.5,1.,(64,64,67,64,70,69,67,62)); riff(z,P['schlag']+.27,.135,((0,0),(0,1.),(0,1.),(1,0)),.55); dazu(z,steigen(P['schlag']+.27-z,110,3000,1.4),1.0,0,.4); [dazu(z+i*.27,taiko(80,.3),.7,(-1)**i*.3) for i in range(6)]
sch=1.464/(.42+.22+.9); z=P['schlag']+.42*sch; saus(z-.26,.26,2.6,-.5,.2,300,7000); KNALL=z; knall(z,2.2,2.6); hieb(z,2.4,110); treffer(z,(nt(28),nt(40),nt(47)),2.,1.4); becken(z,1.2); saus(z+.22*sch,.9,2.6,0,0,200,4500)
z=P['boden']+.24; BERG=z; dazu(z-.24,fallen(.24,2400,900),.6,0,.5); knall(z,1.8,2.8); dazu(z,lawine(1.6,1.,.1),1.4,0,.5); z=P['boden']; dazu(z+.95,wind(.9,200,900),.6)
z=P['fels_ende']; dazu(z+.30,knirsch(.32,120,(150,2600)),1.8,.3,.3); dazu(z+.36,bumm(120,45,.4,.8,2.),1.2); z+=1.593*.487; [zup(z+.08+i*.07,n,.3,.5) for i,n in enumerate((72,76,79,84))]; pop(z+.1,.8)
# --- Morgen danach
z=P['morgen']; leicht(z,z+.95,B*1.35,.55,((57,60,64),(53,57,60))); [dazu(z+.2+i*.4,vogelruf(2800+300*i,3),.18,(-1)**i*.6,.5) for i in range(2)]; m=2.814/2.75; [dazu(z+(.9+q)*m,schnipp(),.8) for q in(.1,.4,.68)]; dazu(z+(.9+.72)*m,filt(rausch(.25),[900,5000],'band')*np.exp(-T(.25)*12),.4); [boing(z+(1.8+q)*m,.5,160,330) for q in(.0,.5)]
z=P['hoeren']; dazu(z,wind(.9,300,1300),.3); [dazu(z+.35+i*.18,filt(rausch(.12),[700,2600],'band')*np.exp(-T(.12)*20),.35,.6,.6) for i in range(3)]
z=P['alle_h']; phonk(z,P['ausser']-.02,B,.95,(64,None,67,64,None,70,69,67)); [dazu(z+i*.36,taiko(66,.4),.9,(-1)**i*.4) for i in range(10)]
z=P['alle']; [dazu(z+q,bumm(80,26,1.,1.,2.4),1.7,0,.4) for q in(.35,1.1)]
z=P['ausser']; dazu(z,filt(rausch(.18),[600,5000],'band')*np.linspace(1,0,int(.18*R)),1.1); leicht(z+.35,DAUER,B*1.5,.6,((60,64,67),(65,69,72),(60,64,67),(55,59,62))); z=P['schlaf']; [dazu(z+.75+i*1.0,filt(saege(62+18*np.sin(np.pi*T(.6)/.6),.6,3,.01)*np.sin(np.pi*T(.6)/.6)**2,[80,900],'band')*(1+.5*np.sin(2*np.pi*26*T(.6))),.55,.1,.2) for i in range(1)]; dazu(z+1.45,pfiff(.55,900,1500)*.6,.22,.1,.4)
# --- Keuchen der ganzen Stadt
with wave.open(HIER+'/stimme.wav') as f: st=np.frombuffer(f.readframes(f.getnframes()),'<i2')/32768; fr=f.getframerate()
st=resample_poly(st,147,80)[:N]; st=np.pad(st,(0,N-len(st)))
q=P['alle_h']; n=int(1.8*R); x=st[int(q*R):int(q*R)+n]
for v,p,o in((.94,-.7,.012),(1.05,.7,.02),(.88,-.3,.03),(1.13,.35,.008),(.99,0,.04)): y=np.interp(np.arange(int(n/v))*v,np.arange(n),x); dazu(q+o,y,1.3,p,.4)
t=T(1.4); ir=np.stack([filt(rg.normal(size=len(t)),4500)*np.exp(-t*5) for _ in(0,1)],1); ir/=np.sqrt((ir**2).sum(0)); M=L+np.stack([fftconvolve(H[:,c],ir[:,c])[:N] for c in(0,1)],1)*.7
M=np.tanh(filt(M.T,32,'high').T*.34)*.62
# Musik weicht der Stimme aus
h=np.convolve(np.abs(st),np.ones(4410)/4410,'same'); h=np.clip(h/.05,0,1); h=np.convolve(h,np.hanning(6600)/np.hanning(6600).sum(),'same'); huss=np.zeros(N)
for p in PL:
    if p['w'][0][0]=='huss': huss[int(p['a']*R):int((p['a']+p['d'])*R)]=1
M*=(1-.62*h*(1-.45*huss))[:,None]
for z,v in((KNALL,.10),(BERG,.05)): i,j=int((z-v)*R),int(z*R); M[i:j]*=np.linspace(1,.05,j-i)[:,None]
sp=filt(st,90,'high'); sp=sp+.35*filt(sp,[2500,6000],'band'); sp=np.tanh(sp*1.9)*.62
O=M+sp[:,None]; O=np.tanh(O*1.15)/np.tanh(1.15)*.80; O[-int(.12*R):]*=np.linspace(1,0,int(.12*R))[:,None]; print('Spitze',np.abs(O).max())
os.makedirs(HIER+'/../sound',exist_ok=True); w=HIER+'/../sound/tmp.wav'
with wave.open(w,'wb') as f: f.setnchannels(2); f.setsampwidth(2); f.setframerate(R); f.writeframes((np.clip(O,-1,1)*32767).astype('<i2').tobytes())
subprocess.run(['ffmpeg','-v','error','-y','-i',w,'-b:a','256k',HIER+'/../sound/inthistown.mp3'],check=True); os.remove(w)
for p in PL: a,b=int(p['a']*R),int((p['a']+p['d'])*R); m=20*np.log10(np.sqrt((M[a:b]**2).mean())+1e-6); s=20*np.log10(np.sqrt((sp[a:b]**2).mean())+1e-6); print(p['name'],'Musik',round(m),'Stimme',round(s),end=' | ')
