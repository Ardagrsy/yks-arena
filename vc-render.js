function roomLessonOf(r){ return r.subject||'Diğer'; }
function renderRoomsListPage(){
  roomSubscribe(); roomLoadCounts();
  const lessons=['Tüm Dersler',...ROOM_LESSONS];
  const filtered=roomList.filter(r=>{
    if(roomLessonFilter&&roomLessonFilter!=='Tüm Dersler'&&roomLessonOf(r)!==roomLessonFilter&&!(roomLessonOf(r)||'').toLocaleLowerCase('tr').includes(roomLessonFilter.toLocaleLowerCase('tr').replace(/^tyt |^ayt /,''))) return false;
    if(roomSearchQuery&&!(r.name||'').toLocaleLowerCase('tr').includes(roomSearchQuery.toLocaleLowerCase('tr'))) return false;
    return true;
  });
  const cards=filtered.length?filtered.map(r=>{
    const cnt=roomCounts[r.id]||0, full=cnt>=12;
    const owner=socProfiles[r.owner_id]||{id:r.owner_id,display_name:'Sahip',username:''};
    return `<div class="vc-card ${full?'full':''}">
      ${socAvatar(owner,44)}
      <div class="vc-card-top"><b>${esc(r.name)}</b><span class="vc-badge ${r.is_public?'open':'private'}">${r.is_public?'Açık':'Özel'}</span></div>
      <div class="vc-sub">${esc(roomLessonOf(r))}${r.topic?' · '+esc(r.topic):''} · Sahip: @${esc(owner.username||'kullanıcı')}</div>
      ${r.description?`<div class="vc-sub">${esc(r.description)}</div>`:''}
      <div class="vc-cap"><span>${cnt}/12 dolu · ${Math.max(0,12-cnt)} boş sıra</span><span class="vc-bar"><i style="width:${Math.round(cnt/12*100)}%"></i></span></div>
      <button class="hm-btn ${full?'':'fill'}" ${full?'disabled':''} onclick="roomOpen('${r.id}')">${full?'Sınıf Dolu (12/12)':'Sınıfa Gir'}</button>
      ${r.owner_id===socUid()?`<button class="soc-btn danger" style="margin-top:8px;width:100%" onclick="roomDeleteClass('${r.id}')">🗑 Sınıfı Sil / Kapat</button>`:''}
    </div>`;
  }).join(''):'<div class="hm-empty">Arama/filtreye uygun sınıf yok. Yeni sınıf oluşturmayı deneyebilirsin.</div>';
  return `<div class="hm"><div class="league-top"><div class="league-icon-big">${ICN.users?ICN.users.replace('<svg','<svg style="width:30px;height:30px;color:#fff"'):''}</div><div class="league-title-main">SANAL SINIFLAR</div><div class="league-sub-main">Birlikte ders çalışılan 12 kişilik sınıflar</div></div>
  ${roomErr?`<div class="hm-card ya2-card"><div class="hm-empty">${esc(roomErr)}</div></div>`:''}
  <div class="vc-tools">
    <input class="hm-in" id="room-search" placeholder="Sınıf adına göre ara" maxlength="60" value="${esc(roomSearchQuery)}" oninput="roomSearchQuery=this.value;renderApp()" onkeydown="if(event.key==='Enter')renderApp()">
    <select class="hm-in" id="room-filter" onchange="roomLessonFilter=this.value;renderApp()">${lessons.map(l=>`<option ${roomLessonFilter===l?'selected':''} value="${l}">${l}</option>`).join('')}</select>
    <div class="vc-code-row"><input class="hm-in" id="room-join-code" placeholder="Oda kodu ile katıl (örn: A1B2C3D4)" maxlength="12" style="text-transform:uppercase"><button class="hm-btn fill" onclick="roomJoinByCode()">Kodla Katıl</button></div>
    <button class="hm-btn fill" onclick="roomOpenCreate()">+ Yeni Sınıf Oluştur</button>
  </div>
  <div class="vc-grid">${cards}</div>
  <div class="hm-card ya2-card"><div class="hm-h">Nasıl çalışır <span>12 sıra</span></div><div class="hm-empty">Sınıfa girince boş sıraya tıklayarak oturabilirsin. Tahtada ortak süre ve duyuru görünür; alttaki sohbet yalnızca sınıf üyelerine açıktır.</div></div></div>`;
}
function vcSeatHtml(n,seatOf,me,owner){
  const m=seatOf[n];
  const label=n===0?'ÖĞR':'Sıra '+n;
  if(m&&m.user_id!==socUid()){
    const p=socProfiles[m.user_id]||{id:m.user_id,display_name:'Oyuncu'};
    const active=m.last_heartbeat&&(Date.now()-new Date(m.last_heartbeat).getTime()<90000);
    return `<div class="vc-seat occupied ${n===0?'teacher':''}" title="${esc(socName(p))}"><span class="vc-seat-no">${label}</span>${socAvatar(p,46)}<span class="vc-seat-name">${esc(socName(p).split(' ')[0])}</span><span class="vc-seat-state ${m.studying&&active?'on':''}">${n===0?'Hoca':(m.studying?'Çalışıyor':'Bekliyor')}</span>${owner&&n!==0?`<button class="soc-btn danger vc-kick" onclick="roomKickMember('${m.user_id}')">Çıkar</button>`:''}</div>`;
  }
  if(m&&m.user_id===socUid()) return `<button class="vc-seat mine ${n===0?'teacher':''}" onclick="roomAssignSeat(${n},true)"><span class="vc-seat-no">${label}</span>${socAvatar(socProfiles[m.user_id]||currentProfile,46)}<span class="vc-seat-name">Sen${n===0?' (Hoca)':''}</span><span class="vc-seat-state ${roomFocusState.running?'on':''}">${roomFocusState.running?'Çalışıyorsun':'Oturuyorsun'} · ${focusFmt(roomFocusElapsedMs())}</span></button>`;
  return `<button class="vc-seat empty ${n===0?'teacher empty-teacher':''}" ${socUid()?'':'disabled'} onclick="roomAssignSeat(${n},false)"><span class="vc-seat-no">${label}</span><span class="vc-empty-ic">${n===0?'🎓':'+'}</span><span class="vc-seat-name">${n===0?'Hoca Masası':'Boş sıra'}</span><span class="vc-seat-state">${socUid()?'Oturmak için dokun':'Giriş yapmalısın'}</span></button>`;
}
function vcBoardHud(room,studyingN){
  const sec=((room.timer_accum_seconds||0)+(room.timer_running&&room.timer_started_at?Math.max(0,Math.round((Date.now()-new Date(room.timer_started_at).getTime())/1000)):0));
  return sec;
}
function renderClassroomPage(){
  roomWatchMsgs();
  const room=roomList.find(r=>r.id===roomCurrent)||{};
  const members=Object.values(roomMembers);
  const me=roomMembers[socUid()];
  const owner=room.owner_id===socUid();
  const seatOf={}; members.forEach(m=>{ if(m.seat_number!==null&&m.seat_number!==undefined) seatOf[m.seat_number]=m; });
  const studyingN=members.filter(m=>m.studying).length;
  const boardSec=vcBoardHud(room,studyingN);
  const boardNote=(room.announcement||'').trim()||'Bugün birlikte odaklanıyoruz — hedefini yaz, süreni başlat, ders çalışmaya başla.';
  const boardGoal=(room.goal||'').trim();
  const allSeats=[...Array.from({length:12},(_,i)=>i+1)].map(n=>vcSeatHtml(n,seatOf,me,owner)).join('');
  const attReq=me&&me.attendance_request_at?new Date(me.attendance_request_at).getTime():0;
  const attLeft=attReq?Math.max(0,Math.ceil((attReq+10000-Date.now())/1000)):0;
  const attCard=(me&&attReq&&me.attendance_present===null&&attLeft>0)?`<div class="vc-att-card" id="vc-att-card"><b>Yoklama!</b> Buradayım mı? <span id="vc-att-left">${attLeft} sn</span><div class="vc-att-btns"><button class="hm-btn fill" onclick="roomAttendanceAnswer(true)">Evet, buradayım</button><button class="hm-btn" onclick="roomAttendanceAnswer(false)">Hayır</button></div></div>`:'';
  const attList=owner?`<div class="vc-att-list"><div class="vc-att-head"><b>Yoklama Listesi</b><button class="soc-btn ghost" onclick="roomAttendanceStart()">Yoklama Al</button></div>${members.length?members.map(m=>{const pr=socProfiles[m.user_id]||{id:m.user_id,display_name:'Oyuncu'};const asked=!!m.attendance_request_at;const left=asked?Math.max(0,Math.ceil((new Date(m.attendance_request_at).getTime()+10000-Date.now())/1000)):0;const mark=!asked?'—':(m.attendance_present===true?'<span class="vc-att-ok">✔</span>':(m.attendance_present===false?'<span class="vc-att-no">✘</span>':(left>0?'<span class="vc-att-wait">… '+left+' sn</span>':'<span class="vc-att-no">✘</span>')));return `<button class="vc-att-row" onclick="roomAttendanceAsk('${m.user_id}')">${socAvatar(pr,28)}<span>${esc(socName(pr))}</span><span class="vc-att-mark">${mark}</span></button>`}).join(''):'<div class="vc-sub">Üye yok.</div>'}<div class="vc-att-hint">Kullanıcı adına basarsan o kişiye tekrar “burada mısın?” sorusu açılır (10 sn).</div></div>`:'';
  const chatMsgs=roomMsgs.length?roomMsgs.map(m=>{const p=socProfiles[m.sender_id]||{id:m.sender_id,display_name:'Oyuncu'};return `<div class="rc-msg ${m.sender_id===socUid()?'me':''}"><span class="rc-msg-who">${esc(socName(p))} · ${socFmtMsgTime(m.created_at)}</span><span>${esc(m.content||'')}</span></div>`}).join(''):'<div class="hm-empty">Henüz mesaj yok. Sınıfa bir selam ver.</div>';
  return `<div class="vc-wrap">
  <div class="vc-smartboard" role="img" aria-label="Akıllı tahta">
    <div class="vc-sb-frame-top"><span class="vc-sb-dot live"></span><span class="vc-sb-title">AKILLI TAHTA</span><span class="vc-sb-lesson">${esc(roomLessonOf(room))}${room.topic?' · '+esc(room.topic):''}</span>${room.invite_code?`<button class="vc-sb-code" onclick="roomCopyCode('${esc(room.invite_code)}')" title="Kodu kopyala">Kod: ${esc(room.invite_code)} ⧉</button>`:''}</div>
    <div class="vc-board">
      <div class="vc-board-head"><div><b>${esc(room.name||'Sanal Sınıf')}</b><small>${room.is_public?'Herkese açık sınıf':'Özel sınıf'} · ${members.length}/12 kişi sınıfta</small></div>
      <div class="vc-board-stats">
        <div class="vc-stat"><small>ORTAK SÜRE</small><b class="vc-stat-num" id="room-board-timer">${focusFmt(boardSec*1000)}</b><span class="vc-stat-state" id="room-board-state">${room.timer_running?'● Çalışıyor':'○ Bekliyor'}</span></div>
        <div class="vc-stat"><small>ÇALIŞAN</small><b class="vc-stat-num" id="room-board-count">${studyingN} kişi</b><span class="vc-stat-state">şu an derste</span></div>
      </div></div>
      <div class="vc-board-writing">
        <div class="vc-board-note-label">📝 Hocanın tahtadaki yazısı — herkes görür</div>
        <div class="vc-board-note-text" id="room-board-note">${esc(boardNote)}</div>
        ${boardGoal?`<div class="vc-board-goal">🎯 ${esc(boardGoal)}</div>`:''}
      </div>
      ${owner?`<div class="vc-board-edit">
        <textarea id="room-board-input" class="vc-board-textarea" maxlength="500" rows="2" placeholder="Tahtaya yaz… Örn: Bugün Üslü Sayılar — sayfa 120’ye kadar çözüyoruz!">${esc(room.announcement||'')}</textarea>
        <div class="vc-board-edit-actions">
          <input id="room-board-goal-input" class="hm-in vc-board-goal-input" maxlength="160" placeholder="Hedef (isteğe bağlı) örn: 50 soru" value="${esc(room.goal||'')}">
          <button class="hm-btn fill" onclick="roomWriteBoard()">Tahtaya Yaz</button>
        </div>
        <div class="vc-board-hint">Yazdığın not anında tüm sınıfın tahtasında görünür.</div>
      </div>`:''}
    </div>
    <div class="vc-sb-tray"><span></span><span></span><span class="vc-marker pink"></span><span class="vc-marker blue"></span></div>
  </div>
  <div class="vc-desk-row"><div class="vc-desk-label">👩‍🏫 Öğretmen Masası</div><div class="vc-desk-seat">${vcSeatHtml(0,seatOf,me,owner)}</div></div>
  <div class="vc-userbar"><span><b>Kişisel süren:</b> <span id="room-personal-clock">${focusFmt(roomFocusElapsedMs())}</span> <span id="room-personal-state">${roomFocusState.running?'Çalışıyor':'Duraklatıldı'}</span></span><span>Genel kronometreden bağımsızdır.</span></div>
  <div class="vc-seats">${allSeats}</div>
  <div class="vc-actions">
    ${roomFocusState.running?`<button class="hm-btn fill" onclick="roomFocusPause()">Kişisel Süreyi Duraklat</button>`:`<button class="hm-btn fill" onclick="roomFocusStart()">Kişisel Süreyi Başlat</button>`}
    ${me?`<button class="hm-btn" onclick="roomAskLeave('${roomCurrent}')">Ayrıl</button>`:`<button class="hm-btn fill" onclick="roomJoinClassroom()">Katıl</button>`}
    ${owner?`<button class="hm-btn" style="border-color:rgba(255,92,108,.6);color:var(--no)" onclick="roomDeleteClass('${roomCurrent}')">🗑 Sınıfı Kapat / Sil</button>`:''}
  </div>
  ${owner?(room.timer_running?`<div class="vc-ownerbar"><span>⏱ Ortak süre çalışıyor: <b id="room-board-timer2">${focusFmt(boardSec*1000)}</b></span><button class="hm-btn" onclick="roomTimerCmd('pause')">Duraklat</button><button class="hm-btn" onclick="roomTimerCmd('finish')">Bitir</button></div>`:`<div class="vc-ownerbar"><span>⏱ Ortak ders süresi</span><button class="hm-btn fill" onclick="roomTimerCmd('start')">Ortak Süreyi Başlat (Hoca)</button></div>`):''}
  <div class="vc-statusline">${members.length}/12 dolu${!me?' · oturmak ve yazmak için önce Katıl’a bas':''}</div>
  ${attCard}${attList}
  <div class="vc-chat"><div class="vc-chat-head"><b>Sınıf Sohbeti</b><small>Yalnızca üyeler</small></div><div class="vc-chat-msgs" id="room-chat-msgs">${chatMsgs}</div>
  <div class="soc-search-row"><input class="hm-in" id="room-chat-input" placeholder="Sınıfa mesaj yaz..." maxlength="2000" onkeydown="if(event.key==='Enter')roomSendMsg()"><button class="hm-send" onclick="roomSendMsg()" aria-label="Gönder">${ICO.send||'➤'}</button></div></div>
  ${owner?`<details class="vc-manage"><summary>Sınıf Yönetimi</summary>
    <label class="rc-lbl">Açıklama</label><input class="hm-in" id="room-upd-desc" value="${esc(room.description||'')}" maxlength="300" style="margin-bottom:8px">
    <label class="rc-lbl">Yeni özel şifre (boş bırakırsan değişmez)</label><input class="hm-in" id="room-upd-pwd" type="password" maxlength="40" style="margin-bottom:10px">
    <div class="hm-btns"><button class="hm-btn fill" onclick="roomUpdateMeta()">Kaydet</button><button class="hm-btn" onclick="roomCloseRoom()">Kapat</button></div>
    <div class="ya2-sub">Üyeler — Çıkar / Öğretmen Yap</div>
    <div>${members.filter(m=>m.user_id!==socUid()).map(m=>{const pr=socProfiles[m.user_id]||{id:m.user_id,display_name:'Oyuncu'};return `<div class="vc-att-row" style="cursor:default"><span>${esc(socName(pr))}${socRoleBadge(m.user_id)}</span><span class="vc-att-mark"><button class="soc-btn danger" onclick="roomKickMember('${m.user_id}')">Çıkar</button> <button class="soc-btn ghost" onclick="roomTransferOwner('${m.user_id}')">Öğretmen Yap</button></span></div>`}).join('')||'<div class="vc-sub">Çıkarılacak üye yok.</div>'}</div>

    <div class="ya2-sub">Arkadaş Davet Et</div><div style="display:flex;gap:6px;flex-wrap:wrap">${socFriends.map(f=>{const p=socProfiles[f.id];return p?`<button class="soc-btn ghost" onclick="roomInviteMember('${p.id}')">${esc(socName(p))}</button>`:''}).join('')||'<span class="vc-sub">Arkadaş yok.</span>'}</div>
  </details>`:''}
  </div>`;
}
function roomIsOwner(roomId){
  var r=roomList.find(x=>x.id===roomId)||{};
  return r.owner_id===socUid() || (roomMembers[socUid()]&&roomMembers[socUid()].role==='owner');
}
async function roomDeleteClass(roomId){
  var room=roomList.find(x=>x.id===roomId)||{};
  if(!roomIsOwner(roomId)) return toast('Bu sınıfın sahibi değilsin; yalnızca sınıfı açan öğretmen silebilir.');
  if(!confirm('Bu sınıf silinsin mi?\n\n"'+(room.name||'Sınıf')+'" kalıcı olarak kapatılacak; içindeki herkes çıkarılacak ve geri getirilemez.')) return;
  try{
    var r=await sbClient.from('study_rooms').delete().eq('id',roomId).eq('owner_id',socUid()).select('id');
    if(r.error) throw r.error;
    if(!r.data||!r.data.length){
      var r2=await sbClient.rpc('leave_study_room',{p_room:roomId});
      if(r2&&r2.error) throw r2.error;
    }
  }catch(e){ return toast('Sınıf silinemedi: '+roomErrText(e)); }
  roomList=roomList.filter(x=>x.id!==roomId);
  if(roomCurrent===roomId){
    await roomFocusFinishAndLeave().catch(function(){});
    roomHeartbeatStop(); roomFocusStopTick(); roomFocusState={running:false,accumMs:0,startedAt:0,loaded:false};
    roomCurrent=null; roomTab='list'; roomMembers={};
  }
  toast('Sınıf kapatıldı / silindi.');
  renderApp(); roomLoadList();
}
async function roomAskLeave(id){
  if(roomIsOwner(id)){
    var room=roomList.find(x=>x.id===id)||{};
    var ok=confirm('Öğretmen olarak çıkarsan bu sınıf KAPANACAK ve silinecek.\n\n"'+(room.name||'Sınıf')+'" içindeki herkes çıkarılacak, sınıf geri getirilemez.\n\nYine de çıkmak istiyor musun?');
    if(!ok) return;
    await roomDeleteClass(id);
    return;
  }
  if(!confirm('Sınıftan ayrılmak istiyor musun?')) return;
  await roomLeave(id);
}
async function roomCloseRoom(){
  await roomDeleteClass(roomCurrent);
}
