import assert from 'node:assert/strict';
import {test} from 'node:test';
import {spawnSync} from 'node:child_process';
import {createServer} from 'node:http';
import {once} from 'node:events';
import {fileURLToPath} from 'node:url';
import {fleet,distance,DEVICE_IDS,loadRoute,validateConfig,routeFingerprint,DEFAULT_TERMINAL_DWELL_SECONDS} from './model.mjs';
import {readConfig,readFixture,createOsmAndSender,parseArgs,runFleet} from './simulator.mjs';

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
