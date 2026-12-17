import {execFile,spawn} from 'node:child_process';
import {mkdtemp, readFile, rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {existsSync} from 'node:fs';
import {promisify} from 'node:util';
const env=process.env, hook=process.argv.includes('--hook');
const raw=process.argv.filter((x,i)=>i>1&&x!=='--hook');
const delay=ms=>new Promise(r=>setTimeout(r,ms));
const selectors='button,[role="button"],input[type="button"],input[type="submit"],input[type="reset"],input[type="image"],a.btn,a.button,a[data-button],[data-button-qa-control]';
const icons='svg,img,i,[data-icon],[data-button-qa-icon],[class~="icon"],[class^="icon-"]';
function inspect({selectors,icons,tol}){
  const results=[], seen=new Set(), canvas=document.createElement('canvas').getContext('2d');
  function visible(el){
    for(let e=el;e&&e.nodeType===1;e=e.parentElement||e.getRootNode()?.host){
      const s=getComputedStyle(e);
      if(e.hidden||s.display==='none'||s.visibility==='hidden'||s.visibility==='collapse'||Number(s.opacity)===0||s.contentVisibility==='hidden')return false;
    }
    const r=el.getBoundingClientRect();return r.width>0&&r.height>0&&r.right>0&&r.left<innerWidth;
  }
  function union(rs){
    if(!rs.length)return null;
    return {top:Math.min(...rs.map(r=>r.top)),bottom:Math.max(...rs.map(r=>r.bottom)),left:Math.min(...rs.map(r=>r.left)),right:Math.max(...rs.map(r=>r.right))};
  }
  function ink(r,text,el) {
    const s=getComputedStyle(el);
    canvas.font=[s.fontStyle,s.fontWeight,s.fontSize,s.fontFamily].join(' ');
    let m=canvas.measureText(text);
    if (!Number.isFinite(m.fontBoundingBoxAscent)||!Number.isFinite(m.fontBoundingBoxDescent))return r;
    // Range rectangles track layout (including transforms); infer a baseline from the CSS font box.
    const h=m.fontBoundingBoxAscent+m.fontBoundingBoxDescent;
    if(h<=0||!Number.isFinite(m.actualBoundingBoxAscent)||m.actualBoundingBoxAscent+m.actualBoundingBoxDescent<=0)return r;
    const ratio=r.height/h, base=r.top+m.fontBoundingBoxAscent*ratio;
    return {top:base-m.actualBoundingBoxAscent*ratio,bottom:base+m.actualBoundingBoxDescent*ratio,left:r.left,right:r.right};
  }
  function ctx(e){return e.tagName.toLowerCase()+(e.id?'#'+e.id.slice(0,100):'')+(e.getAttribute('data-button-qa-control')?'[data-button-qa-control]':'');}
  function measure(e) {
    if(seen.has(e)||!visible(e))return;
    seen.add(e);
    if(e.closest('[data-button-qa-ignore]')){results.push({kind:'ignored',control:ctx(e)});return;}
    const box=e.getBoundingClientRect(), cy=(box.top+box.bottom)/2;
    const iconEls=[...e.querySelectorAll(icons)].filter(n=>visible(n)&&!n.parentElement?.closest(icons)&&(!n.closest(selectors)||n.closest(selectors)===e));
    const iconBoxes=iconEls.map(n=>{
      const r=n.getBoundingClientRect();
      // SVG may have a padded viewBox: use visible vector geometry when available.
      if(n instanceof SVGSVGElement){
        try{
          const b=n.getBBox({fill:true,stroke:true}), m=n.getScreenCTM();
          if(m&&b.width>0&&b.height>0){
            const p=[[b.x,b.y],[b.x+b.width,b.y],[b.x,b.y+b.height],[b.x+b.width,b.y+b.height]].map(([x,y])=>new DOMPoint(x,y).matrixTransform(m));
            return {top:Math.min(...p.map(p=>p.y)),bottom:Math.max(...p.map(p=>p.y)),left:r.left,right:r.right};
          }
        }catch{}
      }
      return r;
    });
    const textRects=[],layoutRects=[];
    if(e.matches('input:not([type="image"])')){
      // Native form control internals are not exposed as a DOM Range. Compare CSS content-box alignment only.
      const s=getComputedStyle(e);
      const top=box.top+(parseFloat(s.borderTopWidth)||0)+(parseFloat(s.paddingTop)||0);
      const bottom=box.bottom-(parseFloat(s.borderBottomWidth)||0)-(parseFloat(s.paddingBottom)||0);
      if(bottom>top)layoutRects.push({top,bottom,left:box.left,right:box.right});
    } else {
      const walker=document.createTreeWalker(e,NodeFilter.SHOW_TEXT);
      for(let n=walker.nextNode();n;n=walker.nextNode()){
        const p=n.parentElement, v=n.nodeValue, t=v.trim();
        if(!t||!p||!visible(p)||p.closest(icons)||p.closest(selectors)!==e)continue;
        // Group characters into rendered lines; one box per line gives more accurate real glyph extents.
        const byLine=new Map(), range=document.createRange(); const start=v.indexOf(t);
        for(let i=start;i<start+t.length;){
          const c=String.fromCodePoint(v.codePointAt(i));
          range.setStart(n,i); range.setEnd(n,i+c.length); i+=c.length;
          for(const r of range.getClientRects()){
            if(!r.height||!r.width)continue;
            const key=r.top.toFixed(2)+':'+r.bottom.toFixed(2);
            const line=byLine.get(key)||{t:'',rs:[]};line.t+=c;line.rs.push(r);byLine.set(key,line);
          }
        }
        for(const {t,rs} of byLine.values())if(t.trim()){const r=union(rs);layoutRects.push(r);textRects.push(ink(r,t,p));}
      }
    }
    const text=union(textRects),layout=union(layoutRects),icon=union(iconBoxes), issues=[];
    const offset=b=>b?(b.top+b.bottom)/2-cy:null;
    const report=(name,b,limit)=>{const x=offset(b);if(x!==null&&Math.abs(x)>limit)issues.push({name,offsetPx:+x.toFixed(2),limitPx:limit});};
    report('text layout vs button center',layout,tol);
    report('text ink vs button center',text,tol+1);
    report('icon group vs button center',icon,tol);
    if(text&&icon&&Math.abs(offset(text)-offset(icon))>tol+1)issues.push({name:'text ink vs icon group',offsetPx:+(offset(text)-offset(icon)).toFixed(2),limitPx:tol+1});
    if(e.matches('input[type=image]'))issues.push({name:'manual: native image input content geometry unavailable',manual:true});
    if(!layout&&!icon&&!e.matches('input[type=image]'))issues.push({name:'manual: no measurable DOM label or icon (maybe CSS pseudo-element)',manual:true});
    results.push({kind:'checked',control:ctx(e),issues});
  }
  function visit(root){for(const el of root.querySelectorAll(selectors))measure(el);for(const el of root.querySelectorAll('*'))if(el.shadowRoot)visit(el.shadowRoot);}
  visit(document);
  return {results,iframeCount:document.querySelectorAll('iframe').length};
}
class CDP{
  constructor(socket){this.s=socket;this.id=0;this.waiting=new Map();socket.addEventListener('message',({data})=>{const x=JSON.parse(data);if(x.id&&this.waiting.has(x.id)){const [ok,err]=this.waiting.get(x.id);this.waiting.delete(x.id);x.error?err(new Error(x.error.message)):ok(x.result);}});}
  send(method,params={}){return new Promise((ok,err)=>{const id=++this.id;const t=setTimeout(()=>{this.waiting.delete(id);err(new Error('Browser command timeout: '+method));},12000);this.waiting.set(id,[x=>{clearTimeout(t);ok(x);},x=>{clearTimeout(t);err(x);}]);this.s.send(JSON.stringify({id,method,params}));});}
}
const windowsProfileSweep=String.raw`
$ErrorActionPreference='Stop'
$profile=[Regex]::Escape($env:BUTTON_QA_PROFILE_INTERNAL)
$arg='(?i)(?:^|\s)(?:"--user-data-dir='+$profile+'"|--user-data-dir=(?:"'+$profile+'"|'+$profile+'))(?=\s|$)'
$filter="Name='chrome.exe' OR Name='chromium.exe' OR Name='msedge.exe'"
for($attempt=0;$attempt -lt 4;$attempt++){
  $owned=@(Get-CimInstance Win32_Process -Filter $filter | Where-Object {$_.CommandLine -match $arg})
  if(!$owned.Count){exit 0}
  $ownedIds=@($owned|ForEach-Object {$_.ProcessId})
  foreach($browser in ($owned|Where-Object {$_.ParentProcessId -notin $ownedIds})){
    & (Join-Path $env:SystemRoot 'System32\taskkill.exe') /PID $browser.ProcessId /T /F 2>$null | Out-Null
  }
  Start-Sleep -Milliseconds 250
}
if(@(Get-CimInstance Win32_Process -Filter $filter | Where-Object {$_.CommandLine -match $arg}).Count){exit 1}
`;
async function shutdown(proc, exited, profile, port, endpoint){
  const alive=()=>proc?.pid&&proc.exitCode===null&&proc.signalCode===null;
  const wait=async (promise,ms)=>{
    let timer;
    try{await Promise.race([promise,new Promise(resolve=>{timer=setTimeout(resolve,ms);})]);}
    finally{clearTimeout(timer);}
  };
  try{
    if(/^\d+$/.test(port||'')&&/^\/devtools\/browser\/[\w-]+$/.test(endpoint||'')){
      let control;
      try{
        control=new WebSocket('ws://127.0.0.1:'+port+endpoint);
        const closed=new Promise(resolve=>{
          control.addEventListener('close',resolve,{once:true});
          control.addEventListener('error',resolve,{once:true});
        });
        control.addEventListener('open',()=>{
          try{control.send(JSON.stringify({id:1,method:'Browser.close'}));}catch{}
        },{once:true});
        await wait(closed,3500);
      }catch{}finally{control?.close();}
      if(alive())await wait(exited,1500);
    }
    if(process.platform==='win32'){
      // Match only the unique profile argument on browser processes, including detached Chrome children.
      await promisify(execFile)(join(env.SystemRoot||'C:\\Windows','System32','WindowsPowerShell','v1.0','powershell.exe'),
        ['-NoProfile','-NonInteractive','-Command',windowsProfileSweep],{
          timeout:12000,windowsHide:true,env:{...env,BUTTON_QA_PROFILE_INTERNAL:profile}});
    }
    if(alive()){
      if(process.platform==='win32'){
        try{await promisify(execFile)(join(env.SystemRoot||'C:\\Windows','System32','taskkill.exe'),['/PID',String(proc.pid),'/T','/F'],{timeout:6000,windowsHide:true});}
        catch(e){if(alive())throw e;}
      }else proc.kill('SIGKILL');
      if(alive())await wait(exited,2500);
      if(alive())throw new Error('Isolated browser did not exit');
    }
  }finally{
    await rm(profile,{recursive:true,force:true,maxRetries:8,retryDelay:120});
  }
}

async function run(){
  if(!raw.length&&!env.BUTTON_QA_URLS){
    if(hook)return;
    throw new Error('Pass one or more URLs, or set BUTTON_QA_URLS.');
  }
  const urls=(raw.length?raw:env.BUTTON_QA_URLS.split(/[;,\s]+/)).filter(Boolean).map(x=>{const u=new URL(x);if(!['http:','https:'].includes(u.protocol))throw new Error('Only http(s) pages are supported');return u});
  const widths=(env.BUTTON_QA_WIDTHS||'390,768,1440').split(',').map(Number);
  const tol=Number(env.BUTTON_QA_TOLERANCE||2);
  if(widths.some(x=>!Number.isInteger(x)||x<220||x>3500)||!Number.isFinite(tol)||tol<0||tol>20)throw new Error('Invalid viewport width or tolerance');
  const browser=[env.BUTTON_QA_BROWSER,String.raw`C:\Program Files\Google\Chrome\Application\chrome.exe`,String.raw`C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe`,'/usr/bin/chromium','/usr/bin/google-chrome','/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'].find(x=>x&&existsSync(x));
  if(!browser)throw new Error('Install Chrome/Chromium/Edge or set BUTTON_QA_BROWSER');
  const profile=await mkdtemp(join(tmpdir(),'button-qa-'));let proc, socket, port, endpoint, exited;
  try{
    proc=spawn(browser,[...(process.platform==='win32'?['--do-not-de-elevate']:[]),'--headless','--disable-gpu','--no-first-run','--no-default-browser-check','--disable-background-networking','--remote-debugging-address=127.0.0.1','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank',...(env.BUTTON_QA_NO_SANDBOX==='1'?['--no-sandbox']:[])],{stdio:'ignore'});
    exited=new Promise(resolve=>{proc.once('exit',resolve);proc.once('error',resolve);});
    for(let i=0;i<100&&!port;i++){try{[port,endpoint]=(await readFile(join(profile,'DevToolsActivePort'),'utf8')).split(/\r?\n/);}catch{await delay(80);}}
    if(!port)throw new Error('Chrome did not start with an isolated debug profile');
    const tabs=await fetch('http://127.0.0.1:'+port+'/json/list',{signal:AbortSignal.timeout(5000)}).then(r=>r.json());
    const tab=tabs.find(t=>t.type==='page');if(!tab)throw new Error('CDP tab unavailable');
    socket=new WebSocket(tab.webSocketDebuggerUrl); await new Promise((ok,err)=>{socket.addEventListener('open',ok,{once:true});socket.addEventListener('error',()=>err(new Error('CDP socket failed')),{once:true});});
    const cdp=new CDP(socket); const all=[];
    for(const u of urls)for(const w of widths){
      await cdp.send('Emulation.setDeviceMetricsOverride',{width:w,height:900,deviceScaleFactor:1,mobile:false});
      const nav=await cdp.send('Page.navigate',{url:u.href});if(nav.errorText)throw new Error('Navigation failed: '+nav.errorText);
      const expr=async expression=>(await cdp.send('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true}));
      let ready=false;
      const deadline=Date.now()+8000; for(let i=0;i<65&&Date.now()<deadline;i++){try{const v=await expr("document.readyState==='complete' && location.href!=='about:blank'");if(v.result?.value){ready=true;break;}}catch{}await delay(80);}
      if(!ready)throw new Error('Page did not finish loading: '+u.pathname);
      const response=await expr(`(async()=>{await Promise.race([document.fonts.ready,new Promise(r=>setTimeout(r,1500))]);await new Promise(r=>setTimeout(r,200));return (${inspect.toString()})(${JSON.stringify({selectors:env.BUTTON_QA_SELECTORS?selectors+','+env.BUTTON_QA_SELECTORS:selectors,icons,tol})});})()`);
      if(response.exceptionDetails||!response.result?.value)throw new Error('Browser scan failed; check BUTTON_QA_SELECTORS');
      all.push({page:u.origin+u.pathname,width:w,...response.result.value});
    }
    const fails=all.flatMap(x=>x.results.flatMap(y=>(y.issues||[]).filter(z=>!z.manual).map(z=>({page:x.page,width:x.width,control:y.control,...z}))));
    const count=all.reduce((n,x)=>n+x.results.filter(y=>y.kind==='checked').length,0);
    const report={checked:count,failures:fails,views:all};
    if(hook){
      if(fails.length)process.stdout.write(JSON.stringify({decision:'block',reason:'Button alignment QA: '+fails.length+' issue(s). First findings: '+fails.slice(0,8).map(f=>f.control+' @'+f.width+'px: '+f.name+' '+f.offsetPx+'px').join('; ')})+'\n');
      else if(!count)console.error('Button alignment QA: no eligible buttons found; not a pass.');
    }else{console.log(JSON.stringify(report,null,2));if(!count)process.exitCode=2;else if(fails.length)process.exitCode=1;}
  }finally{
    try{await shutdown(proc,exited,profile,port,endpoint);}finally{socket?.close();}
  }
}
run().catch(e=>{console.error('Button alignment QA: '+e.message);process.exitCode=hook?0:2;});
