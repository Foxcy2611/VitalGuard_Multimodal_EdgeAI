// Hồ sơ và sự kiện của bản demo được giữ cục bộ trên trình duyệt.
const KEY = 'vitalguard-clinic-demo-v2';
const demoPatient = {id:'VG-2026-001',name:'Nguyễn Văn An',age:72,gender:'Nam',bed:'Phòng A-03',background:'Theo dõi nguy cơ té ngã',nodes:['S3_Gateway','Luckfox_Edge_Hub']};
export const DEFAULT_SETTINGS = Object.freeze({hrMin:45,hrMax:130,fallTh:.75,graceCamera:10,graceEcg:10,graceKws:3});

function demoTrend(end=Date.now()) {
  return Array.from({length:289},(_,i)=>({at:end-(288-i)*300000,bpm:Math.round(76+4*Math.sin(i*.17)+2*Math.sin(i*.47))}));
}
function initial() {
  return {patient:demoPatient,archivedPatients:[],notes:{},events:[],incidents:[],trends:{[demoPatient.id]:demoTrend()},settings:{...DEFAULT_SETTINGS}};
}
function load() {
  const seed=initial();
  try {
    const saved=JSON.parse(localStorage.getItem(KEY));
    if(!saved||typeof saved!=='object'||!Array.isArray(saved.events))return seed;
    const value={...seed,...saved,settings:{...DEFAULT_SETTINGS,...saved.settings}};
    value.archivedPatients=Array.isArray(saved.archivedPatients)?saved.archivedPatients:[];
    value.incidents=Array.isArray(saved.incidents)?saved.incidents:[];
    value.trends=saved.trends&&typeof saved.trends==='object'?{...seed.trends,...saved.trends}:seed.trends;
    // Chỉ làm mới mẫu lịch sử cũ của bệnh nhân demo; dữ liệu bệnh nhân nhập tay được giữ nguyên.
    const sample=value.trends[demoPatient.id];
    if(Array.isArray(sample)&&sample.length&&sample.every(point=>point.at<Date.now()-3600000))value.trends[demoPatient.id]=demoTrend();
    return value;
  } catch {return seed;}
}
const data=load();
function persist(){try{localStorage.setItem(KEY,JSON.stringify(data));return true;}catch{return false;}}
let eventRevision=0;
export function getPatient(){return data.patient;}
export function getArchivedPatients(){return [...data.archivedPatients];}
export function savePatient(patient){
  const clean={id:String(patient.id).trim(),name:String(patient.name).trim(),age:Number(patient.age),gender:patient.gender,bed:String(patient.bed).trim(),background:String(patient.background||'').trim(),nodes:[...patient.nodes]};
  if(!clean.id||!clean.name||!clean.bed||!Number.isInteger(clean.age)||clean.age<0||clean.age>125)throw new Error('Nhập Mã BN, Họ tên, Tuổi hợp lệ và Phòng/Giường.');
  const previous=data.patient;data.patient=clean;
  if(!data.trends[clean.id])data.trends[clean.id]=[{at:Date.now(),bpm:76}];
  if(!persist()){data.patient=previous;throw new Error('Không thể lưu hồ sơ trên trình duyệt này. Kiểm tra quyền lưu trữ.');}
  return clean;
}
export function dischargePatient(){
  const old=data.patient;if(!old)return null;
  data.patient=null;data.archivedPatients.unshift({...old,dischargedAt:Date.now()});
  if(!persist()){data.patient=old;data.archivedPatients.shift();throw new Error('Không thể kết thúc theo dõi vì trình duyệt không lưu được dữ liệu.');}
  return old;
}
export function getNote(patientId=data.patient?.id){return patientId?data.notes[patientId]||'':'';}
export function saveNote(text,patientId=data.patient?.id){
  if(!patientId)throw new Error('Tiếp nhận bệnh nhân trước khi lưu ghi chú.');
  const previous=data.notes[patientId];data.notes[patientId]=String(text);
  if(!persist()){if(previous===undefined)delete data.notes[patientId];else data.notes[patientId]=previous;throw new Error('Không thể lưu ghi chú trên trình duyệt này. Kiểm tra quyền lưu trữ.');}
}
export function addEvent({condition,event,detail='',severity='info',status='Mở',scenario='',runId=0,incidentId='',patientId=data.patient?.id||'',at=Date.now(),alertAt=null}){
  const item={id:`EV-${at}-${Math.random().toString(36).slice(2,6)}`,patientId,at,condition,event,detail,severity,status,scenario,runId,incidentId,alertAt,ackAt:null};
  data.events.unshift(item);data.events.length=Math.min(data.events.length,300);eventRevision++;persist();return item;
}
export function ackEvent(id,at=Date.now()){const item=data.events.find(x=>x.id===id);if(!item)return null;item.status='Đã ACK';item.ackAt=at;eventRevision++;persist();return item;}
export function resolveEvent(id){const item=data.events.find(x=>x.id===id);if(item){item.status='Đã xử lý';eventRevision++;persist();}return item;}
export function resolveRun(runId,exceptId=''){let changed=false;for(const item of data.events){if(item.runId===runId&&item.id!==exceptId&&item.status==='Mở'){item.status='Đã xử lý';changed=true;}}if(changed){eventRevision++;persist();}}
export function getEvents(){return [...data.events];}
export function getEventRevision(){return eventRevision;}
export function recordIncident(incident){
  if(!incident?.id||data.incidents.some(item=>item.id===incident.id))return;
  data.incidents.unshift({...incident,frames:incident.frames.map(frame=>frame.map(point=>[...point]))});
  data.incidents.length=Math.min(data.incidents.length,30);eventRevision++;persist();
}
export function getIncidents(){return [...data.incidents];}
export function getIncident(id){return data.incidents.find(item=>item.id===id)||null;}
export function markIncident(id,status){const item=getIncident(id);if(item){item.status=status;eventRevision++;persist();}return item;}
export function getSettings(){return {...data.settings};}
export function saveSettings(input){
  const next={hrMin:Number(input.hrMin),hrMax:Number(input.hrMax),fallTh:Number(input.fallTh),graceCamera:Number(input.graceCamera),graceEcg:Number(input.graceEcg),graceKws:Number(input.graceKws)};
  if(!Number.isInteger(next.hrMin)||next.hrMin<30||next.hrMin>59||!Number.isInteger(next.hrMax)||next.hrMax<101||next.hrMax>190||!Number.isFinite(next.fallTh)||next.fallTh<.5||next.fallTh>.99||[next.graceCamera,next.graceEcg,next.graceKws].some(value=>!Number.isInteger(value)||value<1||value>30))throw new Error('Kiểm tra lại ngưỡng nhịp tim, té ngã và thời gian Grace.');
  const old=data.settings;data.settings=next;
  if(!persist()){data.settings=old;throw new Error('Không thể lưu ngưỡng trên trình duyệt này.');}
  return {...next};
}
export function getTrend(rangeHours=1,patientId=data.patient?.id){
  if(!patientId)return [];
  const since=Date.now()-rangeHours*3600000;
  return (data.trends[patientId]||[]).filter(point=>point.at>=since&&point.at<=Date.now()&&Number.isFinite(point.bpm));
}
let lastTrendPersist=0;
export function appendBpm(bpm,at=Date.now()){
  const id=data.patient?.id;if(!id||!Number.isFinite(bpm)||bpm<=0)return;
  const points=data.trends[id]||[];
  if(points.length&&at-points[points.length-1].at<1000)return;
  points.push({at,bpm});
  const hour=at-3600000,day=at-24*3600000;
  data.trends[id]=points.filter((point,index)=>point.at>=hour||(point.at>=day&&index%30===0));
  if(at-lastTrendPersist>=10000){lastTrendPersist=at;persist();}
}
export function handoverStats(fsm=0){const emergency=data.events.filter(e=>e.condition==='S4');const acked=emergency.filter(e=>e.alertAt!=null&&e.ackAt!=null);return {monitoring:data.patient?1:0,unacked:emergency.filter(e=>e.status==='Mở').length,emergency:fsm===4?1:0,avgAckMs:acked.length?acked.reduce((sum,e)=>sum+Math.max(0,e.ackAt-e.alertAt),0)/acked.length:null};}
export function exportSnapshot(){return {exportedAt:new Date().toISOString(),source:'VitalGuard demo ngoại tuyến',patient:data.patient,archivedPatients:getArchivedPatients(),notes:data.notes,events:getEvents(),incidents:getIncidents(),trends:data.trends,settings:getSettings()};}
