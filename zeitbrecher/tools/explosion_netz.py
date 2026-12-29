# Macht aus der Simulation (explosion.py) flache Anime-Farbflächen als echte 3D-Netze.
# Aufruf: python tools/explosion_netz.py simulation.npz     schreibt tools/explosion_netze.npz
import sys, os, numpy as np
from scipy.ndimage import gaussian_filter as G, map_coordinates
from skimage.measure import marching_cubes, label
import fast_simplification
d=np.load(sys.argv[1]); h=float(d["h"]); aus={}; DREIECKE=3600; STUFEN=[2,3,4,5,6,8,9,10,12,13,15,18]
LICHT=np.array([-.45,.74,.50]); LICHT/=np.linalg.norm(LICHT)
def anteil(s): return [float(np.interp(s,(0,.06,.2,.3,.5,.8,1.1),k)) for k in((1,1,.84,.64,.34,.10,0),(1,.93,.62,.41,.17,.02,0),(1,.62,.33,.19,.05,0,0))]   # wie viel der Hülle glüht: rot, orange, gelb
def schneide(P,W,t,w):                                         # Dreiecke entlang W=w sauber zerteilen; W: (n,m) Werte je Punkt, Spalte 0 zählt
    a=W[t,0]>w; n=a.sum(1); oben=[t[n==3]]; unten=[t[n==0]]; P=[P]; WW=[W]; k=len(W)
    for zahl in(1,2):
        q=t[n==zahl]; b=a[n==zahl]
        if len(q)==0: continue
        e=(b if zahl==1 else ~b).argmax(1); r=np.arange(len(q)); A,B,C=q[r,e],q[r,(e+1)%3],q[r,(e+2)%3]
        def mitte(I,J):
            nonlocal k
            K,umk=np.unique(np.sort(np.c_[I,J],1),axis=0,return_inverse=True); umk=umk.ravel(); i,j=K.T; x=((w-W[i,0])/(W[j,0]-W[i,0]+1e-12)).clip(0,1)[:,None]
            P.append(P[0][i]*(1-x)+P[0][j]*x); WW.append(W[i]*(1-x)+W[j]*x); r0=umk+k; k+=len(K); return r0
        X=mitte(A,B); Y=mitte(A,C); s,g=(oben,unten) if zahl==1 else (unten,oben)
        s.append(np.c_[A,X,Y]); g+= [np.c_[X,B,C],np.c_[X,C,Y]]
    return np.concatenate(P),np.concatenate(WW),np.concatenate(oben),np.concatenate(unten)
MITTE=np.zeros(3); MASS=1.
def ablegen(name,P,t):
    P=(P-MITTE)/MASS
    if len(t)==0: return
    # doppelte Schnittpunkte verschmelzen
    f=np.unique(t); q=np.round(P[f],5); u,i=np.unique(q,axis=0,return_inverse=True); neu=np.zeros(len(P),int); neu[f]=i.ravel(); t=neu[t]; t=t[(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2])]
    if len(t): aus[name+"_v"]=u.astype(np.float32); aus[name+"_t"]=t.astype(np.int32)
