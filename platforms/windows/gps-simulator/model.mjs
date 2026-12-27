import {createHash} from 'node:crypto';

export const ROUTE_ID='573665a5-0cd9-4f31-8fe9-e0dd5547328f';
export const DIRECTION_IDS=Object.freeze({toUrgello:'57d61199-fbef-4061-9109-dd29402f0105',toParkmall:'c480f713-bc65-480a-925f-410f66ad4fa4'});
export const DEVICE_IDS=Object.freeze(Array.from({length:5},(_,i)=>'VALRYDE-SIM-01K-'+String(i+1).padStart(3,'0')));
export const ENDPOINT='http://127.0.0.1:5055/';
export const ROUTE_SOURCE='https://valryde-api.vercel.app/api/transit-routes?q=01K';
export const DEFAULT_TERMINAL_DWELL_SECONDS=Object.freeze({min:120,max:300});
const RAD=Math.PI/180;
const clamp=(value,lo,hi)=>Math.max(lo,Math.min(hi,value));
const finite=Number.isFinite;
const assert=(condition,message)=>{if(!condition)throw Error(message);};

export function distance(a,b){
 const dy=(b[1]-a[1])*RAD,dx=(b[0]-a[0])*RAD;
 const h=Math.sin(dy/2)**2+Math.cos(a[1]*RAD)*Math.cos(b[1]*RAD)*Math.sin(dx/2)**2;
 return 6371008.8*2*Math.asin(Math.sqrt(clamp(h,0,1)));
}
function bearing(a,b){
 const x=Math.sin((b[0]-a[0])*RAD)*Math.cos(b[1]*RAD);
 const y=Math.cos(a[1]*RAD)*Math.sin(b[1]*RAD)-Math.sin(a[1]*RAD)*Math.cos(b[1]*RAD)*Math.cos((b[0]-a[0])*RAD);
 return (Math.atan2(x,y)/RAD+360)%360;
}
function lerp(a,b,f){return [a[0]+(b[0]-a[0])*f,a[1]+(b[1]-a[1])*f];}
function rand(seed){
 let n=createHash('sha256').update(seed).digest().readUInt32LE()||1;
 return ()=>{n^=n<<13;n^=n>>>17;n^=n<<5;return (n>>>0)/4294967296;};
}
export function validateConfig(c){
 assert(c?.routeId===ROUTE_ID&&c.routeCode==='01K','Only canonical 01K is supported');
 assert(c.endpoint===ENDPOINT&&c.cadenceSeconds===10,'Fixed local OsmAnd endpoint and ten-second cadence required');
 assert(c.directionIds?.toUrgello===DIRECTION_IDS.toUrgello&&c.directionIds?.toParkmall===DIRECTION_IDS.toParkmall,'Unexpected direction IDs');
 assert(finite(c.maxSpeedKph)&&c.maxSpeedKph>=15&&c.maxSpeedKph<=30,'Conservative speed cap must be 15–30 km/h');
 const dwell=c.terminalDwellSeconds===undefined?DEFAULT_TERMINAL_DWELL_SECONDS:c.terminalDwellSeconds;
 assert(dwell!==null&&Number.isInteger(dwell.min)&&Number.isInteger(dwell.max)&&dwell.min>=60&&dwell.max<=900&&dwell.min<dwell.max,
   'Terminal dwell minimum and maximum must be ascending integers within 60–900 seconds');
 assert(typeof c.seed==='string'&&c.seed.length>0&&c.seed.length<=128,'Invalid seed');
 assert(Array.isArray(c.vehicles)&&c.vehicles.length===5,'Exactly five synthetic vehicles required');
 const seen=new Set();
 for(let i=0;i<c.vehicles.length;i++){
 const v=c.vehicles[i];
 assert(v.id===DEVICE_IDS[i]&&v.plate==='SIM01K'+String(i+1).padStart(3,'0'),'Unexpected synthetic identity');
 assert(Object.hasOwn(DIRECTION_IDS,v.direction)&&finite(v.offsetRatio)&&v.offsetRatio>=0&&v.offsetRatio<1,'Invalid initial direction/offset');
 assert(Number.isInteger(v.phaseSeconds)&&v.phaseSeconds>=0&&v.phaseSeconds<10&&!seen.has(v.phaseSeconds),'Independent phases required');
 seen.add(v.phaseSeconds);
 }
 return c;
}

