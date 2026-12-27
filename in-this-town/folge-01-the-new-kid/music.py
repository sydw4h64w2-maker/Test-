# Original score and sound effects, synthesised. Times given in voice time T, mapped to video time.
import json,numpy as np
from scipy.signal import butter,sosfilt
from scipy.io import wavfile
SR=44100; inv=np.array(json.load(open('inv.json'))); V=lambda T:float(np.interp(T,inv[:,1],inv[:,0]))
DUR=90.0; N=int(DUR*SR); L=np.zeros(N+SR*4); R=np.zeros(N+SR*4); FX=np.zeros(N+SR*4); rg=np.random.default_rng(5)
f=lambda m:440*2**((m-69)/12)
def flt(x,lo=None,hi=None):
    if lo: x=sosfilt(butter(2,lo,'hp',fs=SR,output='sos'),x)
    if hi: x=sosfilt(butter(2,hi,'lp',fs=SR,output='sos'),x)
    return x
def put(x,t,g=1,pan=0,fx=False):
    i=int(max(0,t)*SR); x=x[:len(L)-i]
    if fx: FX[i:i+len(x)]+=x*g
    else: L[i:i+len(x)]+=x*g*np.sqrt(.5-pan/2); R[i:i+len(x)]+=x*g*np.sqrt(.5+pan/2)
def mar(m,d=.9):
    t=np.arange(int(d*SR))/SR; F=f(m); return (np.sin(2*np.pi*F*t)*np.exp(-t*5)+.35*np.sin(2*np.pi*F*3.93*t)*np.exp(-t*16)+.12*np.sin(2*np.pi*F*9.2*t)*np.exp(-t*40))*np.minimum(1,t*400)
def piano(m,d=2.6):
    t=np.arange(int(d*SR))/SR; F=f(m); return sum(np.sin(2*np.pi*F*k*t*(1+.0002*k*k))*np.exp(-t*(1.3+.7*k))/k**1.5 for k in range(1,7))*np.minimum(1,t*200)*np.minimum(1,(d-t)*8)
def pad(ms,d,hi=1400):
    t=np.arange(int(d*SR))/SR; x=sum(sum(2*((F*t+p)%1)-1 for F,p in((f(m)*1.003,.1),(f(m)*.997,.6))) for m in ms); return flt(x,80,hi)*np.minimum(1,t/.5)*np.minimum(1,(d-t)/.6)/len(ms)
def bass(m,d=.5):
    t=np.arange(int(d*SR))/SR; return (np.sin(2*np.pi*f(m)*t)+.3*np.sin(4*np.pi*f(m)*t))*np.exp(-t*4)*np.minimum(1,t*200)
