import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {pathToFileURL} from 'node:url';
import {setTimeout as delay} from 'node:timers/promises';
import {performance} from 'node:perf_hooks';
import {fleet,validateConfig,loadRoute,snapshotFromPublic,routeFingerprint,ENDPOINT,DEVICE_IDS,ROUTE_PROFILES} from './model.mjs';

export function readConfig(profile=ROUTE_PROFILES['01K'],live=false){
 const file=profile.code==='01K'?'./config.json':live?'./config-04l.local.json':'./config-04l.example.json';
 return validateConfig(JSON.parse(fs.readFileSync(new URL(file,import.meta.url),'utf8')),profile);
}
export function readFixture(profile=ROUTE_PROFILES['01K']){const route=JSON.parse(fs.readFileSync(new URL('./route-'+profile.code.toLowerCase()+'.json',import.meta.url),'utf8'));loadRoute(route,profile);return route;}
export class TransientRouteError extends Error {}
const monitorGraceMs=180000,monitorIntervalMs=60000,retryDelays=[10000,20000,30000];
function transientNetwork(error){
 const code=error?.cause?.code??error?.code;
 return error?.name==='TimeoutError'||['ETIMEDOUT','ECONNRESET','ECONNREFUSED','ENOTFOUND','EAI_AGAIN','EHOSTUNREACH','ENETUNREACH',
  'UND_ERR_CONNECT_TIMEOUT','UND_ERR_HEADERS_TIMEOUT','UND_ERR_BODY_TIMEOUT','UND_ERR_SOCKET'].includes(code)
  ||(error instanceof TypeError&&error.cause===undefined&&['fetch failed','terminated','Failed to fetch'].includes(error.message));
}
export async function fetchCanonicalRoute(fetchImpl=fetch,signal,profile=ROUTE_PROFILES['01K']){
 let response,body;
 const timeout=AbortSignal.timeout(5000);
 try{
  response=await fetchImpl(profile.source,{redirect:'error',cache:'no-store',signal:signal?AbortSignal.any([signal,timeout]):timeout});
  if(!response.ok){
   await response.body?.cancel().catch(()=>{});
   const message='Canonical route fetch failed: HTTP '+response.status;
   if(response.status===429||response.status>=500&&response.status<=599)throw new TransientRouteError(message);
   throw Error(message);
  }
  body=await response.json();
 }catch(error){
  if(signal?.aborted)throw error;
  if(error instanceof TransientRouteError)throw error;
  if(timeout.aborted||transientNetwork(error))throw new TransientRouteError('Canonical route temporarily unavailable');
  throw error;
 }
 const route=snapshotFromPublic(body,profile);loadRoute(route,profile);return route;
}
// Last verified canonical route grants a bounded lease, not indefinite authority.
// Only a complete, identical public route revalidation extends this lease.
export function createRouteMonitor({fingerprint,verifiedAt,fetchRoute,signal,stop,log=()=>{},now=()=>performance.now(),sleep=delay,profile=ROUTE_PROFILES['01K']}){
 let lastVerified=verifiedAt,paused=false,generation=0,failures=0,stopped=false;
 function gate(){
  if(stopped||signal?.aborted)return {allowed:false,generation};
  if(now()-lastVerified>=monitorGraceMs&&!paused){
   paused=true;generation++;log({event:'route-monitor-paused',reason:'Last verified route expired'});
  }
  return {allowed:!paused,generation};
 }
 async function run(){
  let wait=monitorIntervalMs;
  while(!signal?.aborted&&!stopped){
   try{await sleep(wait,undefined,{signal});}catch(error){if(signal?.aborted)return;throw error;}
   if(signal?.aborted)return;
   gate();
   try{
    const updated=await fetchRoute(signal);
    if(signal?.aborted)return;
    if(routeFingerprint(updated,profile)!==fingerprint)throw Error('Active '+profile.code+' route changed; stop and restart after review');
    // A long-running fetch may return after the prior route lease expired.
    gate();lastVerified=now();
    if(paused){paused=false;log({event:'route-monitor-resumed'});}
    else if(failures)log({event:'route-monitor-recovered'});
    failures=0;wait=monitorIntervalMs;
   }catch(error){
    if(signal?.aborted)return;
    if(!(error instanceof TransientRouteError)){
     stopped=true;log({event:'route-monitor-stop',error:String(error.message).slice(0,160)});stop();return;
    }
    gate();wait=retryDelays[Math.min(failures,retryDelays.length-1)];failures++;
    log({event:'route-monitor-retry',retrySeconds:wait/1000});
   }
  }
 }
 return {gate,run};
}
// Only the fixed synthetic IDs, loopback endpoint, actual measured simulated
// positions and current timestamps are accepted. Alternate loopback port is a
// dependency-injected test seam; CLI cannot override actual target.
export function createOsmAndSender(endpoint=ENDPOINT,request=fetch,approvedIds=DEVICE_IDS){
 const allowlist=new Set(approvedIds);
 const base=new URL(endpoint);
 if(base.protocol!=='http:'||base.hostname!=='127.0.0.1'||!base.port||base.pathname!=='/'||base.search||base.hash||base.username||base.password)throw Error('OsmAnd endpoint must be explicit loopback HTTP');
 return async (fix,signal)=>{
  if(!allowlist.has(fix.id)||!Number.isFinite(fix.latitude)||fix.latitude<10.2||fix.latitude>10.4||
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
 const out={mode:'dry-run',ticks:3,ack:false,logDir:null,seed:null,profile:'01K'};
 for(const arg of args){
  if(arg==='--dry-run')out.mode='dry-run';
  else if(arg==='--run')out.mode='run';
  else if(arg.startsWith('--profile=')){out.profile=arg.slice(10);if(!Object.hasOwn(ROUTE_PROFILES,out.profile))throw Error('Unsupported simulator profile');}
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
export async function runFleet(vehicles,send,{signal,log=()=>{},cadenceMs=10000,now=()=>performance.now(),sleep=delay,maxTicks=Infinity,routeGate=()=>({allowed:true,generation:0})}={}){
 if(cadenceMs!==10000)throw Error('True 10-second cadence is mandatory');
 const loops=vehicles.map(async v=>{
   let deadline=now()+v.phaseSeconds*1000,last=deadline,count=0,lastGeneration=0;
   while(!signal?.aborted&&count<maxTicks){
    try{await sleep(Math.max(0,deadline-now()),undefined,{signal});}catch(e){if(signal?.aborted)return;throw e;}
    if(signal?.aborted)return;
    const current=now(),elapsed=clampElapsed((current-last)/1000),gate=routeGate();
    count++;last=current;
    if(gate.allowed){
     // Resume from the last point on this vehicle's next regular phase, never catch up.
     const resumed=lastGeneration!==gate.generation;
     if(resumed)v.speed=0;
     const fix=v.advance(resumed?0:elapsed);lastGeneration=gate.generation;
     try{const timestamp=await send(fix,signal);log({event:'sent',timestamp,...fix});}
     catch(error){if(!signal?.aborted)log({event:'send-failed',id:v.id,error:error.name==='TimeoutError'?'timeout':String(error.message).slice(0,100)});}
    }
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
 const profile=ROUTE_PROFILES[o.profile],config=readConfig(profile,o.mode==='run');if(o.seed!==null)config.seed=o.seed;validateConfig(config,profile);
 if(o.mode==='dry-run'){
   const vehicles=fleet(config,readFixture(profile),profile);
   for(let n=0;n<o.ticks;n++)for(const v of vehicles)console.log(JSON.stringify({mode:'dry-run',tick:n,phaseSeconds:v.phaseSeconds,...v.advance(n===0?0:10)}));
   return;
 }
 const abort=new AbortController(),stop=()=>abort.abort();
 process.once('SIGINT',stop);process.once('SIGTERM',stop);
 const directory=o.logDir??path.join(os.homedir(),'.valryde-'+profile.code.toLowerCase()+'-simulator','logs'),log=logger(directory);
 let routeMonitor;
 try{
   const snapshot=await fetchCanonicalRoute(fetch,abort.signal,profile),verifiedAt=performance.now(),fingerprint=routeFingerprint(snapshot,profile);
   const vehicles=fleet(config,snapshot,profile);
   const server=await fetch('http://127.0.0.1:8082/api/server',{redirect:'error',signal:AbortSignal.timeout(3000)});
   if(!server.ok)throw Error('Local Traccar is not ready');await server.body?.cancel();
   const bridgeResponse=await fetch('http://127.0.0.1:8091/health',{redirect:'error',signal:AbortSignal.timeout(3000)});
   if(!bridgeResponse.ok)throw Error('Local Bridge health unavailable');
   const bridge=await bridgeResponse.json();
   if(bridge.state!=='RUNNING'||bridge.persistence?.leaseHeld!==true||bridge.persistence?.recoveryReady!==true)
     throw Error('Local Bridge must hold ready lease before simulator may send');
   log({event:'synthetic-demo-start',routeId:config.routeId,routeFingerprint:fingerprint,devices:config.vehicles.map(v=>v.id)});
   const monitor=createRouteMonitor({fingerprint,verifiedAt,fetchRoute:signal=>fetchCanonicalRoute(fetch,signal,profile),signal:abort.signal,stop,log,profile});
   routeMonitor=monitor.run();
   // A monitor infrastructure failure must stop the sender as well.
   await Promise.all([routeMonitor.catch(error=>{stop();throw error;}),runFleet(vehicles,createOsmAndSender(ENDPOINT,fetch,config.vehicles.map(v=>v.id)),{signal:abort.signal,log,routeGate:monitor.gate})]);
 }finally{stop();if(routeMonitor)await routeMonitor.catch(()=>{});process.removeListener('SIGINT',stop);process.removeListener('SIGTERM',stop);log({event:'synthetic-demo-stop'});}
}
if(process.argv[1]&&import.meta.url===pathToFileURL(path.resolve(process.argv[1])).href){
 main().catch(error=>{console.error('Simulator stopped: '+error.message);process.exitCode=1;});
}
