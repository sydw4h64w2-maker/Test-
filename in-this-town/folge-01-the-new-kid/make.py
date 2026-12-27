import json,sys,os
from pathlib import Path
S=Path(__file__).parent; P=S.parent/'stil'
sys.path.insert(0,str(P/'kit')); import anim
src=(P/'skills/roblox/template.html').read_text()
i=src.index('// ####',src.index('const onScreen'))
lines=json.loads((S/'lines.json').read_text()); GAP=.31
v=lines[0][0]
for k,(s,e) in enumerate(lines):
    v+=e-s
    if k+1<len(lines): v+=min(GAP,lines[k+1][0]-e)
dur=round(min(90.0,v+1.0)*30)/30
caps=json.loads((S/'caps.json').read_text()) if (S/'caps.json').exists() else []
(S/'tpl.html').write_text(src[:i]+(S/'scene.js').read_text())
anim.prepare(S/'tpl.html',{'lines':lines,'gap':GAP,'caps':caps},dur,S/'work',True)
print('speech end',round(v,2),'dur',dur)
