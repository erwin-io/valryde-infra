import assert from 'node:assert/strict';
import {test} from 'node:test';
import {spawnSync} from 'node:child_process';
import {createServer} from 'node:http';
import {once} from 'node:events';
import {fileURLToPath} from 'node:url';
import {fleet,distance,DEVICE_IDS,loadRoute,validateConfig,routeFingerprint,DEFAULT_TERMINAL_DWELL_SECONDS,ROUTE_PROFILES} from './model.mjs';
import {readConfig,readFixture,createOsmAndSender,parseArgs,runFleet,createRouteMonitor,fetchCanonicalRoute,TransientRouteError} from './simulator.mjs';

test('actual entrypoint defaults to offline dry-run and rejects unacknowledged network mode',()=>{
 const entry=fileURLToPath(new URL('./simulator.mjs',import.meta.url));
 const result=spawnSync(process.execPath,[entry,'--ticks=2'],{encoding:'utf8'});
 assert.equal(result.status,0,result.stderr);
 const lines=result.stdout.trim().split('\n').map(JSON.parse);
 assert.equal(lines.length,10);assert.deepEqual(lines.slice(0,5).map(x=>x.id),DEVICE_IDS);
 assert(lines.every(f=>f.mode==='dry-run'));
 const unsafe=spawnSync(process.execPath,[entry,'--run'],{encoding:'utf8'});
 assert.notEqual(unsafe.status,0);assert.match(unsafe.stderr,/acknowledge-synthetic-demo/);
 assert.throws(()=>parseArgs(['--run','--endpoint=http://evil.invalid']),/Unknown/);
});
test('fixed identities and exact route geometry are validated',()=>{
 const config=readConfig(),route=readFixture(),paths=loadRoute(route);
 assert(paths.toUrgello.length>7500&&paths.toParkmall.length>7500);
 assert.equal(routeFingerprint(route).length,64);
 const bad=structuredClone(config);bad.vehicles[0].id='REAL-TRACKER';assert.throws(()=>validateConfig(bad),/synthetic/);
 bad.vehicles[0].id=DEVICE_IDS[0];bad.endpoint='https://example.invalid/';assert.throws(()=>validateConfig(bad),/Fixed/);
 const wrong=structuredClone(route);wrong.directions.pop();assert.throws(()=>loadRoute(wrong),/two active directions/);
});
test('five independent trajectories complete round trips, stop, turn and remain bounded without jumps',()=>{
 const config=readConfig(),route=readFixture(),a=fleet(config,route),b=fleet(config,route);
 const distinctSpeeds=new Set(),seenDirections=new Map(a.map(v=>[v.id,new Set()])),relativeOrder=new Map();let overtakes=0;
 for(let t=0;t<10800;t+=10){
  for(let i=0;i<a.length;i++){
   const previous=a[i].fix(),next=a[i].advance(10),repeat=b[i].advance(10);
   assert.deepEqual(next,repeat,'seeded vehicle determinism');
   assert(next.speedKph>=0&&next.speedKph<=30.00001);
   assert(distance([previous.longitude,previous.latitude],[next.longitude,next.latitude])<=84,'no impossible fix jump');
   seenDirections.get(next.id).add(next.direction);
   distinctSpeeds.add(Math.round(next.speedKph));
   if(next.state==='passenger'||next.state==='traffic'||next.state==='terminal')assert.equal(next.speedKph,0);
  }
  for(let i=0;i<a.length;i++)for(let k=i+1;k<a.length;k++){
   const x=a[i].fix(),y=a[k].fix(),key=x.id+y.id;
   if(x.direction!==y.direction){relativeOrder.delete(key);continue;}
   const sign=Math.sign(x.progressM-y.progressM),prior=relativeOrder.get(key);
   if(sign&&prior&&sign!==prior)overtakes++;
   if(sign)relativeOrder.set(key,sign);
  }
 }
 assert(distinctSpeeds.size>20);
 assert(a.every(v=>v.stops.passenger>0&&v.stops.traffic>0&&v.stops.terminal>=2&&v.laps>=1));
 assert([...seenDirections.values()].every(d=>d.size===2));
 assert(overtakes>0,'Independent progress admits overtaking, not synchronized loops');
 console.log('virtual movement evidence',JSON.stringify({seconds:10800,overtakes,vehicles:a.map(v=>({id:v.id,laps:v.laps,stops:v.stops}))}));
});
test('terminal dwell configuration defaults safely and rejects invalid bounds',()=>{
 const config=readConfig();assert.deepEqual(config.terminalDwellSeconds,DEFAULT_TERMINAL_DWELL_SECONDS);
 const legacy=structuredClone(config);delete legacy.terminalDwellSeconds;
 assert.deepEqual(fleet(legacy,readFixture())[0].terminalDwellSeconds,DEFAULT_TERMINAL_DWELL_SECONDS);
 for(const dwell of [null,{}, {min:120,max:120},{min:300,max:120},{min:59,max:300},{min:120,max:901},{min:120.5,max:300},{min:'120',max:300}]){
  assert.throws(()=>validateConfig({...config,terminalDwellSeconds:dwell}),/Terminal dwell/);
 }
 const custom={min:180,max:240};
 assert.deepEqual(fleet({...config,terminalDwellSeconds:custom},readFixture())[0].terminalDwellSeconds,custom);
});

