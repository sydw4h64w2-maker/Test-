// node shoot.js <outdir> snap <T,T,..|shots>   |   node shoot.js <outdir> render <from> <to>
const {chromium}=require('playwright'),fs=require('fs'),path=require('path'),http=require('http');
const [,,out,mode,a,b]=process.argv,root=path.join(__dirname,'work');fs.mkdirSync(out,{recursive:true});
const mt={'.html':'text/html','.js':'text/javascript','.woff2':'font/woff2'};
const srv=http.createServer((q,r)=>{const f=path.join(root,decodeURIComponent(q.url.split('?')[0]));if(!fs.existsSync(f)){r.writeHead(404);return r.end()}r.writeHead(200,{'content-type':mt[path.extname(f)]||'application/octet-stream'});fs.createReadStream(f).pipe(r)});
srv.listen(0,async()=>{const br=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const p=await br.newPage({viewport:{width:1080,height:1920}});p.on('pageerror',e=>console.log('ERR',e.message));p.on('console',m=>m.type()==='error'&&console.log('CON',m.text().slice(0,600)));
await p.goto(`http://localhost:${srv.address().port}/index.html`);await p.waitForFunction('window.__ready',null,{timeout:45000});await p.evaluate(()=>document.fonts.ready);
const seek=t=>p.evaluate(t=>{window.dispatchEvent(new CustomEvent('hf-seek',{detail:{time:t}}))},t);
if(mode==='snap'){const inv=JSON.parse(fs.readFileSync(path.join(__dirname,'inv.json')));const toV=T=>{let i=0;while(i<inv.length-2&&T>inv[i+1][1])i++;const[x,X]=inv[i],[y,Y]=inv[i+1];return x+(T-X)/(Y-X)*(y-x)};
 for(const T of a.split(',').map(Number)){const s=Date.now();await seek(toV(T));await p.screenshot({path:`${out}/${T.toFixed(2).padStart(5,'0')}.jpg`,type:'jpeg',quality:80});console.log(T,Date.now()-s,'ms')}}
else for(let f=+a;f<+b;f++){const fn=`${out}/${String(f).padStart(5,'0')}.jpg`;if(fs.existsSync(fn)&&fs.statSync(fn).size>1000)continue;await seek((f+.001)/30);await p.screenshot({path:fn+'.tmp',type:'jpeg',quality:95});fs.renameSync(fn+'.tmp',fn);if(f%100==0)console.log(f)}
await br.close();srv.close()});
