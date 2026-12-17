function admFmtDate(iso){ if(!iso) return '-'; try{ return new Date(iso).toLocaleString('tr-TR'); }catch(_){ return iso; } }
function admIsBanned(u){ return u&&(u.banned_until&&new Date(u.banned_until)>new Date()); }
function admIsChatBanned(u){ return u&&(u.chat_banned_until&&new Date(u.chat_banned_until)>new Date()); }
/* VIP 7.0 helpers render (draft guncel hali) */
/* ===== ADMIN PANELI 7.0: VIP kontrol merkezi (mevcut RPC/tablolar) ===== */
let admUserFilter='all', admDetailUid='', admConfirmNo=null, admBusy=false;
function admName(u){ return u?((u.display_name||'')||(u.username||'')||'Kullanıcı'):'Kullanıcı'; }
function admUserById(id){ return admUsers.find(x=>x.id===id)||null; }
function admIsPerm(u){ return u&&(u.banned_until&&(u.banned_until==='infinity'||new Date(u.banned_until)>new Date())); }
function admIsChatPerm(u){ return u&&(u.chat_banned_until&&(u.chat_banned_until==='infinity'||new Date(u.chat_banned_until)>new Date())); }
function admActorName(uid){
  if(!uid) return 'Otomatik sistem';
  if(uid===socUid()) return 'Sen';
  var u=admUserById(uid); if(u) return '@'+(u.username||'')+' ('+admName(u)+')';
  var p=socProfiles[uid]; return p?('@'+(p.username||'')+' ('+socName(p)+')'):String(uid).slice(0,8)+'…';
}
function admStatusBadge(u){
  if(admIsPerm(u)) return '<span class="adm2-pill bad">⛔ Banlı</span>';
  if(admIsChatPerm(u)) return '<span class="adm2-pill warn">🔇 Sohbet yasak</span>';
  return '<span class="adm2-pill ok">✓ Aktif</span>';
}
function admBanState(b){
  if(!b) return '—';
  if(b.unbanned_at) return '<span class="adm2-pill ok">Kaldırıldı</span>';
  if(b.until_at && b.until_at!=='infinity' && new Date(b.until_at)<=new Date()) return '<span class="adm2-pill mu">Süresi doldu</span>';
  if(b.until_at==='infinity') return '<span class="adm2-pill bad">Kalıcı · Aktif</span>';
  return '<span class="adm2-pill warn">Aktif</span>';
}
function admRemaining(iso){
  if(!iso) return '—';
  if(iso==='infinity') return 'Kalıcı';
  var ms=new Date(iso)-new Date(); if(ms<=0) return 'Süresi doldu';
  var d=Math.floor(ms/86400000),h=Math.floor(ms%86400000/3600000),m=Math.floor(ms%3600000/60000);
  return d>0?(d+'g '+h+'sa'):h>0?(h+'sa '+m+'dk'):(Math.max(1,m)+'dk');
}
function admRel(iso){
  if(!iso) return '-'; var ms=Date.now()-new Date(iso);
  var dk=Math.floor(ms/60000); if(dk<1) return 'şimdi'; if(dk<60) return dk+'dk önce';
  var sa=Math.floor(dk/60); if(sa<24) return sa+'sa önce';
  var g=Math.floor(sa/24); if(g<30) return g+'g önce';
  return admFmtDate(iso).slice(0,10);
}
function admUserBans(uid){ return admBans.filter(b=>b.user_id===uid); }
function admUserViols(uid){ return admViolations.filter(v=>v.user_id===uid); }
function admOnSearch(el){ admQuery=el.value; renderApp(); var n=document.querySelector('[data-adm-q]'); if(n){ n.focus(); try{ n.setSelectionRange(n.value.length,n.value.length); }catch(_){} } }
function admSetUserFilter(f){ admUserFilter=f; renderApp(); }
function admToggleDetail(uid){ admDetailUid=(admDetailUid===uid?'':uid); renderApp(); }
function admErrText(e){
  var m=(e&&e.message)||String(e||'');
  if(/staff_only|only_admin/.test(m)) return 'Bu işlem için yetkin yok (sunucu reddetti).';
  if(/main_admin_protected/.test(m)) return 'Ana admin korunur: işlem yapılamaz.';
  if(/permission denied|42501|PGRST/.test(m)) return 'Yetki/veritabanı izni eksik olabilir; işlemi tekrar dene.';
  return m||'Bilinmeyen hata';
}
async function admRun(fn,okMsg){
  if(admBusy) return; admBusy=true; renderApp();
  try{ await fn(); toast(okMsg,'ok'); await admLoadPanel(); admConfirmNo=null; admDetailUid=''; }
  catch(e){ toast('İşlem yapılamadı: '+admErrText(e),'err'); }
  finally{ admBusy=false; if(activeTab==='admin') renderApp(); }
}
function admConfirmRemove(uid,kind,note){
  var u=admUserById(uid); if(!u) return;
  if(!confirm((kind==='chat'?'Sohbet yasağı':'Ban')+' kaldırılsın mı?\n\n'+admName(u)+' (@'+(u.username||'')+')')) return;
  var _note=prompt('Kaldırma açıklaması (isteğe bağlı, boş bırakabilirsin):','');
  if(_note===null) return;
  note=(_note||'').trim()||note;
  admRun(async function(){
    var r=await sbClient.rpc('admin_set_ban',{p_user:uid,p_minutes:0,p_reason:((note||'')+' ('+(kind==='chat'?'sohbet yasak kaldirildi':'ban kaldirildi')+')').trim(),p_chat_only:kind==='chat'});
    if(r&&r.error) throw r.error;
  }, kind==='chat'?'Sohbet yasağı kaldırıldı.':'Ban kaldırıldı.');
}
function admBanConfirm(uid){
  var u=admUserById(uid); if(!u||uid===socUid()) return;
  var minsEl=$('adm2-banmin-'+uid), whyEl=$('adm2-banwhy-'+uid);
  var mins=minsEl?parseInt(minsEl.value,10):0; var why=whyEl?whyEl.value.trim():'';
  if(isNaN(mins)||mins<0) mins=0;
  if(!confirm((mins===0?'KALICI ban':'Ban')+' uygulanacak:\n\n'+admName(u)+' (@'+(u.username||'')+')\nSüre: '+(mins===0?'Kalıcı':mins+' dakika')+'\nSebep: '+(why||'(yazılmadı)')+'\n\nOnaylıyor musun?')) return;
  admRun(async function(){
    var r=await sbClient.rpc('admin_set_ban',{p_user:uid,p_minutes:mins,p_reason:why||null,p_chat_only:false});
    if(r&&r.error) throw r.error;
  }, mins===0?'Kullanıcı kalıcı banlandı.':'Ban uygulandı.');
}
function admChatBanConfirm(uid){
  var u=admUserById(uid); if(!u||uid===socUid()) return;
  var minsEl=$('adm2-chatmin-'+uid), whyEl=$('adm2-chatwhy-'+uid);
  var mins=minsEl?parseInt(minsEl.value,10):60; var why=whyEl?whyEl.value.trim():'';
  if(isNaN(mins)||mins<=0) return toast('Sohbet yasağı süresi 1 dakikadan büyük olmalı.','err');
  if(!confirm('Sohbet yasağı uygulanacak:\n\n'+admName(u)+' (@'+(u.username||'')+')\nSüre: '+mins+' dakika\nSebep: '+(why||'sohbet yasagi')+'\n\nOnaylıyor musun?')) return;
  admRun(async function(){
    var r=await sbClient.rpc('admin_set_ban',{p_user:uid,p_minutes:mins,p_reason:why||'sohbet yasagi',p_chat_only:true});
    if(r&&r.error) throw r.error;
  }, 'Sohbet yasağı uygulandı.');
}
function admDetailHtml(u){
  var bans=admUserBans(u.id), viols=admUserViols(u.id);
  var pastBans=bans.map(function(b){
    return '<div class="adm2-row"><span>'+(b.chat_only?'🔇 Sohbet yasağı':'⛔ Ban')+' · '+admFmtDate(b.created_at)+'<br><small style="color:var(--mu)">Bitiş: '+(b.until_at==='infinity'?'Kalıcı':admFmtDate(b.until_at))+' · Kalan: '+admRemaining(b.until_at)+' · Veren: '+esc(admActorName(b.banned_by))+(b.reason?'<br>Sebep: '+esc(b.reason):'')+(b.unbanned_at?'<br>Kaldırıldı: '+admFmtDate(b.unbanned_at)+' · '+esc(admActorName(b.unbanned_by)):'')+'</small></span>'+admBanState(b)+'</div>';
  }).join('')||'<div class="adm2-empty">Bu kullanıcıya ait ceza kaydı yok.</div>';
  var violRows=viols.slice(0,8).map(function(v){
    return '<div class="adm2-row"><span>'+esc(v.word_matched||'—')+' · '+esc(v.area||'')+'<br><small style="color:var(--mu)">'+admFmtDate(v.created_at)+' · '+esc(v.action||'')+'</small></span></div>';
  }).join('');
  return '<div class="adm2-detail">'
    +'<div class="adm2-dgrid"><span>Seviye</span><b>'+(u.level||1)+'</b><span>XP</span><b>'+(u.xp||0)+'</b><span>Coin</span><b>'+(u.coins||0)+' 🪙</b><span>Rol</span><b>'+esc(u.role||'user')+'</b><span>Kayıt</span><b>'+admFmtDate(u.created_at)+'</b><span>Durum</span><b>'+admStatusBadge(u)+'</b></div>'
    +'<div class="adm2-sub">Ceza geçmişi (ban + sohbet yasağı)</div>'+pastBans
    +(violRows?'<div class="adm2-sub">İhlal mesajları ('+viols.length+')</div>'+violRows:'')
    +'</div>';
}
function admUserCard(u){
  var open=admDetailUid===u.id;
  var violN=admUserViols(u.id).length;
  return '<div class="adm2-ucard'+(admIsPerm(u)?' banned':'')+'">'
    +'<div class="adm2-utop">'+socAvatar({id:u.id,display_name:u.display_name,username:u.username},44)
    +'<div class="adm2-uinfo"><b>'+esc(admName(u))+'</b> <small>@'+esc(u.username||'')+'</small> '+(u.role==='admin'?'<span class="adm-badge admin">ADMIN</span>':u.role==='moderator'?'<span class="adm-badge mod">MODERATÖR</span>':'')
    +'<div class="adm2-meta">Sv '+ (u.level||1) +' · '+(u.xp||0)+' XP · 🪙 '+(u.coins||0)+' · '+admRel(u.created_at)+(violN?' · '+violN+' ihlal':'')+'</div></div>'
    +'<span class="adm2-ustatus">'+admStatusBadge(u)+'</span></div>'
    +(admIsPerm(u)?'<div class="adm2-alert bad">⛔ Banlı · Bitiş: '+admFmtDate(u.banned_until)+' ('+admRemaining(u.banned_until)+')</div>':'')
    +(admIsChatPerm(u)&&!admIsPerm(u)?'<div class="adm2-alert warn">🔇 Sohbet yasak · Bitiş: '+admFmtDate(u.chat_banned_until)+' ('+admRemaining(u.chat_banned_until)+')</div>':'')
    +'<div class="adm2-actions">'
    + (u.id!==socUid()? '<button class="soc-btn danger" onclick="document.getElementById(\'adm2-banbox-'+u.id+'\').classList.toggle(\'open\')">⛔ Banla / Kaldır</button>'
      + '<button class="soc-btn ghost" onclick="document.getElementById(\'adm2-chatbox-'+u.id+'\').classList.toggle(\'open\')">🔇 Sohbet Yasakla</button>'
      + (admIsChatPerm(u)?'<button class="soc-btn ghost" onclick="admConfirmRemove(\''+u.id+'\',\'chat\')">Yasağı Kaldır</button>':'')
      + (admIsPerm(u)?'<button class="soc-btn ghost" onclick="admConfirmRemove(\''+u.id+'\',\'ban\')">Banı Kaldır</button>':'') : '<span class="adm2-meta">Bu senin hesabın; kendine ceza uygulayamazsın.</span>')
    +'<button class="soc-btn ghost" onclick="admToggleDetail(\''+u.id+'\')">'+(open?'▲ Ayrıntıyı Gizle':'▼ Profil & Geçmiş')+'</button>'
    +'</div>'
    +'<div class="adm2-toolbox" id="adm2-banbox-'+u.id+'"><div class="adm2-trow"><input class="hm-in adm2-in-sm" id="adm2-banmin-'+u.id+'" type="number" min="0" placeholder="Dakika (0=kalıcı ban)"><input class="hm-in adm2-in-md" id="adm2-banwhy-'+u.id+'" placeholder="Ban sebebi" maxlength="120"><button class="soc-btn danger" onclick="admBanConfirm(\''+u.id+'\')">Banı Uygula</button></div><small style="color:var(--mu)">Süre yazmazsan/0 bırakırsan <b>kalıcı</b> ban uygulanır.</small></div>'
    +'<div class="adm2-toolbox" id="adm2-chatbox-'+u.id+'"><div class="adm2-trow"><input class="hm-in adm2-in-sm" id="adm2-chatmin-'+u.id+'" type="number" min="1" value="60" placeholder="Dakika"><input class="hm-in adm2-in-md" id="adm2-chatwhy-'+u.id+'" placeholder="Sebep (örn: küfür)" maxlength="120"><button class="soc-btn ghost" onclick="admChatBanConfirm(\''+u.id+'\')">Yasağı Uygula</button></div></div>'
    +(open?admDetailHtml(u):'')
    +'</div>';
}
function admModRow(b){
  var u=admUserById(b.user_id);
  var name=u?admName(u):String(b.user_id).slice(0,8)+'…';
  var un=u?('@'+(u.username||'')):'';
  var canRemove=!b.unbanned_at && !(b.until_at && b.until_at!=='infinity' && new Date(b.until_at)<=new Date());
  return '<div class="adm2-mcard">'
    +'<div class="adm2-utop">'+(u?socAvatar({id:u.id,display_name:u.display_name,username:u.username},40):socAvatar({id:b.user_id,display_name:name,username:un.replace('@','')},40))
    +'<div class="adm2-uinfo"><b>'+esc(name)+'</b> <small>'+esc(un)+'</small><div class="adm2-meta">ID: '+esc(String(b.user_id).slice(0,8))+'…</div></div>'
    +'<span class="adm2-pill '+(b.chat_only?'warn':'bad')+'">'+(b.chat_only?'Sohbet yasağı':'Ban')+'</span></div>'
    +'<div class="adm2-dgrid"><span>Sebep</span><b>'+esc(b.reason||'—')+'</b><span>Veren</span><b>'+esc(admActorName(b.banned_by))+'</b><span>Başlangıç</span><b>'+admFmtDate(b.created_at)+'</b><span>Bitiş</span><b>'+(b.until_at==='infinity'?'Kalıcı':admFmtDate(b.until_at))+'</b><span>Kalan</span><b>'+admRemaining(b.until_at)+'</b><span>Durum</span><b>'+admBanState(b)+'</b>'+(b.unbanned_at?'<span>Kaldıran</span><b>'+esc(admActorName(b.unbanned_by))+' · '+admFmtDate(b.unbanned_at)+'</b>':'')+'</div>'
    +(canRemove?'<div class="adm2-actions"><button class="soc-btn ghost" onclick="admConfirmRemove(\''+b.user_id+'\',\''+(b.chat_only?'chat':'ban')+'\',\'panelden kaldirildi\')">'+(b.chat_only?'🔓 Sohbet Yasağını Kaldır':'🔓 Banı Kaldır')+'</button></div>':'')
    +'</div>';
}
function renderAdminPage(){
  if(!admIsStaff()) return '<div class="hm"><div class="adm2-shell"><div class="adm2-card"><div class="adm2-h">🛡 Yönetim Paneli</div><div class="adm2-empty">Bu ekrana yalnızca admin ve moderatörler erişebilir.</div><button class="hm-btn fill" onclick="activeTab=\'home\';renderApp()">Ana Sayfaya Dön</button></div></div></div>';
  var now=new Date(), todayStr=now.toISOString().slice(0,10);
  var total=admUsers.length;
  var bannedN=admUsers.filter(admIsPerm).length;
  var chatN=admUsers.filter(function(u){return admIsChatPerm(u)&&!admIsPerm(u);}).length;
  var activeN=admUsers.filter(function(u){return !admIsPerm(u);}).length;
  var newToday=admUsers.filter(function(u){return u.created_at&&u.created_at.slice(0,10)===todayStr;}).length;
  var modN=admUsers.filter(function(u){return u.role==='moderator';}).length;
  var pendingN=admViolations.length;
  var tabs=[['overview','Genel Bakış','▦'],['users','Kullanıcılar','👥'],['mod','Moderasyon','🛡'],['chats','Sohbet','💬'],['mods','Moderatör','🎓'],['coins','Coin','🪙'],['logs','Kayıtlar','📋'],['themes','Tema','🎨']];
  var body='';
  if(admTab==='overview'){
    body='<div class="adm2-grid">'
      +'<div class="adm2-stat"><small>👥 Toplam Kullanıcı</small><b>'+total+'</b></div>'
      +'<div class="adm2-stat ok"><small>✓ Aktif Kullanıcı</small><b>'+activeN+'</b></div>'
      +'<div class="adm2-stat bad"><small>⛔ Banlı</small><b>'+bannedN+'</b></div>'
      +'<div class="adm2-stat warn"><small>🔇 Sohbet Yasaklı</small><b>'+chatN+'</b></div>'
      +'<div class="adm2-stat"><small>🆕 Bugünkü Kayıt</small><b>'+newToday+'</b></div>'
      +'<div class="adm2-stat warn"><small>⚠️ Bekleyen İhlal</small><b>'+pendingN+'</b></div>'
      +'</div>'
      +'<div class="adm2-card"><div class="adm2-h">⚡ Hızlı Erişim</div><div class="adm2-quick">'
      +'<button class="adm2-qbtn" onclick="admOpenTab(\'mod\')">🛡 Moderasyon Merkezi<small>Aktif cezalar, geçmiş, tek tuşla kaldırma</small></button>'
      +'<button class="adm2-qbtn" onclick="admOpenTab(\'users\')">👥 Kullanıcılar<small>Arama, filtre, profil ve ceza geçmişi</small></button>'
      +'<button class="adm2-qbtn" onclick="admOpenTab(\'coins\')">🪙 Coin Yönetimi<small>Bakiye yükleme / düşme</small></button>'
      +'<button class="adm2-qbtn" onclick="admOpenTab(\'logs\')">📋 Son İşlemler<small>Kim, ne yaptı?</small></button>'
      +'</div></div>'
      +'<div class="adm2-card"><div class="adm2-h">🕘 Son Admin İşlemleri</div>'
      +(admAudit.length?admAudit.slice(0,8).map(function(a){var t=admUserById(a.target_id);return '<div class="adm2-row"><span><b>'+esc(admActorName(a.actor_id))+'</b> · '+esc(a.action||'')+(t?' → <b>'+esc(admName(t))+'</b>':'')+'<br><small style="color:var(--mu)">'+admFmtDate(a.created_at)+(a.details?' · '+esc(a.details):'')+'</small></span><span class="adm2-meta">'+admRel(a.created_at)+'</span></div>';}).join(''):'<div class="adm2-empty">Henüz işlem kaydı yok.</div>')
      +'</div>'
      +'<div class="adm2-card"><div class="adm2-h">🤖 Otomatik Ceza Kademeleri <span>küfür filtresi</span></div><div class="adm2-empty" style="text-align:left">1. ihlal 10 dk · 2. ihlal 1 sa · 3. ihlal 24 sa · 4. ihlal 7 gün sohbet yasağı → 5. ihlalde kalıcı sohbet yasağı (admin incelemesi). Süreler <b>app_config</b> içinde tutulur.</div></div>';
  } else if(admTab==='users'){
    var q=(admQuery||'').toLocaleLowerCase('tr');
    var list=admUsers.filter(function(u){
      if(admUserFilter==='banned'&&!admIsPerm(u)) return false;
      if(admUserFilter==='chat'&&!(admIsChatPerm(u)&&!admIsPerm(u))) return false;
      if(admUserFilter==='active'&&(admIsPerm(u)||admIsChatPerm(u))) return false;
      return !q||((u.username||'')+' '+(u.display_name||'')).toLocaleLowerCase('tr').includes(q);
    });
    var fchip=function(k,l){return '<div class="adm2-fchip'+(admUserFilter===k?' on':'')+'" onclick="admSetUserFilter(\''+k+'\')">'+l+'</div>';};
    body='<div class="adm2-card"><div class="adm2-h">👥 Kullanıcı Yönetimi <span>'+list.length+' kullanıcı</span></div>'
      +'<input class="hm-in" placeholder="Kullanıcı adı veya isim ara (örn: arda)" maxlength="60" value="'+esc(admQuery)+'" data-adm-q oninput="admOnSearch(this)">'
      +'<div class="adm2-fchips">'+fchip('all','Tümü')+fchip('active','✓ Aktif')+fchip('chat','🔇 Sohbet yasak')+fchip('banned','⛔ Banlı')+'</div>'
      +(list.length?list.map(admUserCard).join(''):'<div class="adm2-empty">Kullanıcı bulunamadı. Arama/filtreyi değiştirmeyi dene.</div>')
      +'</div>';
  } else if(admTab==='mod'){
    var chatBans=admBans.filter(function(b){return b.chat_only;});
    var accBans=admBans.filter(function(b){return !b.chat_only;});
    var legacyChat=admUsers.filter(function(u){return admIsChatPerm(u)&&!admBans.some(function(b){return b.user_id===u.id&&b.chat_only&&!b.unbanned_at;});}).map(function(u){return {user_id:u.id,chat_only:true,reason:'Otomatik moderasyon / eski kayıt',banned_by:null,created_at:u.chat_banned_until,until_at:u.chat_banned_until,unbanned_at:null};});
    body='<div class="adm2-card warn-border"><div class="adm2-h">🔇 Sohbet Yasağı Alan Kullanıcılar <span>'+(chatBans.length+legacyChat.length)+' kayıt</span></div>'
      +(chatBans.length||legacyChat.length?(chatBans.concat(legacyChat)).map(admModRow).join(''):'<div class="adm2-empty">Aktif sohbet yasağı yok. 🎉</div>')
      +'</div>'
      +'<div class="adm2-card bad-border"><div class="adm2-h">⛔ Banlanan Kullanıcılar <span>'+accBans.length+' kayıt</span></div>'
      +(accBans.length?accBans.map(admModRow).join(''):'<div class="adm2-empty">Ban kaydı yok.</div>')
      +admUsers.filter(admIsPerm).filter(function(u){return !accBans.some(function(b){return b.user_id===u.id&&!b.unbanned_at;});}).map(function(u){return admModRow({user_id:u.id,chat_only:false,reason:'Eski kayıt / profil banı',banned_by:null,created_at:u.banned_until,until_at:u.banned_until,unbanned_at:null});}).join('')
      +'</div>'
      +'<div class="adm2-card"><div class="adm2-h">⚠️ Son İhlal Mesajları <span>silmek için</span></div>'
      +(admViolations.length?admViolations.slice(0,20).map(function(v){var u=admUserById(v.user_id);return '<div class="adm2-row"><span><b>'+esc(u?admName(u):String(v.user_id).slice(0,8))+'</b> · '+esc(v.word_matched||'—')+'<br><small style="color:var(--mu)">'+admFmtDate(v.created_at)+' · '+esc(v.area||'')+'</small></span><button class="soc-btn danger" onclick="admDeleteMsg(\''+(v.area==='clan'?'clan':(v.area==='room'?'room':'dm'))+'\',\''+(v.message_id||'')+'\')">Sil</button></div>';}).join(''):'<div class="adm2-empty">İhlal kaydı yok.</div>')
      +'</div>';
  } else if(admTab==='chats'){
    body='<div class="adm2-card"><div class="adm2-h">💬 Sohbet Yönetimi <span>canlı durdurma</span></div>'
      +'<div class="adm2-empty" style="text-align:left;margin-bottom:10px">Sohbet durdurulduğunda sunucu mesaj gönderimini reddeder; kullanıcıya <b>"sohbet durduruldu"</b> nedeni gösterilir. Açmak için aynı alandan <b>Aç</b> butonuna bas.</div>'
      +['global','clan','dm','room'].map(function(a){
        return '<div class="adm2-row"><span><b>'+(a==='global'?'Genel Sohbet':a==='clan'?'Klan Sohbeti':a==='dm'?'Özel Mesajlar':'Çalışma Odası Sohbeti')+'</b><br><small style="color:var(--mu)">Bu alan durdurulunca buradaki tüm konuşma durur.</small></span><span><button class="soc-btn danger" onclick="admFreezeRow(\''+a+'\',true)">⏸ Durdur</button> <button class="soc-btn ghost" onclick="admFreezeRow(\''+a+'\',false)">▶ Aç</button></span></div>';
      }).join('')
      +'</div>';
  } else if(admTab==='mods'){
    body='<div class="adm2-card"><div class="adm2-h">🎓 Moderatör Yönetimi <span>yalnızca ana admin</span></div>'
      +(admIsAdmin()?admUsers.filter(function(u){return u.role!=='admin';}).slice(0,100).map(function(u){
        return '<div class="adm2-row"><span>'+socAvatar({id:u.id,display_name:u.display_name,username:u.username},32)+' <b>'+esc(admName(u))+'</b> <small>@'+esc(u.username||'')+'</small><br><small style="color:var(--mu)">'+(u.role==='moderator'?'MODERATÖR':'üye')+' · '+admStatusBadge(u)+'</small></span><span>'+(u.role==='moderator'?'<button class="soc-btn ghost" onclick="admSetRole(\''+u.id+'\',\'user\')">Moderatörlüğü Kaldır</button>':'<button class="soc-btn ghost" onclick="admSetRole(\''+u.id+'\',\'moderator\')">Moderatör Yap</button>')+'</span></div>';
      }).join(''):'<div class="adm2-empty">Moderatör atama/kaldırma yalnızca ana admine açıktır. Moderatörler: admin oluşturamaz, rol değiştiremez, ana admini banlayamaz; ban/sohbet yasağı ve sohbet durdurma yapabilir.</div>')
      +'</div>';
  } else if(admTab==='coins'){
    var q2=(admQuery||'').toLocaleLowerCase('tr');
    var clist=admUsers.filter(function(u){return !q2||((u.username||'')+' '+(u.display_name||'')).toLocaleLowerCase('tr').includes(q2);}).slice(0,50);
    body='<div class="adm2-card"><div class="adm2-h">🪙 Coin Yönetimi <span>bakiye canlı</span></div>'
      +'<input class="hm-in" placeholder="Kullanıcı ara (ad/isim)" maxlength="60" value="'+esc(admQuery)+'" data-adm-q oninput="admOnSearch(this)">'
      +(clist.length?clist.map(function(u){
        return '<div class="adm2-ucard"><div class="adm2-utop">'+socAvatar({id:u.id,display_name:u.display_name,username:u.username},36)+'<div class="adm2-uinfo"><b>'+esc(admName(u))+'</b> <small>@'+esc(u.username||'')+'</small><div class="adm2-meta">Bakiye <b style="color:var(--gold)">'+(u.coins||0)+' 🪙</b></div></div></div>'
          +'<div class="adm2-actions"><input class="hm-in adm2-in-sm" id="adm-coin-amt-'+u.id+'" type="number" placeholder="+/- miktar"><input class="hm-in adm2-in-md" id="adm-coin-why-'+u.id+'" placeholder="Sebep" maxlength="120"><button class="soc-btn ghost" onclick="admCoinAdjust(\''+u.id+'\')">Uygula</button></div></div>';
      }).join(''):'<div class="adm2-empty">Kullanıcı bulunamadı.</div>')
      +'<div class="adm2-sub">⚙️ Sistem Ayarları (salt okunur özet)</div>'
      +'<div class="adm2-empty" style="text-align:left">'+(admConfig&&admConfig.length?admConfig.map(function(c){return esc(c.key)+': <b>'+esc(JSON.stringify(c.value_json||''))+'</b>';}).join('<br>'):'Ayar kaydı okunamadı.')+'<br><br>Satın alma: ödeme sağlayıcısı bağlı değildir; sahte başarı gösterilmez. Paketler <b>app_config</b> içinde tanımlanır, doğrulama yalnızca sunucu webhook ile coin yükler.</div>'
      +'</div>';
  } else if(admTab==='logs'){
    body='<div class="adm2-card"><div class="adm2-h">📋 İhlal Kayıtları <span>'+admViolations.length+'</span></div>'
      +(admViolations.length?admViolations.map(function(v){var u=admUserById(v.user_id);return '<div class="adm2-row"><span>'+admFmtDate(v.created_at)+' · <b>'+esc(u?admName(u):String(v.user_id).slice(0,8))+'</b><br><small style="color:var(--mu)">'+esc(v.word_matched||'—')+' · '+esc(v.action||'')+' · '+esc(v.area||'')+'</small></span></div>';}).join(''):'<div class="adm2-empty">Kayıt yok.</div>')
      +'</div><div class="adm2-card"><div class="adm2-h">🕘 Denetim Kayıtları <span>kim ne yaptı</span></div>'
      +(admAudit.length?admAudit.map(function(a){var t=admUserById(a.target_id);return '<div class="adm2-row"><span>'+admFmtDate(a.created_at)+' · <b>'+esc(a.action||'')+'</b>'+(t?' → '+esc(admName(t)):'')+'<br><small style="color:var(--mu)">İşlemi yapan: '+esc(admActorName(a.actor_id))+(a.details?' · '+esc(a.details):'')+'</small></span></div>';}).join(''):'<div class="adm2-empty">Kayıt yok.</div>')
      +'</div>';
  } else if(admTab==='themes'){
    var cur=(admMe&&admMe.profile_theme)||'default';
    var themes=[['default','Varsayılan'],['crimson','Kızıl'],['ocean','Okyanus'],['royal','Kraliyet'],['forest','Orman'],['sunset','Gün Batımı'],['gold','Altın'],['midnight','Gece']];
    body='<div class="adm2-card"><div class="adm2-h">🎨 Profil Teması <span>yetkililere özel</span></div>'
      +'<div class="adm2-empty" style="text-align:left;margin-bottom:10px">Seçtiğiniz tema profilinizde herkes tarafından görülür ve kalıcı kaydedilir.</div>'
      +'<div class="adm-theme-grid">'+themes.map(function(t){return '<button class="adm-theme adm-theme-'+t[0]+(cur===t[0]?' sel':'')+'" onclick="admSetTheme(\''+t[0]+'\')"><span class="adm-theme-sw"></span>'+t[1]+(cur===t[0]?' ✔':'')+'</button>';}).join('')+'</div>'
      +'</div>';
  }
  return '<div class="hm adm2-wrap">'
    +'<div class="adm2-hero"><div class="adm2-hero-ic">🛡</div><div><div class="adm2-hero-t">YÖNETİM PANELİ</div><div class="adm2-hero-s">VIP Kontrol Merkezi · '+(admMe&&admMe.role==='admin'?'Ana Admin':'Moderatör')+' · Yalnızca yetkililer görür</div><div class="adm2-hero-badges"><span class="adm2-pill ok">✓ '+activeN+' aktif</span><span class="adm2-pill bad">⛔ '+bannedN+' banlı</span><span class="adm2-pill warn">🔇 '+chatN+' sohbet yasak</span></div></div></div>'
    +'<div class="adm2-tabs">'+tabs.map(function(t){return '<button class="adm2-tab'+(admTab===t[0]?' on':'')+'" onclick="admOpenTab(\''+t[0]+'\')">'+t[2]+' '+t[1]+'</button>';}).join('')+'</div>'
    +(admBusy?'<div class="adm2-busy">⏳ İşlem yapılıyor…</div>':'')
    +body
    +'</div>';
}
async function admFreezeRow(area,on){
  if(!confirm(area+' sohbeti '+(on?'DURDURULACAK':'AÇILACAK')+'. Emin misin?')) return;
  admRun(async function(){
    var r=await sbClient.rpc('admin_set_chat_freeze',{p_area:area,p_frozen:on});
    if(r&&r.error) throw r.error;
  }, on?'Sohbet durduruldu.':'Sohbet açıldı.');
}
async function admSetTheme(theme){
  if(!admIsStaff()) return toast('Tema yalnızca admin/moderatörlere açıktır.');
  try{ const r=await sbClient.rpc('admin_set_my_theme',{p_theme:theme});
    if(r&&r.error) throw r.error; if(admMe){ admMe.profile_theme=theme; if(currentProfile) currentProfile.profile_theme=theme; } toast('Tema kaydedildi.'); renderApp();
  }catch(e){ toast('Tema kaydedilemedi: '+(e&&e.message||e)); }
}