test('six-hour actual scheduler maintains independent ten-second fixes through both terminal dwells',async()=>{
 const vehicles=fleet(readConfig(),readFixture()),ticks=2160,queue=[],history=new Map(vehicles.map(v=>[v.id,[]]));
 let clock=0;
 const sleep=ms=>new Promise(resolve=>queue.push({at:clock+ms,resolve}));
 const run=runFleet(vehicles,async fix=>{history.get(fix.id).push({clock,fix});return new Date(clock).toISOString();},
   {now:()=>clock,sleep,maxTicks:ticks});
 let done=false;run.then(()=>done=true);
 for(let i=0;i<ticks*vehicles.length+100&&!done;i++){
  await Promise.resolve();await Promise.resolve();
  if(queue.length){queue.sort((a,b)=>a.at-b.at);const event=queue.shift();clock=Math.max(clock,event.at);event.resolve();}
 }
 assert(done||queue.length===0,'virtual scheduling did not converge');
 await run;
 const allDwells=[],patterns=new Set(),summary=[];
 for(const v of vehicles){
  const fixes=history.get(v.id);assert.equal(fixes.length,ticks);
  const terminals=new Map([['toUrgello',[]],['toParkmall',[]]]);
  let start=null;
  for(let i=0;i<fixes.length;i++){
   const {clock:c,fix:f}=fixes[i];assert.equal(c,v.phaseSeconds*1000+i*10000);
   assert(f.speedKph>=0&&f.speedKph<=30.00001);
   if(i>0){const prev=fixes[i-1].fix;assert(distance([prev.longitude,prev.latitude],[f.longitude,f.latitude])<=84);}
   if(f.state==='terminal'){
    assert.equal(f.speedKph,0);
    if(start===null)start={clock:c,fix:f};
    assert.equal(f.latitude,start.fix.latitude);assert.equal(f.longitude,start.fix.longitude);
   }else if(start!==null){
    const duration=(c-start.clock)/1000;
    // Sampling can observe the true wait with up to one cadence of boundary uncertainty.
    assert(duration>=110&&duration<=310,'terminal dwell out of configured range');
    terminals.get(start.fix.direction).push(duration);allDwells.push(duration);start=null;
   }
   if(f.state==='passenger'||f.state==='traffic')assert.equal(f.speedKph,0);
  }
  assert([...terminals.values()].every(d=>d.length>=2));
  assert(v.stops.passenger>0&&v.stops.traffic>0&&v.laps>=2);
  patterns.add(fixes.map(x=>x.fix.state).join(','));
  summary.push({id:v.id,laps:v.laps,stops:v.stops,terminalSeconds:Object.fromEntries(terminals)});
 }
 assert.equal(patterns.size,5);assert(new Set(allDwells).size>=8,'independent dwell diversity');
 console.log('six-hour scheduled dwell evidence',JSON.stringify({fixes:ticks*vehicles.length,dwellCount:allDwells.length,observedMin:Math.min(...allDwells),observedMax:Math.max(...allDwells),vehicles:summary}));
});
test('asynchronous independent schedules preserve 10-second phases without physical telemetry',async()=>{
 const vehicles=fleet(readConfig(),readFixture());
 const calls=new Map();let clock=0;
 // Deterministic simulated scheduler: advance clock separately for each loop
 // through a virtual time queue, not wall-clock sleeping.
 const queue=[];
 const sleep=(ms)=>new Promise(resolve=>queue.push({at:clock+ms,resolve}));
 const abort=new AbortController();
 const result=runFleet(vehicles,async fix=>{
 const list=calls.get(fix.id)??[];list.push(clock);calls.set(fix.id,list);return new Date(clock).toISOString();
 },{signal:abort.signal,now:()=>clock,sleep,maxTicks:3});
 let done=false;result.then(()=>done=true);
 for(let i=0;i<100&&!done;i++){
  await Promise.resolve();await Promise.resolve();
  if(queue.length){queue.sort((a,b)=>a.at-b.at);const next=queue.shift();clock=Math.max(clock,next.at);next.resolve();}
 }
 await result;
 for(let i=0;i<vehicles.length;i++)assert.deepEqual(calls.get(vehicles[i].id),[i*2000,i*2000+10000,i*2000+20000]);
});
test('mock loopback OsmAnd receives all five exact device IDs and correct knots/bearing',async()=>{
 const received=[];
 const server=createServer((req,res)=>{received.push({method:req.method,url:new URL(req.url,'http://127.0.0.1')});res.writeHead(200).end();});
 server.listen(0,'127.0.0.1');await once(server,'listening');
 try{
  const sender=createOsmAndSender('http://127.0.0.1:'+server.address().port+'/');
  const source=fleet(readConfig(),readFixture());await Promise.all(source.map(v=>sender(v.advance(10))));
  assert.equal(received.length,5);assert.deepEqual(received.map(r=>r.url.searchParams.get('id')).sort(),[...DEVICE_IDS].sort());
  for(const record of received){assert.equal(record.method,'POST');assert.equal(record.url.searchParams.get('valid'),'true');
   assert(Number(record.url.searchParams.get('speed'))<=30/1.852+.01);
   assert(Number(record.url.searchParams.get('bearing'))<360);
   assert(Number.isFinite(Date.parse(record.url.searchParams.get('timestamp'))));}
  await assert.rejects(sender({...source[0].fix(),id:'physical-device'}),/Invalid synthetic/);
  assert.equal(received.length,5);
 }finally{server.close();await once(server,'close');}
});

