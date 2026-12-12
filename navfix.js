
/* ===== Sayfa gecmisi + geri tusu (3.0 duzeltmesi) =====
   Model: navStack = uygulama ici sayfa gecmisi (snapshot'lar).
   - goTo(fn): yeni sayfaya gecmeden once mevcut sayfanin snapshot'ini stack'e iter.
   - Yalnizca renderApp() uzerinden degil, tum gezinme noktalari ayni yoldan gecer.
   - Geri tusu = stack bos degilse ve aktif sayfa home degilse gorunur.
   - Tarayici popstate de ayni stack'i kullanir (pushState entegrasyonu). */
var navStack=[], navRestoring=false, navInApp=0;
function navSnapshot(){
  try{return {tab:activeTab, socTab:socTab, socConvPeer:socConvPeer, duelView:(typeof duelView!=='undefined'?duelView:undefined), lessonsView:lessonsView, qbankSig:(typeof getRouteSig==='function'?getRouteSig():activeTab), scroll:window.scrollY||0}}catch(_){return{tab:activeTab,scroll:0}}
}
function navLabel(s){
  var map={home:'Ana Sayfa',profile:'Profil',settings:'Ayarlar',lessons:'Dersler',qbank:'Soru Bankası',study:'Çalışma',compete:'Rekabet',duels:'Yarışmalar',leagues:'Ligler',clan:'Klan',coach:'YKS Koçu',calendar:'Takvim',smartcards:'Akıllı Kartlar',deneme:'Denemeler',social:'Sosyal',soon:'Sayfa'};
  if(!s) return 'Geri';
  if(s.tab==='social' && s.socConvPeer) return 'Sohbetler';
  if(s.tab==='social' && s.socTab==='chats') return 'Sosyal';
  return map[s.tab]||'Geri';
}
function navPushCurrent(reason){
  var s=navSnapshot();
  if(s.tab==='home' && !navStack.length) return;
  var top=navStack[navStack.length-1];
  if(top && top.tab===s.tab && top.socTab===s.socTab && top.socConvPeer===s.socConvPeer && top.qbankSig===s.qbankSig) return;
  navStack.push(s);
  if(navStack.length>40) navStack.shift();
}
function navApply(s){
  if(!s) return;
  activeTab=s.tab;
  if(s.tab==='social'){ if(s.socTab) socTab=s.socTab; socConvPeer=(s.socTab==='chats'?s.socConvPeer:null); }
  if(typeof duelView!=='undefined' && s.duelView) duelView=s.duelView;
  if(s.lessonsView) lessonsView=s.lessonsView;
}
function navBack(){
  if(navRestoring) return;
  if(activeTab==='social' && socConvPeer){ socConvPeer=null; renderApp(); navScrollSave('social',(navStack[navStack.length-1]||{}).scroll); return; }
  var prev=navStack.pop();
  if(!prev){ activeTab='home'; renderApp(); return; }
  navRestoring=true;
  navApply(prev);
  renderApp();
  navRestoring=false;
  navScrollSave(prev.tab, prev.scroll);
  try{ if(history && history.state && history.state.navModal) history.back(); }catch(_){}
}
function navScrollSave(tab,y){ requestAnimationFrame(function(){ try{ window.scrollTo(0, y||0); }catch(_){} }); }
function navCanBack(){ return activeTab!=='home' && (navStack.length>0 || activeTab==='social' && socConvPeer); }
function navBackBtnHtml(){
  if(!navCanBack()) return '';
  var prev=navStack[navStack.length-1];
  var lbl=(activeTab==='social'&&socConvPeer)?'Sohbetler':navLabel(prev);
  return `<button class="ya-back-btn" onclick="navBack()" aria-label="Geri">&#8592; ${esc(lbl)}</button>`;
}
function navPushBrowser(){
  try{
    var s=navSnapshot();
    history.pushState({navModal:true,sig:s.qbankSig},'','#'+s.tab);
  }catch(_){}
}
window.addEventListener('popstate',function(e){
  if(navRestoring) return;
  if(navStack.length){ navBack(); }
});
