import {ECG_CAPACITY} from './simulator.js';

const UI_FONT='"DejaVu Sans","Segoe UI",system-ui,-apple-system,sans-serif';
const DATA_FONT='"Liberation Mono",ui-monospace,monospace';
const BONES=[[5,6],[5,7],[7,9],[6,8],[8,10],[5,11],[6,12],[11,13],[13,15],[12,14],[14,16],[0,1],[0,2],[1,3],[2,4],[0,5],[0,6]];
function prepare(canvas){
  const rect=canvas.getBoundingClientRect(),dpr=Math.min(window.devicePixelRatio||1,3);
  const width=Math.max(1,Math.round(rect.width*dpr)),height=Math.max(1,Math.round(rect.height*dpr));
  if(canvas.width!==width||canvas.height!==height){canvas.width=width;canvas.height=height;}
  const ctx=canvas.getContext('2d');ctx.setTransform(dpr,0,0,dpr,0,0);
  return {ctx,w:rect.width,h:rect.height};
}
function colors(){const style=getComputedStyle(document.body),v=name=>style.getPropertyValue(name).trim();return {stable:v('--stable'),trace:v('--stable-trace'),caution:v('--caution'),red:v('--emergency'),brand:v('--brand'),bg:v('--scope'),grid:v('--grid'),muted:v('--soft'),text:v('--text')};}
export function drawPose(canvas,pose,{danger=false,replay=false}={}){
  if(!canvas||!pose)return;
  const {ctx,w,h}=prepare(canvas),c=colors();ctx.clearRect(0,0,w,h);
  if(replay){ctx.fillStyle=c.bg;ctx.fillRect(0,0,w,h);ctx.strokeStyle=c.grid;ctx.lineWidth=1;for(let x=0;x<w;x+=28){ctx.beginPath();ctx.moveTo(x,0);ctx.lineTo(x,h);ctx.stroke();}for(let y=0;y<h;y+=28){ctx.beginPath();ctx.moveTo(0,y);ctx.lineTo(w,y);ctx.stroke();}}
  const p=pose.map(([x,y])=>[x*w,y*h]),ink=danger?c.red:c.trace;
  const xs=p.map(x=>x[0]),ys=p.map(x=>x[1]);
  ctx.save();ctx.strokeStyle=ink;ctx.globalAlpha=.3;ctx.setLineDash([4,5]);ctx.lineWidth=1;
  ctx.strokeRect(Math.min(...xs)-20,Math.min(...ys)-18,Math.max(...xs)-Math.min(...xs)+40,Math.max(...ys)-Math.min(...ys)+36);
  ctx.setLineDash([]);ctx.globalAlpha=1;ctx.lineCap='round';ctx.lineJoin='round';
  for(const [a,b] of BONES){const confidence=Math.min(pose[a][2],pose[b][2]);ctx.globalAlpha=.58+confidence*.4;ctx.lineWidth=Math.max(2,Math.min(w,h)*.009);ctx.beginPath();ctx.moveTo(...p[a]);ctx.lineTo(...p[b]);ctx.stroke();}
  ctx.globalAlpha=1;
  p.forEach(([x,y],i)=>{ctx.beginPath();ctx.arc(x,y,i===0?4.3:i<5?2.4:3.3,0,Math.PI*2);ctx.fillStyle=c.bg;ctx.fill();ctx.lineWidth=2;ctx.stroke();});
  ctx.lineWidth=1.2;ctx.globalAlpha=.7;for(const [a,b] of [[1,2],[1,3],[2,4]]){ctx.beginPath();ctx.moveTo(...p[a]);ctx.lineTo(...p[b]);ctx.stroke();}
  ctx.restore();
}
export function drawECG(canvas,samples,writeIndex){
  if(!canvas)return;const {ctx,w,h}=prepare(canvas),c=colors();
  ctx.fillStyle=c.bg;ctx.fillRect(0,0,w,h);
  const minor=Math.max(12,w/50);ctx.strokeStyle=c.grid;ctx.lineWidth=1;
  for(let i=0,x=0;x<w;i++,x+=minor){ctx.globalAlpha=i%5===0?1:.55;ctx.beginPath();ctx.moveTo(x,0);ctx.lineTo(x,h);ctx.stroke();}
  for(let i=0,y=0;y<h;i++,y+=minor){ctx.globalAlpha=i%5===0?1:.55;ctx.beginPath();ctx.moveTo(0,y);ctx.lineTo(w,y);ctx.stroke();}
  ctx.globalAlpha=1;ctx.strokeStyle=c.trace;ctx.lineWidth=2;ctx.lineJoin='round';
  const gap=Math.round(ECG_CAPACITY*.022);let drawing=false;
  for(let i=0;i<ECG_CAPACITY;i++){
    const ahead=(i-writeIndex+ECG_CAPACITY)%ECG_CAPACITY;
    if(ahead<gap){if(drawing){ctx.stroke();drawing=false;}continue;}
    const x=i/(ECG_CAPACITY-1)*w,y=h*.64-samples[i]*h*.42;
    if(!drawing){ctx.beginPath();ctx.moveTo(x,y);drawing=true;}else ctx.lineTo(x,y);
    if(i===ECG_CAPACITY-1){ctx.stroke();drawing=false;}
  }
  const x=writeIndex/ECG_CAPACITY*w;ctx.fillStyle=c.trace;ctx.globalAlpha=.45;ctx.fillRect(x,0,2,h);ctx.globalAlpha=1;
}
export function drawTrend(canvas,points,events,rangeHours=1,thresholds={hrMin:45,hrMax:130}){
  if(!canvas)return;const {ctx,w,h}=prepare(canvas),c=colors();
  ctx.fillStyle=c.bg;ctx.fillRect(0,0,w,h);if(w<80||h<70)return;
  const min=30,max=180,pad={l:45,r:13,t:16,b:31},pw=w-pad.l-pad.r,ph=h-pad.t-pad.b;
  const y=value=>pad.t+(max-value)/(max-min)*ph,end=Date.now(),start=end-rangeHours*3600000,x=at=>pad.l+(at-start)/(end-start)*pw;
  const bands=[[30,thresholds.hrMin-1,c.red,.10],[thresholds.hrMin,59,c.caution,.11],[60,100,c.stable,.09],[101,thresholds.hrMax,c.caution,.11],[thresholds.hrMax+1,180,c.red,.10]];
  for(const [lo,hi,color,alpha] of bands){if(lo>hi)continue;ctx.fillStyle=color;ctx.globalAlpha=alpha;ctx.fillRect(pad.l,y(hi),pw,y(lo)-y(hi));}ctx.globalAlpha=1;
  ctx.strokeStyle=c.grid;ctx.fillStyle=c.muted;ctx.lineWidth=1;ctx.font=`11px ${DATA_FONT}`;
  for(const bpm of [30,45,60,80,100,130,180]){const yy=y(bpm);ctx.beginPath();ctx.moveTo(pad.l,yy);ctx.lineTo(w-pad.r,yy);ctx.stroke();ctx.fillText(String(bpm),5,yy+4);}
  for(let i=0;i<=4;i++){const xx=pad.l+pw*i/4;ctx.beginPath();ctx.moveTo(xx,pad.t);ctx.lineTo(xx,h-pad.b);ctx.stroke();const label=new Date(start+(end-start)*i/4).toLocaleTimeString('vi-VN',{hour:'2-digit',minute:'2-digit'});ctx.fillText(label,Math.min(w-47,Math.max(0,xx-19)),h-8);}
  const visible=events.filter(item=>item.at>=start&&item.at<=end&&(item.condition==='S4'||item.condition.startsWith('LO+')));
  visible.forEach((event,i)=>{const xx=x(event.at);ctx.strokeStyle=c.brand;ctx.setLineDash([3,3]);ctx.beginPath();ctx.moveTo(xx,pad.t);ctx.lineTo(xx,h-pad.b);ctx.stroke();ctx.setLineDash([]);ctx.fillStyle=c.brand;ctx.font=`10px ${UI_FONT}`;const label=event.condition.startsWith('LO+')?'LO+/LO−':event.event.slice(0,15);ctx.fillText(label,Math.min(w-99,xx+3),pad.t+12+(i%3)*13);});
  const values=points.filter(point=>point.at>=start&&point.at<=end&&Number.isFinite(point.bpm));
  if(values.length){ctx.strokeStyle=c.trace;ctx.lineWidth=2;ctx.beginPath();values.forEach((point,i)=>{const xx=x(point.at),yy=y(Math.min(max,Math.max(min,point.bpm)));i?ctx.lineTo(xx,yy):ctx.moveTo(xx,yy);});if(values.length===1)ctx.lineTo(x(values[0].at)+1,y(values[0].bpm));ctx.stroke();}
  else{ctx.fillStyle=c.muted;ctx.font=`13px ${UI_FONT}`;ctx.fillText('Chưa có mẫu BPM trong khoảng này',pad.l+12,h/2);}
}
export function drawPoincare(canvas,rrIntervals,mode='normal'){
  if(!canvas)return;const {ctx,w,h}=prepare(canvas),c=colors();ctx.fillStyle=c.bg;ctx.fillRect(0,0,w,h);if(w<90||h<70)return;
  const max=Math.max(...rrIntervals,0)>1800?3800:1500,min=300,pad={l:45,r:20,t:13,b:37},pw=w-pad.l-pad.r,ph=h-pad.t-pad.b;
  const x=value=>pad.l+(Math.min(max,Math.max(min,value))-min)/(max-min)*pw;
  const y=value=>pad.t+(max-Math.min(max,Math.max(min,value)))/(max-min)*ph;
  ctx.strokeStyle=c.grid;ctx.fillStyle=c.muted;ctx.lineWidth=1;ctx.font=`10px ${DATA_FONT}`;
  for(let i=0;i<=3;i++){const value=Math.round(min+(max-min)*i/3),xx=x(value),yy=y(value);ctx.beginPath();ctx.moveTo(xx,pad.t);ctx.lineTo(xx,h-pad.b);ctx.moveTo(pad.l,yy);ctx.lineTo(w-pad.r,yy);ctx.stroke();ctx.fillText(String(value),Math.max(1,Math.min(w-30,xx-15)),h-19);if(i>0)ctx.fillText(String(value),2,yy+3);}
  ctx.strokeStyle=c.brand;ctx.globalAlpha=.48;ctx.setLineDash([4,4]);ctx.beginPath();ctx.moveTo(x(min),y(min));ctx.lineTo(x(max),y(max));ctx.stroke();ctx.setLineDash([]);ctx.globalAlpha=1;
  ctx.fillStyle=mode==='normal'?c.trace:mode==='vtvf'||mode==='asystole'?c.red:c.caution;
  for(let i=0;i<rrIntervals.length-1;i++){ctx.beginPath();ctx.arc(x(rrIntervals[i]),y(rrIntervals[i+1]),2.6,0,Math.PI*2);ctx.fill();}
  ctx.fillStyle=c.muted;ctx.font=`10px ${UI_FONT}`;
  ctx.fillText(mode==='normal'?'Nhịp đều':mode==='afib'||mode==='pvc'?'Nhịp phân tán':'Nhịp bất thường',pad.l+5,pad.t+12);
  ctx.textAlign='right';ctx.fillText('RR[n] (ms)',w-8,h-4);ctx.textAlign='start';
}