export class Path {
 constructor(raw){
   assert(raw?.type==='LineString'&&Array.isArray(raw.coordinates)&&raw.coordinates.length>=8&&raw.coordinates.length<=10000,'Invalid direction geometry');
   this.coordinates=[];this.cumulative=[0];
   for(const p of raw.coordinates){
     assert(Array.isArray(p)&&p.length===2&&finite(p[0])&&finite(p[1])&&p[0]>123.8&&p[0]<124&&p[1]>10.2&&p[1]<10.4,'Geometry outside supported Cebu corridor');
     const previous=this.coordinates.at(-1);
     if(!previous){this.coordinates.push(p.slice());continue;}
     const length=distance(previous,p);assert(length<=1000,'Geometry segment exceeds canonical corridor bound');
     if(length<0.05)continue;
     this.coordinates.push(p.slice());this.cumulative.push(this.cumulative.at(-1)+length);
   }
   this.length=this.cumulative.at(-1);assert(this.length>=4000&&this.length<=15000,'Implausible direction length');
 }
 sample(at){
   const meter=clamp(at,0,this.length);let lo=1,hi=this.cumulative.length-1;
   while(lo<hi){const mid=(lo+hi)>>1;if(this.cumulative[mid]<meter)lo=mid+1;else hi=mid;}
   const a=this.coordinates[lo-1],b=this.coordinates[lo],fraction=(meter-this.cumulative[lo-1])/(this.cumulative[lo]-this.cumulative[lo-1]);
   return {coordinate:lerp(a,b,clamp(fraction,0,1)),heading:bearing(a,b)};
 }
}
export function loadRoute(snapshot){
 assert(snapshot?.routeId===ROUTE_ID&&snapshot.routeCode==='01K'&&snapshot.directions?.length===2,'Canonical route and two active directions required');
 const paths={};
 for(const key of Object.keys(DIRECTION_IDS)){
  const direction=snapshot.directions.find(x=>x.id===DIRECTION_IDS[key]);
  assert(direction,'Missing required active direction '+key);
  paths[key]=new Path(direction.geometry);
 }
 const a=paths.toUrgello,b=paths.toParkmall;
 assert(distance(a.coordinates.at(-1),b.coordinates[0])<=20&&distance(b.coordinates.at(-1),a.coordinates[0])<=20,'Terminal geometry mismatch');
 return paths;
}
export function snapshotFromPublic(result){
 const route=result?.routes?.find(x=>x.id===ROUTE_ID&&x.routeCode==='01K');
 assert(route?.status==='ACTIVE'&&Array.isArray(route.directions)&&route.directions.length===2
   &&route.directions.every(d=>d?.status==='ACTIVE'&&d.routeId===route.id&&typeof d.updatedAt==='string'&&Number.isFinite(Date.parse(d.updatedAt))
     &&typeof d.directionLabel==='string'&&typeof d.originName==='string'&&typeof d.destinationName==='string'
     &&Number.isInteger(d.corridorM)&&d.corridorM>0),'Public canonical 01K route not available in both active directions');
 return {routeId:route.id,routeCode:route.routeCode,directions:route.directions.map(d=>({id:d.id,directionLabel:d.directionLabel,originName:d.originName,destinationName:d.destinationName,geometry:d.geometry,status:d.status,corridorM:d.corridorM,updatedAt:d.updatedAt}))};
}
export function routeFingerprint(snapshot){
 return createHash('sha256').update(JSON.stringify(Object.keys(DIRECTION_IDS).map(key=>[DIRECTION_IDS[key],((d)=>d&&[d.geometry,d.status,d.corridorM,d.updatedAt,d.directionLabel,d.originName,d.destinationName])(snapshot.directions.find(d=>d.id===DIRECTION_IDS[key]))]))).digest('hex');
}
export class Vehicle {
 constructor(vehicle,paths,config){
  this.id=vehicle.id;this.plate=vehicle.plate;this.direction=vehicle.direction;this.paths=paths;this.phaseSeconds=vehicle.phaseSeconds;
  this.random=rand(config.seed+':'+this.id);this.maxSpeed=config.maxSpeedKph/3.6;
  this.terminalDwellSeconds=config.terminalDwellSeconds??DEFAULT_TERMINAL_DWELL_SECONDS;
  this.progress=vehicle.offsetRatio*this.path.length;
  this.wait=0;this.state='moving';this.laps=0;this.stops={passenger:0,traffic:0,terminal:0};
  this.speed=Math.min(this.maxSpeed,this.between(11,22)/3.6);
  this.profile={accel:this.between(.65,1.1),brake:this.between(1.2,1.8)};
  // Persist a driver-specific moving pace and passenger stop density.
  // Local speed and wait variation remain independent each trip.
  this.cruiseMean=this.between(16,27);
  this.stopSpacing=this.between(.75,1.35);
  this.cruise=this.targetCruise();this.cruiseIn=this.between(15,45);
  this.passengerAt=Math.min(this.path.length,this.progress+this.between(220,550)*this.stopSpacing);
  this.trafficIn=this.between(55,185);this.trafficAt=null;this.seam=null;
  this.heading=this.path.sample(this.progress).heading;
 }
 get path(){return this.paths[this.direction];}
 between(a,b){return a+(b-a)*this.random();}
 targetCruise(){return clamp(this.cruiseMean+this.between(-3.5,4),10,this.maxSpeed*3.6)/3.6;}
 nextDirection(){return this.direction==='toUrgello'?'toParkmall':'toUrgello';}
 advance(seconds){
  assert(finite(seconds)&&seconds>=0&&seconds<=10,'Advance must be bounded to 0–10 seconds');
  for(let elapsed=0;elapsed<seconds;elapsed+=.5)this.step(Math.min(.5,seconds-elapsed));
  return this.fix();
 }
 step(dt){
  if(this.wait>0){
    this.speed=0;this.wait=Math.max(0,this.wait-dt);
    if(this.wait===0&&this.state==='terminal'){
      const next=this.nextDirection(),from=this.path.coordinates.at(-1),to=this.paths[next].coordinates[0],length=distance(from,to);
      if(length<.1){this.beginLeg(next);return;}
      this.seam={from,to,length,progress:0,next};this.state='turnaround';
    } else if(this.wait===0) this.state='moving';
    return;
  }
  if(this.seam){
    const s=this.seam;this.speed=Math.min(5/3.6,this.speed+this.profile.accel*dt);s.progress=Math.min(s.length,s.progress+this.speed*dt);
    this.heading=bearing(s.from,s.to);
    if(s.progress>=s.length){this.beginLeg(s.next);}
    return;
  }
  this.cruiseIn-=dt;this.trafficIn-=dt;
  if(this.cruiseIn<=0){this.cruise=this.targetCruise();this.cruiseIn=this.between(15,45);}
  if(this.trafficIn<=0&&this.trafficAt===null){
    const stopDistance=Math.max(8,this.speed*this.speed/(2*this.profile.brake)+5);
    this.trafficAt=Math.min(this.path.length,this.progress+stopDistance);
  }
  const stop=Math.min(this.path.length,this.passengerAt,this.trafficAt??Infinity);
  const remain=Math.max(0,stop-this.progress);
  const target=Math.min(this.maxSpeed,this.cruise,Math.sqrt(2*this.profile.brake*remain));
  const previous=this.speed;
  this.speed=clamp(target,Math.max(0,previous-this.profile.brake*dt),previous+this.profile.accel*dt);
  const move=(previous+this.speed)/2*dt;
  this.progress=Math.min(stop,this.progress+move);
  this.heading=this.path.sample(this.progress).heading;
  if(remain<=.05||move>=remain){
   this.progress=stop;this.speed=0;
   if(stop>=this.path.length-.01){this.state='terminal';this.wait=this.between(this.terminalDwellSeconds.min,this.terminalDwellSeconds.max);this.stops.terminal++;}
   else if(this.trafficAt!==null&&Math.abs(stop-this.trafficAt)<.01){this.state='traffic';this.wait=this.between(10,40);this.stops.traffic++;this.trafficAt=null;this.trafficIn=this.between(45,150);}
   else{this.state='passenger';this.wait=this.between(8,28);this.stops.passenger++;this.passengerAt=Math.min(this.path.length,this.progress+this.between(180,520)*this.stopSpacing);}
  }
 }
 beginLeg(next){
  this.direction=next;this.progress=0;this.speed=0;this.seam=null;this.state='moving';if(next==='toUrgello')this.laps++;
  this.passengerAt=Math.min(this.path.length,this.between(180,520)*this.stopSpacing);this.trafficAt=null;this.trafficIn=this.between(50,180);
  this.heading=this.path.sample(0).heading;
 }
 fix(){
  const coordinate=this.seam?lerp(this.seam.from,this.seam.to,this.seam.progress/this.seam.length):this.path.sample(this.progress).coordinate;
  return {id:this.id,plate:this.plate,directionId:DIRECTION_IDS[this.direction],direction:this.direction,
    latitude:coordinate[1],longitude:coordinate[0],heading:this.heading,speedKph:this.speed*3.6,
    progressM:this.progress,state:this.state,laps:this.laps,stops:{...this.stops}};
 }
}
export function fleet(config,snapshot){
 validateConfig(config);const paths=loadRoute(snapshot);
 return config.vehicles.map(v=>new Vehicle(v,paths,config));
}
