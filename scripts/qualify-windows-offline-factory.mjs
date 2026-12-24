import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import {createHash} from 'node:crypto';
const phase=process.argv[2], evidence=process.env.PROSEU_EVIDENCE, port=process.env.PROSEU_CDP_PORT;
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
async function eventually(f,label,timeout=60000){let end=Date.now()+timeout,last;while(Date.now()<end){try{let x=await f();if(x)return x}catch(e){last=e}await sleep(500)}throw Error(label+': '+(last?.message||'not observed'))}
const target=await eventually(async()=>{const a=await fetch('http://127.0.0.1:'+port+'/json/list').then(r=>r.json());return a.find(t=>t.type==='page'&&/^https?:\/\/tauri\.localhost\//.test(t.url))},'actual local Tauri WebView2 target');
const u=new URL(target.webSocketDebuggerUrl);assert.equal(u.hostname,'127.0.0.1');assert.equal(u.port,port);
let ws=new WebSocket(u), seq=0, waiting=new Map();
await new Promise((r,j)=>{ws.onopen=r;ws.onerror=j});
ws.onmessage=e=>{let x=JSON.parse(e.data);if(!x.id)return;let v=waiting.get(x.id);if(v){waiting.delete(x.id);x.error?v.reject(Error(JSON.stringify(x.error))):v.resolve(x.result)}};
const send=(method,params={})=>new Promise((resolve,reject)=>{let id=++seq;waiting.set(id,{resolve,reject});ws.send(JSON.stringify({id,method,params}));setTimeout(()=>{if(waiting.delete(id))reject(Error(method+' timeout'))},120000).unref()});
const evalJS=async(expression)=>{let r=await send('Runtime.evaluate',{expression,awaitPromise:true,returnByValue:true});if(r.exceptionDetails)throw Error(r.exceptionDetails.text+' '+r.exceptionDetails.exception?.description);return r.result.value};
const capture=async name=>{let r=await send('Page.captureScreenshot',{format:'png'});await fs.writeFile(path.join(evidence,name+'.png'),Buffer.from(r.data,'base64'))};
try{
 await send('Network.enable');
 // Supplemental block only for actual public service traffic. Native firewall denies all outbound from process and its runtime.
 await send('Network.setBlockedURLs',{urls:['https://*.googleapis.com/*','https://*.firebaseio.com/*','https://*.supabase.co/*','https://subversion.ai.studio/*','https://*.gstatic.com/*']});
 await eventually(()=>evalJS(`document.body.innerText.includes('Build A Case File')&&document.body.innerText.includes('Catalogue of Law')&&document.body.innerText.includes('Analyze Situation')`),'actual legal workspace visible');
 const where=await evalJS('location.origin + location.pathname');
 assert.match(where,/^https?:\/\/tauri\.localhost\/(?:index\.html)?$/);
 console.log('PASS: actual local Tauri workspace, '+where);
 if(phase==='first'){
  const files=JSON.parse(await fs.readFile(path.join(evidence,'asset-manifest.json'),'utf8'));
  assert.ok(files.length>=10);
  for(let i=0;i<files.length;i+=12){
   const expected=files.slice(i,i+12);const actual=await evalJS(`(async()=>Promise.all(${JSON.stringify(expected.map(f=>f.name))}.map(async name=>{let r=await fetch('/'+name.split('/').map(encodeURIComponent).join('/'));if(!r.ok)throw Error(name+' '+r.status);let a=await r.arrayBuffer();let h=await crypto.subtle.digest('SHA-256',a);return {name,bytes:a.byteLength,sha:Array.from(new Uint8Array(h)).map(v=>v.toString(16).padStart(2,'0')).join('')};})))()`);
   assert.deepEqual(actual,expected);
  }
  console.log('PASS: exact embedded Vite assets served by actual native origin: '+files.length);
  await capture('native-home');
  const theme=await evalJS("document.documentElement.classList.contains('dark')?'dark':'light'");
  assert.equal(theme,'light');
  assert.equal(await evalJS(`(()=>{let b=[...document.querySelectorAll('button')].find(b=>b.querySelector('svg.lucide-sun,svg.lucide-moon'));if(!b||!b.getClientRects().length)return false;b.click();return true})()`),true);
  await eventually(()=>evalJS("document.documentElement.classList.contains('dark')&&localStorage.getItem('theme')==='dark'"),'actual theme click persisted');
  await capture('native-dark');
  assert.equal(await evalJS(`(()=>{let a=[...document.querySelectorAll('a')].find(a=>a.textContent.includes('Build A Case File'));if(!a||!a.getClientRects().length)return false;a.click();return true})()`),true);
  await eventually(()=>evalJS(`location.hash.includes('/prepare/new')&&[...document.querySelectorAll('label')].some(l=>l.textContent.includes('Case Title (Plaintiff v Defendant)'))`),'actual case intake UI');
  assert.equal(await evalJS(`(()=>{let l=[...document.querySelectorAll('label')].find(l=>l.textContent.includes('Case Title (Plaintiff v Defendant)'));let x=document.getElementById(l.htmlFor);if(!x||!x.getClientRects().length)return false;x.scrollIntoView({block:'center'});x.focus();return document.activeElement===x})()`),true);
  await send('Input.insertText',{text:'SYNTHETIC WINDOWS QUALIFICATION ONLY'});
  assert.equal(await evalJS(`(()=>{let l=[...document.querySelectorAll('label')].find(l=>l.textContent.includes('Case Title (Plaintiff v Defendant)'));return document.getElementById(l.htmlFor).value})()`),'SYNTHETIC WINDOWS QUALIFICATION ONLY');
  await capture('native-unsent-synthetic-case');
  console.log('PASS: actual Case Identity editable synthetic title, no submit, account or external request triggered by fixture. Case draft persistence not implemented by source.');
 }else{
  await eventually(()=>evalJS("document.documentElement.classList.contains('dark')&&localStorage.getItem('theme')==='dark'"),'theme retained after process exit and relaunch');
  await capture('native-relaunch-dark');
  console.log('PASS: actual theme survives native process relaunch');
 }
}catch(e){try{await capture('failure-'+phase)}catch{}throw e}
finally{ws.close()}
