import {createServer} from 'node:http';
import {spawn} from 'node:child_process';
import {strict as a} from 'node:assert';
import {fileURLToPath} from 'node:url';
import {once} from 'node:events';
const scanner=fileURLToPath(new URL('./button-alignment.mjs',import.meta.url));
const svg='<svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true"><circle cx="12" cy="12" r="8"/></svg>';
const s=createServer((req,res)=>{res.setHeader('content-type','text/html;charset=utf-8');if(req.url==='/valid'){res.end('<button>OK</button>');return;}res.end('<style>button,a.btn{box-sizing:border-box;height:52px;margin:5px;padding:0 14px;display:inline-flex;align-items:center;justify-content:center;gap:5px;font:16px Arial} .up{translate:0 -8px} .down{translate:0 8px}@media(max-width:500px){.responsive{translate:0 -7px}}</style><button id="good"><span>Getting started</span>'+svg+'</button><button id="good-icon" aria-label="Home">'+svg+'</button><button id="bad-text"><span class="up">Getting started</span></button><a id="bad-icon" class="btn" href="#">Settings <i class="down" data-icon>'+svg+'</i></a><button id="bad-responsive"><span class="responsive">Getting started</span></button><button data-button-qa-ignore="intentional logo" id="ignored"><span class="up">Getting started</span></button><button id="hidden" hidden style="display:none"><span class="up">Getting started</span></button>')});
s.listen(0,'127.0.0.1');await once(s,'listening');
try{
 const url='http://127.0.0.1:'+s.address().port+'/';
 const child=spawn(process.execPath,[scanner,url],{env:{...process.env,BUTTON_QA_WIDTHS:'390,1440'},stdio:['ignore','pipe','pipe']});
 let out='',err='';child.stdout.on('data',x=>out+=x);child.stderr.on('data',x=>err+=x);
 const [code]=await once(child,'close');
 a.equal(code,1,err);
 const r=JSON.parse(out);
 a.equal(r.views.length,2);
 a.equal(r.checked,10);
 const has=(id,width,issue)=>r.failures.some(x=>x.control.endsWith('#'+id)&&x.width===width&&x.name.includes(issue));
 for(const w of [390,1440]){a.ok(has('bad-text',w,'text layout'));a.ok(has('bad-icon',w,'icon group'));}
 a.ok(has('bad-responsive',390,'text layout'));a.ok(!has('bad-responsive',1440,'text layout'));
 a.ok(!r.failures.some(f=>/#(?:good|good-icon|ignored|hidden)$/.test(f.control)),JSON.stringify(r.failures));
 a.ok(r.views.every(v=>v.results.some(x=>x.control==='button#ignored'&&x.kind==='ignored')));
 console.log('PASS: aligned text/icon and icon-only accepted; shifted text and icon rejected; responsive-only regression detected; hidden and explicitly ignored controls excluded.');
 const runCase=async (path, selectors) => {
   const child=spawn(process.execPath,[scanner,url+path],{env:{...process.env,BUTTON_QA_WIDTHS:'390',BUTTON_QA_SELECTORS:selectors},stdio:['ignore','pipe','pipe']});
   let out='',err='';child.stdout.on('data',x=>out+=x);child.stderr.on('data',x=>err+=x);
   const [code]=await once(child,'close');return {code,out,err};
 };
 const valid=await runCase('valid','');
 a.equal(valid.code,0,valid.err);
 a.equal(JSON.parse(valid.out).checked,1);
 const failed=await runCase('valid','[');
 a.equal(failed.code,2,failed.err);
 a.match(failed.err,/Browser scan failed/);
 console.log('PASS: successful scan and in-browser exception returned expected status.');
}finally{s.close();}
