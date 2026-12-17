
/* ===== Sanal Sinif 4.3 (koltuk, oda kodu, tahta, oda kronometresi, sohbet) ===== */
const ROOM_LESSONS=['TYT Matematik','TYT Türkçe','TYT Fizik','TYT Kimya','TYT Biyoloji','AYT Matematik','AYT Fizik','AYT Kimya','AYT Biyoloji','AYT Edebiyat','TYT Fen','AYT Sözel','Diğer'];
let roomMsgs=[], roomMsgChan=null, roomChatOpen=false, roomLessonFilter='', roomSearchQuery='', roomCounts={}, roomFocusTimerInt=null, roomFocusState={running:false,accumMs:0,startedAt:0,loaded:false};
const ROOM_FOCUS_LS='yks_room_focus_v1_';
function roomFocusLoaded(){ return roomFocusState.loaded; }
function roomFocusKey(){ return ROOM_FOCUS_LS+(socUid()||'anon')+'_'+(roomCurrent||'x'); }
function roomFocusLoad(){
  try{ const raw=JSON.parse(localStorage.getItem(roomFocusKey())||'null'); if(raw) roomFocusState=Object.assign({running:false,accumMs:0,startedAt:0},raw); }catch(_){}
  roomFocusState.loaded=true;
}
function roomFocusElapsedMs(){ const s=roomFocusState; let ms=s.accumMs||0; if(s.running&&s.startedAt) ms+=Math.max(0,Date.now()-s.startedAt); return ms; }
function roomFocusPersist(){ try{ localStorage.setItem(roomFocusKey(),JSON.stringify({running:roomFocusState.running,accumMs:roomFocusState.accumMs,startedAt:roomFocusState.startedAt})); }catch(_){} }
function roomFocusTickUI(){
  const el=$('room-personal-clock'); if(el) el.textContent=focusFmt(roomFocusElapsedMs());
  const st=$('room-personal-state'); if(st) st.textContent=roomFocusState.running?'Çalışıyor':'Duraklatıldı';
  const rb=$('room-board-timer'), rt=$('room-board-count'), rb2=$('room-board-timer2'), rbs=$('room-board-state');
  const room=roomList.find(r=>r.id===roomCurrent)||{};
  if(rb||rb2){ const base=(room.timer_accum_seconds||0)*1000; const extra=(room.timer_running&&room.timer_started_at)?Math.max(0,Date.now()-new Date(room.timer_started_at).getTime()):0; const txt=focusFmt(base+extra); if(rb) rb.textContent=txt; if(rb2) rb2.textContent=txt; }
  if(rt){ const n=Object.values(roomMembers).filter(m=>m.studying).length; rt.textContent=n+' kişi'; } if(rbs){ rbs.textContent=room.timer_running?'● Çalışıyor':'○ Bekliyor'; }
}
function roomFocusStartTick(){ if(roomFocusTimerInt) return; roomFocusTimerInt=setInterval(roomFocusTickUI,500); roomFocusTickUI(); }
function roomFocusStopTick(){ if(roomFocusTimerInt){clearInterval(roomFocusTimerInt);roomFocusTimerInt=null;} }
function roomFocusStart(){ roomFocusLoad(); if(roomFocusState.running) return toast('Kişisel kronometren zaten çalışıyor.'); roomFocusState.running=true; roomFocusState.startedAt=Date.now(); roomFocusPersist(); roomFocusStartTick(); roomHeartbeat(); if(activeTab==='rooms') renderApp(); }
function roomFocusPause(){ roomFocusLoad(); if(!roomFocusState.running) return; roomFocusState.accumMs=roomFocusElapsedMs(); roomFocusState.running=false; roomFocusState.startedAt=0; roomFocusPersist(); roomFocusStopTick(); roomHeartbeat(); if(activeTab==='rooms') renderApp(); }
async function roomFocusFinishAndLeave(){
  roomFocusLoad();
  const sec=Math.round(roomFocusElapsedMs()/1000);
  roomFocusState.accumMs=roomFocusElapsedMs(); roomFocusState.running=false; roomFocusState.startedAt=0;
  roomFocusPersist(); roomFocusStopTick();
  if(roomCurrent&&sec>0){
    try{ const r=await sbClient.rpc('room_add_focus',{p_room:roomCurrent,p_seconds:sec}); if(r&&r.error) throw r.error;
      const m=roomMembers[socUid()]; if(m) m.total_focus_seconds=(m.total_focus_seconds||0)+sec;
    }catch(e){
      try{ await sbClient.from('study_room_members').update({total_focus_seconds:((roomMembers[socUid()]&&roomMembers[socUid()].total_focus_seconds)||0)+sec,studying:false,last_heartbeat:new Date().toISOString()}).eq('room_id',roomCurrent).eq('user_id',socUid()); }catch(_){}
    }
  }
  if(sec>0) toast('Bu sınıfta '+focusFmt(sec*1000)+' çalıştın. Süre toplamına eklendi.');
  return sec;
}
async function roomTimerCmd(action){
  if(!roomCurrent) return;
  const room=roomList.find(x=>x.id===roomCurrent)||{};
  if(room.owner_id!==socUid()) return toast('Ortak süreyi yalnızca hoca/sahip başlatabilir.');
  const cur=roomList.find(x=>x.id===roomCurrent);
  const applyLocal=(started)=>{
    if(!cur) return;
    if(action==='start'){ cur.timer_running=true; cur.timer_started_at=new Date().toISOString(); }
    else if(action==='pause'){ const extra=cur.timer_started_at?Math.max(0,Math.round((Date.now()-new Date(cur.timer_started_at).getTime())/1000)):0; cur.timer_accum_seconds=(cur.timer_accum_seconds||0)+extra; cur.timer_running=false; cur.timer_started_at=null; }
    else if(action==='finish'){ const extra=cur.timer_running&&cur.timer_started_at?Math.max(0,Math.round((Date.now()-new Date(cur.timer_started_at).getTime())/1000)):0; const fin=(cur.timer_accum_seconds||0)+extra; cur.timer_accum_seconds=0; cur.timer_running=false; cur.timer_started_at=null; toast('Ortak süre bitirildi: '+focusFmt(fin*1000)); return fin; }
  };
  try{ const r=await sbClient.rpc('room_timer_control',{p_room:roomCurrent,p_action:action});
    if(r&&r.error) throw r.error;
    if(cur&&r.data){ if('timer_running' in r.data) cur.timer_running=r.data.timer_running; else if('running' in r.data) cur.timer_running=r.data.running;
      if('timer_started_at' in r.data) cur.timer_started_at=r.data.timer_started_at; else if('started_at' in r.data) cur.timer_started_at=r.data.started_at;
      if('timer_accum_seconds' in r.data) cur.timer_accum_seconds=r.data.timer_accum_seconds; else if('accum_seconds' in r.data) cur.timer_accum_seconds=r.data.accum_seconds;
    }
    if(action==='finish') toast('Ortak süre bitirildi: '+focusFmt(((r.data&&r.data.finished_seconds)||0)*1000));
    else toast(action==='start'?'Ortak süre başladı — tüm sınıf görüyor.':'Ortak süre duraklatıldı.');
  }catch(e){
    const m=(e&&e.message)||'';
    if(/only_owner/.test(m)){ toast('Ortak süreyi yalnızca hoca/sahip başlatabilir.'); return; }
    /* RPC yoksa/hataliysa dogrudan sahip guncellemesi (RLS: yalnizca sahip) */
    try{
      const c2=roomList.find(x=>x.id===roomCurrent)||{}; const extra=c2.timer_running&&c2.timer_started_at?Math.max(0,Math.round((Date.now()-new Date(c2.timer_started_at).getTime())/1000)):0;
      let upd=null;
      if(action==='start') upd={timer_running:true,timer_started_at:new Date().toISOString()};
      else if(action==='pause') upd={timer_running:false,timer_started_at:null,timer_accum_seconds:(c2.timer_accum_seconds||0)+extra};
      else if(action==='finish') upd={timer_running:false,timer_started_at:null,timer_accum_seconds:0};
      if(!upd) return;
      const {error:uerr}=await sbClient.from('study_rooms').update(upd).eq('id',roomCurrent).eq('owner_id',socUid());
      if(uerr) throw uerr;
      Object.assign(c2,upd);
      toast(action==='start'?'Ortak süre başladı — tüm sınıf görüyor.':(action==='finish'?'Ortak süre bitirildi.':'Ortak süre duraklatıldı.'));
    }catch(e2){ toast('Ortak süre çalıştırılamadı: '+roomErrText(e2||e)+' (fix2 migration calistirildi mi?)'); return; }
  }
  roomFocusTickUI();
  try{ const {data:fr}=await sbClient.from('study_rooms').select('timer_running,timer_started_at,timer_accum_seconds,announcement,goal').eq('id',roomCurrent).maybeSingle(); if(fr){ const c2=roomList.find(x=>x.id===roomCurrent); if(c2) Object.assign(c2,fr); } }catch(_){}
  roomFocusTickUI();
  if(activeTab==='rooms') renderApp();
}
async function roomWriteBoard(){
  const ann=((($('room-board-input')||{}).value||'')).trim().slice(0,500);
  const goal=((($('room-board-goal-input')||{}).value||'')).trim().slice(0,160);
  const room=roomList.find(x=>x.id===roomCurrent)||{};
  if(room.owner_id!==socUid()) return toast('Tahtaya yalnızca hoca/sahip yazabilir.');
  try{ const r=await sbClient.rpc('update_virtual_room',{p_room:roomCurrent,p_description:null,p_announcement:ann||null,p_goal:goal||null,p_password:null});
    if(r&&r.error) throw r.error;
    const cur=roomList.find(x=>x.id===roomCurrent); if(cur){ cur.announcement=ann; cur.goal=goal; }
    toast('Tahtaya yazıldı — herkes görüyor.'); renderApp();
  }catch(e){ toast('Tahtaya yazılamadı: '+roomErrText(e)); }
}
async function roomLoadMsgs(){
  if(!roomCurrent) return;
  try{ const {data,error}=await sbClient.from('study_room_messages').select('*').eq('room_id',roomCurrent).order('created_at',{ascending:true}).limit(100);
    if(error){ try{ const r2=await sbClient.from('study_room_messages').select('*').eq('room_id',roomCurrent).order('created_at',{ascending:true}).limit(100); if(!r2.error&&Array.isArray(r2.data)){ roomMsgs=r2.data; await socLoadProfiles(roomMsgs.map(m=>m.sender_id)); } }catch(_){} } else if(Array.isArray(data)){ roomMsgs=data; await socLoadProfiles(roomMsgs.map(m=>m.sender_id)); }
  }catch(_){}
  if(activeTab==='rooms') renderApp();
}
let roomLivePollInt=null;
function roomLivePoll(){
  if(roomLivePollInt||!roomCurrent) return;
  roomLivePollInt=setInterval(async()=>{
    try{
      if(activeTab!=='rooms'||!roomCurrent){ return; }
      /* Tahta + oda durumu yedegi: kanal gecikse bile en fazla birkac sn icinde guncellenir */
      const cur=roomList.find(r=>r.id===roomCurrent);
      const {data}=await sbClient.from('study_rooms').select('*').eq('id',roomCurrent).maybeSingle();
      if(data&&cur){ const changed=(cur.announcement||'')!==(data.announcement||'')||(cur.goal||'')!==(data.goal||'')||!!cur.timer_running!==!!data.timer_running; Object.assign(cur,data); if(changed&&activeTab==='rooms') renderApp(); }
      /* Sohbet yedegi: son 30 mesaj listeyle karsilastirilir, eksik varsa tamamlanir */
      const {data:msgs}=await sbClient.from('study_room_messages').select('*').eq('room_id',roomCurrent).order('created_at',{ascending:true}).limit(60);
      if(Array.isArray(msgs)&&msgs.length){ const have=new Set(roomMsgs.map(x=>x.id)); const add=msgs.filter(m=>!have.has(m.id)); if(add.length){ roomMsgs=roomMsgs.concat(add).sort((a,b)=>new Date(a.created_at)-new Date(b.created_at)); if(activeTab==='rooms') renderApp(); } }
    }catch(_){}
  },3000);
}
function roomWatchMsgs(){
  roomLivePoll();
  const key='roomwatch_'+(roomCurrent||'')+'_'+socUid();
  if(roomMsgChan&&roomMsgChan.__vcKey===key) return;
  try{ if(roomMsgChan){ try{ sbClient.removeChannel(roomMsgChan); }catch(_){} roomMsgChan=null; } }catch(_){}
  if(!socUid()||!roomCurrent) return;
  try{ const ch=sbClient.channel(key,{config:{broadcast:{self:false}}})
    .on('postgres_changes',{event:'INSERT',schema:'public',table:'study_room_messages',filter:'room_id=eq.'+roomCurrent},async(p)=>{
      const m=p&&p.new; if(!m||m.room_id!==roomCurrent) return;
      if(roomMsgs.some(x=>x.id===m.id)) return;
      roomMsgs.push(m); await socLoadProfiles([m.sender_id]);
      if(activeTab==='rooms'){ const w=$('room-chat-msgs'); const pr=socProfiles[m.sender_id]; if(w&&pr){ const d=document.createElement('div'); d.className='rc-msg '+(m.sender_id===socUid()?'me':''); d.innerHTML=`<span class="rc-msg-who">${esc(socName(pr))}${typeof socRoleBadge==='function'?socRoleBadge(m.sender_id):''} · ${socFmtMsgTime(m.created_at)}</span><span>${esc(m.content||'')}</span>`; w.appendChild(d); w.scrollTop=w.scrollHeight; } else renderApp(); }
    })
    .on('postgres_changes',{event:'UPDATE',schema:'public',table:'study_rooms',filter:'id=eq.'+roomCurrent},(p)=>{
      const row=p&&p.new; if(!row||row.id!==roomCurrent) return;
      const room=roomList.find(r=>r.id===roomCurrent); if(room) Object.assign(room,row);
      if(activeTab==='rooms') renderApp();
    })
    .subscribe((st)=>{ if(st==='CHANNEL_ERROR'||st==='TIMED_OUT'){ try{ sbClient.removeChannel(ch); }catch(_){} if(roomMsgChan===ch) roomMsgChan=null; setTimeout(()=>roomWatchMsgs(),1500); } });
    ch.__vcKey=key; roomMsgChan=ch;
  }catch(_){ try{ roomMsgChan=sbClient.channel(key); }catch(__){} }
}
async function roomSendMsg(){
  const inp=$('room-chat-input'); if(!inp||!inp.value.trim()||!roomCurrent) return;
  const txt=inp.value.trim(); inp.value='';
  try{
    const okm=await roomEnsureMember();
    if(!okm) throw new Error('not_member');
    let sent=false;
    try{ const r=await sbClient.rpc('send_room_message',{p_room:roomCurrent,p_content:txt});
      if(r&&r.error) throw r.error; sent=true;
    }catch(rerr){
      /* Yedek: dogrudan insert (uyeyse RLS izin verir) */
      const ins=await sbClient.from('study_room_messages').insert({room_id:roomCurrent,sender_id:socUid(),content:txt});
      if(ins&&ins.error) throw ins.error; sent=true;
    }
    if(sent){ const mine={id:'local_'+Date.now(),room_id:roomCurrent,sender_id:socUid(),content:txt,created_at:new Date().toISOString()}; roomMsgs.push(mine); if(activeTab==='rooms') renderApp(); setTimeout(()=>roomLoadMsgs(),350); }
  }catch(e){ toast('Mesaj gönderilemedi: '+roomErrText(e)+' (üyelik gerekli)'); inp.value=txt; }
}
function roomToggleChat(){ roomChatOpen=!roomChatOpen; renderApp(); if(roomChatOpen) roomLoadMsgs(); }
async function roomReloadMembers(){
  try{ const {data,error}=await sbClient.from('study_room_members').select('*').eq('room_id',roomCurrent).limit(200);
    if(error){ window.__vcReloadErr=(error.message||'reload hata')+' kod:'+(error.code||''); return false; }
    if(Array.isArray(data)){ roomMembers={}; data.forEach(m=>roomMembers[m.user_id]=m); try{ await socLoadProfiles(Object.keys(roomMembers)); }catch(_){} return true; }
  }catch(e){ window.__vcReloadErr=(e&&e.message)||'reload istisna'; }
  return false;
}
async function roomEnsureMember(){
  if(!roomCurrent||!socUid()) return false;
  if(roomMembers[socUid()]) return true;
  const room=roomList.find(r=>r.id===roomCurrent)||{};
  let joined=false;
  try{ const jr=await sbClient.rpc('join_virtual_room',{p_room:roomCurrent,p_password:null});
    if(!(jr&&jr.error)) joined=true; else window.__vcJoinErr=(jr.error.message||'virtual hata');
  }catch(e){ window.__vcJoinErr=(e&&e.message)||'virtual istisna'; }
  if(!joined){ try{ const jr2=await sbClient.rpc('join_study_room',{p_room:roomCurrent}); if(!(jr2&&jr2.error)) joined=true; else window.__vcJoinErr2=(jr2.error.message||'study hata'); }catch(e){ window.__vcJoinErr2=(e&&e.message)||'study istisna'; } }
  if(!joined){
    try{ const ins=await sbClient.from('study_room_members').insert({room_id:roomCurrent,user_id:socUid(),role:(room.owner_id===socUid()?'owner':'member'),studying:false,last_heartbeat:new Date().toISOString()});
      if(ins&&!ins.error) joined=true;
      else if(ins&&ins.error&&ins.error.code==='23505') joined=true; else if(ins&&ins.error) window.__vcJoinErr3=(ins.error.message||'insert hata')+' kod:'+(ins.error.code||'');
    }catch(_){}
  }
  if(joined){ await roomReloadMembers(); }
  if(!roomMembers[socUid()]){ await roomReloadMembers(); if(joined&&!roomMembers[socUid()]){ /* gecici: gercek kayit DB'de, liste RLS'si gecici bos dondu */ } }
  if(joined&&!roomMembers[socUid()]){
    /* Katilma RPC'si basarili ama liste gec dondu: uyeligi yerel kabul et (koltuk atama gercek kaydi dogrular) */
    roomMembers[socUid()]={user_id:socUid(),room_id:roomCurrent,role:(room.owner_id===socUid()?'owner':'member'),seat_number:(room.owner_id===socUid()?0:null),studying:false,total_focus_seconds:0,last_heartbeat:new Date().toISOString()};
  }
  return !!roomMembers[socUid()];
}
async function roomJoinClassroom(){
  if(!roomCurrent) return;
  const ok=await roomEnsureMember();
  if(!ok) return toast('Katılamadın: '+((window.__vcJoinErr||'')+' | '+(window.__vcJoinErr2||'')+' | '+(window.__vcJoinErr3||'')+' | '+(window.__vcReloadErr||'bilinmeyen')));
  roomHeartbeatStart(); roomFocusLoad();
  const _mySeat=roomMembers[socUid()]&&roomMembers[socUid()].seat_number;
  await roomReloadMembers();
  if(_mySeat!=null&&roomMembers[socUid()]&&roomMembers[socUid()].seat_number==null) roomMembers[socUid()].seat_number=_mySeat;
  roomAutoSeat(); roomWatchMsgs(); roomLoadMsgs();
  if(activeTab==='rooms') renderApp();
  toast('Sınıfa katıldın.');
}
async function roomAssignSeat(seat,silent){
  if(!roomCurrent) return;
  const ok=await roomEnsureMember();
  if(!ok&&!silent) return toast('Koltuğa oturabilmek için önce sınıfa katılmalısın.');
  /* Dolu koltuk kontrolu (istemci) + RPC; ayrica dogrudan update yedegi */
  const taken=Object.values(roomMembers).find(m=>m.seat_number===seat&&m.user_id!==socUid());
  if(taken){ if(!silent) toast('Bu koltuk dolu — başka bir koltuğa otur.'); try{ const {data}=await sbClient.from('study_room_members').select('*').eq('room_id',roomCurrent).limit(200); roomMembers={}; (data||[]).forEach(m=>roomMembers[m.user_id]=m); }catch(_){} if(activeTab==='rooms') renderApp(); return; }
  try{ const r=await sbClient.rpc('assign_room_seat',{p_room:roomCurrent,p_seat:seat});
    if(r&&r.error) throw r.error;
  }catch(e){
    const m=(e&&e.message)||'';
    if(/seat_taken/.test(m)){ if(!silent) toast('Bu koltuk dolu — başka bir koltuğa otur.'); return; }
    /* Yedek: dogrudan koltuk guncelleme (RLS yalnizca kendi satirina izin verir; unique index korur) */
    try{
      const up=await sbClient.from('study_room_members').update({seat_number:seat,last_heartbeat:new Date().toISOString()}).eq('room_id',roomCurrent).eq('user_id',socUid());
      if(up&&up.error) throw up.error;
      const {data:chk}=await sbClient.from('study_room_members').select('user_id,seat_number').eq('room_id',roomCurrent).eq('user_id',socUid()).maybeSingle();
      if(!chk||chk.seat_number!==seat) throw new Error('seat_not_saved');
    }catch(e2){ if(!silent) toast('Koltuğa oturulamadı: '+roomErrText(e2)+' (fix2 migration gerekli olabilir)'); return; }
  }
  if(roomMembers[socUid()]) roomMembers[socUid()].seat_number=seat;
  else { roomMembers[socUid()]={user_id:socUid(),room_id:roomCurrent,seat_number:seat,studying:false,total_focus_seconds:0}; }
  if(!silent) toast(seat===0?'Hoca masasına oturdun.':seat+'. sıraya oturdun.');
  if(activeTab==='rooms') renderApp();
  { const _mine=roomMembers[socUid()]; try{ const {data}=await sbClient.from('study_room_members').select('*').eq('room_id',roomCurrent).limit(200); if(Array.isArray(data)&&data.length){ roomMembers={}; data.forEach(m=>roomMembers[m.user_id]=m); } }catch(_){}
    if(_mine&&!roomMembers[socUid()]) roomMembers[socUid()]=_mine;
    else if(_mine&&roomMembers[socUid()]&&roomMembers[socUid()].seat_number==null) roomMembers[socUid()].seat_number=_mine.seat_number;
    if(activeTab==='rooms') renderApp(); }
}
async function roomAutoSeat(){
  if(!roomCurrent||!roomMembers[socUid()]) return;
  if(roomMembers[socUid()].seat_number) return;
  const used=new Set(Object.values(roomMembers).map(m=>m.seat_number).filter(Boolean));
  for(let i=1;i<=12;i++){ if(!used.has(i)){ await roomAssignSeat(i,true); break; } }
}
async function roomLoadCounts(){
  if(!socUid()) return;
  try{ const {data}=await sbClient.from('study_room_members').select('room_id').limit(1000);
    roomCounts={}; (data||[]).forEach(r=>{ roomCounts[r.room_id]=(roomCounts[r.room_id]||0)+1; }); }catch(_){}
}
function roomOpenCreate(){
  const lessonOpts=ROOM_LESSONS.map(l=>`<option value="${l}">${l}</option>`).join('');
  openModal(`<h3 style="color:#fff;margin-bottom:12px">Yeni Sanal Sınıf</h3>
  <label class="rc-lbl">Sınıf adı</label><input class="hm-in" id="room-name" placeholder="örn: TYT Matematik Çalışma Odası" maxlength="60" style="margin-bottom:10px">
  <label class="rc-lbl">Ders</label><select class="hm-in" id="room-lesson" style="margin-bottom:10px">${lessonOpts}</select>
  <label class="rc-lbl">Konu (isteğe bağlı)</label><input class="hm-in" id="room-topic" placeholder="örn: Üslü Sayılar" maxlength="80" style="margin-bottom:10px">
  <label class="rc-lbl">Hedef (isteğe bağlı)</label><input class="hm-in" id="room-goal" placeholder="örn: Bugün 50 soru çözmek" maxlength="120" style="margin-bottom:10px">
  <label class="rc-lbl">Açıklama</label><input class="hm-in" id="room-desc" placeholder="Sınıf hakkında kısa açıklama" maxlength="300" style="margin-bottom:10px">
  <label style="display:flex;gap:8px;align-items:center;font-size:13px;font-weight:700;margin-bottom:10px"><input type="checkbox" id="room-public" checked onchange="document.getElementById('room-pwd-wrap').style.display=this.checked?'none':'block'" style="width:20px;height:20px"> Herkese açık sınıf</label>
  <div id="room-pwd-wrap" style="display:none;margin-bottom:10px"><label class="rc-lbl">Özel sınıf şifresi (en az 4 karakter)</label><input class="hm-in" id="room-password" type="password" placeholder="Şifre belirle" maxlength="40"></div>
  <button class="hm-btn fill" style="width:100%" onclick="roomCreate()">Sınıfı Oluştur</button>
  <p style="color:var(--mu);font-size:11px;margin-top:8px">Kapasite 12 kişi · oda kodu otomatik verilir · oluşturan 1. sıraya oturur.</p>`);
}
async function roomJoinPrivate(id){
  const pwd=prompt('Bu sınıf özel. Katılmak için oda şifresini gir (yoksa sahibin davetini bekle):');
  if(pwd) return roomJoin(id,true,{password:pwd});
  return toast('Şifre girilmedi. Özel sınıflara yalnızca şifre/davet ile girilir.');
}
async function roomJoinByCode(){
  const code=((($('room-join-code')||{}).value||'')).trim().toUpperCase();
  if(code.length<4) return toast('Geçerli bir oda kodu gir (8 karakter).');
  try{ const r=await sbClient.rpc('join_room_by_code',{p_code:code,p_password:null});
    if(r&&r.error) throw r.error;
    toast('Kodla sınıfa katıldın.'); roomHeartbeatStart(); roomOpen(r.data);
  }catch(e){
    const m=(e&&e.message)||'';
    if(/wrong_password/.test(m)){ const pwd=prompt('Bu sınıf şifreli. Oda şifresini gir:'); if(pwd){ try{ const r2=await sbClient.rpc('join_room_by_code',{p_code:code,p_password:pwd}); if(r2&&r2.error) throw r2.error; toast('Sınıfa katıldın.'); roomHeartbeatStart(); roomOpen(r2.data); }catch(e2){ toast('Katılım reddedildi: '+roomErrText(e2)); } } return; }
    toast('Kodla katılınamadı: '+roomErrText(e));
  }
}
function roomCopyCode(code){ try{ navigator.clipboard.writeText(code).then(()=>toast('Oda kodu kopyalandı: '+code)); }catch(_){ toast('Oda kodu: '+code); } }
async function roomUpdateMeta(){
  const desc=(($('room-upd-desc')||{}).value||'').trim().slice(0,300);
  const ann=(($('room-upd-ann')||{}).value||'').trim().slice(0,300);
  const goal=(($('room-upd-goal')||{}).value||'').trim().slice(0,160);
  const pwd=((($('room-upd-pwd')||{}).value||'')).trim();
  try{ const r=await sbClient.rpc('update_virtual_room',{p_room:roomCurrent,p_description:desc||null,p_announcement:ann||null,p_goal:goal||null,p_password:pwd||null});
    if(r&&r.error) throw r.error;
    const room=roomList.find(x=>x.id===roomCurrent); if(room){ if(desc)room.description=desc; if(ann)room.announcement=ann; if(goal)room.goal=goal; }
    toast('Sınıf güncellendi.'); renderApp();
  }catch(e){ toast('Güncellenemedi: '+roomErrText(e)); }
}
async function roomInviteMember(uid){
  try{ const r=await sbClient.rpc('invite_room_member',{p_room:roomCurrent,p_user:uid});
    if(r&&r.error) throw r.error;
    toast('Davet gönderildi (üye sınıfa eklendi, bildirim iletildi).'); roomOpen(roomCurrent);
  }catch(e){ toast('Davet gönderilemedi: '+roomErrText(e)); }
}
async function roomKickMember(uid){
  try{ const r=await sbClient.rpc('kick_room_member',{p_room:roomCurrent,p_user:uid});
    if(r&&r.error) throw r.error;
    delete roomMembers[uid]; toast('Üye çıkarıldı.'); renderApp();
  }catch(e){ toast('Üye çıkarılamadı: '+roomErrText(e)); }
}
async function roomTransferOwner(uid){
  if(!roomCurrent||!uid||uid===socUid()) return;
  const pr=socProfiles[uid]||{};
  if(!confirm((socName(pr)||'Bu kullanıcı')+' öğretmen (sınıf sahibi) yapılacak. Sen üye olacaksın. Emin misin?')) return;
  try{ const r=await sbClient.rpc('transfer_room_owner',{p_room:roomCurrent,p_new_owner:uid});
    if(r&&r.error) throw r.error;
    const room=roomList.find(x=>x.id===roomCurrent); if(room) room.owner_id=uid;
    roomMembers[uid]&& (roomMembers[uid].role='owner');
    if(roomMembers[socUid()]){ roomMembers[socUid()].role='member'; if(roomMembers[socUid()].seat_number===0) roomMembers[socUid()].seat_number=null; }
    toast('Öğretmenlik devredildi.'); if(activeTab==='rooms') renderApp();
  }catch(e){ toast('Devredilemedi: '+roomErrText(e)+' (transfer_room_owner RPC gerekli olabilir)'); }
}


