/* YKS ARENA - Mobil & PWA Köprüsü (Capacitor + Web Uyumlu) */
(function () {
  'use strict';

  var Cap = window.Capacitor || null;
  var Plugins = (Cap && Cap.Plugins) || {};
  var isNative = !!(Cap && typeof Cap.isNativePlatform === 'function' && Cap.isNativePlatform());
  var platform = (Cap && typeof Cap.getPlatform === 'function' && Cap.getPlatform()) || 'web';
  var isTouch = ('ontouchstart' in window) || (navigator.maxTouchPoints > 0);

  var rootEl = document.documentElement;
  if (isNative) {
    rootEl.classList.add('is-native-app', 'platform-' + platform);
  } else {
    rootEl.classList.add('is-web-app');
  }
  if (isTouch) rootEl.classList.add('is-mobile-touch');

  var state = {
    isNative: isNative,
    platform: platform,
    online: typeof navigator !== 'undefined' ? navigator.onLine !== false : true,
    notifPermission: 'unknown',
    pushToken: '',
    lastBackTs: 0,
    splashHidden: false,
    pwaPrompt: null,
    isStandalone: false,
    isIOSWeb: false,
    pwaDismissed: false
  };

  try {
    state.isStandalone = (window.matchMedia && window.matchMedia('(display-mode: standalone)').matches) ||
      window.navigator.standalone === true || isNative;
    state.isIOSWeb = !isNative && /iphone|ipad|ipod/i.test(navigator.userAgent || '');
    state.pwaDismissed = sessionStorage.getItem('yks_pwa_dismissed') === '1';
  } catch (_) {}

  function safeToast(msg, kind) {
    try {
      if (typeof window.toast === 'function') {
        window.toast(msg, kind);
        return;
      }
    } catch (_) {}
    try {
      console.log('[YKS Mobile]', msg);
    } catch (_) {}
  }

  function haptic(kind) {
    try {
      var Haptics = Plugins.Haptics;
      if (isNative && Haptics) {
        if (kind === 'success' || kind === 'warning' || kind === 'error') {
          var map = { success: 'SUCCESS', warning: 'WARNING', error: 'ERROR' };
          Haptics.notification({ type: map[kind] }).catch(function () {});
        } else if (kind === 'medium' || kind === 'heavy') {
          Haptics.impact({ style: kind === 'heavy' ? 'HEAVY' : 'MEDIUM' }).catch(function () {});
        } else {
          Haptics.impact({ style: 'LIGHT' }).catch(function () {});
        }
        return;
      }
      if (navigator.vibrate) {
        if (kind === 'error') navigator.vibrate([22, 30, 22]);
        else if (kind === 'success') navigator.vibrate([12, 24, 18]);
        else navigator.vibrate(10);
      }
    } catch (_) {}
  }

  /* ===== Ağ & Çevrimdışı Yönetimi ===== */
  function renderOfflineBar() {
    try {
      var bar = document.getElementById('yks-offline-bar');
      if (!state.online) {
        if (!bar) {
          bar = document.createElement('div');
          bar.id = 'yks-offline-bar';
          bar.setAttribute('role', 'status');
          bar.innerHTML = '<span>📡 İnternet bağlantısı yok — Çevrimdışı verilerin korunuyor</span><button type="button" id="yks-offline-retry">Yenile</button>';
          document.body.appendChild(bar);
          var btn = document.getElementById('yks-offline-retry');
          if (btn) {
            btn.addEventListener('click', function () {
              checkNetworkNow(true);
            });
          }
        }
        document.body.classList.add('is-offline');
      } else {
        if (bar) bar.remove();
        document.body.classList.remove('is-offline');
      }
    } catch (_) {}
  }

  function setOnlineStatus(nextOnline, announce) {
    var prev = state.online;
    state.online = !!nextOnline;
    renderOfflineBar();
    if (announce && prev !== state.online) {
      if (!state.online) {
        safeToast('İnternet bağlantısı kesildi. Çevrimdışı notların ve yerel verilerin korunuyor.', 'err');
      } else {
        safeToast('İnternet bağlantısı yeniden kuruldu ✓', 'ok');
        try {
          if (typeof window.init === 'function' && !window.currentUser) {
            window.init();
          }
        } catch (_) {}
      }
    }
  }

  async function checkNetworkNow(userTriggered) {
    try {
      if (Plugins.Network && typeof Plugins.Network.getStatus === 'function') {
        var st = await Plugins.Network.getStatus();
        setOnlineStatus(!!(st && st.connected), true);
        if (userTriggered && st && st.connected && typeof window.init === 'function' && !window.currentUser) {
          window.init();
        }
        if (userTriggered && (!st || !st.connected)) {
          safeToast('Hâlâ internet bağlantısı bulunamadı. Wi-Fi veya mobil veriyi kontrol et.', 'err');
        }
        return !!(st && st.connected);
      }
    } catch (_) {}
    var navOn = typeof navigator !== 'undefined' ? navigator.onLine !== false : true;
    setOnlineStatus(navOn, true);
    if (userTriggered && !navOn) {
      safeToast('İnternet bağlantısı yok. Bağlantını kontrol edip tekrar dene.', 'err');
    }
    return navOn;
  }

  function ensureOnline(actionName) {
    if (state.online) return true;
    safeToast((actionName ? actionName + ' için ' : '') + 'internet bağlantısı gerekiyor.', 'err');
    return false;
  }

  /* ===== StatusBar & SplashScreen ===== */
  async function setupSystemBars() {
    if (!isNative) return;
    try {
      var StatusBar = Plugins.StatusBar;
      if (StatusBar) {
        await StatusBar.setStyle({ style: 'DARK' }).catch(function () {});
        if (platform === 'android') {
          await StatusBar.setBackgroundColor({ color: '#0B0720' }).catch(function () {});
          await StatusBar.setOverlaysWebView({ overlay: false }).catch(function () {});
        }
      }
    } catch (_) {}
  }

  function hideSplash() {
    if (state.splashHidden) return;
    state.splashHidden = true;
    try {
      if (isNative && Plugins.SplashScreen && typeof Plugins.SplashScreen.hide === 'function') {
        Plugins.SplashScreen.hide({ fadeOutDuration: 260 }).catch(function () {});
      }
    } catch (_) {}
  }

  /* ===== Kamera & Galeri İzinli Fotoğraf Seçimi ===== */
  function dataUrlToFile(dataUrl, filename) {
    var parts = String(dataUrl || '').split(',');
    var mimeMatch = (parts[0] || '').match(/:(.*?);/);
    var mime = mimeMatch ? mimeMatch[1] : 'image/jpeg';
    var bstr = atob(parts[1] || '');
    var n = bstr.length;
    var u8 = new Uint8Array(n);
    while (n--) u8[n] = bstr.charCodeAt(n);
    var ext = mime.indexOf('png') !== -1 ? 'png' : 'jpg';
    var name = (filename || 'photo_' + Date.now()) + '.' + ext;
    try {
      return new File([u8], name, { type: mime });
    } catch (_) {
      var blob = new Blob([u8], { type: mime });
      blob.name = name;
      return blob;
    }
  }

  async function pickImage(handlerFn, fallbackInputId) {
    if (isNative && Plugins.Camera && typeof Plugins.Camera.getPhoto === 'function') {
      try {
        var Camera = Plugins.Camera;
        if (typeof Camera.checkPermissions === 'function' && typeof Camera.requestPermissions === 'function') {
          var perm = await Camera.checkPermissions().catch(function () { return {}; });
          if (perm.camera === 'denied' || perm.photos === 'denied') {
            var req = await Camera.requestPermissions({ permissions: ['camera', 'photos'] }).catch(function () { return {}; });
            if (req.camera === 'denied' && req.photos === 'denied') {
              safeToast('Kamera veya galeri izni verilmedi. Telefon ayarlarından izin verebilirsiniz.', 'err');
              return false;
            }
          }
        }
        var photo = await Camera.getPhoto({
          quality: 86,
          allowEditing: false,
          resultType: 'dataUrl',
          source: 'PROMPT',
          correctOrientation: true,
          promptLabelHeader: 'Fotoğraf Seç',
          promptLabelPhoto: 'Galeriden Seç',
          promptLabelPicture: 'Kamerayla Çek',
          promptLabelCancel: 'Vazgeç'
        });
        if (!photo || !photo.dataUrl) return false;
        var file = dataUrlToFile(photo.dataUrl, 'yks_photo_' + Date.now());
        if (typeof handlerFn === 'function') {
          await handlerFn({ target: { files: [file], value: '' } });
        }
        return true;
      } catch (err) {
        var msg = String((err && err.message) || err || '');
        if (/cancel|dismiss/i.test(msg)) return false;
        if (/permission|denied|not authorized/i.test(msg)) {
          safeToast('Kamera veya fotoğraf izni gerekli. Lütfen uygulama izinlerini kontrol et.', 'err');
          return false;
        }
        // Native kamera açılamazsa web input'a zarif dönüş
        console.warn('[YKS Mobile] Camera fallback:', msg);
      }
    }
    var el = fallbackInputId ? document.getElementById(fallbackInputId) : null;
    if (el) el.click();
    return true;
  }

  /* ===== Bildirim Altyapısı (Yerel + Push Hazırlığı) ===== */
  var notifHandlersAttached = false;
  async function initNotifications(askPrompt) {
    if (isNative && Plugins.LocalNotifications) {
      var LN = Plugins.LocalNotifications;
      try {
        if (platform === 'android' && typeof LN.createChannel === 'function') {
          await LN.createChannel({
            id: 'yks_arena_general',
            name: 'YKS Arena Bildirimleri',
            description: 'Ders hatırlatmaları, düello davetleri ve mesaj bildirimleri',
            importance: 4,
            visibility: 1,
            sound: 'default',
            vibration: true,
            lights: true,
            lightColor: '#A855F7'
          }).catch(function () {});
        }
        var perm = await LN.checkPermissions().catch(function () { return { display: 'prompt' }; });
        state.notifPermission = (perm && perm.display) || 'prompt';
        if (askPrompt && state.notifPermission !== 'granted') {
          var req = await LN.requestPermissions().catch(function () { return {}; });
          state.notifPermission = (req && req.display) || state.notifPermission;
        }
        if (!notifHandlersAttached && typeof LN.addListener === 'function') {
          notifHandlersAttached = true;
          LN.addListener('localNotificationActionPerformed', function (ev) {
            try {
              var extra = ev && ev.notification && ev.notification.extra;
              if (extra && extra.notif && typeof window.npOpen === 'function') {
                window.npOpen(extra.notif);
              } else if (extra && extra.tab && typeof window.navGoto === 'function') {
                window.navGoto(extra.tab);
              }
            } catch (_) {}
          });
        }
      } catch (_) {}

      // Push token kaydı (Firebase/APNs tanımlıysa alınır; değilse registrationError sessizce yakalanır ve yerel bildirimler çalışmaya devam eder)
      if (askPrompt && state.notifPermission === 'granted' && Plugins.PushNotifications) {
        try {
          var PN = Plugins.PushNotifications;
          var pPerm = await PN.checkPermissions().catch(function () { return {}; });
          if (pPerm.receive !== 'granted' && platform === 'ios') {
            pPerm = await PN.requestPermissions().catch(function () { return {}; });
          }
          if (pPerm.receive === 'granted' || state.notifPermission === 'granted') {
            PN.addListener('registration', function (t) {
              if (t && t.value) {
                state.pushToken = t.value;
                try { localStorage.setItem('yks_push_token', t.value); } catch (_) {}
              }
            });
            PN.addListener('registrationError', function () {});
            PN.addListener('pushNotificationActionPerformed', function (action) {
              try {
                var data = action && action.notification && action.notification.data;
                if (data && data.type && typeof window.npOpen === 'function') {
                  window.npOpen({ id: data.id || ('push_' + Date.now()), type: data.type, payload: data });
                }
              } catch (_) {}
            });
            await PN.register().catch(function () {});
          }
        } catch (_) {}
      }
      return state.notifPermission;
    }

    // Web Notification fallback
    if (typeof Notification !== 'undefined') {
      state.notifPermission = Notification.permission;
      if (askPrompt && Notification.permission === 'default') {
        try {
          state.notifPermission = await Notification.requestPermission();
        } catch (_) {}
      }
      return state.notifPermission;
    }
    state.notifPermission = 'unsupported';
    return state.notifPermission;
  }

  async function requestNotificationPermission() {
    var res = await initNotifications(true);
    if (res === 'granted') {
      safeToast('Mobil bildirimler etkinleştirildi ✓', 'ok');
      haptic('success');
    } else if (res === 'denied') {
      safeToast('Bildirim izni kapalı. Cihaz ayarlarından YKS ARENA için bildirimlere izin verebilirsiniz.', 'err');
    } else {
      safeToast('Bildirim izni durumu: ' + res);
    }
    try { if (typeof window.renderApp === 'function' && window.activeTab === 'notifsettings') window.renderApp(); } catch (_) {}
    return res;
  }

  var _notifSeq = 100;
  async function notifyLocal(opts) {
    opts = opts || {};
    var title = String(opts.title || 'YKS ARENA');
    var body = String(opts.body || '');
    if (!body) return false;
    var nid = Number(opts.id) || (++_notifSeq);

    if (isNative && Plugins.LocalNotifications) {
      try {
        if (state.notifPermission !== 'granted') {
          var p = await Plugins.LocalNotifications.checkPermissions().catch(function () { return {}; });
          state.notifPermission = (p && p.display) || state.notifPermission;
        }
        if (state.notifPermission !== 'granted') return false;
        var at = opts.at instanceof Date ? opts.at : new Date(Date.now() + (opts.delayMs || 350));
        await Plugins.LocalNotifications.schedule({
          notifications: [{
            id: nid,
            title: title,
            body: body,
            channelId: 'yks_arena_general',
            smallIcon: 'ic_stat_yks',
            iconColor: '#A855F7',
            schedule: { at: at, allowWhileIdle: true },
            extra: opts.extra || {}
          }]
        });
        return true;
      } catch (_) {
        return false;
      }
    }

    if (typeof Notification !== 'undefined' && Notification.permission === 'granted' && document.hidden) {
      try {
        new Notification(title, { body: body, icon: '/icons/icon-192.png' });
        return true;
      } catch (_) {}
    }
    return false;
  }

  /* ===== Derin Bağlantı & Şifre Sıfırlama Dönüşü ===== */
  async function handleAuthCallbackUrl(url) {
    if (!url || typeof url !== 'string') return;
    if (url.indexOf('access_token=') === -1 && url.indexOf('code=') === -1 && url.indexOf('auth-callback') === -1 && url.indexOf('error=') === -1) return;
    try {
      var hashPart = url.indexOf('#') !== -1 ? url.slice(url.indexOf('#') + 1) : '';
      var queryPart = url.indexOf('?') !== -1 ? url.slice(url.indexOf('?') + 1).split('#')[0] : '';
      var hParams = new URLSearchParams(hashPart);
      var qParams = new URLSearchParams(queryPart);
      var errDesc = hParams.get('error_description') || qParams.get('error_description') || hParams.get('error') || qParams.get('error');
      if (errDesc) {
        safeToast('Bağlantı geçersiz veya süresi dolmuş. Lütfen yeni bir şifre sıfırlama bağlantısı iste.', 'err');
        return;
      }
      var code = qParams.get('code');
      var accessToken = hParams.get('access_token') || qParams.get('access_token');
      var refreshToken = hParams.get('refresh_token') || qParams.get('refresh_token');
      var type = hParams.get('type') || qParams.get('type');

      if (window.sbClient && window.sbClient.auth) {
        if (code && typeof window.sbClient.auth.exchangeCodeForSession === 'function') {
          await window.sbClient.auth.exchangeCodeForSession(code);
        } else if (accessToken && refreshToken) {
          await window.sbClient.auth.setSession({ access_token: accessToken, refresh_token: refreshToken });
        }
      }
      if (type === 'recovery' && typeof window.openRecoveryPasswordModal === 'function') {
        setTimeout(function () { window.openRecoveryPasswordModal(); }, 400);
      } else if (typeof window.init === 'function') {
        window.init();
      }
    } catch (e) {
      safeToast('Bağlantı işlenemedi: ' + ((e && e.message) || e), 'err');
    }
  }

  /* ===== Donanım Geri Tuşu & Yaşam Döngüsü ===== */
  function setupAppListeners() {
    if (!isNative || !Plugins.App) return;
    var App = Plugins.App;

    App.addListener('backButton', function () {
      try {
        var drw = document.getElementById('drw');
        if (drw && drw.classList.contains('open')) {
          if (typeof window.closeDrawer === 'function') window.closeDrawer();
          return;
        }
        var mo = document.getElementById('modal');
        if (mo && mo.classList.contains('open')) {
          if (typeof window.closeModal === 'function') window.closeModal();
          return;
        }
        // Aktif yarışma esnasında yanlışlıkla çıkışı engelle
        if (window.activeTab === 'duels' && typeof window.duelView === 'string' && ['match', 'dmatch', 'gmatch'].indexOf(window.duelView) !== -1) {
          if (typeof window.openModal === 'function') {
            window.openModal(
              '<h3 style="color:#fff;margin-bottom:10px;">Yarışmadan Çıkılsın mı?</h3>' +
              '<p style="color:var(--mu);font-size:13px;line-height:1.5;margin-bottom:16px;">Aktif bir yarışma içindesin. Çıkarsan maçtan ayrılacaksın.</p>' +
              '<button class="btn-danger" style="margin-bottom:8px;" onclick="closeModal();if(typeof stopDuel===\'function\')stopDuel();if(typeof stopG===\'function\')stopG();if(typeof clearMatchTimer===\'function\')clearMatchTimer();duelGo(\'home\');">Evet, Yarışmadan Çık</button>' +
              '<button class="btn-sec" onclick="closeModal()">Devam Et</button>'
            );
            return;
          }
        }
        if (typeof window.navTrySubViewBack === 'function' && window.navTrySubViewBack(false)) {
          return;
        }
        if (typeof window.navCanBack === 'function' && window.navCanBack()) {
          window.navBack();
          return;
        }
        if (window.activeTab && window.activeTab !== 'home') {
          if (typeof window.navBack === 'function') window.navBack();
          return;
        }

        // Ana sayfadaysa çift geri basışı ile uygulamadan çıkış
        var now = Date.now();
        if (now - state.lastBackTs < 2100) {
          App.exitApp().catch(function () {});
        } else {
          state.lastBackTs = now;
          safeToast('Uygulamadan çıkmak için tekrar geri tuşuna bas.');
        }
      } catch (_) {}
    });

    App.addListener('appStateChange', function (st) {
      if (st && st.isActive) {
        checkNetworkNow(false);
        try {
          if (typeof window.focusTick === 'function') window.focusTick();
          if (typeof window.roomFocusTickUI === 'function') window.roomFocusTickUI();
          if (typeof window.roomHeartbeat === 'function') window.roomHeartbeat();
          if (typeof window.roomReloadMembers === 'function' && window.roomCurrent) window.roomReloadMembers(true);
          if (typeof window.roomLoadList === 'function' && window.activeTab === 'rooms' && !window.roomCurrent) window.roomLoadList();
          if (typeof window.npCheckLocalReminders === 'function') window.npCheckLocalReminders();
        } catch (_) {}
      }
    });

    App.addListener('appUrlOpen', function (ev) {
      if (ev && ev.url) handleAuthCallbackUrl(ev.url);
    });

    if (typeof App.getLaunchUrl === 'function') {
      App.getLaunchUrl().then(function (res) {
        if (res && res.url) handleAuthCallbackUrl(res.url);
      }).catch(function () {});
    }
  }

  /* ===== Klavye & Dokunma Yardımcıları ===== */
  function setupKeyboardListeners() {
    if (isNative && Plugins.Keyboard && typeof Plugins.Keyboard.addListener === 'function') {
      Plugins.Keyboard.addListener('keyboardWillShow', function () {
        document.body.classList.add('kbd-open');
        setTimeout(function () {
          try {
            var el = document.activeElement;
            if (el && (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA')) {
              el.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
            }
          } catch (_) {}
        }, 120);
      });
      Plugins.Keyboard.addListener('keyboardWillHide', function () {
        document.body.classList.remove('kbd-open');
      });
      return;
    }

    // Mobil web fallback: odaklanan input varsa klavye açıkken alt menüyü gizle
    document.addEventListener('focusin', function (e) {
      if (!isTouch) return;
      var t = e.target;
      if (t && (t.tagName === 'INPUT' || t.tagName === 'TEXTAREA' || t.tagName === 'SELECT')) {
        var type = (t.getAttribute('type') || '').toLowerCase();
        if (['checkbox', 'radio', 'file', 'button', 'submit'].indexOf(type) === -1) {
          document.body.classList.add('kbd-open');
        }
      }
    });
    document.addEventListener('focusout', function () {
      setTimeout(function () {
        var el = document.activeElement;
        if (!el || (el.tagName !== 'INPUT' && el.tagName !== 'TEXTAREA' && el.tagName !== 'SELECT')) {
          document.body.classList.remove('kbd-open');
        }
      }, 150);
    });
  }

  /* ===== Harici Bağlantılar & Paylaşım ===== */
  async function openExternal(url) {
    if (!url) return false;
    var s = String(url).trim();
    if (/^mailto:/i.test(s) || /^tel:/i.test(s)) {
      window.location.href = s;
      return true;
    }
    if (!/^https?:\/\//i.test(s)) return false;
    if (isNative && Plugins.Browser && typeof Plugins.Browser.open === 'function') {
      try {
        await Plugins.Browser.open({ url: s, toolbarColor: '#0B0720' });
        return true;
      } catch (_) {}
    }
    var a = document.createElement('a');
    a.href = s;
    a.target = '_blank';
    a.rel = 'noopener noreferrer';
    document.body.appendChild(a);
    a.click();
    a.remove();
    return true;
  }

  async function shareText(opts) {
    opts = opts || {};
    if (isNative && Plugins.Share && typeof Plugins.Share.share === 'function') {
      try {
        await Plugins.Share.share({
          title: opts.title || 'YKS ARENA',
          text: opts.text || '',
          url: opts.url || '',
          dialogTitle: opts.dialogTitle || 'Paylaş'
        });
        return true;
      } catch (e) {
        if (/cancel/i.test(String(e && e.message || e))) return false;
      }
    }
    if (navigator.share) {
      try {
        await navigator.share({ title: opts.title || 'YKS ARENA', text: opts.text || '', url: opts.url || '' });
        return true;
      } catch (_) {}
    }
    if (navigator.clipboard && navigator.clipboard.writeText) {
      try {
        await navigator.clipboard.writeText(opts.url || opts.text || '');
        safeToast('Bağlantı panoya kopyalandı ✓', 'ok');
        return true;
      } catch (_) {}
    }
    return false;
  }

  /* ===== Web / PWA Desteği (Yalnızca Web Tarayıcıda) ===== */
  function setupPwa() {
    if (isNative) return;
    if ('serviceWorker' in navigator) {
      window.addEventListener('load', function () {
        navigator.serviceWorker.register('/sw.js').catch(function () {});
      });
    }
    window.addEventListener('beforeinstallprompt', function (e) {
      e.preventDefault();
      state.pwaPrompt = e;
      try { if (typeof window.renderApp === 'function' && window.activeTab === 'settings') window.renderApp(); } catch (_) {}
    });
    window.addEventListener('appinstalled', function () {
      state.isStandalone = true;
      state.pwaPrompt = null;
      safeToast('YKS ARENA ana ekrana eklendi ✓', 'ok');
    });
  }

  async function triggerPwaInstall() {
    if (state.pwaPrompt) {
      try {
        await state.pwaPrompt.prompt();
        var ch = await state.pwaPrompt.userChoice;
        if (ch && ch.outcome === 'accepted') {
          state.pwaPrompt = null;
          state.isStandalone = true;
        }
        return true;
      } catch (_) {}
    }
    if (state.isIOSWeb && typeof window.openModal === 'function') {
      window.openModal(
        '<h3 style="color:#fff;margin-bottom:10px;">📲 Ana Ekrana Ekle (iPhone / iPad)</h3>' +
        '<p style="color:var(--mu);font-size:13px;line-height:1.65;margin-bottom:16px;">' +
        '1. Safari alt çubuğundaki <b style="color:#fff;">Paylaş</b> simgesine dokun.<br>' +
        '2. Aşağı kaydırıp <b style="color:#fff;">Ana Ekrana Ekle</b> seçeneğine dokun.<br>' +
        '3. Sağ üstten <b style="color:#fff;">Ekle</b> butonuna bas.' +
        '</p>' +
        '<button class="btn-primary" onclick="closeModal()">Anladım</button>'
      );
      return true;
    }
    return false;
  }

  /* ===== Başlatma & Global Hata Koruması ===== */
  function bootstrap() {
    setupSystemBars();
    setupAppListeners();
    setupKeyboardListeners();
    setupPwa();
    initNotifications(false);

    if (Plugins.Network && typeof Plugins.Network.addListener === 'function') {
      Plugins.Network.getStatus().then(function (st) {
        setOnlineStatus(!!(st && st.connected), false);
      }).catch(function () {});
      Plugins.Network.addListener('networkStatusChange', function (st) {
        setOnlineStatus(!!(st && st.connected), true);
      });
    }
    window.addEventListener('online', function () { setOnlineStatus(true, true); });
    window.addEventListener('offline', function () { setOnlineStatus(false, true); });
    renderOfflineBar();

    // Ağ kesintilerinde ham "Failed to fetch" yerine anlaşılır Türkçe uyarı
    window.addEventListener('unhandledrejection', function (e) {
      var msg = String((e && e.reason && (e.reason.message || e.reason)) || '');
      if (/failed to fetch|networkerror|load failed|network request failed/i.test(msg)) {
        if (!state.online) {
          safeToast('İnternet bağlantısı yok. Bağlantın gelince tekrar dene.', 'err');
        }
      }
    });

    // Splash ekranı takılı kalmasın diye güvenlik zamanlayıcısı
    setTimeout(hideSplash, 3800);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', bootstrap);
  } else {
    bootstrap();
  }

  /* ===== Mağaza Uygulama İçi Satın Alma (Google Play / Apple IAP Köprüsü) ===== */
  async function purchaseStoreItem(opts) {
    opts = opts || {};
    var productId = String(opts.productId || '').trim();
    if (!productId) {
      return { ok: false, available: false, reason: 'missing_product_id' };
    }
    if (!ensureOnline('Satın alma')) {
      return { ok: false, available: true, reason: 'offline' };
    }
    if (!isNative) {
      return {
        ok: false,
        available: false,
        reason: 'native_store_required',
        message: 'TL ile satın alma Google Play (Android) veya App Store (iOS) mobil uygulamasında yapılır.'
      };
    }

    try {
      var NativeBilling = Plugins.NativePurchases || Plugins.InAppPurchases || Plugins.Billing || null;
      if (NativeBilling && typeof NativeBilling.purchaseProduct === 'function') {
        var res = await NativeBilling.purchaseProduct({
          productIdentifier: productId,
          productId: productId,
          quantity: 1
        });
        return {
          ok: true,
          available: true,
          platform: platform,
          transactionId: (res && (res.transactionId || res.orderId)) || '',
          purchaseToken: (res && (res.purchaseToken || res.token)) || '',
          receiptData: (res && (res.receiptData || res.appStoreReceipt || res.receipt)) || ''
        };
      }
      if (Plugins.Purchases && typeof Plugins.Purchases.purchaseProduct === 'function') {
        var rc = await Plugins.Purchases.purchaseProduct({ productIdentifier: productId });
        var tx = rc && rc.transaction;
        return {
          ok: true,
          available: true,
          platform: platform,
          transactionId: (tx && tx.transactionIdentifier) || '',
          purchaseToken: (tx && tx.purchaseToken) || '',
          receiptData: (tx && tx.receipt) || ''
        };
      }
    } catch (err) {
      var msg = String((err && (err.message || err.code)) || err || '');
      if (/cancel|user_canceled|USER_CANCELED|2|E_USER_CANCELLED/i.test(msg)) {
        return { ok: false, available: true, cancelled: true, reason: 'cancelled' };
      }
      return {
        ok: false,
        available: true,
        failed: true,
        reason: msg || 'native_iap_failed'
      };
    }

    return {
      ok: false,
      available: false,
      reason: 'iap_plugin_not_linked',
      message: 'Cihazda uygulama içi ödeme modülü henüz aktif değil; ödeme alınmadı.'
    };
  }

  window.YksMobile = {
    get isNative() { return state.isNative; },
    get platform() { return state.platform; },
    get online() { return state.online; },
    get notifPermission() { return state.notifPermission; },
    get canInstallPwa() { return !state.isStandalone && (!!state.pwaPrompt || state.isIOSWeb); },
    get isStandalone() { return state.isStandalone; },
    hideSplash: hideSplash,
    haptic: haptic,
    ensureOnline: ensureOnline,
    checkNetworkNow: checkNetworkNow,
    pickImage: pickImage,
    purchaseStoreItem: purchaseStoreItem,
    initNotifications: initNotifications,
    requestNotificationPermission: requestNotificationPermission,
    notifyLocal: notifyLocal,
    openExternal: openExternal,
    shareText: shareText,
    triggerPwaInstall: triggerPwaInstall,
    getAuthRedirectUrl: function () {
      if (state.isNative) return 'com.yksarena.app://auth-callback';
      return window.location.origin + window.location.pathname;
    },
    getShareBaseUrl: function () {
      if (!state.isNative && window.location.origin && window.location.origin.indexOf('localhost') === -1) {
        return window.location.origin + window.location.pathname;
      }
      return 'https://yksarena.app/';
    }
  };
})();
