import test from 'node:test';import assert from 'node:assert/strict';
import {Runtime,state,keypair,fixture,FEED,OBJECT,INTERVAL} from './passive.mjs';
const k=keypair(), other=keypair(), good={spacing:'compact',motion:'reduced'};
function setup(){const s=state(),r=new Runtime(k.publicKey,s);r.resume();return {s,r};}
function transport(f,log=[],change={}){return async(url,options)=>{log.push([url,options]);return url===FEED?{url,status:200,bytes:f.manifest,etag:'"v1"',...change.manifest}:{url,status:200,bytes:f.object,...change.object};};}
test('verified cold activation, synthetic records untouched and no request during boot',async()=>{
 const {s,r}=setup(), records=[{id:'synthetic-1',draft:'TEST ONLY'}], prior=JSON.stringify(records),log=[];
 assert.equal(await r.check(0,transport(fixture(k.privateKey,1,good),log)),'staged');assert.equal(s.active.seq,0);
 assert.equal(log.length,2);assert.equal(log[1][0].startsWith(OBJECT),true);for(const [,o] of log){assert.equal(o.redirect,'error');assert.equal(o.credentials,'omit');}
 assert.deepEqual(r.boot(),good);assert.equal(s.active.seq,0);r.healthy();assert.equal(s.active.seq,1);
 r.pause();assert.deepEqual(r.boot(),good);assert.equal(log.length,2);assert.equal(JSON.stringify(records),prior);
});
test('failed provisional cold launch rolls back and quarantines',async()=>{
 const {s,r}=setup(), f=fixture(k.privateKey,1,good);assert.equal(await r.check(0,transport(f)),'staged');
 r.boot();const restart=new Runtime(k.publicKey,s);assert.deepEqual(restart.boot(),{spacing:'normal',motion:'normal'});assert.deepEqual(s.quarantine,[1]);
 restart.resume();assert.equal(await restart.check(INTERVAL,transport(f)),'rejected');
});
test('reject wrong pin, app, key, channel, malformed sizes and replay',async()=>{
 for(const f of [fixture(other.privateKey,1,good),fixture(k.privateKey,1,good,{app:'metabolic'}),fixture(k.privateKey,1,good,{key:'shared'}),fixture(k.privateKey,1,good,{channel:'stable'}),fixture(k.privateKey,1,good,{bytes:-1}),fixture(k.privateKey,0,good),fixture(k.privateKey,1,good,{url:'https://external.invalid'})]){
 const {s,r}=setup(),l=[];assert.equal(await r.check(0,transport(f,l)),'rejected');assert.equal(s.pending,null);assert.equal(l.length,1);
 }
});
test('reject signed active code, URL, account or case content; no arbitrary data schema',async()=>{
 for(const payload of [{...good,html:'<script>test</script>'},{...good,caseId:'synthetic'},{...good,account:'synthetic'},{...good,url:'https://external.invalid'},{...good,spacing:'remoteCss'}, {spacing:'x'.repeat(5000),motion:'normal'}]){
 const {s,r}=setup();assert.equal(await r.check(0,transport(fixture(k.privateKey,1,payload))),'rejected');assert.equal(s.pending,null);}
});
test('redirect, corrupt object and malformed JSON reject without activation',async()=>{
 for(const changes of [{manifest:{url:'https://external.invalid'}},{object:{url:'https://external.invalid'}},{object:{bytes:Buffer.from('bad')}},{manifest:{bytes:Buffer.from('{"x":1,"x":2}')}}]){
 const {r,s}=setup();assert.equal(await r.check(0,transport(fixture(k.privateKey,1,good),[],changes)),'rejected');assert.equal(s.pending,null);}
});
test('persisted interval and conditional 304 transfer with actual mock byte size',async()=>{
 const {r,s}=setup(),l=[];await r.check(0,transport(fixture(k.privateKey,1,good),l));r.boot();r.healthy();
 const next=new Runtime(k.publicKey,JSON.parse(JSON.stringify(s)));next.resume();let bytes=0;
 const conditional=async(url,o)=>{assert.equal(o.etag,'"v1"');bytes=Buffer.byteLength('GET /sur-v2/stable.json HTTP/1.1\r\nHost: proseu.invalid\r\nIf-None-Match: '+o.etag+'\r\n\r\nHTTP/1.1 304 Not Modified\r\nETag: "v1"\r\n\r\n');return {url,status:304};};
 assert.equal(await next.check(INTERVAL-1,conditional),'idle');assert.equal(await next.check(INTERVAL,conditional),'304');assert.ok(bytes<1200);console.log('mock HTTP conditional bytes (not TLS/network):',bytes);assert.equal(next.s.active.seq,1);
});
test('pause aborts in-flight request and epoch prevents staging, no closed requests',async()=>{
 const {r,s}=setup(),f=fixture(k.privateKey,1,good);let resume,signal;const gate=new Promise(x=>resume=x);
 const p=r.check(0,async(url,o)=>{signal=o.signal;await gate;return {url,status:200,bytes:f.manifest};});
 r.pause();assert.equal(signal.aborted,true);resume();assert.equal(await p,'rejected');assert.equal(s.pending,null);
 assert.equal(await r.check(INTERVAL,()=>{throw Error('closed request');}),'idle');
});
test('parallel checks suppressed and explicit failed health retains active',async()=>{
 const {r,s}=setup(),f=fixture(k.privateKey,1,good);let finish;const gate=new Promise(x=>finish=x);const t=transport(f);
 const p=r.check(0,async(...a)=>{await gate;return t(...a)});assert.equal(await r.check(0,t),'idle');finish();assert.equal(await p,'staged');
 r.boot();r.failBoot();assert.equal(s.active.seq,0);assert.equal(s.pending,null);assert.deepEqual(s.quarantine,[1]);
});