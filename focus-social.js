
/* ===== Odak Kronometresi (4.0) — tek aktif sayac, kalici, arka plan dahil dogru ===== */
let focusState=null, focusTickInt=null, focusPersistTimer=null, focusSyncing=false;
const FOCUS_LS='yks_focus_v2_';
function focusKey(){return FOCUS_LS+(socUid()||'anon')}
function focusLoad(){
  try{const raw=localStorage.getItem(focusKey()); focusState=raw?JSON.parse(raw):null;}catch(_){focusState=null}
  if(!focusState||typeof focusState!=='object') focusState={running:false,accumMs:0,startedAt:0,subject:'',topicId:'',sessionId:null,sessionStartedAt:0};
  focusState._nowMono=Date.now();
}
function focusElapsedMs(nowTs){
  const s=focusState; if(!s) return 0;
  const now=typeof nowTs==='number'?nowTs:Date.now();
  let ms=s.accumMs||0;
  if(s.running&&s.startedAt) ms+=Math.max(0,now-s.startedAt);
  return ms;
}
function focusFmt(ms){
  ms=Math.max(0,Math.floor((ms||0)/1000));
  const h=Math.floor(ms/3600),m=Math.floor((ms%3600)/60),s=ms%60;
  const p=n=>String(n).padStart(2,'0');
  return h>0?`${h}:${p(m)}:${p(s)}`:`${p(m)}:${p(s)}`;
}
function focusPersist(){
  try{const s=Object.assign({},focusState);delete s._nowMono;localStorage.setItem(focusKey(),JSON.stringify(s));}catch(_){}
  focusPersistSoon();
}
function focusPersistSoon(){ if(focusPersistTimer) return; focusPersistTimer=setTimeout(()=>{focusPersistTimer=null;focusSync();},4000); }
async function focusSync(){
  if(focusSyncing||!socUid()||!focusState||!focusState.sessionId) return;
  focusSyncing=true;
  try{ await sbClient.from('study_sessions').update({duration_seconds:Math.round(focusElapsedMs()/1000)}).eq('id',focusState.sessionId).eq('user_id',socUid()); }catch(_){}
  focusSyncing=false;
}
function focusRenderTick(){
  const el=$('focus-clock'); if(el) el.textContent=focusFmt(focusElapsedMs());
  const st=$('focus-state-line'); if(st&&focusState) st.textContent=focusState.running?'Çalışıyor':'Duraklatıldı';
}
function focusStartTick(){ if(focusTickInt) return; focusTickInt=setInterval(focusRenderTick,250); focusRenderTick(); }
function focusStopTick(){ if(focusTickInt){clearInterval(focusTickInt);focusTickInt=null;} }
async function focusStart(){
  focusLoad();
  if(focusState.running) return toast('Kronometre zaten çalışıyor. Aynı anda tek kronometre çalışabilir.');
  const subj=(($('focus-subject')||{}).value||focusState.subject||'').trim().slice(0,80);
  focusState.subject=subj;
  focusState.running=true; focusState.startedAt=Date.now(); focusState._nowMono=Date.now();
  if(!focusState.sessionId){ focusState.sessionStartedAt=focusState.startedAt; focusState.accumMs=0;
    try{ const {data}=await sbClient.from('study_sessions').insert({user_id:socUid(),subject:subj||null,started_at:new Date(focusState.sessionStartedAt).toISOString(),duration_seconds:0}).select('id').single(); if(data&&data.id) focusState.sessionId=data.id; }catch(_){}
  }
  focusPersist(); focusStartTick(); roomHeartbeat();
  if(activeTab==='timer'||activeTab==='soon') renderApp();
}
function focusPause(){
  focusLoad();
  if(!focusState.running) return;
  focusState.accumMs=focusElapsedMs(); focusState.running=false; focusState.startedAt=0;
  focusPersist(); focusStopTick(); focusSync(); roomHeartbeat();
  if(activeTab==='timer'||activeTab==='soon') renderApp();
}
async function focusFinish(){
  focusLoad();
  focusState.accumMs=focusElapsedMs(); focusState.running=false; focusState.startedAt=0;
  const sec=Math.round(focusState.accumMs/1000);
  if(focusState.sessionId&&sec>0){
    try{ await sbClient.from('study_sessions').update({ended_at:new Date().toISOString(),duration_seconds:sec}).eq('id',focusState.sessionId).eq('user_id',socUid()); }catch(_){}
  }
  focusState={running:false,accumMs:0,startedAt:0,subject:focusState.subject||'',topicId:'',sessionId:null,sessionStartedAt:0};
  focusPersist(); focusStopTick(); roomHeartbeat();
  toast('Çalışma kaydedildi: '+focusFmt(sec*1000));
  if(activeTab==='timer'||activeTab==='soon') renderApp();
}
function focusReset(){
  if(!confirm('Kronometre sıfırlansın mı? Kaydedilmemiş süre silinir.')) return;
  focusState={running:false,accumMs:0,startedAt:0,subject:'',topicId:'',sessionId:null,sessionStartedAt:0};
  focusPersist(); focusStopTick();
  if(activeTab==='timer'||activeTab==='soon') renderApp();
}
function focusTodayStr(){const d=new Date();return d.getFullYear()+'-'+String(d.getMonth()+1).padStart(2,'0')+'-'+String(d.getDate()).padStart(2,'0')}
function focusHistoryKey(){return 'yks_focus_hist_v1_'+(socUid()||'anon')}
function focusReadHistory(){try{const a=JSON.parse(localStorage.getItem(focusHistoryKey())||'{}');return a&&typeof a==='object'?a:{}}catch(_){return {}}}
function focusTodayMs(){ const h=focusReadHistory(); const t=focusTodayStr(); return (h[t]||0)*1000; }
function focusRecordHistory(){
  /* Tamamlanan sureyi gunluk toplamlara ekle (yerel; bulut study_sessions tablosunda) */
  try{const h=focusReadHistory(); const t=focusTodayStr(); h[t]=(h[t]||0)+Math.round((focusState?focusElapsedMs():0)/1000); localStorage.setItem(focusHistoryKey(),JSON.stringify(h));}catch(_){}
}
let focusHistCache=null, focusHistAt=0;
async function focusLoadHistory(){
  const now=Date.now(); if(focusHistCache&&now-focusHistAt<30000) return focusHistCache;
  let rows=[];
  try{ const {data}=await sbClient.from('study_sessions').select('*').eq('user_id',socUid()).order('started_at',{ascending:false}).limit(100); rows=Array.isArray(data)?data:[]; }catch(_){}
  focusHistCache=rows; focusHistAt=now; return rows;
}
function focusDayTotalMs(rows,dayStr){
  let ms=focusTodayMs();
  (rows||[]).forEach(r=>{ if(r.started_at&&r.started_at.slice(0,10)===dayStr) ms+=(r.duration_seconds||0)*1000; });
  return ms;
}
function openTimerTab(){ activeTab='timer'; focusLoad(); if(focusState.running) focusStartTick(); renderApp(); focusLoadHistory().then(()=>{ if(activeTab==='timer') renderApp(); }); }
function renderTimerPage(){
  focusLoad();
  const subjOptions=['','Matematik','Türkçe','Fen Bilimleri','Sosyal Bilimler','Edebiyat','Fizik','Kimya','Biyoloji','Tarih','Coğrafya','Felsefe','Din Kültürü','İngilizce'];
  const rows=focusHistCache||[];
  const hist=rows.slice(0,10).map(r=>`<div class="soc-notif"><span>${esc(r.subject||'Genel çalışma')}<small style="display:block">${esc((r.started_at||'').slice(0,16).replace('T',' '))}</small></span><b>${focusFmt((r.duration_seconds||0)*1000)}</b></div>`).join('');
  return `<div class="hm"><div class="league-top"><div class="league-icon-big">${ICN.clock?ICN.clock.replace('<svg','<svg style="width:30px;height:30px;color:#fff"'):''}</div><div class="league-title-main">ODAK KRONOMETRESİ</div><div class="league-sub-main">Çalışma süren sayfa değiştirsen de kaybolmaz</div></div>
  <div class="hm-card ya2-card focus-card">
    <div class="focus-clock" id="focus-clock">${focusFmt(focusElapsedMs())}</div>
    <div class="focus-state-line" id="focus-state-line">${focusState.running?'Çalışıyor':'Duraklatıldı'}</div>
    <div class="soc-search-row" style="margin:12px 0"><input class="hm-in" id="focus-subject" placeholder="Ders / konu (örn: Matematik - Üslü Sayılar)" maxlength="80" value="${esc(focusState.subject||'')}"></div>
    <div class="hm-btns">${focusState.running?`<button class="hm-btn fill" onclick="focusPause()">Duraklat</button>`:`<button class="hm-btn fill" onclick="focusStart()">Başlat / Devam Et</button>`}<button class="hm-btn" onclick="focusFinish()">Bitir &amp; Kaydet</button><button class="hm-btn" onclick="focusReset()">Sıfırla</button></div>
    <div class="hm-note" style="margin-top:10px">Bugün toplam (yerel kayıt + bulut): <b style="color:var(--gold)">${focusFmt(focusDayTotalMs(rows,focusTodayStr()))}</b> · Aynı anda tek kronometre çalışır.</div>
  </div>
  <div class="hm-card ya2-card"><div class="hm-h">Çalışma Geçmişim <span>study_sessions</span></div>${rows.length?hist:'<div class="hm-empty">Henüz kayıtlı çalışma oturumu yok. Kronometreyi başlatıp bitirdiğinde burada görünecek. (study_sessions tablosu uygulanmadıysa bu liste boş kalır.)</div>'}</div></div>`;
}

