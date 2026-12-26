import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {pathToFileURL} from 'node:url';
import {setTimeout as delay} from 'node:timers/promises';
import {performance} from 'node:perf_hooks';
import {fleet,validateConfig,loadRoute,snapshotFromPublic,routeFingerprint,ROUTE_SOURCE,ENDPOINT,DEVICE_IDS} from './model.mjs';

export function readConfig(){return validateConfig(JSON.parse(fs.readFileSync(new URL('./config.json',import.meta.url),'utf8')));}
export function readFixture(){const route=JSON.parse(fs.readFileSync(new URL('./route-01k.json',import.meta.url),'utf8'));loadRoute(route);return route;}
export async function fetchCanonicalRoute(fetchImpl=fetch,signal){
 const response=await fetchImpl(ROUTE_SOURCE,{redirect:'error',cache:'no-store',signal:signal?AbortSignal.any([signal,AbortSignal.timeout(5000)]):AbortSignal.timeout(5000)});
 if(!response.ok)throw Error('Canonical route fetch failed: HTTP '+response.status);
 const route=snapshotFromPublic(await response.json());loadRoute(route);return route;
}
// Only the fixed synthetic IDs, loopback endpoint, actual measured simulated
// positions and current timestamps are accepted. Alternate loopback port is a
// dependency-injected test seam; CLI cannot override actual target.
export function createOsmAndSender(endpoint=ENDPOINT,request=fetch){
 const base=new URL(endpoint);
 if(base.protocol!=='http:'||base.hostname!=='127.0.0.1'||!base.port||base.pathname!=='/'||base.search||base.hash||base.username||base.password)throw Error('OsmAnd endpoint must be explicit loopback HTTP');
 return async (fix,signal)=>{
  if(!DEVICE_IDS.includes(fix.id)||!Number.isFinite(fix.latitude)||fix.latitude<10.2||fix.latitude>10.4||
     !Number.isFinite(fix.longitude)||fix.longitude<123.8||fix.longitude>124||
     !Number.isFinite(fix.speedKph)||fix.speedKph<0||fix.speedKph>30.0001||
     !Number.isFinite(fix.heading)||fix.heading<0||fix.heading>=360)throw Error('Invalid synthetic fix');
  const url=new URL(base.href);
  const timestamp=new Date().toISOString();
  for(const [name,value] of Object.entries({id:fix.id,timestamp,valid:true,accuracy:8,lat:fix.latitude.toFixed(7),
   lon:fix.longitude.toFixed(7),speed:(fix.speedKph/1.852).toFixed(2),bearing:fix.heading.toFixed(1)}))url.searchParams.set(name,String(value));
  // Rounded 359.95 degrees can produce 360; export 0 instead.
  if(Number(url.searchParams.get('bearing'))>=360)url.searchParams.set('bearing','0');
  const response=await request(url,{method:'POST',redirect:'error',signal:signal?AbortSignal.any([signal,AbortSignal.timeout(3000)]):AbortSignal.timeout(3000)});
  if(!response.ok){await response.body?.cancel();throw Error('OsmAnd HTTP '+response.status);}
  await response.body?.cancel();
  return timestamp;
 };
}
function logger(directory){
 fs.mkdirSync(directory,{recursive:true});
 const log=path.join(directory,'gps-simulator.jsonl');
 return record=>{
  const line=JSON.stringify({at:new Date().toISOString(),...record})+'\n';
  try{
   if(fs.existsSync(log)&&fs.statSync(log).size+Buffer.byteLength(line)>5*1024*1024){
     const previous=log+'.1';if(fs.existsSync(previous))fs.unlinkSync(previous);fs.renameSync(log,previous);
   }
   fs.appendFileSync(log,line,'utf8');
  }catch(error){process.stderr.write('Simulator log failure: '+error.name+'\n');throw error;}
 };
}
export function parseArgs(args){
 const out={mode:'dry-run',ticks:3,ack:false,logDir:null,seed:null};
 for(const arg of args){
  if(arg==='--dry-run')out.mode='dry-run';
  else if(arg==='--run')out.mode='run';
  else if(arg==='--acknowledge-synthetic-demo')out.ack=true;
  else if(arg.startsWith('--ticks='))out.ticks=Number(arg.slice(8));
  else if(arg.startsWith('--seed='))out.seed=arg.slice(7);
  else if(arg.startsWith('--log-dir='))out.logDir=arg.slice(10);
  else if(arg==='--help')out.mode='help';
  else throw Error('Unknown simulator argument: '+arg.split('=')[0]);
 }
 if(!Number.isInteger(out.ticks)||out.ticks<1||out.ticks>360)throw Error('Dry-run ticks must be 1–360');
 if(out.mode==='run'&&!out.ack)throw Error('Explicit --acknowledge-synthetic-demo is required; never use live telemetry for unsuspecting commuters');
 if(out.mode==='run'&&args.some(a=>a.startsWith('--ticks=')))throw Error('Ticks applies only to dry-run');
 return out;
}
export async function runFleet(vehicles,send,{signal,log=()=>{},cadenceMs=10000,now=()=>performance.now(),sleep=delay,maxTicks=Infinity}={}){
 if(cadenceMs!==10000)throw Error('True 10-second cadence is mandatory');
 const loops=vehicles.map(async v=>{
   let deadline=now()+v.phaseSeconds*1000,last=deadline,count=0;
   while(!signal?.aborted&&count<maxTicks){
    try{await sleep(Math.max(0,deadline-now()),undefined,{signal});}catch(e){if(signal?.aborted)return;throw e;}
    if(signal?.aborted)return;
    const current=now(),elapsed=clampElapsed((current-last)/1000);
    const fix=v.advance(elapsed);last=current;count++;
    try{const timestamp=await send(fix,signal);log({event:'sent',timestamp,...fix});}
    catch(error){if(!signal?.aborted)log({event:'send-failed',id:v.id,error:error.name==='TimeoutError'?'timeout':String(error.message).slice(0,100)});}
    // Fixed per-vehicle phase; late deadlines are skipped, not replayed as a burst.
    deadline+=cadenceMs;
    while(deadline<=now())deadline+=cadenceMs;
   }
 });
 await Promise.all(loops);
}
function clampElapsed(s){return Math.min(10,Math.max(0,s));}
export async function main(args=process.argv.slice(2)){
 const o=parseArgs(args);
 if(o.mode==='help'){console.log('Node.js 24+ | default: --dry-run --ticks=3 | run: --run --acknowledge-synthetic-demo [--seed=...] [--log-dir=...]');return;}
 const config=readConfig();if(o.seed!==null)config.seed=o.seed;validateConfig(config);
 if(o.mode==='dry-run'){
   const vehicles=fleet(config,readFixture());
   for(let n=0;n<o.ticks;n++)for(const v of vehicles)console.log(JSON.stringify({mode:'dry-run',tick:n,phaseSeconds:v.phaseSeconds,...v.advance(n===0?0:10)}));
   return;
 }
 const abort=new AbortController(),stop=()=>abort.abort();
 process.once('SIGINT',stop);process.once('SIGTERM',stop);
 const directory=o.logDir??path.join(os.homedir(),'.valryde-01k-simulator','logs'),log=logger(directory);
 let routeMonitor;
 try{
   const snapshot=await fetchCanonicalRoute(fetch,abort.signal),fingerprint=routeFingerprint(snapshot);
   const vehicles=fleet(config,snapshot);
   const server=await fetch('http://127.0.0.1:8082/api/server',{redirect:'error',signal:AbortSignal.timeout(3000)});
   if(!server.ok)throw Error('Local Traccar is not ready');await server.body?.cancel();
   const bridgeResponse=await fetch('http://127.0.0.1:8091/health',{redirect:'error',signal:AbortSignal.timeout(3000)});
   if(!bridgeResponse.ok)throw Error('Local Bridge health unavailable');
   const bridge=await bridgeResponse.json();
   if(bridge.state!=='RUNNING'||bridge.persistence?.leaseHeld!==true||bridge.persistence?.recoveryReady!==true)
     throw Error('Local Bridge must hold ready lease before simulator may send');
   log({event:'synthetic-demo-start',routeId:config.routeId,routeFingerprint:fingerprint,devices:DEVICE_IDS});
   let monitoring=false;
   routeMonitor=setInterval(async()=>{
     if(monitoring||abort.signal.aborted)return;monitoring=true;
     try{
       const updated=await fetchCanonicalRoute(fetch,abort.signal);
       if(routeFingerprint(updated)!==fingerprint)throw Error('Active 01K geometry changed; stop and restart after review');
     }catch(e){if(!abort.signal.aborted){log({event:'route-monitor-stop',error:e.message});stop();}}
     finally{monitoring=false;}
   },60000);
   await runFleet(vehicles,createOsmAndSender(),{signal:abort.signal,log});
 }finally{clearInterval(routeMonitor);stop();process.removeListener('SIGINT',stop);process.removeListener('SIGTERM',stop);log({event:'synthetic-demo-stop'});}
}
if(process.argv[1]&&import.meta.url===pathToFileURL(path.resolve(process.argv[1])).href){
 main().catch(error=>{console.error('Simulator stopped: '+error.message);process.exitCode=1;});
}
