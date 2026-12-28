// Nguồn tín hiệu duy nhất của bản demo ngoại tuyến. Không sử dụng dữ liệu ECG lâm sàng thật.
export const SAMPLE_RATE=250;
export const ECG_CAPACITY=1500;

const standing=[
  [.50,.19],[.486,.177],[.514,.177],[.470,.186],[.530,.186],
  [.438,.305],[.562,.305],[.410,.441],[.590,.441],[.398,.558],[.602,.558],
  [.465,.535],[.535,.535],[.455,.710],[.545,.710],[.450,.875],[.550,.875]
];
const fallen=[
  [.285,.755],[.278,.744],[.292,.746],[.267,.750],[.305,.751],
  [.380,.724],[.382,.802],[.448,.706],[.449,.837],[.507,.696],[.505,.861],
  [.540,.754],[.540,.818],[.645,.762],[.650,.832],[.748,.780],[.755,.851]
];
function poseFrame(progress=0,sway=0){
  return standing.map(([x,y],i)=>{const [fx,fy]=fallen[i];return [x+(fx-x)*progress+sway*(1-progress),y+(fy-y)*progress,.90+(i%4)*.025];});
}
export const REPLAY_FRAMES=Array.from({length:20},(_,i)=>poseFrame(Math.min(1,Math.max(0,(i-5)/11))));
const QUIET_FRAMES=Array.from({length:20},(_,i)=>poseFrame(0,Math.sin(i*.3)*.006));
const initialHistory=[{id:'INC-DEMO-01',at:Date.now(),type:'Té ngã',title:'Chuỗi khung xương minh họa',status:'Đã xác nhận',frames:REPLAY_FRAMES}];
const INJECTIONS=new Set(['normal','afib','pvc','vtvf','asystole']);
const SCENARIOS=new Set(['normal','fall','distress','multimodal','lead-off','noisy','vision-loss','exercise']);

function ecgSample(time,rate,mode,sqi,elapsed){
  if(sqi==='LEAD_OFF')return .007*Math.sin(time*11);
  if(sqi==='NOISY')return .06*Math.sin(time*83)+.035*Math.sin(time*121);
  if(mode==='asystole'&&elapsed>=3)return .005*Math.sin(time*9);
  if(mode==='vtvf')return .23*Math.sin(time*31)+.18*Math.sin(time*53)+.09*Math.sin(time*89);
  const wobble=mode==='afib'?.065*Math.sin(time*3.4):mode==='pvc'?.025*Math.sin(time*2.1):0;
  const phase=(time*(rate||76)/60+wobble)%1;
  const g=(center,width,height)=>height*Math.exp(-Math.pow((phase-center)/width,2));
  const pvcBeat=mode==='pvc'&&Math.floor(time*(rate||76)/60)%5===4;
  return .012*Math.sin(time*2*Math.PI*.23)
    +(mode==='afib'?.02*Math.sin(time*21):0)
    +g(.18,.036,mode==='afib'?0:.12)-g(.375,pvcBeat?.025:.012,.14)
    +g(.403,pvcBeat?.027:.008,pvcBeat?.78:1.04)-g(.431,pvcBeat?.028:.014,.27)
    +g(.67,.085,mode==='afib'?.13:.27);
}