/* ===== Yoklama ===== */
let roomAttTimerInt=null;
async function roomAttendanceStart(){
  const room=roomList.find(x=>x.id===roomCurrent)||{};
  if(room.owner_id!==socUid()) return toast('Yoklamayı yalnızca hoca/sahip alabilir.');
  try{ const r=await sbClient.rpc('room_attendance_start',{p_room:roomCurrent});
    if(r&&r.error) throw r.error;
    Object.values(roomMembers).forEach(m=>{ m.attendance_request_at=(r.data||new Date().toISOString()); m.attendance_present=null; m.attendance_answered_at=null; });
    toast('Yoklama başladı — üyelere soru gitti, 10 saniye.');
  }catch(e){ toast('Yoklama başlatılamadı: '+roomErrText(e)+' (fix3 migration gerekli olabilir)'); }
  if(activeTab==='rooms') renderApp(); roomAttendanceTickStart();
}
async function roomAttendanceAsk(uid){
  const room=roomList.find(x=>x.id===roomCurrent)||{};
  if(room.owner_id!==socUid()) return;
  const t=new Date().toISOString();
  try{ await sbClient.from('study_room_members').update({attendance_request_at:t,attendance_present:null,attendance_answered_at:null}).eq('room_id',roomCurrent).eq('user_id',uid); }catch(_){}
  if(roomMembers[uid]){ roomMembers[uid].attendance_request_at=t; roomMembers[uid].attendance_present=null; }
  toast('Kişiye soru gönderildi (10 sn).'); if(activeTab==='rooms') renderApp(); roomAttendanceTickStart();
}
async function roomAttendanceAnswer(present){
  try{ const r=await sbClient.rpc('room_attendance_answer',{p_room:roomCurrent,p_present:!!present});
    if(r&&r.error) throw r.error;
    if(roomMembers[socUid()]){ roomMembers[socUid()].attendance_present=!!present; roomMembers[socUid()].attendance_answered_at=new Date().toISOString(); }
    toast(present?'✔ Yoklamada işaretlendin.':'✘ Yoklama dışı işaretlendin.');
  }catch(e){
    /* Yedek: dogrudan cevap (10 sn penceresi istemcide) */
    try{ await sbClient.from('study_room_members').update({attendance_present:!!present,attendance_answered_at:new Date().toISOString()}).eq('room_id',roomCurrent).eq('user_id',socUid()); if(roomMembers[socUid()]) roomMembers[socUid()].attendance_present=!!present; toast(present?'✔ Yoklamada işaretlendin.':'✘ Yoklama dışı işaretlendin.'); }
    catch(_){ toast('Cevap kaydedilemedi: '+roomErrText(e)); }
  }
  if(activeTab==='rooms') renderApp();
}
function roomAttendanceTickUI(){
  const c=$('vc-att-card'); const leftEl=$('vc-att-left');
  const me=roomMembers[socUid()];
  if(c&&me&&me.attendance_request_at){
    const left=Math.max(0,Math.ceil((new Date(me.attendance_request_at).getTime()+10000-Date.now())/1000));
    if(leftEl) leftEl.textContent=left+' sn';
    if(left<=0&&me.attendance_present===null){ c.innerHTML='<b>Yoklama süresi doldu.</b> Öğretmene ✘ olarak görüneceksin.'; me.attendance_present=false; }
  }
  document.querySelectorAll('.vc-att-row').forEach(()=>{});
}
function roomAttendanceTickStart(){ if(roomAttTimerInt) return; roomAttTimerInt=setInterval(()=>{ roomAttendanceTickUI(); },500); }
function roomAttendanceTickStop(){ if(roomAttTimerInt){ clearInterval(roomAttTimerInt); roomAttTimerInt=null; } }
