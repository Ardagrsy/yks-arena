
/* ===== Admin/Moderator/Coin/Moderasyon 5.0 (istemci) ===== */
let admMe=null, admLoading=false, admTab='overview', admUsers=[], admViolations=[], admAudit=[], admConfig=null, admCoinUsers=[], admQuery='', admBans=[];
function admIsStaff(){ return admMe&&(admMe.role==='admin'||admMe.role==='moderator'); }
function admIsAdmin(){ return admMe&&admMe.role==='admin'; }
function socRoleBadge(uid){
  const p=socProfiles[uid];
  if(uid===socUid()&&admMe) return admMe.role==='admin'?' <span class="adm-badge admin">ADMIN</span>':(admMe.role==='moderator'?' <span class="adm-badge mod">MODERATÖR</span>':'');
  const r=p&&p.role;
  if(r==='admin') return ' <span class="adm-badge admin">ADMIN</span>';
  if(r==='moderator') return ' <span class="adm-badge mod">MODERATÖR</span>';
  return '';
}
async function admLoadMe(force){
  const uid=socUid();
  if(!uid) return null;
  if(admLoading&&!force) return admMe;
  admLoading=true;
  try{ const {data,error}=await sbClient.from('profiles').select('role,profile_theme').eq('id',uid).maybeSingle();
    if(error||!data) admMe=null; else admMe=data;
    if(force&&admMe&&typeof admPatchMyRow==='function') admPatchMyRow();
  }catch(_){ admMe=null; }
  admLoading=false; return admMe;
}
function admPatchMyRow(){}
/* Benim satirima rol etiketi icin: socProfiles cache'ini tazele */
async function admRefreshMyProfileTag(){ const uid=socUid(); if(!uid) return; try{ await socLoadProfiles([uid]); if(socProfiles[uid]&&admMe) socProfiles[uid].role=admMe.role; }catch(_){} }
async function admLoadPanel(){
  if(!admIsStaff()) return;
  try{ const {data}=await sbClient.from('profiles').select('id,username,display_name,xp,level,coins,role,banned_until,chat_banned_until,created_at').order('xp',{ascending:false}).limit(300);
    admUsers=Array.isArray(data)?data:[]; }catch(_){}
  try{ const {data}=await sbClient.from('chat_violations').select('*').order('created_at',{ascending:false}).limit(200);
    admViolations=Array.isArray(data)?data:[]; }catch(_){}
  try{ const {data}=await sbClient.from('admin_audit_log').select('*').order('created_at',{ascending:false}).limit(200);
    admAudit=Array.isArray(data)?data:[]; }catch(_){}
  try{ const {data}=await sbClient.rpc('coin_config_list'); if(Array.isArray(data)) admConfig=data; }catch(_){}
  try{ const {data}=await sbClient.from('user_bans').select('*').order('created_at',{ascending:false}).limit(100); admBans=Array.isArray(data)?data:[]; }catch(_){}
}
async function admSetBan(uid){ const m=($('adm-ban-min')||{}).value; const why=(($('adm-ban-why')||{}).value||'').trim(); const mins=isNaN(+m)?0:+m;
  try{ const r=await sbClient.rpc('admin_set_ban',{p_user:uid,p_minutes:mins,p_reason:why||null,p_chat_only:false});
    if(r&&r.error) throw r.error; toast('Ban uygulandı.'); admLoadPanel().then(()=>{ if(activeTab==='admin') renderApp(); });
  }catch(e){ toast('Ban uygulanamadı: '+(e&&e.message||e)); } }
async function admUnban(uid){ try{ const r=await sbClient.rpc('admin_set_ban',{p_user:uid,p_minutes:0,p_reason:'ban kaldirildi',p_chat_only:false});
  if(r&&r.error) throw r.error; toast('Ban kaldırıldı.'); admLoadPanel().then(()=>{ if(activeTab==='admin') renderApp(); }); }catch(e){ toast('Ban kaldırılamadı: '+(e&&e.message||e)); } }
async function admChatBan(uid){ const mins=+((($('adm-chatmin')||{}).value)||60);
  try{ const r=await sbClient.rpc('admin_set_ban',{p_user:uid,p_minutes:isNaN(mins)?60:mins,p_reason:'sohbet yasagi',p_chat_only:true});
    if(r&&r.error) throw r.error; toast('Sohbet yasağı uygulandı.'); admLoadPanel().then(()=>{ if(activeTab==='admin') renderApp(); }); }catch(e){ toast('Uygulanamadı: '+(e&&e.message||e)); } }
async function admSetRole(uid,role){
  if(!admIsAdmin()) return toast('Rol değiştirme yalnızca ana adminde.');
  if(!confirm('Rol değiştirilsin mi?')) return;
  try{ const r=await sbClient.rpc('admin_set_role',{p_user:uid,p_role:role});
    if(r&&r.error) throw r.error; toast('Rol güncellendi.'); admLoadPanel().then(()=>{ if(activeTab==='admin') renderApp(); }); }catch(e){ toast('Rol değiştirilemedi: '+(e&&e.message||e)); } }