noise=lambda d:rg.standard_normal(int(d*SR))
def shaker(): t=np.arange(int(.07*SR))/SR; return flt(noise(.07)[:len(t)],6000)*np.exp(-t*60)
def thump(F=90,d=.3): t=np.arange(int(d*SR))/SR; return np.sin(2*np.pi*(F*t+F*.04*(1-np.exp(-t*30))))*np.exp(-t*13)
def poof(): t=np.arange(int(.7*SR))/SR; return flt(noise(.7)[:len(t)],250,2600)*np.exp(-t*6)*np.minimum(1,t*60)
def whoosh(d,hi=1200): t=np.arange(int(d*SR))/SR; return flt(noise(d)[:len(t)],120,hi)*np.sin(np.pi*t/d)**2
def knock(): return thump(170,.16)+.4*flt(noise(.16),300,1800)*np.exp(-np.arange(int(.16*SR))/SR*50)
def pop(F0=500,F1=1100): t=np.arange(int(.1*SR))/SR; F=F0+(F1-F0)*t/.1; return np.sin(2*np.pi*np.cumsum(F)/SR)*np.exp(-t*25)*np.minimum(1,t*500)
def groove(a,b,beat,ch,pat,inst,g,bs=True,sh=True):
    t=a;i=0
    while t<b-.05:
        c=ch[(i//8)%len(ch)]; p=pat[i%len(pat)]
        if p is not None: put(inst(c[p%len(c)]+12*(p//len(c))),t,g*(1 if i%4==0 else .75),.35*np.sin(i))
        if bs and i%4==0: put(bass(c[0]-24 if c[0]>58 else c[0]-12),t,g*1.3)
        if sh and i%2: put(shaker(),t,g*.35,.3)
        t+=beat/2;i+=1
Cj=[60,64,67];G=[55,59,62];Am=[57,60,64];Fj=[53,57,60];Dm=[62,65,69];Em=[52,55,59]
# hook: dark drone and sting on "gone"
put(pad([36,43,48,51],V(3.5),700),0,.3); put(whoosh(1.6,900),.9,.5,fx=True); put(poof(),V(2.68),.9,fx=True); put(thump(60,.6),V(2.68),.7,fx=True)
# day
beat=60/112; pat=[0,2,1,2,3,2,1,None]
groove(V(3.46),V(26.65),beat,[Cj,G,Am,Fj],pat,mar,.2)
for i in range(3): put(pop(),V(3.75+i*.25),.35,fx=True)
for t in np.arange(8.0,10,.13): put(thump(120,.09),V(t),.18,fx=True)
put(pop(400,900),V(13.1),.4,fx=True); put(knock(),V(17.86),1.1,fx=True); put(thump(70,.4),V(17.86),.7,fx=True)
for i,m in enumerate([48,51,54]): put(piano(m,1.2),V(20.2+i*.3),.25)
# bench, hill: slow and lonely
t=V(26.65);i=0;seq=[Am,Fj,Cj,G]
while t<V(35.1): 
    c=seq[(i//4)%4]; put(piano(c[i%3]+12),t,.2,.2*np.sin(i)); 
    if i%4==0: put(piano(c[0]-12),t,.18); put(pad(c,2.4,900),t,.06)
    t+=.54;i+=1
# night: tiptoe
groove(V(35.25),V(43.6),60/104,[Am,Am,Dm,[52,56,59]],[0,None,1,None,2,None,1,0],lambda m:mar(m-12,.35),.32,sh=False)
for t in np.arange(41.25,43.2,.262): put(flt(noise(.13),1500,5000)*np.hanning(int(.13*SR)),V(t),.22,fx=True)
put(piano(75,1.6)+piano(76,1.6)+piano(82,1.6),V(43.95),.16); put(thump(55,.7),V(43.95),.8,fx=True)
put(pad([45,52,57,58],V(54.9)-V(44.6),650),V(44.6),.3)
for i in range(6): put(pop(900,240),V(48.5+i*.4),.45,fx=True)
put(whoosh(V(54.6)-V(51.2),700),V(51.2),1.0,fx=True)
put(thump(42,1.1),V(55.0),1.2,fx=True); put(pad([33,40,45,46],1.6,1000),V(54.95),.45)
# chase
t=V(56.6);i=0
while t<V(63.8):
    put(bass([33,33,36,33,38,33,36,32][i//2%8]+12,.22),t,.42); put(shaker(),t,.14,.2)
    if i%4==0: put(thump(70,.2),t,.45)
    if i%8==6: put(mar(69+[0,3,1,5][i//8%4],.4),t,.22)
    t+=60/152/2;i+=1
put(poof(),V(58.2),.7,fx=True); put(poof(),V(59.5),.9,fx=True)
for t in np.arange(60.6,61.9,.37): put(knock(),V(t),.75,fx=True)
for t in(62.35,62.7): put(knock(),V(t),.5,fx=True)
# door, hand, climbing fog
put(pad([53,57,60,64],V(69.3)-V(64.5),1600),V(64.6),.24)
for i,m in enumerate([65,69,72,76]): put(mar(m+12),V(64.7+i*.13),.28,.2)
for t in np.arange(66,67.7,.17): put(thump(120,.09),V(t),.25,fx=True)
put(knock(),V(67.95),.6,fx=True); put(thump(65,.5),V(67.95),.7,fx=True)
put(pad([45,52,57,60],V(74)-V(69.3),900),V(69.3),.28); put(whoosh(V(72.4)-V(69.3),1100),V(69.3),.6,fx=True)
for i in range(6): put(thump(48,.35),V(70.0+i*.7),.5,fx=True)
for i in range(3): put(pop(300,750),V(74+i*.2),.4,fx=True)
# close to the fog: soft piano, the bench theme again
t=V(76.4);i=0
while t<V(85.7):
    c=[Am,Fj,Cj,G][(i//4)%4]; put(piano(c[i%3]+12),t,.24,.2*np.sin(i))
    if i%4==0: put(piano(c[0]-12),t,.2); put(pad(c,2.4,1000),t,.07)
    t+=.54;i+=1
put(pop(500,1000),V(82.4),.3,fx=True); put(piano(79,2.2),V(86.1),.2)
# free, small, warm ending
a=V(87.6); put(pad([48,55,60,64],V(90.7)-a+.4,1500),a,.2)
put(poof(),V(88.3),.7,fx=True); put(thump(90,.25),V(88.6),.5,fx=True)
for i in range(12): put(mar([91,88,86,84,81,79,76,74,72,69,67,64][i],.5),V(89.0+i*.085),.15,.3*np.sin(i))
t=V(90.75);i=0
for c,d in(([53,57,60,65],1.45),([55,59,62,67],1.3)): put(pad(c,d+.5,1300),t,.13); [put(piano(m+12,2),t+.12*k,.13) for k,m in enumerate(c[:3])]; t+=d
for k,m in enumerate([48,55,60,64,67,72,76]): put(piano(m,3)+.5*mar(m+12,3),V(93.45)-.02+k*.05,.2)
# short room echo
def rev(x):
    y=x.copy()
    for d,g in((.031,.3),(.053,.24),(.089,.18),(.137,.12),(.21,.07)): k=int(d*SR); y[k:]+=x[:-k]*g
    return y
m=np.stack([rev(L)+FX*.6,rev(R)+FX*.6],1)[:N]; fo=int(.35*SR); m[-fo:]*=np.linspace(1,0,fo)[:,None]
m=np.tanh(m*1.1); m/=np.abs(m).max()/.8; wavfile.write('music.wav',SR,(m*32767).astype(np.int16)); print('ok',len(m)/SR)
