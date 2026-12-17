// ===== GELİŞİM ANALİZİ — deneme dahil TÜM verilerden (deneme sayfasına dokunulmaz) =====
function openAnalysis(){
  ensureLessonsLoaded(); ensureQBankLoaded(); calEnsureLoaded();
  if(typeof ensureSmartCardsLoaded==='function') try{ ensureSmartCardsLoaded(); }catch(_){}
  activeTab='analysis'; try{navPushTab();}catch(_){}
  renderApp(); window.scrollTo(0,0);
  try{ if(typeof denemeLoad==='function' && denemeLoadedUid!==currentUser.id && !denemeLoading) denemeLoad(); }catch(_){}
  try{ if(typeof focusLoadHistory==='function') focusLoadHistory(); }catch(_){}
}
function anTrend(tr){
  if(tr==null) return '';
  const up=tr>0;
  return '<div class="ys-rank"><span>Önceki denemeye göre fark</span><b style="color:'+(up?'var(--ok)':(tr<0?'var(--no)':'var(--mu)'))+';">'+(up?'▲ +':(tr<0?'▼ ':''))+tr+' net</b></div>';
}
function renderAnalysisPage(){
  ensureLessonsLoaded(); ensureQBankLoaded(); calEnsureLoaded();
  if(typeof ensureSmartCardsLoaded==='function') try{ ensureSmartCardsLoaded(); }catch(_){}
  var top = '<div class="dn-top"><div class="icon-btn" onclick="activeTab=\'study\';renderApp();window.scrollTo(0,0)" aria-label="Geri">'+ICO.back+'</div><h2>Gelişim Analizi</h2></div>';
  var lessonCalcs = calcOverallLessonStats();
  var tytL = calcExamStats('TYT'), aytL = calcExamStats('AYT');
  var qb = calcQBankSummary('');
  var wrongs = ysDueCounts();
  var fc = (typeof fcStatsSummary==='function') ? fcStatsSummary('') : {total:0,learned:0,due:0,hard:0,totalReviews:0};
  var streak = calcStreak();
  var daySt = calDayStats(calTodayStr());
  var weekSt = (typeof calWeekStats==='function') ? calWeekStats(calTodayStr()) : {doneMin:0,done:0,total:0};
  var todayMin = (typeof homeTodayMinutes==='function') ? homeTodayMinutes() : daySt.doneMin;
  var overdue = (typeof calOverdueTasks==='function') ? calOverdueTasks() : [];
  var denemeSummary = '';
  try{
    var tytSorted = (typeof dnSorted==='function') ? dnSorted('TYT') : [];
    var aytSorted = (typeof dnSorted==='function') ? dnSorted('AYT') : [];
    var fmt = function(e){ if(!e) return null; var st = dnStats(e); return { name:e.name, date:e.date, net:st.net, max:st.max }; };
    var lt = fmt(tytSorted.length?tytSorted[tytSorted.length-1]:null);
    var la = fmt(aytSorted.length?aytSorted[aytSorted.length-1]:null);
    var tytTrend = tytSorted.length>=2 ? (dnStats(tytSorted[tytSorted.length-1]).net - dnStats(tytSorted[tytSorted.length-2]).net) : null;
    var aytTrend = aytSorted.length>=2 ? (dnStats(aytSorted[aytSorted.length-1]).net - dnStats(aytSorted[aytSorted.length-2]).net) : null;
    denemeSummary = '<div class="hm-card"><div class="hm-h">📝 Deneme Performansın <span onclick="openDeneme()" style="cursor:pointer">Denemeler &gt;</span></div>'
      + (lt ? '<div class="ys-rank"><span>Son TYT · '+esc(lt.name||'')+' ('+esc(lt.date||'')+')</span><b style="color:#fff;">'+lt.net+' / '+lt.max+' net</b></div>' : '<div class="ys-rank"><span>Son TYT denemen</span><b style="color:var(--mu);">Henüz yok</b></div>')
      + anTrend(tytTrend)
      + (la ? '<div class="ys-rank"><span>Son AYT · '+esc(la.name||'')+' ('+esc(la.date||'')+')</span><b style="color:#fff;">'+la.net+' / '+la.max+' net</b></div>' : '<div class="ys-rank"><span>Son AYT denemen</span><b style="color:var(--mu);">Henüz yok</b></div>')
      + anTrend(aytTrend)
      + '<div style="font-size:11px;color:var(--mu);margin-top:6px;">Deneme girişi ve net hesapları Deneme Sonuçları sayfasında aynen durur; bu bölüm tüm verilerinden oluşan gelişim özetini gösterir.</div></div>';
  }catch(_){}
  var bars = (typeof homeSubjectBars==='function') ? homeSubjectBars() : [];
  var weak = [];
  try{
    Object.keys(YKS_TOPIC_MAP).forEach(function(tid){
      var r=getTopicProgress(tid); var b=(typeof getTopicBankStats==='function')?getTopicBankStats(tid):{correct:0,wrong:0};
      var w=r.wrong+b.wrong, tot=w+r.correct+b.correct;
      if(tot>=5 && w>=3){ var e=YKS_TOPIC_MAP[tid]; weak.push({name:e.subj.name+' / '+e.topic.title,w:w,tot:tot,pct:Math.round(w/tot*100)}); }
    });
    weak.sort(function(a,b){ return b.pct-a.pct || b.w-a.w; });
  }catch(_){}
  var accuracy = (qb.correct+qb.wrong)>0 ? Math.round(qb.correct/(qb.correct+qb.wrong)*100) : 0;
  function card(label,val,sub,color){ return '<div class="ls-stat-box"><div class="ls-stat-val" style="color:'+(color||'#fff')+';">'+val+'</div><div class="ls-stat-lbl">'+label+'</div><div style="font-size:10px;color:var(--mu);margin-top:2px;">'+(sub||'')+'</div></div>'; }
  var barsHtml = bars.length ? '<div style="margin-top:10px;">'+bars.map(function(b){ var tot=b.correct+b.wrong; var pp=tot?Math.round(b.correct/tot*100):0; return '<div style="margin-bottom:8px;"><div style="display:flex;justify-content:space-between;font-size:12px;"><span style="color:#fff;font-weight:700;">'+esc(b.name)+'</span><span style="color:var(--mu);">'+b.solved+' çözüm · %'+pp+' doğru</span></div><div class="hm-bar" style="margin-top:4px;"><div style="width:'+pp+'%"></div></div></div>'; }).join('')+'</div>' : '';
  var weakHtml = weak.length ? weak.slice(0,6).map(function(w){ return '<div class="ys-rank"><span>'+esc(w.name)+'</span><b style="color:var(--no);">%'+w.pct+' yanlış ('+w.w+'/'+w.tot+')</b></div>'; }).join('') : '<div class="hm-empty">Yeterli veri yok. Konularda soru çözdükçe zayıf konuların burada belirecek.</div>';
  return '<div class="hm">'+top
    + '<div class="ls-hero" style="margin:0 20px 12px;"><div class="ls-stats-grid">'
    + card('Çalışma Serisi', streak+' gün', streak>=7?'Seri çok iyi gidiyor':(streak>0?'Devam et!':'Bugün başla'), 'var(--gold)')
    + card('Bugün Çalışılan', todayMin+' dk', 'Planlanan: '+daySt.plannedMin+' dk', '#fff')
    + card('Bu Hafta (takvim dk)', weekSt.doneMin+' dk', weekSt.done+'/'+weekSt.total+' görev', '#fff')
    + card('Soru Bankası Doğruluğu', '%'+accuracy, qb.correct+' doğru · '+qb.wrong+' yanlış', qb.correct>=qb.wrong?'var(--ok)':'var(--no)')
    + '</div></div>'
    + denemeSummary
    + '<div class="hm-card"><div class="hm-h">📚 Ders İlerlemen (konu tamamlama)</div>'
    + '<div class="ys-rank"><span>TYT Konuları</span><b style="color:#fff;">'+tytL.completed+'/'+tytL.total+' (%'+tytL.pct+')</b></div><div class="hm-bar"><div style="width:'+tytL.pct+'%"></div></div>'
    + '<div class="ys-rank" style="margin-top:8px;"><span>AYT Konuları</span><b style="color:#fff;">'+aytL.completed+'/'+aytL.total+' (%'+aytL.pct+')</b></div><div class="hm-bar"><div style="width:'+aytL.pct+'%"></div></div>'
    + '<div class="ys-rank" style="margin-top:8px;"><span>Genel İlerleme</span><b style="color:var(--gold);">%'+lessonCalcs.pct+'</b></div>'
    + '<div class="hm-btns" style="margin-top:8px;"><button class="hm-btn fill" onclick="openLessonsTab()">Derslere Git</button></div></div>'
    + '<div class="hm-card"><div class="hm-h">🎯 Soru Bankası Performansın</div><div class="ls-stats-grid">'
    + card('Toplam Soru', qb.total, '', '#fff')
    + card('Çözülen (defa)', qb.solvedAttempts, qb.solvedUnique+' farklı soru', 'var(--or-2)')
    + card('Aktif Yanlış', qb.wrongActive, 'Bugün tekrar: '+wrongs.due+' · Geciken: '+wrongs.overdue, 'var(--no)')
    + card('Sonra Çöz İşaretli', qb.laterCount, '', 'var(--gold)')
    + '</div>' + barsHtml
    + '<div class="hm-btns" style="margin-top:8px;"><button class="hm-btn fill" onclick="openQBankTab()">Soru Bankası</button><button class="hm-btn" onclick="goWrongBook()">📒 Yanlış Defteri</button></div></div>'
    + '<div class="hm-card"><div class="hm-h">⚠️ Geliştirilmesi Gereken Konular</div>' + weakHtml + '</div>'
    + '<div class="hm-card"><div class="hm-h">🗂️ Akıllı Kartlar &amp; Tekrar</div>'
    + '<div class="ys-rank"><span>Toplam Kart</span><b style="color:#fff;">'+fc.total+'</b></div>'
    + '<div class="ys-rank"><span>Bugün Tekrar Bekleyen</span><b style="color:var(--gold);">'+fc.due+'</b></div>'
    + '<div class="ys-rank"><span>Öğrenilen Kart</span><b style="color:var(--ok);">'+fc.learned+'</b></div>'
    + (overdue.length?'<div class="ys-rank"><span>Geciken Takvim Görevi</span><b style="color:var(--no);">'+overdue.length+' görev</b></div>':'')
    + '<div class="hm-btns" style="margin-top:8px;"><button class="hm-btn fill" onclick="openSmartCardsTab()">Akıllı Kartlar</button><button class="hm-btn" onclick="openCalendarTab(\'day\')">Takvimim</button></div></div>'
    + '<div class="hm-card" onclick="openTargetUni()" style="cursor:pointer;"><div class="hm-h">🎓 Üniversite Hedefim <span>'+(((coachSettings&&coachSettings.targetUni)||'')?'Değiştir >':'Belirle >')+'</span></div><div style="font-size:12px;color:var(--mu);line-height:1.6;">'+(((coachSettings&&coachSettings.targetUni)||'')?esc(coachSettings.targetUni)+(coachSettings.targetDepartment?' · '+esc(coachSettings.targetDepartment):'')+((coachSettings.targetRank)?' · Taban sıralama ~'+tuFmtNum(coachSettings.targetRank):''):'Üniversite ve bölüm seç, taban sıralamayı gör.')+'</div></div>'
    + '<div class="hm-card"><div class="hm-h">🤖 Koç Önerisi</div><div style="font-size:12px;color:var(--mu);line-height:1.6;">Verilerinin tamamı (deneme, dersler, soru bankası, yanlışlar, akıllı kartlar, takvim) YKS Koçu\'na aktarılır; koç sana bu verilerle kişiye özel plan ve ders hatırlatması yapar.</div><div class="hm-btns" style="margin-top:8px;"><button class="hm-btn fill" onclick="openCoachTab(\'chat\')">Koça Sor</button></div></div>'
    + '</div>';
}
