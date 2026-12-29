# Malt den Abendhimmel: getürmte Wolken aus tausenden Kugeln, in wenigen harten Farbtönen wie ein Anime-Hintergrund
import numpy as np, sys
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom, map_coordinates
from concurrent.futures import ProcessPoolExecutor
ZIEL=sys.argv[1] if len(sys.argv)>1 else '.'; F=float(sys.argv[2]) if len(sys.argv)>2 else 1.
B,H=int(16384*F),int(2560*F); PG=B/360; SONNE=180.; G=np.pi/180                         # x: 0..360 Grad, Sonne in der Bildmitte; y: Höhe -2..54 Grad
Y0,Y1=-2.,54.25
def rausch(h,w,sk,rng,n=4):
    x=np.zeros((h,w),np.float32); a=1.
    for k in range(n):
        gh,gw=max(3,int(h/sk)+3),max(3,int(w/sk)+3); g=rng.standard_normal((gh,gw)).astype(np.float32); yy=np.linspace(0,gh-2.01,h); xx=np.linspace(0,gw-2.01,w)
        x+=a*map_coordinates(g,np.meshgrid(yy,xx,indexing='ij'),order=1); a*=.5; sk=max(2,sk/2.1)
    return x/1.6
def wolke(arg):
    """eine Wolke: (Azimut, Fuß in Grad, Breite, Höhe, Ferne 0..1, Saat) -> Ausschnitt RGBA"""
    az,fuss,br,ho,fern,saat=arg; rng=np.random.default_rng(saat); w,h=int(br*PG*1.25),int(ho*PG*1.30); w=max(w,24);h=max(h,16); Z=np.full((h,w),-1e9,np.float32); NX=np.zeros((h,w),np.float32); NY=NX.copy(); NZ=NX.copy()
    KX=NX.copy(); KY=NX.copy(); KZ=NX.copy(); hp=ho*PG; bp=br*PG
    # Köpfe: große Bauschen, zu Türmen gestapelt, jeder Kopf besteht aus vielen kleinen Knollen
    T=[(rng.uniform(.22,.78),rng.uniform(.5,.95),rng.uniform(.07,.13)) for _ in range(max(2,int(rng.integers(3,5)*br/ho/1.5)))]; T[0]=(rng.uniform(.35,.65),1.,.12); Kopf=[]
    for m,a,sb in T:
        v=0.
        while v<a:
            q=(.20-.085*v/a)*rng.uniform(.8,1.15)*min(1.,a+.2)
            for _ in range(3 if v<.5*a else 2): Kopf.append((bp*(m+rng.normal(0,sb*(1.15-.75*v/a)))+w*.1,h*.90-v*hp,q*hp*rng.uniform(.75,1.2),rng.uniform(-.5,.5)*hp*.25-v*hp*.25))
            v+=q*.62
    for _ in range(int(6+8*br/ho)): Kopf.append((w*.1+bp*rng.uniform(.03,.97),h*.90-hp*rng.uniform(0,.13),hp*rng.uniform(.07,.15),hp*rng.uniform(.1,.4)))
    for kx,ky,kr,kt in Kopf:
        n=46; a=rng.uniform(0,2*np.pi,n); b=np.sqrt(rng.uniform(0,1,n)); px=kx+np.cos(a)*b*kr*1.05; py=ky-np.sin(a)*b*kr*.92; pz=kt+np.sqrt(np.maximum(0,1-b*b))*kr*.75; pr=kr*rng.uniform(.20,.46,n)*(1.1-.35*b)
        k=rng.integers(0,n,n); a2=rng.uniform(0,2*np.pi,n); px=np.r_[kx,px,px[k]+np.cos(a2)*pr[k]*.85]; py=np.r_[ky,py,py[k]-np.sin(a2)*pr[k]*.85]; pz=np.r_[kt,pz,pz[k]+pr[k]*.1]; pr=np.r_[kr*.94,pr,pr[k]*rng.uniform(.25,.5,n)]
        for x,y,q,t in zip(px,py,pr,pz):
            x0,x1,y0,y1=max(0,int(x-q)),min(w,int(x+q)+2),max(0,int(y-q)),min(h,int(y+q)+2)
            if x1<=x0 or y1<=y0: continue
            yy,xx=np.ogrid[y0:y1,x0:x1]; dx=(xx-x)/q; dy=(yy-y)/q; d=1-dx*dx-dy*dy; m=d>0; z=np.sqrt(np.maximum(d,0)); s=Z[y0:y1,x0:x1]; m&=(t+z*q)>s; s[m]=(t+z*q)[m]
            for Q,val in((NX,dx),(NY,-dy)): Q[y0:y1,x0:x1][m]=np.broadcast_to(val,m.shape)[m]
            NZ[y0:y1,x0:x1][m]=z[m]; ex=np.clip((xx-kx)/kr,-1.2,1.2); ey=np.clip(-(yy-ky)/kr,-1.2,1.2); KX[y0:y1,x0:x1][m]=np.broadcast_to(ex,m.shape)[m]; KY[y0:y1,x0:x1][m]=np.broadcast_to(ey,m.shape)[m]
    R0=hp*.15; KZ=np.sqrt(np.clip(1-KX**2-KY**2,0.05,1))
    A=(Z>-1e8).astype(np.float32); da=(az-SONNE)*G; L=np.array([-np.sin(da)*.95,.42,-np.cos(da)*.62]); L/=np.linalg.norm(L)
    hoehe=(1-np.arange(h)[:,None]/(h*.9)); s1=max(1,3.6*F); gx,gy,gz=(gaussian_filter(q,s1) for q in(NX,NY,NZ)); Zg=np.where(A>0,Z,Z[A>0].min() if A.any() else 0); gr=gaussian_filter(Zg,R0*.55); ao=np.clip((Zg-gr)/(R0*.7),-1,1)
    s2=max(2,9*F); kx_,ky_,kz_=(gaussian_filter(q,s2) for q in(KX,KY,KZ)); lum=.20*(gx*L[0]+gy*L[1]+gz*L[2])+.12*gy+.46*(kx_*L[0]+ky_*L[1]+kz_*L[2])+.20*ky_+.16*ao+.50*(hoehe-.36)+rausch(h,w,40*F+4,rng)*.05
    dx=gaussian_filter(rausch(h,w,14*F+3,rng),1)*5*F; dy=gaussian_filter(rausch(h,w,14*F+3,rng),1)*5*F; yy,xx=np.mgrid[0:h,0:w]; lum=map_coordinates(lum,[yy+dy,xx+dx],order=1,mode='nearest'); A=map_coordinates(A,[yy+dy,xx+dx],order=1)
    nah=np.exp(-(da/.55)**2); ton=[np.array(c,float) for c in ((74,52,116),(118,74,140),(186,98,138),(243,142,122),(255,196,146),(255,240,206))]; gr_=(-.36,-.12,.10,.30,.52); K=np.broadcast_to(ton[0],(h,w,3)).copy()
    for g_,c in zip(gr_,ton[1:]): m=np.clip((lum-g_)/.030+.5,0,1)[...,None]; K=K*(1-m)+c*m
    rand=np.clip(1-gaussian_filter(A,7*F+1)*1.18,0,1)*A*2.6; rand=np.clip(rand,0,1)[...,None]*(.25+.75*nah); K=K*(1-rand)+np.array((255,226,160.))*rand          # Sonnenrand
    dunst=np.clip(.55*fern+.55*np.clip(1-hoehe*2.0,0,1)*.9,0,.92); dunst=np.broadcast_to(dunst,(h,w))[...,None]; hz=np.array((255,170,118.))*nah+np.array((214,128,150.))*(1-nah); K=K*(1-dunst)+hz*dunst
    unten=np.clip((hoehe+.02)/.10,0,1); return az,fuss,w,h,K.astype(np.float32),(A*np.clip(unten,0,1)).astype(np.float32)
