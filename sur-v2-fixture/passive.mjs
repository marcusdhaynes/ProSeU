// Synthetic fixture only. Never imported by ProSeU or connected to a real account.
import {createHash, generateKeyPairSync, sign, verify} from 'node:crypto';
export const APP='proseu', KEY='proseu-fixture-v2', ORIGIN='https://proseu.invalid';
export const FEED=ORIGIN+'/sur-v2/stable.json', OBJECT=ORIGIN+'/sur-v2/objects/';
export const INTERVAL=6*60*60*1000, CAP=4096;
const sha=b=>createHash('sha256').update(b).digest('hex');
const fields=(x,keys)=>x&&typeof x==='object'&&!Array.isArray(x)&&Object.keys(x).sort().join(',')===keys.split(',').sort().join(',');
const parse=(b,max)=>{if(!Buffer.isBuffer(b)||b.length>max)throw Error('bound');const t=b.toString('utf8'),v=JSON.parse(t);if(JSON.stringify(v)!==t)throw Error('canonical');return v;};
function display(b){const v=parse(b,CAP);if(!fields(v,'spacing,motion')||!['normal','compact'].includes(v.spacing)||!['reduced','normal'].includes(v.motion))throw Error('passive only');return Object.freeze(v);}
export const keypair=()=>generateKeyPairSync('ec',{namedCurve:'prime256v1'});
export function fixture(privateKey,seq,payload,changes={}){
 const object=Buffer.from(JSON.stringify(payload));
 const body={app:APP,key:KEY,channel:'fixture',seq,sha256:sha(object),bytes:object.length,...changes};
 const manifest=Buffer.from(JSON.stringify({body,signature:sign('sha256',Buffer.from(JSON.stringify(body)),privateKey).toString('base64')}));
 return {manifest,object,hash:body.sha256};
}
export class Runtime {
 constructor(pin,state){if(pin.asymmetricKeyType!=='ec'||pin.asymmetricKeyDetails.namedCurve!=='prime256v1')throw Error('pin');this.pin=pin;this.s=state;this.epoch=0;this.open=false;this.busy=false;}
 resume(){this.open=true;}
 pause(){this.open=false;this.epoch++;this.abort?.abort();}
 boot(){
   const s=this.s; if(s.provisional){s.quarantine.push(s.provisional.seq);s.provisional=null;s.etag=null;}
   if(s.pending){s.provisional=s.pending;s.pending=null;}
   if(s.provisional){try{return display(Buffer.from(s.provisional.raw,'base64'));}catch{this.failBoot();}}
   return display(Buffer.from(s.active.raw,'base64'));
 }
 failBoot(){if(this.s.provisional){this.s.quarantine.push(this.s.provisional.seq);this.s.provisional=null;this.s.etag=null;}}
 healthy(){if(this.s.provisional){this.s.active=this.s.provisional;this.s.provisional=null;}}
 async check(now,transport){
   const s=this.s;if(!this.open||this.busy||s.pending||s.provisional||now<s.next)return 'idle';
   this.busy=true;this.abort=new AbortController();const gen=this.epoch;
   const current=()=>{if(!this.open||gen!==this.epoch)throw Error('suspended');};
   const get=async(url,etag)=>{
     current();const r=await transport(url,{etag,redirect:'error',signal:this.abort.signal,credentials:'omit'});current();if(r.url!==url)throw Error('origin');return r;
   };
   // Persist before dispatch, including failures; no polling/background timer.
   s.next=now+INTERVAL;
   try{
     const res=await get(FEED,s.etag);if(res.status===304)return s.etag?'304':'rejected';if(res.status!==200)throw Error('status');
     const m=parse(res.bytes,8192);if(!fields(m,'body,signature')||!fields(m.body,'app,key,channel,seq,sha256,bytes'))throw Error('schema');
     const b=m.body;if(typeof m.signature!=='string'||!verify('sha256',Buffer.from(JSON.stringify(b)),this.pin,Buffer.from(m.signature,'base64')))throw Error('signature');
     if(b.app!==APP||b.key!==KEY||b.channel!=='fixture'||!Number.isSafeInteger(b.seq)||b.seq<=s.active.seq||s.quarantine.includes(b.seq)||!/^[a-f0-9]{64}$/.test(b.sha256)||!Number.isInteger(b.bytes)||b.bytes<1||b.bytes>CAP)throw Error('gate');
     const obj=await get(OBJECT+b.sha256,null);if(obj.status!==200||!Buffer.isBuffer(obj.bytes)||obj.bytes.length!==b.bytes||sha(obj.bytes)!==b.sha256)throw Error('hash');
     display(obj.bytes);current();s.pending={seq:b.seq,raw:obj.bytes.toString('base64')};
     if(typeof res.etag==='string'&&/^"[a-zA-Z0-9_-]{1,80}"$/.test(res.etag))s.etag=res.etag;else s.etag=null;
     return 'staged';
   }catch{return 'rejected';}finally{this.busy=false;this.abort=null;}
 }
}
export const state=()=>({active:{seq:0,raw:Buffer.from(JSON.stringify({spacing:'normal',motion:'normal'})).toString('base64')},pending:null,provisional:null,quarantine:[],etag:null,next:0});