test('default real monotonic clock can send a fix without a custom clock',async()=>{
 const v=fleet(readConfig(),readFixture())[0];let sent=0;
 await runFleet([v],async fix=>{assert.equal(fix.id,DEVICE_IDS[0]);sent++;return new Date().toISOString();},{maxTicks:1});
 assert.equal(sent,1);
});

function publicRoute(){
 const fixture=readFixture();
 return {routes:[{id:fixture.routeId,routeCode:'01K',status:'ACTIVE',directions:fixture.directions.map(d=>({...d,routeId:fixture.routeId,status:'ACTIVE',corridorM:50,updatedAt:'2026-01-01T00:00:00Z'}))}]};
}
test('canonical fetch distinguishes transient transport failures from fatal status, redirect, JSON and plan validation',async()=>{
 const valid=publicRoute();
 const route=await fetchCanonicalRoute(async()=>Response.json(valid));
 for(const status of [429,500,503,599])
  await assert.rejects(fetchCanonicalRoute(async()=>new Response(null,{status})),TransientRouteError);
 for(const status of [400,401,403,404,410])
  await assert.rejects(fetchCanonicalRoute(async()=>new Response(null,{status})),error=>!(error instanceof TransientRouteError)&&error.message.includes(String(status)));
 for(const error of [new DOMException('timeout','TimeoutError'),new TypeError('fetch failed',{cause:{code:'ECONNRESET'}})])
  await assert.rejects(fetchCanonicalRoute(async()=>{throw error;}),TransientRouteError);
 await assert.rejects(fetchCanonicalRoute(async()=>{throw new TypeError('fetch failed',{cause:new Error('unexpected redirect')});}),error=>!(error instanceof TransientRouteError));
 await assert.rejects(fetchCanonicalRoute(async()=>new Response('not JSON')),SyntaxError);
 const inactive=publicRoute();inactive.routes[0].directions[0].status='INACTIVE';
 await assert.rejects(fetchCanonicalRoute(async()=>Response.json(inactive)),/both active directions/);
 const sameGeometryNewPlan=publicRoute();sameGeometryNewPlan.routes[0].directions[0].updatedAt='2026-01-02T00:00:00Z';
 assert.notEqual(routeFingerprint(await fetchCanonicalRoute(async()=>Response.json(sameGeometryNewPlan))),routeFingerprint(route));
});