if __name__=='__main__':
    rng=np.random.default_rng(11); W=[]
    for i in range(46): W.append((rng.uniform(0,360),-1.0+rng.uniform(-.5,.4),rng.uniform(14,34),rng.uniform(2.2,5.5),.95,100+i))
    for i in range(26): W.append((i*14+rng.uniform(-5,5),-1.4,rng.uniform(20,40),rng.uniform(6,12),.62,200+i))
    W+=[(128,-1.6,52,33,.16,301),(224,-1.6,60,27,.20,302),(300,-1.6,64,38,.10,303),(18,-1.6,66,30,.14,304),(72,-1.6,46,22,.24,305),(256,-1.6,34,17,.35,306),(163,-1.6,30,13,.42,307),(345,-1.6,40,19,.30,308),(196,-1.6,26,9,.55,309)]
    W.sort(key=lambda q:-q[4]); C=np.zeros((H,B,3),np.float32); Al=np.zeros((H,B),np.float32)
    # Federwolken hoch oben: gebürstete Schleier
    r2=np.random.default_rng(5); h2,b2=H//4,B//4; yy,xx=np.mgrid[0:h2,0:b2].astype(np.float32); q=rausch(h2,b2,170*F,r2,3); st=np.zeros((h2,b2),np.float32); 
    for sx,sy,g_ in((520,11,1.),(260,6,.6),(120,3.4,.35)):
        gh,gw=int(h2/(sy*F))+3,int(b2/(sx*F))+3; gg=r2.standard_normal((gh,gw)).astype(np.float32); st+=g_*map_coordinates(gg,[np.clip((yy+q*26*F+xx*.06*0)/(sy*F),0,gh-1.01),np.clip((xx+q*40*F)/(sx*F),0,gw-1.01)],order=1)
    zi=np.clip((st-.55)*.9,0,1)*np.clip((.86-yy/h2)*2.6,0,1)*np.clip(rausch(h2,b2,300*F,r2,2)*1.4+.25,0,1); zi=gaussian_filter(zi,.8); zi=zoom(zi,(H/h2,B/b2),order=1)[:H,:B]; Al=zi.astype(np.float32)*.62; C[:]=np.array((255,190,170.)); 
    with ProcessPoolExecutor(4) as ex:
        for az,fuss,w,h,K,A in ex.map(wolke,W):
            x0=int(az*PG-w/2); y0=int((1-(fuss-Y0)/(Y1-Y0))*H-h*.90); ys=max(0,y0); ye=min(H,y0+h); 
            for sh in(-B,0,B):
                xs=max(0,x0+sh); xe=min(B,x0+sh+w)
                if xe<=xs: continue
                a=A[ys-y0:ye-y0,xs-x0-sh:xe-x0-sh]; k=K[ys-y0:ye-y0,xs-x0-sh:xe-x0-sh]; q=C[ys:ye,xs:xe]; al=Al[ys:ye,xs:xe]; na=a+al*(1-a); C[ys:ye,xs:xe]=np.where(na[...,None]>1e-4,(k*a[...,None]+q*(al*(1-a))[...,None])/np.maximum(na,1e-4)[...,None],k); Al[ys:ye,xs:xe]=na
    im=np.dstack([np.clip(C,0,255),np.clip(Al,0,1)*255]).astype(np.uint8)
    for i in(0,1): Image.fromarray(im[:,i*B//2:(i+1)*B//2]).save(f'{ZIEL}/wolken{i}.webp',quality=92,method=2,exact=True)
    v=im[::4,::4].astype(float); a=v[...,3:]/255; t=np.linspace(0,1,v.shape[0])[:,None,None]; bg=np.array((84,96,168.))*(1-t)+np.array((255,176,120.))*t; Image.fromarray((v[...,:3]*a+bg*(1-a)).astype(np.uint8)).save(f'{ZIEL}/probe_himmel.jpg',quality=88)
