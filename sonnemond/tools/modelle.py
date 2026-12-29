# Holt Drache, Riesen-Samurai, Katana, Torii und Kirschbaum aus den fertigen Szenen (Sonnenfresser, Mondschnitter)
# python3 modelle.py sonnenfresser.jsonl mondschnitter.jsonl   -> modelle.bin, modelle.json
import json,sys,numpy as np
S,K=sys.argv[1:3];N=[];puf=[];pos=0
def lege(a,t):
    global pos
    b=np.asarray(a,t).tobytes();b+=b'\0'*(-len(b)%4);puf.append(b);o=pos;pos+=len(b);return o
def laden(f,bilder):
    F=open(f);H=json.loads(F.readline());D={}
    for i,l in enumerate(F):
        if i in bilder:D[i]={p[0]:p for p in json.loads(l)['p']}
        if i>=max(bilder):break
    return H,D
def netz(H,k):                       # Gitter k auf Größe 1 gebracht
    m=H['mesh'][k];v=np.array(m['v']).reshape(-1,3)/np.array(m['s']);n=np.array(m['n']).reshape(-1,3)*np.array(m['s']);n/=np.maximum(np.linalg.norm(n,axis=1),1e-9)[:,None];u=np.array(m['u']).reshape(-1,2);c=np.array(m['c']) if m.get('c') else np.ones(len(v));f=np.array(m['f'])
    e=np.abs(np.abs(v).max(0)-.5)
    N.append(dict(v=lege(np.c_[v,n,u,c],'<f4'),nv=len(v),f=lege(f,'<u4'),nf=len(f)));return len(N)-1
def M(p):
    m=np.eye(4);m[:3,0]=np.array(p[1:4])*p[13];m[:3,1]=np.array(p[4:7])*p[14];m[:3,2]=np.array(p[7:10])*p[15];m[:3,3]=p[10:13];return m
def R(p):
    m=np.eye(4);m[:3,0]=p[1:4];m[:3,1]=p[4:7];m[:3,2]=p[7:10];m[:3,3]=p[10:13];return m
fl=lambda m:np.round(m.T.ravel(),5).tolist()       # spaltenweise wie three.js
out={}
# --- Drache: 72 Glieder, dazu Kopf, Beine
H,D=laden(S,[150]);Q=D[150];P=H['parts'];G={}
def g(k):
    k=P[k][2]-1
    if k not in G:G[k]=netz(H,k)
    return G[k]
teile=[];basis=[np.linalg.inv(R(Q[81+12*k])) for k in range(72)]
T2={10:'schuppen',5:'bauch',3:'maehne',21:'elfenbein',15:'gold',-1:''}
for k in range(72):
    for j in range(81+12*k,93+12*k):
        if j in Q and P[j][2] and np.linalg.det(M(Q[j]))>0:teile.append([k,g(j),T2[P[j][3]-1],fl(basis[k]@M(Q[j]))])
for j in range(54,66):
    if j in Q:teile.append([71 if j in(64,65) else (-1 if j in(56,57,59) else 0),g(j),T2[P[j][3]-1],fl(basis[71 if j in(64,65) else 0]@M(Q[j]))])
for a,k in((994,13),(1000,14),(1006,41),(1012,41)):
    for j in range(a,a+6):
        if j in Q and P[j][2]:teile.append([k,g(j),T2[P[j][3]-1],fl(basis[k]@M(Q[j]))])
kug=[]
for j in range(66,81):
    if j in Q:kug.append([P[j][0],fl(basis[0]@M(Q[j])),Q[j][16:19],P[j][1]])
out['drache']=dict(teile=teile,kugeln=kug,schritt=1.92,groesse=[Q[81+12*k][13] for k in range(72)])
# --- Riesen-Samurai: Bewegung Bild für Bild (30 je Sekunde)
A,E=156,440;H,D=laden(K,set(range(A,E+1))|{40,417});P=H['parts'];G={}
T3={35:'lack',29:'gold',37:'maske',2:'elfenbein',11:'weisshaar',3:'lamellen',27:'wickel',5:'stoff',7:'klinge',9:'torii',4:'rinde',-1:''}
ids=[j for j in range(49,144) if j in D[300] and P[j][2] and D[300][j][11]>0]
sp=[];fehlt=0
for i in range(A,E+1):
    for j in ids:
        if j in D[i]:m=M(D[i][j])[:3].T.ravel();z=m
        else:m=np.zeros(12);fehlt+=1
        sp.append(m)
out['samurai']=dict(teile=[[g(j),T3[P[j][3]-1]] for j in ids],ids=ids,von=A,n=E-A+1,spur=lege(np.array(sp),'<f4'))
print('Samurai',len(ids),'Teile, fehlend',fehlt)
ku=[]
for j in range(49,144):
    if j in D[300] and not P[j][2]:ku.append((j,P[j][:2],D[300][j][10:16]))
print('ohne Gitter',ku[:8])
# --- Katana des Mondschnitters: Ursprung am Stichblatt, Klinge nach -Z, Schneide nach -Y
Q=D[417];o=np.linalg.inv(R(Q[149]));out['katana']=[[g(j),T3[P[j][3]-1],fl(o@M(Q[j]))] for j in(144,146,147,149,151)]
o=np.linalg.inv(R(Q[152]));out['scheide']=[[g(j),T3[P[j][3]-1],fl(o@M(Q[j]))] for j in(152,154,155)]
Q=D[40];t=np.linalg.inv(R(Q[1]))
out['scheide_sitz']=fl(t@R(Q[152]));out['katana_sitz']=fl(t@R(Q[149]))
out['torii']=[[g(j),T3[P[j][3]-1],fl(M(Q[j]))] for j in(646,648,649,651)]
o=np.eye(4);o[:3,3]=[-Q[711][10],0,-Q[711][12]];out['baum']=[[g(j),T3[P[j][3]-1],fl(o@M(Q[j]))] for j in(711,713)]
# Blütenbüschel des ersten Baums: Bild, Ort, Größe, Drehung
F=open(K);F.readline()
for i,l in enumerate(F):
    if i==40:d=json.loads(l);break
sp=[s for s in d['sp'] if s[0] in(6,8) and s[2]>0];o=Q[711][10:13];s0=[s for s in sp if np.hypot(s[1]-o[0],s[3]-o[2])<24];out['blueten']=[[int(s[0]==8),s[1]-o[0],s[2],s[3]-o[2],s[4],s[6]] for s in s0];print('Büschel',len(s0),'von',len(sp))
out['netze']=N;open('modelle.bin','wb').write(b''.join(puf));json.dump(out,open('modelle.json','w'),separators=(',',':'));print(len(N),'Gitter',pos//1024,'KB')
