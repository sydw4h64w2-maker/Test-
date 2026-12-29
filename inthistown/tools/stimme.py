# Spricht den Erzähltext mit Kokoro (freies Modell, läuft lokal) ein und legt den Zeitplan an.
# Aufruf: python stimme.py <Ordner mit kokoro-v1.0.fp16.onnx und voices-v1.0.bin>   ->  stimme.wav, plan.json
import sys,json,re,os,numpy as np,soundfile as sf
from kokoro_onnx import Kokoro
from scipy.signal import resample_poly,butter,sosfilt
from text import TEXT
D=sys.argv[1]; HIER=os.path.dirname(os.path.abspath(__file__)); k=Kokoro(D+'/kokoro-v1.0.fp16.onnx',D+'/voices-v1.0.bin'); R=24000; rg=np.random.default_rng(3); HOCH=(11,10); VOR=.12
def rand(a,vorn=.012):                                                     # Stille vorn und hinten abschneiden
    e=np.convolve(np.abs(a),np.ones(240)/240,'same'); i=np.flatnonzero(e>.012); return a[max(0,i[0]-int(.01*R)):i[-1]+int(.03*R)]
def sag(t,v=1.10):
    a,r=k.create(t,voice='am_fenrir',speed=v,lang='en-us'); a=resample_poly(a,HOCH[1],HOCH[0]); a=rand(a); return a/np.abs(a).max()*.8
def kuerze(a,hoch=.16):                                                    # lange Sprechpausen im Satz straffen
    e=np.convolve(np.abs(a),np.ones(480)/480,'same')>.014; out=[]; i=0; n=len(a)
    while i<n:
        j=i
        while j<n and e[j]==e[i]: j+=1
        s=a[i:j]; m=int(hoch*R)
        if not e[i] and len(s)>m: h=m//2; s=np.concatenate([s[:h],s[-h:]])
        out.append(s); i=j
    return np.concatenate(out)
def gewicht(w):
    p=k.tokenizer.phonemize(w,'en-us'); return sum(1.7 if c in 'aeiouæɑɒɔəɚɛɜɪʊʌiuAIOWYᵊ' else 2 if c=='ː' else .9 for c in p if c not in " ˈˌ.,!?")+.8+(3.0 if w[-1] in ',.?' else 0)
def huss(i,kraft=1.):                                                      # ein Keuchen: Stimme und Atem
    a,r=k.create("Huss!",voice='am_fenrir',speed=1.25,lang='en-us'); a=rand(resample_poly(a,HOCH[1],HOCH[0])); a=a/np.abs(a).max()*.62; n=int(.27*R); a=np.pad(a,(0,max(0,n-len(a))))[:n]; a[-1200:]*=np.linspace(1,0,1200)
    t=np.arange(n)/R; b=sosfilt(butter(2,[700,3400],'band',fs=R,output='sos'),rg.normal(size=n))*np.minimum(t/.03,1)*np.exp(-t*9)*.55; c=sosfilt(butter(2,4200,'high',fs=R,output='sos'),rg.normal(size=n))*np.exp(-((t-.19)/.045)**2)*.16
    return (a+b*.5+c)*kraft
HUSS={'lauf_h':(5,.30),'party_h':(4,.34),'fels_h':(4,.33),'anlauf':(6,.27),'alle_h':(5,.36)}
out=[np.zeros(int(VOR*R))]; z=VOR; plan=[]
for name,t,p in TEXT:
    w=[]
    if t=='*huss*':
        n,s=HUSS[name]; a=np.zeros(int((n*s+.06)*R))
        for i in range(n): x=huss(i,1 if name!='alle_h' else .5); q=int(i*s*R); a[q:q+len(x)]+=x[:len(a)-q]; w.append(['huss',round(z+i*s,3),round(z+(i+1)*s,3)])
    else:
        a=kuerze(sag(t)); W=t.split(); g=np.cumsum([0]+[gewicht(x) for x in W]); g=g/(g[-1]-(3.0 if W[-1][-1] in ',.?' else 0))*(len(a)/R); 
        for i,x in enumerate(W): w.append([x,round(z+g[i],3),round(z+min(g[i+1],len(a)/R),3)])
    d=len(a)/R+p; plan.append(dict(name=name,a=round(z,3),d=round(d,3),w=w)); out+=[a,np.zeros(int(d*R)-len(a))]; z+=int(d*R)/R
plan[0]['d']=round(plan[0]['d']+plan[0]['a'],3); plan[0]['a']=0
sf.write(HIER+'/stimme.wav',np.concatenate(out),R); json.dump(plan,open(HIER+'/plan.json','w'),ensure_ascii=False)
print(round(z,2),'s'); [print(q['name'],q['a'],q['d']) for q in plan]