async function monitorScenario(responseFor,{ticks=40}={}){
 const route=readFixture(),vehicles=fleet(readConfig(),route),history=new Map(vehicles.map(v=>[v.id,[]]));
 const abort=new AbortController(),queue=[],events=[],requests=[];
 let clock=0,inFlight=0,maxInFlight=0,done=false;
 const sleep=(ms,_value,{signal}={})=>new Promise((resolve,reject)=>{
  if(signal?.aborted){reject(signal.reason);return;}
  let remove;
  const item={at:clock+ms,resolve:()=>{remove?.();resolve();}};
  const cancelled=()=>{const i=queue.indexOf(item);if(i>=0)queue.splice(i,1);reject(signal.reason);};
  if(signal){signal.addEventListener('abort',cancelled,{once:true});remove=()=>signal.removeEventListener('abort',cancelled);}
  queue.push(item);
 });
 const monitor=createRouteMonitor({fingerprint:routeFingerprint(route),verifiedAt:0,signal:abort.signal,stop:()=>abort.abort(),now:()=>clock,sleep,
  log:event=>events.push({clock,...event}),fetchRoute:async signal=>{
   requests.push(clock);maxInFlight=Math.max(maxInFlight,++inFlight);
   try{
    await sleep(5000,undefined,{signal});
    const response=responseFor(requests.length,route);
    if(response instanceof Error)throw response;
    return response;
   }finally{--inFlight;}
  }});
 const all=Promise.all([monitor.run(),runFleet(vehicles,async fix=>{history.get(fix.id).push({clock,fix});return new Date(clock).toISOString();},
  {signal:abort.signal,now:()=>clock,sleep,maxTicks:ticks,routeGate:monitor.gate}).finally(()=>abort.abort())]).then(()=>{done=true;});
 for(let i=0;i<ticks*vehicles.length+100&&!done;i++){
  for(let j=0;j<12;j++)await Promise.resolve();
  if(queue.length){queue.sort((a,b)=>a.at-b.at);const event=queue.shift();clock=Math.max(clock,event.at);event.resolve();}
 }
 await all;
 assert.equal(maxInFlight,1);assert.equal(queue.length,0);assert.equal(inFlight,0);
 return {vehicles,history,events,requests};
}
test('one timeout recovers without any lost GPS phases',async()=>{
 const {vehicles,history,events,requests}=await monitorScenario((n,route)=>n===1?new TransientRouteError('timeout'):route);
 assert.deepEqual(requests.slice(0,2),[60000,75000]);
 assert(events.some(x=>x.event==='route-monitor-recovered'));assert(!events.some(x=>x.event==='route-monitor-paused'));
 for(const v of vehicles){const fixes=history.get(v.id);assert.equal(fixes.length,40);
  assert(fixes.every((x,i)=>x.clock===v.phaseSeconds*1000+i*10000));}
});
test('extended outage pauses all five at 180s and resumes unchanged on fixed phases after identical route revalidation',async()=>{
 const {vehicles,history,events,requests}=await monitorScenario((n,route)=>n<=6?new TransientRouteError('timeout'):route);
 const resumed=events.find(e=>e.event==='route-monitor-resumed');
 assert.deepEqual(requests.slice(0,7),[60000,75000,100000,135000,170000,205000,240000]);
 assert.equal(resumed.clock,245000);
 assert.equal(events.find(e=>e.event==='route-monitor-paused').clock,180000);
 for(const v of vehicles){
  const fixes=history.get(v.id),pre=fixes.filter(x=>x.clock<180000),post=fixes.filter(x=>x.clock>=245000);
  assert.equal(fixes.length,pre.length+post.length);assert(pre.length&&post.length);
  assert.equal(post[0].fix.latitude,pre.at(-1).fix.latitude);assert.equal(post[0].fix.longitude,pre.at(-1).fix.longitude);
  assert.equal(post[0].fix.speedKph,0);
  assert(post.every(x=>(x.clock-v.phaseSeconds*1000)%10000===0));
  assert(post.every((x,i)=>i===0||x.clock-post[i-1].clock===10000));
 }
});
test('successful changed geometry or fatal validation stops immediately before grace rather than retrying',async()=>{
 for(const result of [(_n,route)=>{const copy=structuredClone(route);copy.directions[0].geometry.coordinates[5][0]+=.0001;return copy;},()=>Error('Canonical route fetch failed: HTTP 403')]){
  const {history,events,requests}=await monitorScenario(result);
  assert.deepEqual(requests,[60000]);
  assert.equal(events.find(e=>e.event==='route-monitor-stop').clock,65000);
  assert(!events.some(e=>e.event==='route-monitor-retry'));
  assert([...history.values()].every(fixes=>fixes.length>0&&fixes.every(f=>f.clock<65000)));
 }
});


