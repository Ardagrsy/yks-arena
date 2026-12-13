function admFmtDate(iso){ if(!iso) return '-'; try{ return new Date(iso).toLocaleString('tr-TR'); }catch(_){ return iso; } }
function admIsBanned(u){ return u&&(u.banned_until&&new Date(u.banned_until)>new Date()); }
function admIsChatBanned(u){ return u&&(u.chat_banned_until&&new Date(u.chat_banned_until)>new Date()); }
function renderAdminPage(){
  if(!admIsStaff()) return `<div class="hm"><div class="hm-card ya2-card"><div class="hm-h">Yönetim <span>yetkisiz</span></div><div class="hm-empty">Bu ekrana yalnızca admin ve moderatörler erişebilir.</div><button class="hm-btn" onclick="activeTab='home';renderApp()">Ana Sayfaya Dön</button></div></div>`;
  const total=admUsers.length, activeN=admUsers.filter(u=>!admIsBanned(u)).length, bannedN=admUsers.filter(u=>admIsBanned(u)).length;
  const modN=admUsers.filter(u=>u.role==='moderator').length, totalCoins=admUsers.reduce((a,u)=>a+(u.coins||0),0);
  const tabs=[['overview','Genel Bakış'],['users','Kullanıcılar'],['bans','Ban Yönetimi'],['chats','Sohbet Yönetimi'],['mods','Moderatörler'],['coins','Coin Yönetimi'],['logs','İhlal & Kayıtlar'],['themes','Tema Yönetimi']];
  let body='';
  if(admTab==='overview'){
    body=`<div class="adm-grid">
      <div class="adm-stat"><small>Toplam Kullanıcı</small><b>${total}</b></div>
      <div class="adm-stat"><small>Aktif Kullanıcı</small><b>${activeN}</b></div>
      <div class="adm-stat"><small>Banlı Kullanıcı</small><b>${bannedN}</b></div>
      <div class="adm-stat"><small>Moderatör</small><b>${modN}</b></div>
      <div class="adm-stat"><small>Toplam Coin</small><b>${totalCoins}</b></div>
      <div class="adm-stat"><small>Güncel İhlal</small><b>${admViolations.length}</b></div></div>
    <div class="hm-card ya2-card"><div class="hm-h">Ceza Kademeleri <span>otomatik</span></div><div class="hm-empty">1. ihlal 10 dk · 2. ihlal 1 sa · 3. ihlal 24 sa · 4. ihlal 7 gün · Sonrası admin incelemesine düşer (kalıcı sohbet yasağı). Süreler app_config'te tutulur, admin değiştirebilir.</div></div>`;
  } else if(admTab==='users'){
    const q=admQuery.toLocaleLowerCase('tr');
    const list=admUsers.filter(u=>!q||(u.username||'').toLocaleLowerCase('tr').includes(q)||(u.display_name||'').toLocaleLowerCase('tr').includes(q));
    body=`<div class="hm-card ya2-card"><div class="hm-h">Kullanıcılar <span>${list.length}</span></div>
    <input class="hm-in" placeholder="Kullanıcı adı veya isim ara" maxlength="60" value="${esc(admQuery)}" oninput="admQuery=this.value;renderApp()" style="margin-bottom:10px">
    ${list.map(u=>{ const viol=admViolations.filter(v=>v.user_id===u.id);
      return `<div class="adm-user">
        <div class="adm-user-top">${socAvatar({id:u.id,display_name:u.display_name,username:u.username},34)}<div><b>${esc(u.display_name||'Oyuncu')}</b> <small>@${esc(u.username||'')}</small> ${u.role==='admin'?'<span class="adm-badge admin">ADMIN</span>':(u.role==='moderator'?'<span class="adm-badge mod">MODERATÖR</span>':'')}<div class="vc-sub">Seviye ${u.level||1} · ${u.xp||0} XP · Coin ${u.coins||0} ${admIsBanned(u)?'· <span style="color:#ff6b6b">BANLI</span>':''} ${admIsChatBanned(u)?'· <span style="color:#fbbf24">sohbet yasak</span>':''}</div></div></div>
        <div class="adm-actions">
          <input class="hm-in adm-in-sm" id="adm-ban-min" type="number" placeholder="dk (0=kalıcı yerine süre)" min="0">
          <input class="hm-in adm-in-md" id="adm-ban-why" placeholder="Ban sebebi" maxlength="120">
          <button class="soc-btn danger" onclick="admSetBan('${u.id}')">Banla</button>
          <button class="soc-btn ghost" onclick="admUnban('${u.id}')">Banı Kaldır</button>
          <input class="hm-in adm-in-sm" id="adm-chatmin" type="number" placeholder="sohbet dk" min="1" value="60">
          <button class="soc-btn ghost" onclick="admChatBan('${u.id}')">Sohbet Yasakla</button>
        </div>
        <details><summary class="vc-sub">Geçmiş cezalar (${viol.length})</summary>${viol.length?viol.map(v=>`<div class="vc-sub">${admFmtDate(v.created_at)} · ${esc(v.action||'')} · ${esc(v.reason||v.word_matched||'')}</div>`).join(''):'<div class="vc-sub">Kayıt yok.</div>'}</details>
      </div>`}).join('')||'<div class="hm-empty">Kullanıcı bulunamadı.</div>'}
    </div>`;
  } else if(admTab==='bans'){
    body=`<div class="hm-card ya2-card"><div class="hm-h">Ban Kayıtları <span>${admBans.length}</span></div>
    ${admBans.length?admBans.map(b=>{ const u=admUsers.find(x=>x.id===b.user_id); return `<div class="adm-row"><span>${esc(u?(u.display_name||u.username||''):String(b.user_id).slice(0,8))} · ${b.chat_only?'sohbet':'genel'} · bitiş ${admFmtDate(b.until_at)} · ${esc(b.reason||'')} ${b.unbanned_at?'· <span style="color:#35D49A">kaldırıldı</span>':''}</span>${b.unbanned_at?'':`<button class="soc-btn ghost" onclick="admUnban('${b.user_id}')">Kaldır</button>`}</div>`}).join(''):'<div class="hm-empty">Ban kaydı yok.</div>'}
    </div>`;
  } else if(admTab==='chats'){
    body=`<div class="hm-card ya2-card"><div class="hm-h">Sohbet Yönetimi <span>canlı</span></div>
    <div class="hm-empty" style="margin-bottom:10px">Sohbet durdurulduğunda backend mesaj gönderimini reddeder ve kullanıcıya "sohbet durduruldu" nedeni gösterilir.</div>
    ${['global','clan','dm','room'].map(a=>`<div class="adm-row"><span>${a==='global'?'Genel Sohbet':a==='clan'?'Klan Sohbeti':a==='dm'?'Özel Mesajlar':'Çalışma Odası Sohbeti'}</span><span><button class="soc-btn danger" onclick="admFreezeChat('${a}',true)">Durdur</button> <button class="soc-btn ghost" onclick="admFreezeChat('${a}',false)">Aç</button></span></div>`).join('')}
    <div class="ya2-sub">Son ihlal mesajları (silmek için)</div>
    ${admViolations.slice(0,20).map(v=>`<div class="adm-row"><span>${esc(v.word_matched||'')} · ${admFmtDate(v.created_at)}</span><button class="soc-btn danger" onclick="admDeleteMsg('${v.area==='clan'?'clan':(v.area==='room'?'room':'dm')}','${v.message_id||''}')">Sil</button></div>`).join('')||'<div class="hm-empty">İhlal kaydı yok.</div>'}
    </div>`;
  } else if(admTab==='mods'){
    body=`<div class="hm-card ya2-card"><div class="hm-h">Moderatör Yönetimi <span>yalnızca ana admin</span></div>
    ${admIsAdmin()?admUsers.filter(u=>u.role!=='admin').slice(0,100).map(u=>`<div class="adm-row"><span>${esc(u.display_name||u.username||'')} — ${u.role==='moderator'?'MODERATÖR':'üye'}</span><span>${u.role==='moderator'?`<button class="soc-btn ghost" onclick="admSetRole('${u.id}','user')">Moderatörlüğü Kaldır</button>`:`<button class="soc-btn ghost" onclick="admSetRole('${u.id}','moderator')\">Moderatör Yap</button>`}</span></div>`).join(''):'<div class="hm-empty">Moderatör atama/kaldırma yalnızca ana admine açıktır. Moderatörler admin oluşturamaz, rol değiştiremez, ana admini banlayamaz.</div>'}
    </div>`;
  } else if(admTab==='coins'){
    const cfgs=admConfig||[];
    body=`<div class="hm-card ya2-card"><div class="hm-h">Coin Yönetimi <span>bakiye canlı</span></div>
    <input class="hm-in" placeholder="Kullanıcı ara (ad/isim)" maxlength="60" value="${esc(admQuery)}" oninput="admQuery=this.value;renderApp()" style="margin-bottom:10px">
    ${admUsers.filter(u=>{const q=admQuery.toLocaleLowerCase('tr'); return !q||((u.username||'')+(u.display_name||'')).toLocaleLowerCase('tr').includes(q)}).slice(0,50).map(u=>`<div class="adm-user"><b>${esc(u.display_name||'Oyuncu')}</b> <small>@${esc(u.username||'')}</small> · Coin <b>${u.coins||0}</b>
      <div class="adm-actions"><input class="hm-in adm-in-sm" id="adm-coin-amt-${u.id}" type="number" placeholder="+/- miktar"><input class="hm-in adm-in-md" id="adm-coin-why-${u.id}" placeholder="Sebep" maxlength="120"><button class="soc-btn ghost" onclick="admCoinAdjust('${u.id}')">Uygula</button></div></div>`).join('')||'<div class="hm-empty">Kullanıcı bulunamadı.</div>'}
    <div class="ya2-sub">Ayarlar (joker fiyatları / paketler / cezalar)</div>
    <div class="hm-empty">${cfgs.length?cfgs.map(c=>`${esc(c.key)}: <b>${esc(JSON.stringify(c.value_json||''))}</b>`).join('<br>'):'Ayar kaydı okunamadı (migration sonrası görünür).'}</div>
    <div class="hm-empty">Satın alma: ödeme sağlayıcısı bağlı değil; sahte başarı gösterilmez. Paketler app_config'te tanımlanır, doğrulama yalnızca backend webhook ile coin yükler.</div>
    </div>`;
  } else if(admTab==='logs'){
    body=`<div class="hm-card ya2-card"><div class="hm-h">İhlal Kayıtları <span>${admViolations.length}</span></div>
    ${admViolations.map(v=>`<div class="adm-row"><span>${admFmtDate(v.created_at)} · kullanıcı ${esc(String(v.user_id||'').slice(0,8))} · ${esc(v.word_matched||'')} · ${esc(v.action||'')}</span></div>`).join('')||'<div class="hm-empty">Kayıt yok.</div>'}
    <div class="ya2-sub">Denetim Kayıtları (admin/moderatör işlemleri)</div>
    ${admAudit.map(a=>`<div class="adm-row"><span>${admFmtDate(a.created_at)} · ${esc(a.action||'')} · hedef ${esc(String(a.target_id||'').slice(0,8))} · ${esc(a.details||'')}</span></div>`).join('')||'<div class="hm-empty">Kayıt yok.</div>'}
    </div>`;
  } else if(admTab==='themes'){
    const cur=(admMe&&admMe.profile_theme)||'default';
    const themes=[['default','Varsayılan'],['crimson','Kızıl'],['ocean','Okyanus'],['royal','Kraliyet'],['forest','Orman'],['sunset','Gün Batımı'],['gold','Altın'],['midnight','Gece']];
    body=`<div class="hm-card ya2-card"><div class="hm-h">Profil Teması <span>yetkililere özel</span></div>
    <div class="hm-empty">Seçtiğiniz tema profilinizde herkes tarafından görülür ve kalıcı kaydedilir.</div>
    <div class="adm-theme-grid">${themes.map(t=>`<button class="adm-theme adm-theme-${t[0]} ${cur===t[0]?'sel':''}" onclick="admSetTheme('${t[0]}')"><span class="adm-theme-sw"></span>${t[1]}${cur===t[0]?' ✔':''}</button>`).join('')}</div>
    </div>`;
  }
  return `<div class="hm"><div class="league-top"><div class="league-icon-big" style="background:linear-gradient(135deg,#ff5f6d,#7c5cff)">🛡</div><div class="league-title-main">YÖNETİM PANELİ</div><div class="league-sub-main">${admMe&&admMe.role==='admin'?'Ana Admin':'Moderatör'} · Yalnızca yetkililer görür</div></div>
  <div class="adm-tabs">${tabs.map(t=>`<button class="chip ${admTab===t[0]?'on':''}" onclick="admOpenTab('${t[0]}')">${t[1]}</button>`).join('')}</div>
  ${body}</div>`;
}
async function admSetTheme(theme){
  if(!admIsStaff()) return toast('Tema yalnızca admin/moderatörlere açıktır.');
  try{ const r=await sbClient.rpc('admin_set_my_theme',{p_theme:theme});
    if(r&&r.error) throw r.error; if(admMe){ admMe.profile_theme=theme; if(currentProfile) currentProfile.profile_theme=theme; } toast('Tema kaydedildi.'); renderApp();
  }catch(e){ toast('Tema kaydedilemedi: '+(e&&e.message||e)); }
}