/* ===== Bildirimler 4.0 ===== */
let npPrefs={dm:true,friend_request:true,friend_accepted:true,follow:true,room_invite:true,task_reminder:true,study_reminder:true,goal:true};
async function npLoadPrefs(){
  try{ const {data}=await sbClient.from('notification_prefs').select('*').eq('user_id',socUid()).maybeSingle(); if(data) npPrefs=Object.assign({},npPrefs,data); }catch(_){}
}
async function npSavePrefs(patch){
  npPrefs=Object.assign({},npPrefs,patch);
  try{ const {error}=await sbClient.from('notification_prefs').upsert({user_id:socUid(),...patch,updated_at:new Date().toISOString()});
    if(error){ console.warn('[YKS4] prefs',error); toast('Tercih kaydedilemedi: '+error.message); return; }
    toast('Bildirim tercihi kaydedildi.'); }catch(e){ toast('Tercih kaydedilemedi: '+(e&&e.message||e)); }
}
let npChannel=null;
function npSubscribe(){
  if(npChannel||!socUid()) return;
  try{ npChannel=sbClient.channel('notif_'+socUid()).on('postgres_changes',{event:'INSERT',schema:'public',table:'notifications',filter:`user_id=eq.${socUid()}`},(p)=>{
    const n=p&&p.new; if(!n) return;
    socNotifCount++; socNotifs.unshift(n);
    if(activeTab==='social'){ if(socTab==='notifications') renderApp(); else renderApp(); }
  }).subscribe(); }catch(e){ console.warn('[YKS4] notif channel',e); }
}
async function npMarkOne(id){
  try{ await sbClient.from('notifications').update({is_read:true}).eq('id',id).eq('user_id',socUid()); }catch(_){}
  socNotifs.forEach(n=>{if(n.id===id)n.is_read=true}); socNotifCount=Math.max(0,socNotifCount-1); renderApp();
}
function npOpen(n){
  const p=n.payload||{};
  npMarkOne(n.id);
  if(n.type==='dm'&&p.from_user) return socOpenChat(p.from_user);
  if(n.type==='friend_request'||n.type==='friend_accepted') return openSocialTab('requests');
  if(n.type==='follow'&&p.from_user) return socOpenProfile(p.from_user);
  if(n.type==='room_invite'&&p.room_id) return openRoomTab(p.room_id);
  if(n.type==='task_reminder'||n.type==='study_reminder'||n.type==='goal') return openCalendarTab('day');
  if(n.type==='clan_invite') { activeTab='clan'; renderApp(); return; }
  if(n.type==='tournament') { activeTab='duels'; duelView='tournaments'; renderApp(); return; }
}
/* Yerel hatirlatmalar: gercek veriden (takvim gorevleri) — sahte bildirim uretilmez */
let npLocalDone={};
function npCheckLocalReminders(){
  try{
    if(typeof calTasks==='undefined'||!npPrefs.task_reminder) return;
    calEnsureLoaded();
    const today=calTodayStr();
    (calTasks||[]).filter(t=>t.status!=='done'&&t.date&&t.date<=today).slice(0,5).forEach(t=>{
      const key='task_'+t.id+'_'+today;
      if(npLocalDone[key]) return; npLocalDone[key]=true;
      socNotifs.unshift({id:'local_'+key,type:'task_reminder',payload:{text:'Görev hatırlatması: '+t.title},is_read:false,created_at:new Date().toISOString(),local:true});
      socNotifCount++;
    });
    if((calTasks||[]).some(t=>t.status!=='done'&&t.date&&t.date<=today)&&activeTab==='social'&&socTab==='notifications') renderApp();
  }catch(_){}
}