export function createSimulator(){
  const ecg=new Float32Array(ECG_CAPACITY),listeners=new Set();
  let ecgWrite=0,sampleIndex=0,ecgTimer=null,tickTimer=null,pausedAt=null,lastRrAt=performance.now();
  let runCounter=0,lastVisionAt=performance.now();
  const triggerTimes={fall:null,kws:null,ecg:null};
  const sessionId=Math.random().toString(36).slice(2,10);
  const state={
    source:'simulated',scenario:'normal',injection:'normal',privacy:false,
    fsm:0,fsmCode:'S0_NORMAL',grace:0,graceSource:'',bpm:76,runId:0,alertAt:null,startedAt:0,
    fallProbability:.08,pose:poseFrame(),poseConfidence:.96,poseFps:27.4,
    kws:'Âm nền',kwsScores:[.01,.02,.03,.94],leadOff:false,sqi:'GOOD',ecgAlertLocked:false,
    postureCtx:'nằm',reverseGating:false,visionAlive:true,visionHeartbeatAt:Date.now(),visionAge:0,
    rrIntervals:Array.from({length:36},(_,i)=>Math.round(790+11*Math.sin(i*.5))),
    incidentHistory:[...initialHistory],currentIncidentId:'',logs:[],alertTitle:'',alertDescription:'',
    thresholds:{hrMin:45,hrMax:130,fallTh:.75,graceCamera:10,graceEcg:10,graceKws:3}
  };
  function log(message,severity='info'){
    state.logs.unshift({time:new Date().toLocaleTimeString('vi-VN',{hour12:false}),message,severity});
    state.logs.length=Math.min(state.logs.length,30);
  }
  function emit(){for(const listener of listeners)listener(state);}
  function beginRun(label){
    const active=state.scenario!=='normal'||state.injection!=='normal';
    state.runId=active?`${sessionId}-${++runCounter}`:0;
    state.startedAt=performance.now();state.alertAt=null;state.fsm=0;state.grace=0;
    state.currentIncidentId='';
    triggerTimes.fall=triggerTimes.kws=triggerTimes.ecg=null;
    lastVisionAt=performance.now();state.visionHeartbeatAt=Date.now();
    if(active){
      const incident={id:`INC-${sessionId}-${runCounter}`,at:Date.now(),type:label,title:`Sự cố mô phỏng: ${label}`,status:'Đang theo dõi',frames:state.privacy?[]:['fall','multimodal'].includes(state.scenario)?REPLAY_FRAMES:QUIET_FRAMES};
      state.incidentHistory.unshift(incident);state.incidentHistory.length=Math.min(state.incidentHistory.length,30);
      state.currentIncidentId=incident.id;log(`Bắt đầu kịch bản ${label} (giả lập).`,'warning');
    }else log('Đã chuyển về trạng thái theo dõi bình thường.');
    update();
  }
  function setScenario(scenario){
    if(!SCENARIOS.has(scenario))return;
    state.scenario=scenario;state.injection='normal';
    const labels={normal:'Bình thường',fall:'Té ngã',distress:'KWS cầu cứu',multimodal:'Té ngã và KWS',
      'lead-off':'Mất tiếp xúc điện cực',noisy:'Tín hiệu ECG nhiễu','vision-loss':'Mất heartbeat thị giác',exercise:'Đi lại, nhịp tim tăng'};
    beginRun(labels[scenario]);
  }
  function setInjection(mode){
    if(!INJECTIONS.has(mode))return;
    state.injection=mode;state.scenario='normal';
    const labels={normal:'Bình thường',afib:'AFib',pvc:'PVC',vtvf:'VT/VF',asystole:'Asystole RR > 3 giây'};
    beginRun(`ECG ${labels[mode]}`);
  }
  function setThresholds(value){state.thresholds={...state.thresholds,...value};update();}
  function setPrivacy(value){
    state.privacy=Boolean(value);
    log(state.privacy?'Đã bật PRIVACY; chỉ tạm dừng hiển thị khung xương.':'Đã tắt PRIVACY; tiếp tục hiển thị khung xương.');
    update();
  }
  function acknowledge(){
    if(state.fsm===0)return null;
    const result={runId:state.runId,incidentId:state.currentIncidentId,scenario:state.scenario,alertAt:state.alertAt,ackAt:Date.now()};
    const incident=state.incidentHistory.find(item=>item.id===state.currentIncidentId);
    if(incident)incident.status='Đã ACK';
    state.scenario='normal';state.injection='normal';state.fsm=0;state.runId=0;state.grace=0;state.alertAt=null;state.startedAt=0;
    state.currentIncidentId='';triggerTimes.fall=triggerTimes.kws=triggerTimes.ecg=null;
    log('Đã ACK cảnh báo mô phỏng.');update();return result;
  }
  function updateRr(now,elapsed){
    if(now-lastRrAt<1000)return;
    lastRrAt=now;
    const i=state.rrIntervals.length,mode=state.injection;
    const rr=mode==='afib'?Math.round(550+240*Math.abs(Math.sin(i*2.13))):
      mode==='pvc'?(i%5===0?520:i%5===1?1050:790):
      mode==='vtvf'?Math.round(365+45*Math.sin(i*1.7)):
      mode==='asystole'&&elapsed>=3?3500:Math.round(790+12*Math.sin(i*.58));
    state.rrIntervals.push(rr);if(state.rrIntervals.length>90)state.rrIntervals.shift();
  }
  function update(){
    const now=performance.now(),elapsed=Math.max(0,(now-state.startedAt)/1000),scenario=state.scenario,mode=state.injection;
    const falling=scenario==='fall'||scenario==='multimodal',distress=scenario==='distress'||scenario==='multimodal';
    state.leadOff=scenario==='lead-off';state.sqi=state.leadOff?'LEAD_OFF':scenario==='noisy'?'NOISY':'GOOD';
    state.ecgAlertLocked=state.sqi!=='GOOD';
    state.postureCtx=scenario==='exercise'?'đi':falling?(elapsed>=2?'nằm':'đứng'):distress?'ngồi':'nằm';
    state.reverseGating=scenario==='exercise';
    if(scenario!=='vision-loss'&&now-lastVisionAt>=2800){lastVisionAt=now;state.visionHeartbeatAt=Date.now();}
    state.visionAge=Math.max(0,(now-lastVisionAt)/1000);state.visionAlive=state.visionAge<=3;
    state.bpm=state.leadOff?0:mode==='asystole'&&elapsed>=3?0:mode==='vtvf'?155:
      mode==='afib'?Math.round(108+12*Math.sin(now/740)):mode==='pvc'?86:
      scenario==='exercise'?134:falling||distress?112:Math.round(76+2*Math.sin(now/1400));
    state.fallProbability=state.privacy?0:falling?Math.min(.97,.82+elapsed*.01):.07+Math.abs(Math.sin(now/2500))*.05;
    if(!state.privacy)state.pose=poseFrame(falling?Math.min(1,elapsed/4):0,Math.sin(now/1100)*.007);
    state.poseConfidence=state.privacy?0:state.visionAlive?0.96:0;
    state.poseFps=state.privacy?0:state.visionAlive?27.4+Math.sin(now/1200)*.5:0;
    state.kws=distress?'Cầu cứu':'Âm nền';state.kwsScores=distress?[.92,.03,.02,.03]:[.01,.02,.03,.94];
    updateRr(now,elapsed);
    const fallTrigger=!state.privacy&&state.visionAlive&&state.fallProbability>=state.thresholds.fallTh;
    const kwsTrigger=distress;
    const ecgTrigger=!state.ecgAlertLocked&&!state.reverseGating&&(
      mode!=='normal'&&(mode!=='asystole'||elapsed>=3)||state.bpm>0&&(state.bpm<state.thresholds.hrMin||state.bpm>state.thresholds.hrMax));
    for(const [name,active] of Object.entries({fall:fallTrigger,kws:kwsTrigger,ecg:ecgTrigger})){
      if(active&&triggerTimes[name]===null)triggerTimes[name]=now;
      if(!active)triggerTimes[name]=null;
    }
    const active=Object.entries(triggerTimes).filter(([,at])=>at!==null).sort((a,b)=>a[1]-b[1]);
    const lateFusion=active.length>=2&&active.at(-1)[1]-active[0][1]<=5000;
    const previous=state.fsm;
    if(previous===4){state.fsm=4;state.grace=0;}
    else if(lateFusion){state.fsm=4;state.grace=0;state.graceSource='Đa phương thức';}
    else if(!active.length){state.fsm=state.ecgAlertLocked||!state.visionAlive?1:0;state.grace=0;state.graceSource='';}
    else {
      const [source,started]=active[0],duration=(now-started)/1000;
      const criticalHr=source==='ecg'&&(state.bpm<state.thresholds.hrMin||state.bpm>state.thresholds.hrMax);
      const warningAt=source==='kws'?.8:source==='fall'?2:criticalHr?.1:2;
      const graceAt=warningAt+(source==='kws'?.4:1);
      const graceSeconds=source==='kws'?state.thresholds.graceKws:source==='fall'?state.thresholds.graceCamera:state.thresholds.graceEcg;
      state.graceSource=source==='kws'?'KWS':source==='fall'?'Camera':'ECG';
      if(duration<warningAt)state.fsm=1;
      else if(duration<graceAt)state.fsm=2;
      else if(duration<graceAt+graceSeconds){state.fsm=3;state.grace=Math.max(0,Math.ceil(graceAt+graceSeconds-duration));}
      else{state.fsm=4;state.grace=0;}
    }
    if(state.fsm===4&&state.alertAt===null)state.alertAt=Date.now();
    state.fsmCode=['S0_NORMAL','S1_PRE_ALARM','S2_WARNING','S3_GRACE','S4_EMERGENCY'][state.fsm];
    state.alertTitle=state.fsm===0?'':state.fsm===4?'Báo động khẩn cấp':state.ecgAlertLocked?'Chất lượng ECG chưa đạt':!state.visionAlive?'Mất tín hiệu thị giác':state.fsm===3?'Đang đếm thời gian Grace':'Tín hiệu cần xác minh';
    state.alertDescription=state.fsm===0?'Các luồng theo dõi đang ổn định.':state.fsm===4?'Kiểm tra bệnh nhân tại giường và ACK cảnh báo mô phỏng.':
      state.ecgAlertLocked?'NOISY / POOR CONTACT: tạm khóa cảnh báo rối loạn nhịp.':!state.visionAlive?'Camera mất heartbeat; KWS và ECG vẫn hoạt động.':
      state.fsm===3?`${state.graceSource}: còn ${state.grace} giây trước báo động.`:'Đang xác minh tín hiệu bằng SQI và ngữ cảnh tư thế.';
    if(previous!==state.fsm&&state.fsm===4)log('FSM chuyển S4: báo động mô phỏng.','alert');
    emit();
  }
  function writeECG(){
    const elapsed=Math.max(0,(performance.now()-state.startedAt)/1000);
    for(let i=0;i<10;i++){
      ecg[ecgWrite]=ecgSample(sampleIndex/SAMPLE_RATE,state.bpm||76,state.injection,state.sqi,elapsed);
      ecgWrite=(ecgWrite+1)%ECG_CAPACITY;sampleIndex++;
    }
  }
  for(let i=0;i<ECG_CAPACITY/10;i++)writeECG();
  log('Trạm demo ngoại tuyến đã sẵn sàng.');update();
  return {
    state,ecg,get ecgWrite(){return ecgWrite;},
    subscribe(listener){listeners.add(listener);listener(state);return()=>listeners.delete(listener);},
    start({ecg:useECG=true}={}){
      if(tickTimer)return;
      if(pausedAt!==null){const delta=performance.now()-pausedAt;state.startedAt+=delta;lastVisionAt+=delta;lastRrAt+=delta;for(const key of Object.keys(triggerTimes))if(triggerTimes[key]!==null)triggerTimes[key]+=delta;pausedAt=null;}
      if(useECG)ecgTimer=setInterval(writeECG,40);
      tickTimer=setInterval(update,useECG?100:1000);
    },
    stop(){if(tickTimer)pausedAt=performance.now();clearInterval(ecgTimer);clearInterval(tickTimer);ecgTimer=tickTimer=null;},
    setScenario,setInjection,setThresholds,setPrivacy,acknowledge
  };
}
