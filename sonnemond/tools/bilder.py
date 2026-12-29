# Rechnet die Texturen der beiden Vorlagen (Sonnenfresser, Mondschnitter) in vierfacher Auflösung neu -> bild/*.webp
import re,sys,pathlib,numpy as np
from PIL import Image
W=pathlib.Path(__file__).resolve().parents[2];ZI=pathlib.Path(__file__).parent/'bild';ZI.mkdir(exist_ok=True)
wer=sys.argv[1];q=(W/wer/'tools/modelle.py').read_text().split('\n')
kopf=[z for z in q[:26]];ab=next(i for i,z in enumerate(q) if z.startswith('def C(h)'));bis=next(i for i,z in enumerate(q) if 'Schreiben' in z)
hilf='\n'.join(q[:ab]);h0=hilf.find('def wellen');
import base64
ns={'np':np,'base64':base64,'Image':Image,'sys':sys,'pathlib':pathlib}
def teil(name):                      # eine Hilfsfunktion samt Rumpf herausziehen
    i=next(i for i,z in enumerate(q) if z.startswith('def '+name));j=i+1
    while j<len(q) and (q[j].startswith(' ') or q[j].strip()==''):j+=1
    return '\n'.join(q[i:j])
for z in q[:ab]:
    if re.match(r'(SP|SB|RE)\b.*=',z):exec(z.split('#')[0],ns)
for f in('wellen','rausch','sm(','kegel','bogen','kugel'):
    try:exec(teil(f),ns)
    except StopIteration:pass
G0=2 if len(sys.argv)<3 else float(sys.argv[2])
t='\n'.join(q[ab:bis]);Z=4
t=re.sub(r"(?<![\w.'#])(128|192|256|384|448|512|640)(?![\w.'])",lambda m:str(int(m[1])*Z),t)
t=re.sub(r"\bG\(((?:[^()]|\([^()]*\))*),(\d*\.?\d+)\)",lambda m:f"G({m[1]},{float(m[2])*Z*.6})",t)
for a,b in((')*50,0,1)',')*170,0,1)'),(')*60,0,1)',')*200,0,1)'),('d*150','d*500')):t=t.replace(a,b)
brauch=set((sys.argv[3] if len(sys.argv)>3 else '').split(','))-{''}
exec(t,ns)
for k,(rgb,al) in ns['T'].items():
    if brauch and k not in brauch:continue
    a=np.clip(rgb,0,255).astype('uint8');im=Image.fromarray(a if al is None else np.dstack([a,np.round(np.clip(al,0,1)*255).astype('uint8')]));im.save(ZI/f'{wer[0]}_{k}.webp',quality=93,method=4);print(k,im.size)
