// node rendern.js ausgabe breite höhe teiler rest [bildliste]  -> rendert die Einzelbilder (fortsetzbar)
const {chromium}=require('playwright'),fs=require('fs'),http=require('http');const[,,out,w,h,mod='1',rem='0',liste]=process.argv,D=process.cwd();
const TY={js:'text/javascript',html:'text/html',json:'application/json',webp:'image/webp'};
(async()=>{const s=http.createServer((q,a)=>{const f=D+q.url.split('?')[0];if(!fs.existsSync(f)){a.writeHead(404);return a.end()}a.setHeader('content-type',TY[f.split('.').pop()]||'application/octet-stream');a.end(fs.readFileSync(f))}).listen(0);
const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:+w,height:+h}});let z=0;p.on('console',m=>m.type()=='error'&&z++<6&&console.log(m.text().slice(0,900)));p.on('pageerror',e=>console.log(e.message,(e.stack||'').slice(0,600)));
await p.goto('http://localhost:'+s.address().port+'/page.html');await p.waitForFunction('window.ok',null,{timeout:180000});fs.mkdirSync(out,{recursive:true});const N=await p.evaluate('N');if(process.env.PLAN&&rem=='0')console.log(JSON.stringify(await p.evaluate('plan')),N);
const L=liste?liste.split(',').map(Number):[...Array(N).keys()];for(const[i,n]of L.entries()){if(i%mod!=rem)continue;const z=`${out}/${String(n).padStart(4,'0')}.jpg`;if(!process.env.NEU&&fs.existsSync(z))continue;const d=await p.evaluate(n=>male(n),n);fs.writeFileSync(z+'.teil',Buffer.from(d.split(',')[1],'base64'));fs.renameSync(z+'.teil',z)}
await b.close();s.close()})()