/* ===== Takip sistemi 4.0 ===== */
let folFollowing={}, folCounts={};
async function folLoadMine(){
  if(!socUid()) return;
  try{ const {data}=await sbClient.from('follows').select('followee_id').eq('follower_id',socUid()).limit(500); folFollowing={}; (data||[]).forEach(r=>folFollowing[r.followee_id]=true); }catch(_){}
}
async function folCountsFor(uid){
  if(folCounts[uid]) return folCounts[uid];
  let followers=0,following=0;
  try{ const a=await sbClient.from('follows').select('*',{count:'exact',head:true}).eq('followee_id',uid); followers=a.count||0; }catch(_){}
  try{ const b=await sbClient.from('follows').select('*',{count:'exact',head:true}).eq('follower_id',uid); following=b.count||0; }catch(_){}
  folCounts[uid]={followers,following}; return folCounts[uid];
}
async function folToggle(uid){
  if(!uid||uid===socUid()) return toast('Kendi profilini takip edemezsin.');
  const on=!!folFollowing[uid];
  try{
    if(on){ const {error}=await sbClient.from('follows').delete().eq('follower_id',socUid()).eq('followee_id',uid); if(error) throw error; folFollowing[uid]=false; delete folCounts[uid]; toast('Takip bırakıldı.'); }
    else { const {error}=await sbClient.from('follows').insert({follower_id:socUid(),followee_id:uid}); if(error&&error.code!=='23505') throw error; else if(error&&error.code==='23505'){ /* zaten takip ediliyor */ } folFollowing[uid]=true; delete folCounts[uid];
      try{ await sbClient.rpc('notify_user',{p_user:uid,p_type:'follow',p_payload:{from_user:socUid(),from_name:(currentProfile&&currentProfile.display_name)||''},p_dedupe:'follow_'+socUid()+'_'+uid}); }catch(_){}
      toast('Takip edildi.'); }
    if(activeTab==='social') renderApp();
  }catch(e){ toast('Takip işlemi yapılamadı: '+(e&&e.message||e)+' (follows tablosu uygulanmadıysa migration gerekli)'); }
}
function folBtnHtml(uid,cls){
  if(!uid||uid===socUid()) return '';
  var on=!!folFollowing[uid];
  return `<button class="${cls||'soc-btn'} ${on?'ghost':''}" onclick="folToggle('${uid}')">${on?'Takip Ediliyor':'Takip Et'}</button>`;
}
async function folOpenList(uid,kind){
  let rows=[];
  try{
    if(kind==='followers'){ const {data}=await sbClient.from('follows').select('follower_id').eq('followee_id',uid).limit(100); rows=(data||[]).map(r=>r.follower_id); }
    else { const {data}=await sbClient.from('follows').select('followee_id').eq('follower_id',uid).limit(100); rows=(data||[]).map(r=>r.followee_id); }
  }catch(e){ return toast('Liste yüklenemedi: '+(e&&e.message||e)); }
  await socLoadProfiles(rows); await folLoadMine();
  openModal(`<h3 style="color:#fff;margin-bottom:10px">${kind==='followers'?'Takipçiler':'Takip Edilenler'}</h3>${rows.length?rows.map(id=>{const p=socProfiles[id];return p?socUserRow(p,folBtnHtml(id,'soc-btn ghost')):''}).join(''):'<div class="hm-empty">Liste boş.</div>'}<button class="btn-primary" style="background:#333;margin-top:12px" onclick="closeModal()">Kapat</button>`);
}