def baue(kurz,D,T,zeit,dreiecke,weich=.75):
    D=np.concatenate([D[:,:,:1]]*3+[D],2); T=np.concatenate([T[:,:,:1]]*3+[T],2); D=np.pad(D,((2,2),(2,2),(0,2))); T=np.pad(T,((2,2),(2,2),(0,2)))
    l=label(D>.45); z=np.bincount(l.ravel()); z[0]=0; D=np.where((l==z.argmax())|(l==0),D,0); D=G(D,weich); W=G(D,1.7); weit=G(D,3); T=G(T,1.7)
    v,t,_,_=marching_cubes(D,.45); 
    if len(t)>dreiecke: v,t=fast_simplification.simplify(v.astype(np.float32),t.astype(np.int32),target_count=dreiecke); 
    g=np.stack(np.gradient(W)); hol=lambda f,p: map_coordinates(f,p.T,order=1,mode="nearest"); n=-np.stack([hol(x,v) for x in g],1); n/=np.linalg.norm(n,axis=1)[:,None]+1e-6
    x=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]); 
    if (x*n[t].mean(1)).sum()<0: t=t[:,::-1]
    waerme=sum(hol(T,v-n*m) for m in(2.,3.5))/2; waerme=waerme/(np.quantile(waerme,.99)+1e-6)*.7+1.6*(hol(weit,v)-.45)
    P=np.c_[(v[:,0]-2+.5)*h-1,(v[:,2]-3+.5)*h,(v[:,1]-2+.5)*h-1]; N=n[:,[0,2,1]]; hell=N@LICHT; t=t[:,::-1]           # Achsen: y nach oben
    fl=np.linalg.norm(np.cross(P[t[:,1]]-P[t[:,0]],P[t[:,2]]-P[t[:,0]]),axis=1); m=waerme[t].mean(1); o=np.argsort(-m); summe=np.cumsum(fl[o])/fl.sum(); W=np.c_[waerme,hell]; rest=t; anz=0
    if zeit is not None:
        # von heiß nach kalt abschneiden
        for name,a in zip(("gelb","orange","rot"),anteil(zeit)[::-1]):
            if a<=.004: continue
            w=-1e9 if a>=.999 else m[o[min(np.searchsorted(summe,a),len(o)-1)]]
            P,W,ob,rest=schneide(P,W,rest,w); ablegen(f"{kurz}_{name}",P,ob); anz+=len(ob)
            if len(rest)==0: break
    if len(rest):
        W=W[:,::-1]; P,W,ob,rest=schneide(P,W,rest,.50); ablegen(f"{kurz}_hell",P,ob); anz+=len(ob)
        P,W,ob,rest=schneide(P,W,rest,.05); ablegen(f"{kurz}_mittel",P,ob); ablegen(f"{kurz}_dunkel",P,rest); anz+=len(ob)+len(rest)
    return np.abs(P[:,[0,2]]).max(),P[:,1].max(),anz
R=[]
for nr,i in enumerate(STUFEN):
    i-=1; z=d["zeiten"][i]; S,T=(d[f"{b}{i}"].astype(np.float32) for b in"ST"); D=np.minimum(S,1)+np.minimum(T,1); r=baue(f"ex{nr+1}",D,T,float(z),DREIECKE if 5<i<14 else 5600 if i>=14 else int(DREIECKE*.7),1.3 if i>=14 else .75); v=D>.45; R.append(float((v.sum()*h**3)**(1/3))); print(nr+1,z,np.round(r,2),round(R[-1],3))
# zwei Haufenwolken für den Staubring am Boden: große Kugel, darauf immer kleinere Beulen
h=.05; q=np.stack(np.meshgrid(*[np.arange(60)*h-1.5]*2,np.arange(46)*h-.45,indexing="ij"))
for j in range(2):
    rg=np.random.default_rng(j+3); f=np.full(q.shape[1:],9.); K=[(np.zeros(3),.62)]
    for n,r,r0 in((9,.36,.55),(30,.21,.78)):
        for i in range(n): w=i*2.39996+rg.uniform(-.3,.3); e=rg.uniform(-.1,1.45); K.append((np.array([np.cos(w)*np.cos(e)*1.15,np.sin(w)*np.cos(e)*1.15,np.sin(e)*.85])*r0,r*rg.uniform(.75,1.2)))
    for c,r in K: g=np.sqrt(((q-c[:,None,None,None])**2).sum(0))-r; f=np.minimum(f,g)
    MITTE=np.array([.5,.55,.5]); print("ballen",baue(f"ballen{j+1}",np.clip(.45-f*4,0,1),f*0,None,1500,.6))
print(sum(len(aus[k]) for k in aus if k.endswith("_v")),"Punkte",len(aus)//2,"Netze"); np.savez_compressed(os.path.dirname(os.path.abspath(__file__))+"/explosion_netze.npz",masse=np.array(R),**aus)