test('04L profile reuses the motion model with two independent trips and rejects other route profiles',()=>{
 const profile=ROUTE_PROFILES['04L'],config=readConfig(profile),route=readFixture(profile);
 const paths=loadRoute(route,profile);assert(paths.toJYSquare.length>4500&&paths.toSMCity.length>3900);
 assert.throws(()=>validateConfig(config),/canonical route/);
 assert.throws(()=>validateConfig({...config,testOnly:false},profile),/testOnly/);
 assert.throws(()=>validateConfig({...config,vehicles:[config.vehicles[0],config.vehicles[0]]},profile),/duplicate/);
 assert.throws(()=>parseArgs(['--profile=05L']),/Unsupported/);
 const vehicles=fleet(config,route,profile),directions=new Map(vehicles.map(v=>[v.id,new Set()]));
 for(let t=0;t<10800;t+=10)for(const v of vehicles){const previous=v.fix(),fix=v.advance(10);directions.get(v.id).add(fix.directionId);assert(fix.speedKph<=30.00001);assert(distance([previous.longitude,previous.latitude],[fix.longitude,fix.latitude])<=84);if(['terminal','traffic','passenger'].includes(fix.state))assert.equal(fix.speedKph,0);}
 assert(vehicles.every(v=>v.laps>=1&&v.stops.terminal>=2&&directions.get(v.id).size===2));
 const entry=fileURLToPath(new URL('./simulator.mjs',import.meta.url));const dry=spawnSync(process.execPath,[entry,'--profile=04L','--dry-run','--ticks=3'],{encoding:'utf8'});assert.equal(dry.status,0,dry.stderr);assert.equal(dry.stdout.trim().split('\n').length,6);
});

test('04L sender allows only configured demo identities and retains the fixed loopback endpoint',async()=>{
 const profile=ROUTE_PROFILES['04L'],config=readConfig(profile),fix=fleet(config,readFixture(profile),profile)[0].fix(),calls=[];
 const send=createOsmAndSender('http://127.0.0.1:5055/',async u=>{calls.push(u);return new Response('ok');},config.vehicles.map(v=>v.id));
 await assert.rejects(()=>send({...fix,id:'UNAPPROVED-TRACKER'}),/Invalid synthetic fix/);assert.equal(calls.length,0);
 await send(fix);assert.equal(calls.length,1);assert.equal(calls[0].searchParams.get('id'),fix.id);
 assert.throws(()=>createOsmAndSender('https://example.invalid/'),/loopback/);
});
