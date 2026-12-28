import {createSimulator} from './simulator.js';
import {drawECG,drawPose,drawTrend,drawPoincare} from './canvas.js';
import {getPatient,getArchivedPatients,savePatient,dischargePatient,getNote,saveNote,addEvent,ackEvent,resolveEvent,resolveRun,getEvents,getEventRevision,getTrend,appendBpm,handoverStats,exportSnapshot,getSettings,saveSettings,recordIncident,getIncidents,getIncident,markIncident} from './store.js';
import {AUTH_KEY,getSession,loginAdmin,enterViewer,logout as clearAuth} from './auth.js';

const $=id=>document.getElementById(id);
const sim=createSimulator();sim.setThresholds(getSettings());
const pages={
  'tong-quan':['Tổng quan lâm sàng','Giám sát tổng hợp tại trạm y tế.'],
  'thi-giac':['Thị giác AI','Tọa độ COCO-17 và xác suất té ngã Pose-LSTM mô phỏng.'],
  'am-thanh':['Âm thanh & Sinh hiệu','KWS, ECG và chất lượng tín hiệu điện cực.'],
  'lich-su':['Lịch sử & Replay','Dòng thời gian sự kiện, bàn giao ca và replay khung xương.'],
  'cau-hinh':['Cấu hình','Thiết bị tại phòng và ngưỡng cảnh báo của bản demo.'],
  'benh-nhan':['Bệnh nhân','Tiếp nhận, theo dõi và ghi chú điều dưỡng trên máy trạm.'],
  'tac-gia':['Tác giả','Thông tin dự án VitalGuard Multimodal EdgeAI.']
};
const fsmNames=['S0 · Giám sát bình thường','S1 · Tiền cảnh báo','S2 · Cảnh báo','S3 · Đếm Grace','S4 · Báo động khẩn cấp'];
const fsmShort=['Bình thường','Tiền cảnh báo','Cảnh báo','Grace','Khẩn cấp'];
const viewerFsmLabels=['Ổn định','Đang kiểm tra','Cần theo dõi','Đang xác minh','Khẩn cấp'];
const escapeHTML=value=>String(value??'').replace(/[&<>"']/g,ch=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[ch]));
const timeText=at=>new Date(at).toLocaleString('vi-VN',{hour12:false,hour:'2-digit',minute:'2-digit',second:'2-digit',day:'2-digit',month:'2-digit'});
let currentSession=getSession(),activePage='tong-quan',rangeHours=1,selectedIncidentId='';
let lastRunId=0,lastFsm=0,currentAlertEventId='',openedRunId=0,lastLogKey='',renderedHistoryRevision=-1;
let lastViewerNoticeKey='';
let runtimeActive=false,animationId=0,clockTimer=0,lastTrendDraw=0,lastPoincareDraw=0,toastTimer=null;
let socket=null,loginOpener=null,modalOpener=null,resizeObserver=null;
const observedCanvases=new WeakSet(),pendingCanvasFrames=new Set();
const replayPosition={history:0,emergency:0},replayTimer={history:null,emergency:null};

function toast(message){const node=$('toast');node.textContent=message;node.hidden=false;clearTimeout(toastTimer);toastTimer=setTimeout(()=>node.hidden=true,3500);}
function queueCanvasFrame(callback){const id=requestAnimationFrame(()=>{pendingCanvasFrames.delete(id);if(currentSession.role==='admin')callback();});pendingCanvasFrames.add(id);}
function patientInitials(name){const words=String(name||'').trim().split(/\s+/).filter(Boolean);if(!words.length)return '—';return (Array.from(words[0])[0]+(words.length>1?Array.from(words.at(-1))[0]:'')).toLocaleUpperCase('vi-VN');}
function updatePatientSummary(){const patient=getPatient();$('patientAvatar').textContent=patientInitials(patient?.name);$('overviewPatientName').textContent=patient?.name||'Chưa tiếp nhận';$('overviewPatientInfo').textContent=patient?`${patient.gender}, ${patient.age} tuổi · ${patient.bed}`:'Tiếp nhận bệnh nhân để theo dõi';$('overviewPatientId').textContent=patient?.id||'—';}

function applyRole(){
  const admin=currentSession.role==='admin';document.body.dataset.role=admin?'admin':'viewer';
  document.querySelectorAll('[data-role="admin"]').forEach(node=>node.hidden=!admin);
  $('adminLoginButton').hidden=admin;$('logoutButton').hidden=!admin;$('roleBadge').hidden=admin;
  $('wsChannelText').textContent=`WebSocket /ws/${admin?'admin':'viewer'}`;
}
function nav(page){
  if(!pages[page]||(currentSession.role==='viewer'&&page!=='tong-quan')){page='tong-quan';history.replaceState(null,'','#tong-quan');}
  if(activePage==='lich-su'&&page!=='lich-su')pauseReplay('history');activePage=page;
  const admin=currentSession.role==='admin';
  $('pageTitle').textContent=admin?pages[page][0]:'Thông tin cho người nhà';
  $('overviewPage').hidden=!admin||page!=='tong-quan';$('viewerPage').hidden=admin||page!=='tong-quan';$('detailPage').hidden=page==='tong-quan';
  document.querySelectorAll('.nav-item').forEach(link=>{const on=link.dataset.page===page;link.classList.toggle('is-active',on);on?link.setAttribute('aria-current','page'):link.removeAttribute('aria-current');});
  if(admin&&page!=='tong-quan')renderDetail(page);
  if(!admin)updateViewer(sim.state);
  window.scrollTo({top:0,behavior:'auto'});
}
function go(page){location.hash=page;if(activePage===page)nav(page);}

function openLogin(){loginOpener=document.activeElement;$('loginDialog').hidden=false;$('loginError').hidden=true;document.body.classList.add('dialog-open');$('loginUsername').focus();}
function closeLogin(){if($('loginDialog').hidden)return;$('loginDialog').hidden=true;document.body.classList.remove('dialog-open');loginOpener?.focus?.();}
function updateThemeControls(){
  const dark=document.body.dataset.theme==='dark';
  $('themeToggle').setAttribute('aria-label',dark?'Chuyển sang giao diện sáng':'Chuyển sang giao diện tối');
  document.querySelector('meta[name="theme-color"]').content=dark?'#0B1720':'#0F2C3F';
}
function toggleTheme(){
  const theme=document.body.dataset.theme==='dark'?'light':'dark';document.body.dataset.theme=theme;
  try{localStorage.setItem('vitalguard-theme',theme);}catch{}
  updateThemeControls();queueCanvasFrame(drawVisibleCanvases);
}

function noteMarkup(){const patient=getPatient();return `<article class="detail-card wide"><h3>Ghi chú điều dưỡng</h3><div class="note-box"><label class="form-label" for="nursingNote">Ghi chú cho ${escapeHTML(patient?.id||'bệnh nhân chưa tiếp nhận')}</label><textarea id="nursingNote" ${patient?'':'disabled'} placeholder="Diễn biến, chăm sóc và nội dung bàn giao ca...">${escapeHTML(getNote())}</textarea><div class="inline-actions"><button id="saveNoteButton" class="primary-button" type="button" ${patient?'':'disabled'}>Lưu ghi chú</button><span class="subtle">Lưu cục bộ trên máy trạm</span></div></div></article>`;}
function bindNote(){const button=$('saveNoteButton');if(!button)return;button.addEventListener('click',()=>{try{saveNote($('nursingNote').value);addEvent({condition:`S${sim.state.fsm}`,event:'Ghi chú điều dưỡng',detail:$('nursingNote').value,status:'Đã xử lý'});toast('Đã lưu ghi chú điều dưỡng.');refreshHistory();}catch(error){toast(error.message);}});}
function trendMarkup(){const settings=getSettings();return `<article class="detail-card wide"><div class="trend-toolbar"><h3>Xu hướng BPM</h3><div class="segmented" role="group" aria-label="Khoảng thời gian biểu đồ"><button type="button" data-range="1" class="${rangeHours===1?'is-active':''}">1 giờ</button><button type="button" data-range="6" class="${rangeHours===6?'is-active':''}">6 giờ</button><button type="button" data-range="24" class="${rangeHours===24?'is-active':''}">24 giờ</button></div></div><div class="trend-stage"><canvas id="trendCanvas" role="img" aria-label="Xu hướng BPM mô phỏng với vùng ngưỡng và mốc sự kiện"></canvas></div><div class="chart-legend"><span>Bình thường 60–100 BPM</span><span class="legend-caution">Cảnh báo ${settings.hrMin}–59 / 101–${settings.hrMax}</span><span class="legend-danger">Nguy kịch &lt;${settings.hrMin} / &gt;${settings.hrMax}</span><span class="legend-event">Mốc sự kiện</span></div><p class="subtle">Ngưỡng minh họa cho giao diện demo, không dùng để chẩn đoán.</p></article>`;}
function bindTrend(){document.querySelectorAll('[data-range]').forEach(button=>button.addEventListener('click',()=>{rangeHours=Number(button.dataset.range);document.querySelectorAll('[data-range]').forEach(item=>item.classList.toggle('is-active',item===button));renderTrend();}));queueCanvasFrame(renderTrend);}
function renderTrend(){if(currentSession.role!=='admin'||activePage!=='benh-nhan'||!$('trendCanvas'))return;drawTrend($('trendCanvas'),getTrend(rangeHours),getEvents(),rangeHours,getSettings());}

function renderDetail(page){
  $('detailTitle').textContent=pages[page][0];$('detailIntro').textContent=pages[page][1];const content=$('detailContent');
  if(page==='thi-giac'){
    content.innerHTML=`<article class="detail-card wide"><h3>Khung xương COCO-17</h3><div class="replay-stage"><canvas id="detailPoseCanvas" role="img" aria-label="Tọa độ khung xương mô phỏng hiện tại"></canvas><div id="detailPrivacyCover" class="privacy-cover" hidden><strong>Khung xương tạm ẩn</strong><span>PRIVACY hoặc camera mất heartbeat</span></div></div><p class="subtle">Chỉ vẽ 17 khớp. Không nhận hoặc hiển thị hình ảnh camera.</p></article><article class="detail-card"><h3>Pose-LSTM</h3><div class="readout" id="detailFall">8%</div><p>Xác suất té ngã mô phỏng</p></article><article class="detail-card"><h3>Thiết bị biên</h3><dl><div><dt>Thiết bị</dt><dd>Luckfox_Edge_Hub</dd></div><div><dt>Heartbeat</dt><dd id="detailVision">Đang nhận</dd></div></dl></article>`;
  }else if(page==='am-thanh'){
    content.innerHTML=`<article class="detail-card"><h3>Sinh hiệu và chất lượng tín hiệu</h3><dl><div><dt>Nhịp tim</dt><dd id="detailBpm">76 BPM</dd></div><div><dt>Nguy cơ té ngã</dt><dd id="detailRisk">8%</dd></div><div><dt>KWS</dt><dd id="detailKws">Âm nền</dd></div><div><dt>SQI Gate</dt><dd id="detailLead">GOOD</dd></div></dl><p><button id="openPatientTrend" class="secondary-button" type="button">Xem xu hướng BPM</button></p></article><article class="detail-card"><h3>KWS · 4 lớp</h3><div id="kwsMeters">${['Cầu cứu','Ho / rên','Va đập','Âm nền'].map((label,i)=>`<div class="meter-row"><span>${label}</span><div class="meter-track"><span id="kwsBar${i}"></span></div><strong id="kwsValue${i}" class="telemetry">0%</strong></div>`).join('')}</div><p class="subtle">Phân loại mô phỏng. Không lưu âm thanh thô.</p></article><article class="detail-card wide"><h3>ECG một đạo trình</h3><p>250 mẫu/giây · Đạo trình I · <a class="text-button" href="#tong-quan">Xem sóng trực tiếp</a></p><p class="subtle">AD8232 Lead I chỉ hỗ trợ sàng lọc rối loạn nhịp và biến cố nhịp tim cấp, không dùng để chẩn đoán nhồi máu cơ tim hay bệnh lý đoạn ST–T.</p></article>`;
    $('openPatientTrend').addEventListener('click',()=>go('benh-nhan'));
  }else if(page==='lich-su'){renderHistory();return;}
  else if(page==='cau-hinh'){
    const settings=getSettings();
    content.innerHTML=`<article class="detail-card wide"><h3>Kiến trúc hai thiết bị tự vận hành</h3><div class="architecture-list"><article><h4>S3_Gateway</h4><p>ESP32-S3 N16R8 · AD8232 Lead I 250 Hz · INMP441 I2S</p><p>Màn hình SPI TFT 3 vùng · Còi Piezo/LED · 2 SSID · MQTT :1883</p></article><article><h4>Luckfox_Edge_Hub</h4><p>RV1106G3 · Buildroot · vision_app · mosquitto</p><p>vitalguard_server C++17/CivetWeb/SQLite WAL · mDNS http://vitalguard.local:8000</p><p>Cloud Bridge Outbound TLS :8883 là tùy chọn; bản demo không gửi dữ liệu ra ngoài.</p></article></div><div class="settings-row"><span>Kênh giao diện</span><strong>/ws/admin · <span id="detailWsStatus">Chưa kết nối</span></strong></div><div class="settings-row"><span>Heartbeat thị giác</span><strong id="detailVisionStatus">Đang mô phỏng</strong></div></article><article class="detail-card wide"><h3>Ngưỡng cảnh báo demo</h3><p class="settings-description">Ngưỡng chỉ thay đổi bộ mô phỏng trên trình duyệt. Grace cho Camera, ECG và KWS được đếm riêng theo nguồn.</p><form id="settingsForm" class="settings-form"><div class="form-field"><label for="settingHrMin">Nhịp tim tối thiểu (BPM)</label><input id="settingHrMin" type="number" min="30" max="59" required value="${settings.hrMin}"></div><div class="form-field"><label for="settingHrMax">Nhịp tim tối đa (BPM)</label><input id="settingHrMax" type="number" min="101" max="190" required value="${settings.hrMax}"></div><div class="form-field"><label for="settingFall">Ngưỡng té ngã</label><input id="settingFall" type="number" min="0.5" max="0.99" step="0.01" required value="${settings.fallTh}"></div><div class="form-field"><label for="settingGraceCamera">Grace Camera (giây)</label><input id="settingGraceCamera" type="number" min="1" max="30" required value="${settings.graceCamera}"></div><div class="form-field"><label for="settingGraceEcg">Grace ECG (giây)</label><input id="settingGraceEcg" type="number" min="1" max="30" required value="${settings.graceEcg}"></div><div class="form-field"><label for="settingGraceKws">Grace KWS (giây)</label><input id="settingGraceKws" type="number" min="1" max="30" required value="${settings.graceKws}"></div><div class="form-actions"><button class="primary-button" type="submit">Lưu ngưỡng</button><span id="settingsError" class="form-error" role="alert"></span></div></form></article><article class="detail-card wide"><h3>Giao diện</h3><div class="inline-actions"><button id="detailThemeButton" class="secondary-button" type="button">Đổi giao diện sáng / tối</button><button id="detailPrivacyButton" class="secondary-button" type="button">Bật / tắt PRIVACY</button></div><p class="subtle">Dữ liệu, ACK và PRIVACY trong bản này chỉ là giả lập. Trình duyệt không thay thế còi báo tại phòng.</p></article>`;
    bindSettings();$('detailThemeButton').addEventListener('click',toggleTheme);$('detailPrivacyButton').addEventListener('click',()=>setPrivacy(!sim.state.privacy));
  }else if(page==='benh-nhan'){
    const patient=getPatient(),gender=patient?.gender||'Nam',nodes=patient?.nodes||['S3_Gateway','Luckfox_Edge_Hub'];
    const assignedVision=nodes.includes('Luckfox_Edge_Hub')||nodes.includes('Luckfox_Vision_Hub');
    content.innerHTML=`<article class="detail-card wide"><h3>${patient?'Hồ sơ đang theo dõi':'Tiếp nhận bệnh nhân'}</h3><form id="patientForm" class="patient-form"><div class="form-field"><label for="patientId">Mã BN</label><input id="patientId" type="text" required maxlength="40" value="${escapeHTML(patient?.id||'')}"></div><div class="form-field"><label for="patientName">Họ tên</label><input id="patientName" type="text" required maxlength="100" value="${escapeHTML(patient?.name||'')}"></div><div class="form-field"><label for="patientAge">Tuổi</label><input id="patientAge" type="number" min="0" max="125" required value="${escapeHTML(patient?.age??'')}"></div><div class="form-field"><label for="patientGender">Giới tính</label><select id="patientGender"><option ${gender==='Nam'?'selected':''}>Nam</option><option ${gender==='Nữ'?'selected':''}>Nữ</option><option ${gender==='Khác'?'selected':''}>Khác</option></select></div><div class="form-field"><label for="patientBed">Phòng / Giường</label><input id="patientBed" type="text" required maxlength="80" value="${escapeHTML(patient?.bed||'')}"></div><div class="form-field"><label for="patientBackground">Bệnh nền / Ghi chú</label><input id="patientBackground" type="text" maxlength="250" value="${escapeHTML(patient?.background||'')}"></div><fieldset class="form-field wide"><legend class="form-label">Thiết bị được phân công</legend><div class="node-options"><label><input id="nodeS3" type="checkbox" ${nodes.includes('S3_Gateway')?'checked':''}> S3_Gateway</label><label><input id="nodeVision" type="checkbox" ${assignedVision?'checked':''}> Luckfox_Edge_Hub</label></div></fieldset><div class="form-actions"><button class="primary-button" type="submit">${patient?'Lưu hồ sơ':'Tiếp nhận bệnh nhân'}</button><button id="dischargeButton" class="secondary-button" type="button" ${patient?'':'disabled'}>Kết thúc theo dõi</button><span id="patientFormError" class="form-error" role="alert"></span></div></form></article>${trendMarkup()}${noteMarkup()}<article class="detail-card wide"><h3>Hồ sơ đã kết thúc</h3><p class="subtle">${getArchivedPatients().length} hồ sơ được giữ cục bộ trên máy trạm để bàn giao.</p></article>`;
    bindPatient();bindTrend();bindNote();
  }else if(page==='tac-gia'){
    content.innerHTML=`<article class="detail-card wide"><h3>VitalGuard Multimodal EdgeAI</h3><p>Nguyên mẫu giám sát tại biên cho trạm y tế tuyến cơ sở. Hai thiết bị tại phòng trao đổi qua MQTT trên LAN nội bộ.</p><p>Thiết kế hệ thống: Nguyễn Ngọc Chiến · PTIT</p><p class="subtle">Bản demo phục vụ trao đổi lâm sàng và bàn giao ca. Không dùng để chẩn đoán.</p></article>`;
  }
  updateDetail(sim.state);observeCanvases();
}

function bindSettings(){
  $('settingsForm').addEventListener('submit',event=>{event.preventDefault();try{
    const settings=saveSettings({hrMin:$('settingHrMin').value,hrMax:$('settingHrMax').value,fallTh:$('settingFall').value,graceCamera:$('settingGraceCamera').value,graceEcg:$('settingGraceEcg').value,graceKws:$('settingGraceKws').value});
    sim.setThresholds(settings);$('settingsError').textContent='';toast('Đã lưu ngưỡng cảnh báo demo.');
  }catch(error){$('settingsError').textContent=error.message;}});
}
function bindPatient(){
  $('patientForm').addEventListener('submit',event=>{event.preventDefault();try{
    const patient=savePatient({id:$('patientId').value,name:$('patientName').value,age:$('patientAge').value,gender:$('patientGender').value,bed:$('patientBed').value,background:$('patientBackground').value,nodes:[$('nodeS3').checked?'S3_Gateway':null,$('nodeVision').checked?'Luckfox_Edge_Hub':null].filter(Boolean)});
    addEvent({condition:`S${sim.state.fsm}`,event:'Tiếp nhận / cập nhật hồ sơ',detail:`${patient.name} · ${patient.bed}`,status:'Đã xử lý'});
    updatePatientSummary();toast('Đã lưu hồ sơ bệnh nhân.');renderDetail('benh-nhan');
  }catch(error){$('patientFormError').textContent=error.message;}});
  $('dischargeButton').addEventListener('click',()=>{const patient=getPatient();if(!patient||!window.confirm(`Kết thúc theo dõi ${patient.name}? Hồ sơ và ghi chú vẫn được giữ trong dữ liệu demo.`))return;try{
    dischargePatient();addEvent({condition:`S${sim.state.fsm}`,event:'Kết thúc theo dõi',detail:patient.name,patientId:patient.id,status:'Đã xử lý'});
    updatePatientSummary();toast('Đã lưu hồ sơ vào mục đã kết thúc.');renderDetail('benh-nhan');
  }catch(error){toast(error.message);}});
}

function eventRows(){const events=getEvents();if(!events.length)return '<tr><td colspan="5" class="empty-state">Chưa có sự kiện. Chọn kịch bản mô phỏng trên màn Tổng quan.</td></tr>';
  return events.map(item=>`<tr><td data-label="Thời gian"><time>${escapeHTML(timeText(item.at))}</time></td><td data-label="Điều kiện">${escapeHTML(item.condition)}</td><td data-label="Sự kiện">${escapeHTML(item.event)}</td><td data-label="Chi tiết">${escapeHTML(item.detail)}</td><td data-label="Trạng thái"><span class="status-chip ${item.status==='Đã ACK'?'ack':item.status==='Đã xử lý'?'resolved':''}">${escapeHTML(item.status)}</span>${item.status==='Đã ACK'?`<button class="text-button table-action" data-resolve="${escapeHTML(item.id)}" type="button">Đã xử lý</button>`:''}</td></tr>`).join('');
}
function incidentRows(){const incidents=getIncidents().slice(0,12);return incidents.length?incidents.map(item=>`<button class="incident-button ${selectedIncidentId===item.id?'is-selected':''}" type="button" data-incident="${escapeHTML(item.id)}"><span><strong>${escapeHTML(item.title)}</strong><span>${escapeHTML(timeText(item.at))}</span></span><span>${escapeHTML(item.status)}</span></button>`).join(''):'<p class="subtle">Chưa có sự cố để replay.</p>';}
function renderHistory(){
  const incidents=getIncidents();if(!incidents.some(item=>item.id===selectedIncidentId))selectedIncidentId=incidents[0]?.id||'';
  $('detailContent').innerHTML=`<div class="trend-stats wide"><div><span>ĐANG THEO DÕI</span><strong id="statMonitoring">—</strong></div><div><span>CHƯA ACK</span><strong id="statUnacked">—</strong></div><div><span>KHẨN CẤP</span><strong id="statEmergency">—</strong></div><div><span>THỜI GIAN ACK TB</span><strong id="statAckTime">—</strong></div></div><article class="detail-card wide"><div class="trend-toolbar"><h3>Dòng thời gian sự kiện</h3><div class="inline-actions"><button id="exportCsv" class="secondary-button" type="button">Xuất CSV</button><button id="exportJson" class="secondary-button" type="button">Xuất JSON</button></div></div><div class="timeline-wrap"><table class="timeline-table"><thead><tr><th>Thời gian</th><th>Điều kiện</th><th>Sự kiện</th><th>Chi tiết</th><th>Trạng thái</th></tr></thead><tbody id="timelineBody"></tbody></table></div></article><article class="detail-card"><h3>Sự cố và replay 20 frame</h3><div class="history-list" id="historyList"></div></article><article class="detail-card"><h3>Replay khung xương</h3><div class="replay-stage"><canvas id="historyReplayCanvas" role="img" aria-label="Replay 20 frame khung xương COCO-17"></canvas><div id="historyPrivacyCover" class="privacy-cover" hidden><strong id="historyReplayCoverTitle">PRIVACY đang bật</strong><span id="historyReplayCoverText">Đã ẩn tọa độ khung xương</span></div></div><div class="replay-controls"><button id="historyPlay" class="secondary-button" type="button">Phát replay</button><input id="historyRange" type="range" min="0" max="19" value="0" aria-label="Chọn frame replay"><strong id="historyCounter">01 / 20</strong></div><div class="replay-info"><strong id="replayTitle">Chuỗi khung xương minh họa</strong><span>Chỉ có tọa độ khớp; không có ảnh camera.</span></div></article>${noteMarkup()}`;
  $('historyList').addEventListener('click',event=>{const button=event.target.closest('[data-incident]');if(!button)return;selectedIncidentId=button.dataset.incident;replayPosition.history=0;pauseReplay('history');document.querySelectorAll('[data-incident]').forEach(item=>item.classList.toggle('is-selected',item===button));drawReplay('history');});
  $('timelineBody').addEventListener('click',event=>{const button=event.target.closest('[data-resolve]');if(!button)return;resolveEvent(button.dataset.resolve);toast('Đã đánh dấu sự kiện đã xử lý.');refreshHistory();});
  $('historyPlay').addEventListener('click',()=>toggleReplay('history'));
  $('historyRange').addEventListener('input',event=>setReplayPosition('history',Number(event.target.value)));
  $('exportCsv').addEventListener('click',exportCSV);
  $('exportJson').addEventListener('click',()=>download('vitalguard-demo.json',JSON.stringify(exportSnapshot(),null,2),'application/json'));
  bindNote();renderedHistoryRevision=-1;refreshHistory(true);observeCanvases();queueCanvasFrame(()=>drawReplay('history'));
}
function refreshHistory(force=false){
  if(currentSession.role!=='admin'||activePage!=='lich-su'||!$('timelineBody'))return;
  const stats=handoverStats(sim.state.fsm);
  $('statMonitoring').textContent=stats.monitoring;$('statUnacked').textContent=stats.unacked;
  $('statEmergency').textContent=stats.emergency;$('statAckTime').textContent=stats.avgAckMs==null?'—':`${Math.round(stats.avgAckMs/1000)} giây`;
  const revision=getEventRevision();if(!force&&revision===renderedHistoryRevision)return;
  renderedHistoryRevision=revision;$('timelineBody').innerHTML=eventRows();
  const incidents=getIncidents();if(!incidents.some(item=>item.id===selectedIncidentId))selectedIncidentId=incidents[0]?.id||'';
  $('historyList').innerHTML=incidentRows();
}
function framesFor(kind){const id=kind==='emergency'?sim.state.currentIncidentId:selectedIncidentId;return getIncident(id)?.frames||sim.state.incidentHistory.find(item=>item.id===id)?.frames||[];}
function drawReplay(kind){
  if(currentSession.role!=='admin')return;const prefix=kind==='history'?'history':'emergency',canvas=$(prefix==='history'?'historyReplayCanvas':'emergencyReplayCanvas');
  if(!canvas)return;const frames=framesFor(kind),frame=Math.min(replayPosition[kind],Math.max(0,frames.length-1));
  $(prefix+'Range').value=String(frame);$(prefix+'Range').disabled=frames.length===0;
  $(prefix+'Counter').textContent=frames.length?`${String(frame+1).padStart(2,'0')} / ${String(frames.length).padStart(2,'0')}`:'00 / 00';
  $(prefix+'PrivacyCover').hidden=!sim.state.privacy&&frames.length>0;
  $(prefix+'ReplayCoverTitle').textContent=sim.state.privacy?'PRIVACY đang bật':'Không có khung xương';
  $(prefix+'ReplayCoverText').textContent=sim.state.privacy?'Tọa độ khung xương đã được ẩn':'Sự cố này không có frame camera để phát lại.';
  if(!sim.state.privacy&&frames[frame])drawPose(canvas,frames[frame],{danger:kind==='emergency',replay:true});
  if(kind==='history')$('replayTitle').textContent=getIncident(selectedIncidentId)?.title||'Chưa có sự cố được chọn';
}
function setReplayPosition(kind,frame){replayPosition[kind]=Math.max(0,Math.min(19,frame));drawReplay(kind);}
function pauseReplay(kind){if(replayTimer[kind]){clearInterval(replayTimer[kind]);replayTimer[kind]=null;}const button=$(kind+'Play');if(button)button.textContent='Phát replay';}
function toggleReplay(kind){if(!framesFor(kind).length){toast('Sự cố này không có khung xương để phát lại.');return;}if(replayTimer[kind]){pauseReplay(kind);return;}if(replayPosition[kind]===19)setReplayPosition(kind,0);$(kind+'Play').textContent='Tạm dừng';replayTimer[kind]=setInterval(()=>{if(replayPosition[kind]>=19){pauseReplay(kind);return;}setReplayPosition(kind,replayPosition[kind]+1);},280);}

function updateDetail(state){
  if(activePage==='thi-giac'&&$('detailFall')){
    $('detailFall').textContent=`${(state.fallProbability*100).toFixed(1)}%`;
    $('detailVision').textContent=state.visionAlive?`Đang nhận · ${state.poseFps.toFixed(1)} FPS`:'Mất tín hiệu > 3 giây';
    $('detailPrivacyCover').hidden=!state.privacy&&state.visionAlive;
  }else if(activePage==='am-thanh'&&$('detailBpm')){
    $('detailBpm').textContent=state.leadOff?'—':`${state.bpm} BPM`;
    $('detailRisk').textContent=`${Math.round(state.fallProbability*100)}%`;
    $('detailKws').textContent=state.kws;
    $('detailLead').textContent=state.sqi==='GOOD'?'GOOD':`${state.sqi} · NOISY / POOR CONTACT`;
    state.kwsScores.forEach((score,i)=>{const bar=$(`kwsBar${i}`),value=$(`kwsValue${i}`);if(bar)bar.style.width=`${Math.round(score*100)}%`;if(value)value.textContent=`${Math.round(score*100)}%`;});
  }else if(activePage==='cau-hinh'&&$('detailVisionStatus')){
    $('detailVisionStatus').textContent=state.visionAlive?'Đang nhận mỗi 3 giây':'Mất tín hiệu > 3 giây';
    $('detailWsStatus').textContent=$('wsStatus').textContent;
  }
}

function processState(state){
  if(state.runId!==lastRunId){
    lastRunId=state.runId;lastFsm=0;currentAlertEventId='';
    if(state.currentIncidentId){const incident=state.incidentHistory.find(item=>item.id===state.currentIncidentId);if(incident)recordIncident(incident);}
  }
  if(state.fsm!==lastFsm){
    if(state.fsm>0){
      const emergencyLabel=state.scenario==='fall'?'Té ngã · Báo động':state.scenario==='distress'?'KWS cầu cứu · Báo động':state.scenario==='multimodal'?'Té ngã và KWS · Báo động':state.injection!=='normal'?'ECG · Báo động':'Báo động khẩn cấp';
      const label=state.fsm===4?emergencyLabel:state.fsm===3?`Đếm Grace ${state.graceSource}`:state.fsm===2?'Tín hiệu cảnh báo cần xác minh':state.ecgAlertLocked?'Chất lượng ECG chưa đạt':!state.visionAlive?'Mất heartbeat thị giác':'Phát hiện tín hiệu nghi vấn';
      const condition=state.fsm===1&&state.leadOff?'LO+/LO−':`S${state.fsm}`;
      const event=addEvent({condition,event:label,detail:state.alertDescription,severity:state.fsm===4?'emergency':'caution',scenario:state.injection!=='normal'?state.injection:state.scenario,runId:state.runId,incidentId:state.currentIncidentId,alertAt:state.fsm===4?state.alertAt:null});
      if(state.fsm===4)currentAlertEventId=event.id;
    }
    lastFsm=state.fsm;refreshHistory();
    if(state.fsm===4&&openedRunId!==state.runId&&currentSession.role==='admin'){openedRunId=state.runId;openEmergency();}
  }
  appendBpm(state.bpm);
}
function updateViewer(state){
  if(currentSession.role!=='viewer')return;
  const warning=state.fsm>0&&state.fsm<4,emergency=state.fsm===4;
  $('viewerStatusCard').classList.toggle('is-caution',warning);$('viewerStatusCard').classList.toggle('is-emergency',emergency);
  const badge=`S${state.fsm} · ${viewerFsmLabels[state.fsm]}`;
  const title=emergency?'Nhân viên trực đang xử lý cảnh báo':warning?'Nhân viên trực đang kiểm tra tín hiệu':'Đang theo dõi ổn định';
  const detail=emergency?'Vui lòng liên hệ quầy điều dưỡng để được cập nhật tình trạng.':warning?'Hệ thống đang xác minh một tín hiệu; nhân viên y tế sẽ kiểm tra khi cần.':'Chưa ghi nhận cảnh báo đang hoạt động.';
  if($('viewerStatusBadge').textContent!==badge)$('viewerStatusBadge').textContent=badge;
  if($('viewerStatusTitle').textContent!==title)$('viewerStatusTitle').textContent=title;
  if($('viewerStatusDescription').textContent!==detail)$('viewerStatusDescription').textContent=detail;
  const bpm=Number(state.bpm),hasBpm=!state.leadOff&&Number.isFinite(bpm)&&bpm>0;
  $('viewerBpm').textContent=hasBpm?String(Math.round(bpm)):'—';
  $('viewerBpmSummary').textContent=`Cập nhật mỗi giây · Dữ liệu ${state.source==='live'?'trực tiếp':'giả lập'}`;
  $('viewerBpmMarker').hidden=!hasBpm;
  if(hasBpm){
    $('viewerBpmMarker').style.left=`${Math.max(4,Math.min(96,bpm-40))}%`;
    $('viewerBpmMarker').classList.toggle('is-outside',bpm<60||bpm>100);
  }
  const rangeText=!hasBpm?'Chưa có số đo nhịp tim. Nhân viên trực sẽ kiểm tra.':bpm<60?'Nhịp tim dưới khoảng tham khảo 60–100 BPM.':bpm>100?'Nhịp tim trên khoảng tham khảo 60–100 BPM.':'Trong khoảng tham khảo 60–100 BPM.';
  $('viewerBpmRangeLabel').textContent=rangeText;
  $('viewerBpmRange').setAttribute('aria-label',hasBpm?`Nhịp tim ${Math.round(bpm)} BPM. ${rangeText}`:rangeText);
  const posture={'nằm':'Đang nằm nghỉ','ngồi':'Đang ngồi','đứng':'Đang đứng','đi':'Đang đi lại'};
  $('viewerPosture').textContent=state.privacy?'Tư thế tạm ẩn':!state.visionAlive?'Đang kiểm tra chuyển động':posture[state.postureCtx]||'Đang theo dõi tư thế';
  $('viewerPrivacyNote').hidden=!state.privacy;
  $('viewerHeartState').textContent=hasBpm?'Đang theo dõi':'Đang kiểm tra';
  $('viewerMotionState').textContent=state.privacy?'Tạm ẩn':state.visionAlive?'Đang theo dõi':'Đang kiểm tra';
  $('viewerMotionItem').classList.toggle('is-paused',state.privacy||!state.visionAlive);
  const noticeKey=[state.fsm,hasBpm,state.privacy,state.visionAlive,getEventRevision(),getPatient()?.id||''].join('|');
  if(noticeKey!==lastViewerNoticeKey){
    lastViewerNoticeKey=noticeKey;
    const notices=[
      {text:emergency?'Có cảnh báo khẩn cấp. Vui lòng liên hệ nhân viên trực.':warning?'Có tín hiệu cần kiểm tra. Nhân viên trực sẽ xác minh.':'Tình trạng hiện tại đang ổn định.',tone:emergency?'emergency':warning?'caution':'stable'},
      {text:hasBpm?'Nhịp tim đang được theo dõi liên tục.':'Tín hiệu nhịp tim đang được kiểm tra.',tone:hasBpm?'stable':'caution'},
      {text:state.privacy?'Cảm biến hình ảnh đang tạm ẩn theo chế độ riêng tư.':state.visionAlive?'Chuyển động tại phòng đang được theo dõi.':'Cảm biến chuyển động đang được kiểm tra.',tone:!state.privacy&&!state.visionAlive?'caution':'stable'}
    ];
    const patientId=getPatient()?.id||'',now=Date.now();
    getEvents().filter(item=>item.patientId===patientId&&(item.severity==='caution'||item.severity==='emergency')&&Number.isFinite(item.at)&&item.at<=now&&item.at>=now-86400000).slice(0,2).forEach(item=>{
      notices.push({text:item.severity==='emergency'?'Đã ghi nhận một cảnh báo cần nhân viên kiểm tra.':'Đã ghi nhận một lần kiểm tra tín hiệu.',tone:item.severity,time:item.at});
    });
    const list=$('viewerNoticeList');
    list.replaceChildren(...notices.map(notice=>{
      const item=document.createElement('li');item.dataset.tone=notice.tone;item.textContent=notice.text;
      if(notice.time){const time=document.createElement('time');time.dateTime=new Date(notice.time).toISOString();time.textContent=timeText(notice.time);item.append(time);}
      return item;
    }));
  }
}
function updateSourceFlag(source){
  const live=source==='live',badge=$('sourceBadge');
  badge.dataset.source=live?'live':'simulated';
  $('sourceLabel').textContent=live?'DỮ LIỆU TRỰC TIẾP':'DỮ LIỆU GIẢ LẬP';
}
function updateUI(state){
  updateSourceFlag(state.source);
  processState(state);
  if(currentSession.role==='viewer'){updateViewer(state);return;}
  $('heartRate').textContent=state.leadOff||state.bpm===0?'—':String(state.bpm);
  $('vitalFallRisk').textContent=String(Math.round(state.fallProbability*100));$('vitalKws').textContent=state.kws;
  $('leadText').textContent=state.sqi==='GOOD'?'LO+ / LO− ổn định':state.leadOff?'LO+ / LO− mất tiếp xúc':'NOISY / POOR CONTACT';
  $('leadDot').className=`status-dot ${state.sqi==='GOOD'?'ok':'caution'}`;
  document.querySelector('.lead-status').classList.toggle('is-warning',state.sqi!=='GOOD');
  $('poseState').textContent=state.privacy?'PRIVACY đang bật':state.visionAlive?state.fallProbability>=state.thresholds.fallTh?'Nghi vấn té ngã':'Đang theo dõi':'Mất camera > 3 giây';
  $('kwsState').textContent=state.kws;$('postureCtx').textContent=state.postureCtx;
  $('reverseGating').textContent=state.reverseGating?'Đang hạ mức cảnh báo':'Không áp dụng';
  $('sqiGate').textContent=state.sqi==='GOOD'?'GOOD':`${state.sqi} · khóa cảnh báo nhịp`;
  $('visionStatus').textContent=state.visionAlive?`Đang nhận · ${Math.floor(state.visionAge)} giây`:'Mất tín hiệu > 3 giây';
  $('visionHeartbeatStrip').textContent=state.visionAlive?'Đang mô phỏng':'Mất tín hiệu > 3 giây';
  $('visionStripDot').className=`status-dot ${state.visionAlive?'ok':'caution'}`;
  $('poseFps').textContent=state.visionAlive?`${state.poseFps.toFixed(1)} FPS`:'Mất tín hiệu';
  const risk=Math.round(state.fallProbability*100);$('fallProbability').textContent=`${(state.fallProbability*100).toFixed(1)}%`;
  $('fallBar').setAttribute('aria-valuenow',String(risk));$('fallFill').style.width=`${risk}%`;
  $('fallFill').style.background=state.fsm===4?'var(--emergency)':state.fsm>0?'var(--caution)':'var(--stable)';
  $('privacyCover').hidden=!state.privacy&&state.visionAlive;
  $('privacyCoverTitle').textContent=state.privacy?'Chế độ riêng tư đang bật':'Mất tín hiệu thị giác';
  $('privacyCoverText').textContent=state.privacy?'Đã tạm dừng hiển thị tọa độ khung xương':'Camera mất heartbeat hơn 3 giây; KWS và ECG vẫn hoạt động.';
  const alert=$('alertPanel');alert.classList.toggle('is-caution',state.fsm>0&&state.fsm<4);alert.classList.toggle('is-emergency',state.fsm===4);
  $('alertCount').textContent=state.fsm>0?'1 mới':'0 mới';$('alertTitle').textContent=state.alertTitle||'Không có cảnh báo';
  $('alertDescription').textContent=state.alertDescription;$('ackButton').disabled=state.fsm!==4;
  $('ackHint').textContent=state.fsm===4?'Xác nhận cảnh báo mô phỏng':'Chưa có báo động cần ACK';
  $('fsmBadge').textContent=`S${state.fsm} · ${fsmShort[state.fsm]}`;$('fsmCurrent').textContent=fsmNames[state.fsm];
  $('fsmBadge').classList.toggle('is-caution',state.fsm>0&&state.fsm<4);
  $('fsmBadge').classList.toggle('is-emergency',state.fsm===4);
  $('graceTimer').textContent=state.fsm===3?`${state.graceSource}: ${state.grace}s`:'—';
  document.querySelectorAll('#fsmSteps li').forEach((item,i)=>{item.classList.toggle('is-active',i===state.fsm);item.classList.toggle('is-complete',i<state.fsm);item.classList.toggle('is-caution',i===state.fsm&&i>0&&i<4);item.classList.toggle('is-danger',i===4&&state.fsm===4);});
  const logKey=state.logs[0]?.time+state.logs[0]?.message;
  if(logKey!==lastLogKey){lastLogKey=logKey;$('eventLog').innerHTML=state.logs.slice(0,4).map(item=>`<li class="${item.severity==='alert'?'alert-event':''}"><time>${escapeHTML(item.time)}</time><span>${escapeHTML(item.message)}</span></li>`).join('');}
  $('ecgSignalLabel').textContent=state.sqi==='GOOD'?'● Tín hiệu ECG đạt':`● ${state.sqi} · NOISY / POOR CONTACT`;
  $('rhythmLabel').textContent=state.injection==='normal'?'Nhịp đều':state.injection==='afib'||state.injection==='pvc'?'Nhịp phân tán':'Biến cố nhịp mô phỏng';
  updateDetail(state);if(activePage==='lich-su')refreshHistory();
  if(!$('emergencyDialog').hidden)$('emergencyPrivacyCover').hidden=!state.privacy&&framesFor('emergency').length>0;
}

function acknowledgeAlert(fromModal=false){
  if(currentSession.role!=='admin'||sim.state.fsm!==4)return;
  const alertId=currentAlertEventId,result=sim.acknowledge();if(!result)return;
  let noteError='';if(fromModal){const note=$('emergencyNote').value.trim();if(note&&getPatient()){try{const existing=getNote();saveNote(`${existing}${existing?'\n':''}[${timeText(Date.now())}] ${note}`);addEvent({condition:'S4',event:'Ghi chú điều dưỡng',detail:note,status:'Đã xử lý',runId:result.runId,incidentId:result.incidentId});}catch(error){noteError=error.message;}}}
  if(result.alertAt!=null&&alertId){ackEvent(alertId,result.ackAt);resolveRun(result.runId,alertId);}else resolveRun(result.runId);
  markIncident(result.incidentId,'Đã ACK');$('scenarioSelect').value='normal';$('injectionSelect').value='normal';
  closeEmergency();toast(noteError?`Đã ACK; ${noteError}`:'Đã ACK cảnh báo và tắt còi mô phỏng.');refreshHistory();
}
function openEmergency(){
  if(currentSession.role!=='admin')return;modalOpener=document.activeElement;const state=sim.state,patient=getPatient();
  $('emergencyTitle').textContent=state.scenario==='multimodal'?'Khẩn cấp đa phương thức':state.scenario==='fall'?'Phát hiện té ngã':state.injection!=='normal'?'Biến cố nhịp ECG':'Phát hiện cầu cứu';
  $('emergencyDescription').textContent='Kiểm tra bệnh nhân tại giường và xác nhận cảnh báo.';
  $('emergencyPatient').textContent=patient?`${patient.name} · ${patient.bed}`:'Chưa có hồ sơ bệnh nhân';
  $('emergencyCondition').textContent='S4 · Báo động khẩn cấp';$('emergencyTime').textContent=timeText(state.alertAt||Date.now());
  $('emergencyNote').value='';$('emergencyNote').disabled=!patient;
  $('emergencyNote').placeholder=patient?'Diễn biến tại giường, thao tác đã thực hiện...':'Tiếp nhận bệnh nhân để lưu ghi chú.';
  replayPosition.emergency=0;$('emergencyDialog').hidden=false;document.body.classList.add('dialog-open');
  queueCanvasFrame(()=>{if(!$('emergencyDialog').hidden)drawReplay('emergency');});$('emergencyAck').focus();
}
function closeEmergency(){pauseReplay('emergency');$('emergencyDialog').hidden=true;document.body.classList.remove('dialog-open');modalOpener?.focus?.();}
function setPrivacy(value){if(currentSession.role!=='admin')return;sim.setPrivacy(value);$('privacyToggle').checked=value;toast(value?'Đã bật PRIVACY mô phỏng; KWS và ECG tiếp tục.':'Đã tắt PRIVACY mô phỏng.');drawVisibleCanvases();}

function download(name,body,type){const blob=new Blob([body],{type:`${type};charset=utf-8`}),url=URL.createObjectURL(blob),link=document.createElement('a');link.href=url;link.download=name;document.body.append(link);link.click();link.remove();setTimeout(()=>URL.revokeObjectURL(url),1000);toast(`Đã xuất ${name}.`);}
function exportCSV(){
  const safe=value=>{let text=String(value??'');if(/^[\s]*[=+@-]/.test(text))text="'"+text;return '"'+text.replaceAll('"','""')+'"';};
  const rows=[['Thời gian','Mã BN','Điều kiện','Sự kiện','Chi tiết','Trạng thái','Thời gian ACK (giây)']];
  getEvents().forEach(item=>rows.push([new Date(item.at).toISOString(),item.patientId,item.condition,item.event,item.detail,item.status,item.alertAt!=null&&item.ackAt!=null?Math.round((item.ackAt-item.alertAt)/1000):'']));
  download('vitalguard-su-kien.csv','\uFEFF'+rows.map(row=>row.map(safe).join(',')).join('\r\n'),'text/csv');
}

function drawVisibleCanvases(){
  if(currentSession.role!=='admin')return;const state=sim.state;
  if(activePage==='tong-quan'){
    if(!state.privacy&&state.visionAlive)drawPose($('poseCanvas'),state.pose,{danger:state.fsm===4});
    drawECG($('ecgCanvas'),sim.ecg,sim.ecgWrite);
    drawPoincare($('poincareCanvas'),state.rrIntervals,state.injection);
  }else if(activePage==='thi-giac'&&!state.privacy&&state.visionAlive)drawPose($('detailPoseCanvas'),state.pose,{danger:state.fsm===4,replay:true});
  else if(activePage==='benh-nhan')renderTrend();
  else if(activePage==='lich-su')drawReplay('history');
  if(!$('emergencyDialog').hidden)drawReplay('emergency');
}
function frame(now){
  if(!runtimeActive||currentSession.role!=='admin')return;
  const state=sim.state;
  if(activePage==='tong-quan'){
    if(!state.privacy&&state.visionAlive)drawPose($('poseCanvas'),state.pose,{danger:state.fsm===4});
    drawECG($('ecgCanvas'),sim.ecg,sim.ecgWrite);
    if(now-lastPoincareDraw>=1000){lastPoincareDraw=now;drawPoincare($('poincareCanvas'),state.rrIntervals,state.injection);}
  }else if(activePage==='thi-giac'&&!state.privacy&&state.visionAlive)drawPose($('detailPoseCanvas'),state.pose,{danger:state.fsm===4,replay:true});
  else if(activePage==='benh-nhan'&&now-lastTrendDraw>=1000){lastTrendDraw=now;renderTrend();}
  animationId=requestAnimationFrame(frame);
}
function observeCanvases(){
  if(!('ResizeObserver' in window))return;
  if(!resizeObserver)resizeObserver=new ResizeObserver(()=>queueCanvasFrame(drawVisibleCanvases));
  document.querySelectorAll('canvas').forEach(canvas=>{if(!observedCanvases.has(canvas)){observedCanvases.add(canvas);resizeObserver.observe(canvas);}});
}
function disconnectDataSource(){if(socket){socket.onopen=socket.onclose=socket.onerror=null;socket.close();socket=null;}}
function connectChannel(){
  disconnectDataSource();$('wsStatus').textContent='Chưa kết nối';
  if(!('WebSocket' in window)||!/^https?:$/.test(location.protocol))return;
  const role=currentSession.role,path=`/ws/${role}`,url=`${location.protocol==='https:'?'wss:':'ws:'}//${location.host}${path}`;
  try{
    const channel=new WebSocket(url);socket=channel;$('wsStatus').textContent='Đang kết nối';
    channel.onopen=()=>{if(socket===channel)$('wsStatus').textContent='Kênh mở · Dữ liệu giả lập';};
    channel.onerror=()=>{if(socket===channel)$('wsStatus').textContent='Chưa kết nối';};
    channel.onclose=()=>{if(socket===channel){socket=null;$('wsStatus').textContent='Chưa kết nối';}};
  }catch{$('wsStatus').textContent='Chưa kết nối';}
}
function stopRuntime(){
  runtimeActive=false;if(animationId)cancelAnimationFrame(animationId);animationId=0;
  for(const id of pendingCanvasFrames)cancelAnimationFrame(id);pendingCanvasFrames.clear();
  clearInterval(clockTimer);clockTimer=0;pauseReplay('history');pauseReplay('emergency');
  sim.stop();disconnectDataSource();
}
function startRuntime(){
  if(runtimeActive)return;runtimeActive=true;
  sim.start({ecg:currentSession.role==='admin'});
  const clock=()=>$('clock').textContent=new Date().toLocaleTimeString('vi-VN',{hour12:false});clock();clockTimer=setInterval(clock,1000);
  if(currentSession.role==='admin')animationId=requestAnimationFrame(frame);
  connectChannel();observeCanvases();
}
function activateSession(session){
  stopRuntime();currentSession=session;applyRole();updatePatientSummary();nav(location.hash.slice(1));
  updateUI(sim.state);startRuntime();
  if(session.role==='admin'&&sim.state.fsm===4&&$('emergencyDialog').hidden)openEmergency();
}

try{if(localStorage.getItem('vitalguard-theme')==='dark')document.body.dataset.theme='dark';}catch{}
updateThemeControls();
recordIncident(sim.state.incidentHistory[0]);
window.addEventListener('hashchange',()=>nav(location.hash.slice(1)));
window.addEventListener('storage',event=>{if(event.key===AUTH_KEY&&event.newValue===null&&currentSession.role==='admin'&&currentSession.source==='local'){closeEmergency();activateSession(enterViewer());toast('Phiên quản trị đã kết thúc ở tab khác.');}});
window.addEventListener('resize',()=>queueCanvasFrame(drawVisibleCanvases));
$('themeToggle').addEventListener('click',toggleTheme);
$('adminLoginButton').addEventListener('click',openLogin);
$('closeLogin').addEventListener('click',closeLogin);
$('loginDialog').addEventListener('click',event=>{if(event.target===$('loginDialog'))closeLogin();});
$('loginDialog').addEventListener('keydown',event=>{if(event.key==='Escape'){closeLogin();return;}if(event.key!=='Tab')return;const items=[...$('loginDialog').querySelectorAll('button,input')].filter(item=>!item.disabled);const first=items[0],last=items.at(-1);if(event.shiftKey&&document.activeElement===first){event.preventDefault();last.focus();}else if(!event.shiftKey&&document.activeElement===last){event.preventDefault();first.focus();}});
$('loginForm').addEventListener('submit',event=>{event.preventDefault();const session=loginAdmin($('loginUsername').value,$('loginPassword').value,$('rememberSession').checked);if(!session){$('loginError').textContent='Không thể đăng nhập. Kiểm tra tài khoản demo và quyền lưu trữ của trình duyệt.';$('loginError').hidden=false;return;}$('loginError').hidden=true;$('loginPassword').value='';closeLogin();activateSession(session);});
$('logoutButton').addEventListener('click',()=>{clearAuth();closeEmergency();activateSession(enterViewer());toast('Đã trở về chế độ Người nhà.');});
$('quickPatientButton').addEventListener('click',()=>{if(currentSession.role==='admin')go('benh-nhan');});
$('scenarioSelect').addEventListener('change',event=>{if(currentSession.role!=='admin')return;if(sim.state.fsm===4){event.target.value=sim.state.scenario;toast('ACK cảnh báo S4 trước khi đổi kịch bản.');return;}if(sim.state.currentIncidentId){resolveRun(sim.state.runId);markIncident(sim.state.currentIncidentId,'Đã xử lý');}$('injectionSelect').value='normal';sim.setScenario(event.target.value);toast(`Đã chọn kịch bản ${event.target.selectedOptions[0].textContent}.`);});
$('injectionSelect').addEventListener('change',event=>{if(currentSession.role!=='admin')return;if(sim.state.fsm===4){event.target.value=sim.state.injection;toast('ACK cảnh báo S4 trước khi đổi kịch bản.');return;}if(sim.state.currentIncidentId){resolveRun(sim.state.runId);markIncident(sim.state.currentIncidentId,'Đã xử lý');}$('scenarioSelect').value='normal';sim.setInjection(event.target.value);toast(`Đã chọn mẫu ECG ${event.target.selectedOptions[0].textContent} (giả lập).`);});
$('ackButton').addEventListener('click',()=>acknowledgeAlert());
$('privacyToggle').addEventListener('change',event=>setPrivacy(event.target.checked));
for(const id of ['replayShortcut','historyShortcut'])$(id).addEventListener('click',()=>{if(currentSession.role==='admin')go('lich-su');});
$('emergencyAck').addEventListener('click',()=>acknowledgeAlert(true));
$('emergencyLater').addEventListener('click',closeEmergency);$('closeEmergency').addEventListener('click',closeEmergency);
$('emergencyPlay').addEventListener('click',()=>toggleReplay('emergency'));
$('emergencyRange').addEventListener('input',event=>setReplayPosition('emergency',Number(event.target.value)));
$('emergencyDialog').addEventListener('keydown',event=>{if(event.key==='Escape'){closeEmergency();return;}if(event.key!=='Tab')return;const items=[...$('emergencyDialog').querySelectorAll('button,input,textarea')].filter(item=>!item.disabled);const first=items[0],last=items.at(-1);if(event.shiftKey&&document.activeElement===first){event.preventDefault();last.focus();}else if(!event.shiftKey&&document.activeElement===last){event.preventDefault();first.focus();}});
activateSession(currentSession);sim.subscribe(updateUI);