async function admCoinAdjust(uid){
  const amtEl=$('adm-coin-amt-'+uid), whyEl=$('adm-coin-why-'+uid);
  const amt=+(amtEl?amtEl.value:0); const why=((whyEl&&whyEl.value)||'').trim();
  if(!amt) return toast('Önce miktar yaz (örn. 50 veya -20).');
  const btn=[...document.querySelectorAll('button')].find(b=>(b.getAttribute('onclick')||'').includes("admCoinAdjust('"+uid+"')"));
  if(btn&&btn.dataset.busy) return; if(btn){ btn.dataset.busy='1'; btn.disabled=true; btn.textContent='İşleniyor…'; }
  try{
    const r=await sbClient.rpc('admin_coin_adjust',{p_user:uid,p_amount:amt,p_reason:why||null});
    if(r&&r.error) throw r.error;
    let bal=(r.data&&typeof r.data==='object'&&r.data.new_balance!=null)?r.data.new_balance:null;
    if(bal==null){ try{ const v=await sbClient.from('profiles').select('coins').eq('id',uid).maybeSingle(); if(v.data&&v.data.coins!=null) bal=v.data.coins; }catch(_){} }
    /* Panel satirini ve (kendi hesabimsa) profil bakiyemi ayni anda guncelle */
    const row=admUsers.find(u=>u.id===uid); if(row&&bal!=null) row.coins=bal;
    if(uid===socUid()&&currentProfile){ if(bal!=null) coinSetLocal(bal); try{ await coinRefreshMine(); }catch(_){} }
    toast(bal!=null?('Coin işlendi ✓ Yeni bakiye: '+bal):'Coin işlendi (bakiye yenileniyor).');
    if(amtEl) amtEl.value=''; if(whyEl) whyEl.value='';
    if(activeTab==='admin') renderApp();
    admLoadPanel().then(()=>{ if(activeTab==='admin') renderApp(); });
  }catch(e){ const m=modErrText((e&&e.message)||'')||((e&&e.message)||String(e)); toast('Coin işlemi başarısız: '+m); }
  finally{ if(btn){ delete btn.dataset.busy; btn.disabled=false; btn.textContent='Uygula'; } }
}

async function admFreezeChat(area,on){
  try{ const r=await sbClient.rpc('admin_set_chat_freeze',{p_area:area,p_frozen:on});
    if(r&&r.error) throw r.error; toast(on?'Sohbet durduruldu.':'Sohbet açıldı.'); admLoadPanel().then(()=>{ if(activeTab==='admin') renderApp(); }); }catch(e){ toast('İşlem başarısız: '+(e&&e.message||e)); } }
async function admDeleteMsg(kind,id){
  if(!confirm('Mesaj silinsin mi?')) return;
  try{ let r;
    if(kind==='dm') r=await sbClient.rpc('admin_delete_message',{p_kind:'dm',p_id:id});
    else if(kind==='clan') r=await sbClient.rpc('admin_delete_message',{p_kind:'clan',p_id:id});
    else r=await sbClient.rpc('admin_delete_message',{p_kind:'room',p_id:id});
    if(r&&r.error) throw r.error; toast('Mesaj silindi.'); admLoadPanel().then(()=>{ if(activeTab==='admin') renderApp(); }); }catch(e){ toast('Silinemedi: '+(e&&e.message||e)); } }
function admOpenTab(t){ admTab=t; admLoadPanel().then(()=>renderApp()); }
async function admOpen(){ activeTab='admin'; renderApp(); await admLoadMe(true); admLoadPanel().then(()=>{ if(activeTab==='admin') renderApp(); }); }
async function admLoadMeForRender(){ if(admMe&&admMe.role) return; admMe=null; await admLoadMe(true); admRefreshMyProfileTag(); }
let _coinSeq=0, _coinLocalAt=0;
async function coinRefreshMine(){
  if(!socUid()||coinRefreshBusy) return; coinRefreshBusy=true;
  const seqAtStart=_coinSeq, t0=Date.now();
  try{ const {data,error}=await sbClient.from('profiles').select('coins').eq('id',socUid()).maybeSingle();
    if(!error&&data&&currentProfile){
      /* Bu okuma basladiktan SONRA RPC'den gelen yeni bakiye varsa onu ezme (yaris durumu) */
      if(_coinSeq!==seqAtStart) return;
      currentProfile.coins=data.coins;
    }
  }catch(_){} finally{ coinRefreshBusy=false; }
}
let coinRefreshBusy=false;
function coinSetLocal(v){ _coinSeq++; _coinLocalAt=Date.now(); if(currentProfile) currentProfile.coins=v; }

/* ===== Moderasyon istemci yardimcilari (asıl yaptırım backend RPC + trigger) ===== */
function modErrText(msg){
  msg=String(msg||'');
  if(/profanity_violation_permanent/.test(msg)) return 'Mesajın engellendi: tekrarlanan ihlaller nedeniyle sohbet erişimin admin incelemesine alındı.';
  if(/profanity_violation/.test(msg)) return 'Mesajın engellendi ve sana sohbet yasağı uygulandı: '+msg.replace('profanity_violation:','');
  if(/chat_frozen/.test(msg)) return 'Bu sohbet geçici olarak durduruldu; yönetici açana kadar mesaj gönderilemez.';
  if(/chat_banned_until/.test(msg)) return 'Sohbet yasağın sürüyor (bitiş: '+msg.replace('chat_banned_until:','')+').';
  if(/account_banned/.test(msg)) return 'Hesabın banlı; mesaj gönderilemez.';
  return null;
}
async function modCheck(area,text){
  try{ const r=await sbClient.rpc('moderate_message',{p_area:area,p_text:String(text||'')});
    if(r&&r.data&&r.data.allowed===false) return {blocked:true,reason:modErrText(r.data.reason||'profanity_violation')||'Mesaj moderasyon nedeniyle engellendi.',data:r.data};
    if(r&&r.error){ const t=modErrText(r.error.message); if(t) return {blocked:true,reason:t}; }
    return {blocked:false};
  }catch(e){ const t=modErrText(e&&e.message); return t?{blocked:true,reason:t}:{blocked:false}; }
}