/* ===== Calisma Odalari 4.0 (gercek tablolar; yoksa acik hata) ===== */
let roomList=[], roomMembers={}, roomCurrent=null, roomTab='list', roomErr='', roomHeartbeatInt=null;
async function roomLoadList(){
  try{ const {data,error}=await sbClient.from('study_rooms').select('*').order('created_at',{ascending:false}).limit(50);
    if(error){ roomErr='study_rooms tablosu yok/erişilemiyor: '+error.message+' (supabase/migrations/20261212_focus_social.sql uygulanmalı)'; roomList=[]; }
    else { roomList=Array.isArray(data)?data:[]; roomErr=''; }
  }catch(e){ roomErr='Oda listesi yüklenemedi: '+(e&&e.message||e); roomList=[]; }
  if(activeTab==='rooms') renderApp();
}
function openRoomsTab(roomId){
  activeTab='rooms'; roomTab=roomId?'room':'list';
  if(roomId) roomOpen(roomId); else { renderApp(); roomLoadList(); }
}
async function roomCreate(){
  const name=(($('room-name')||{}).value||'').trim(), desc=(($('room-desc')||{}).value||'').trim().slice(0,300), subj=(($('room-subject')||{}).value||'').trim().slice(0,80);
  const pub=!!(($('room-public')||{}).checked);
  if(name.length<2) return toast('Oda adı en az 2 karakter olmalı.');
  try{
    const {data,error}=await sbClient.from('study_rooms').insert({owner_id:socUid(),name,description:desc||null,subject:subj||null,is_public:pub}).select().single();
    if(error) return toast('Oda oluşturulamadı: '+error.message+' (migration gerekli olabilir)');
    await sbClient.from('study_room_members').insert({room_id:data.id,user_id:socUid(),role:'owner',studying:false});
    toast('Oda oluşturuldu.'); roomOpen(data.id);
  }catch(e){ toast('Oda oluşturulamadı: '+(e&&e.message||e)); }
}
async function roomOpen(id){
  roomCurrent=id; roomTab='room'; renderApp();
  try{ const {data}=await sbClient.from('study_room_members').select('*').eq('room_id',id).limit(200);
    roomMembers={}; (data||[]).forEach(m=>roomMembers[m.user_id]=m);
    const iAm=roomMembers[socUid()];
    if(!iAm){ /* uyelik yoksa katilma secenegi listede; burada otomatik ekleme yok */ }
    await socLoadProfiles(Object.keys(roomMembers));
    renderApp();
  }catch(e){ toast('Oda üyeleri yüklenemedi: '+(e&&e.message||e)); }
}
async function roomJoin(id){
  const room=roomList.find(r=>r.id===id);
  if(!room||!room.is_public&&room.owner_id!==socUid()){
    /* davetli oda: uyelik davetle (owner insert) veya acik odaya katilim; burada acik oda katilimi */
    if(room&&!room.is_public&&room.owner_id!==socUid()) return toast('Bu oda davetli. Oda sahibinden davet isteyin; davetli oda bildirimine tıklayarak katılabilirsiniz.');
  }
  try{ const {error}=await sbClient.from('study_room_members').insert({room_id:id,user_id:socUid(),role:'member',studying:!!(focusState&&focusState.running),current_subject:(focusState&&focusState.subject)||null,last_heartbeat:new Date().toISOString()});
    if(error&&error.code!=='23505') return toast('Odaya katılınamadı: '+error.message);
    toast('Odaya katıldın.'); roomOpen(id);
  }catch(e){ toast('Odaya katılınamadı: '+(e&&e.message||e)); }
}
async function roomLeave(id){
  try{ await sbClient.from('study_room_members').delete().eq('room_id',id).eq('user_id',socUid()); }catch(_){}
  roomCurrent=null; roomTab='list'; renderApp(); roomLoadList();
}
async function roomKick(roomId,uid){
  const room=roomList.find(r=>r.id===roomId)||{}; if(room.owner_id!==socUid()) return toast('Yalnızca oda sahibi üye çıkarabilir.');
  if(uid===socUid()) return toast('Kendi hesabını buradan çıkaramazsın; ayrılmayı kullan.');
  try{ const {error}=await sbClient.from('study_room_members').delete().eq('room_id',roomId).eq('user_id',uid); if(error) throw error; delete roomMembers[uid]; toast('Üye çıkarıldı.'); renderApp(); }catch(e){ toast('Üye çıkarılamadı: '+(e&&e.message||e)); }
}
async function roomInvite(roomId,uid){
  try{ await sbClient.rpc('notify_user',{p_user:uid,p_type:'room_invite',p_payload:{from_user:socUid(),from_name:(currentProfile&&currentProfile.display_name)||'',room_id:roomId},p_dedupe:'roominvite_'+roomId+'_'+uid+'_'+Date.now()}); toast('Davet bildirimi gönderildi.'); }catch(e){ toast('Davet gönderilemedi: '+(e&&e.message||e)); }
}
function roomHeartbeat(){
  if(!roomCurrent||!socUid()) return;
  const now=new Date().toISOString();
  sbClient.from('study_room_members').update({last_heartbeat:now,studying:!!(focusState&&focusState.running),current_subject:(focusState&&focusState.subject)||null}).eq('room_id',roomCurrent).eq('user_id',socUid()).then(()=>{}).catch(()=>{});
}
/* Realtime: oda uyelik/durum degisimi */
let roomChan=null;
function roomSubscribe(){
  if(roomChan||!socUid()) return;
  try{ roomChan=sbClient.channel('rooms_'+socUid()).on('postgres_changes',{event:'*',schema:'public',table:'study_room_members'},(p)=>{
    const row=p&&p.new; if(row&&row.room_id===roomCurrent){ if(p.eventType==='DELETE'){ if(row.user_id) delete roomMembers[row.user_id]; } else roomMembers[row.user_id]=row; if(activeTab==='rooms') renderApp(); }
  }).subscribe(); }catch(e){ console.warn('[YKS4] room channel',e); }
}
function renderRoomsPage(){
  roomSubscribe(); folLoadMine();
  if(roomTab==='room'&&roomCurrent){
    const members=Object.values(roomMembers);
    const room=roomList.find(r=>r.id===roomCurrent)||{};
    const me=roomMembers[socUid()];
    const owner=room.owner_id===socUid();
    return `<div class="hm"><div class="hm-card ya2-card"><div class="hm-h">${esc(room.name||'Çalışma Odası')} <span>${room.is_public?'Herkese açık':'Davetli'}</span></div>
    <p style="color:var(--mu);font-size:12px">${esc(room.description||'')} ${room.subject?'· '+esc(room.subject):''}</p>
    <div class="ya2-sub">Katılımcılar (${members.length})</div>
    ${members.length?members.map(m=>{const p=socProfiles[m.user_id]||{id:m.user_id,display_name:'Oyuncu'};const active=m.last_heartbeat&&(Date.now()-new Date(m.last_heartbeat).getTime()<90000);return `<div class="soc-user"><span class="soc-dot ${m.studying&&active?'on':''}"></span>${socAvatar(p,40)}<div class="soc-user-info"><b>${esc(socName(p))}${m.user_id===socUid()?' (Sen)':''}</b><small>${m.studying?'Çalışıyor':'Beklemede'}${m.current_subject?' · '+esc(m.current_subject):''} · ${focusFmt((m.total_focus_seconds||0)*1000)} odak süresi</small></div>${owner&&m.user_id!==socUid()?`<button class="soc-btn danger" onclick="roomKick('${roomCurrent}','${m.user_id}')">Çıkar</button>`:''}</div>`}).join(''):'<div class="hm-empty">Üye yükleniyor...</div>'}
    <div class="hm-btns"><button class="hm-btn fill" onclick="openTimerTab()">Kronometreyi Aç</button>${me?`<button class="hm-btn" onclick="roomLeave('${roomCurrent}')">Odadan Ayrıl</button>`:`<button class="hm-btn" onclick="roomJoin('${roomCurrent}')">Odaya Katıl</button>`}</div>
    ${owner?`<div class="ya2-sub">Davet Gönder (arkadaşların)</div><div style="display:flex;gap:6px;flex-wrap:wrap">${socFriends.map(f=>{const p=socProfiles[f.id];return p?`<button class="soc-btn ghost" onclick="roomInvite('${roomCurrent}','${p.id}')">${esc(socName(p))}</button>`:''}).join('')||'<div class="hm-empty">Davet edilecek arkadaş yok.</div>'}</div>`:''}
    </div></div>`;
  }
  return `<div class="hm"><div class="league-top"><div class="league-icon-big">${ICN.users?ICN.users.replace('<svg','<svg style="width:30px;height:30px;color:#fff"'):''}</div><div class="league-title-main">ÇALIŞMA ODALARI</div><div class="league-sub-main">Birlikte odaklanarak çalış</div></div>
  ${roomErr?`<div class="hm-card ya2-card"><div class="hm-empty">${esc(roomErr)}</div></div>`:''}
  <div class="hm-card ya2-card"><div class="hm-h">Yeni Oda Oluştur</div>
    <input class="hm-in" id="room-name" placeholder="Oda adı" maxlength="60" style="margin-bottom:8px">
    <input class="hm-in" id="room-subject" placeholder="Çalışma konusu (örn: Matematik)" maxlength="80" style="margin-bottom:8px">
    <input class="hm-in" id="room-desc" placeholder="Açıklama" maxlength="300" style="margin-bottom:8px">
    <label style="display:flex;gap:8px;align-items:center;font-size:13px;font-weight:700"><input type="checkbox" id="room-public" checked style="width:20px;height:20px"> Herkese açık oda</label>
    <div class="hm-btns"><button class="hm-btn fill" onclick="roomCreate()">Oda Oluştur</button></div></div>
  <div class="hm-card ya2-card"><div class="hm-h">Odalar <span>${roomList.length} oda</span></div>
    ${roomList.length?roomList.map(r=>`<div class="soc-conv" onclick="roomOpen('${r.id}')"><div class="soc-user-info"><b>${esc(r.name)}</b><small>${esc(r.subject||'Genel çalışma')} · ${r.is_public?'Herkese açık':'Davetli'}${r.description?' · '+esc(r.description):''}</small></div></div>`).join(''):'<div class="hm-empty">Henüz oda yok. Yukarıdan ilk odayı oluştur. (Tablo yoksa migration uygulanmalı.)</div>'}
  </div></div>`;
}
