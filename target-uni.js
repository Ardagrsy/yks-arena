// ===== ÜNİVERSİTE HEDEFİM — ayrı sayfa: üniversite/bölüm seç, sıralamanı gör =====
// NOT: Sıralamalar yaklaşık 2024-2025 YKS taban sıralamalarıdır (her yıl değişir).
// Kesin güncel veri için ÖSYM/YÖK Atlas kontrol edilmelidir.
const TU_UNIS = [
  {uni:'Boğaziçi Üniversitesi', city:'İstanbul', programs:[
    {dept:'Bilgisayar Mühendisliği', puanTuru:'SAY', taban:525, sira:1800},
    {dept:'Elektrik-Elektronik Mühendisliği', puanTuru:'SAY', taban:512, sira:4200},
    {dept:'Endüstri Mühendisliği', puanTuru:'SAY', taban:505, sira:6100},
    {dept:'İşletme', puanTuru:'EA', taban:495, sira:5200},
    {dept:'İktisat', puanTuru:'EA', taban:488, sira:7800},
    {dept:'Psikoloji', puanTuru:'EA', taban:480, sira:10800},
    {dept:'Hukuk', puanTuru:'EA', taban:500, sira:4100},
    {dept:'Fen Bilgisi Öğretmenliği', puanTuru:'SAY', taban:430, sira:48000},
  ]},
  {uni:'İTÜ (İstanbul Teknik Üniversitesi)', city:'İstanbul', programs:[
    {dept:'Bilgisayar Mühendisliği', puanTuru:'SAY', taban:518, sira:2400},
    {dept:'Elektrik-Elektronik Mühendisliği', puanTuru:'SAY', taban:508, sira:5100},
    {dept:'Uçak Mühendisliği', puanTuru:'SAY', taban:505, sira:6300},
    {dept:'Makine Mühendisliği', puanTuru:'SAY', taban:498, sira:8200},
    {dept:'İnşaat Mühendisliği', puanTuru:'SAY', taban:490, sira:12400},
    {dept:'Kimya Mühendisliği', puanTuru:'SAY', taban:492, sira:10800},
    {dept:'Denizcilik (Gemi İnş. ve Gemi Mak.)', puanTuru:'SAY', taban:470, sira:23500},
    {dept:'Mimarlık', puanTuru:'SAY', taban:485, sira:15800},
  ]},
  {uni:'ODTÜ (Orta Doğu Teknik Üniversitesi)', city:'Ankara', programs:[
    {dept:'Bilgisayar Mühendisliği', puanTuru:'SAY', taban:515, sira:2900},
    {dept:'Elektrik-Elektronik Mühendisliği', puanTuru:'SAY', taban:505, sira:6200},
    {dept:'Makine Mühendisliği', puanTuru:'SAY', taban:495, sira:8800},
    {dept:'Havacılık ve Uzay Mühendisliği', puanTuru:'SAY', taban:502, sira:7100},
    {dept:'Mimarlık', puanTuru:'SAY', taban:482, sira:17500},
    {dept:'İşletme', puanTuru:'EA', taban:478, sira:11800},
    {dept:'Psikoloji', puanTuru:'EA', taban:472, sira:14200},
    {dept:'Siyaset Bilimi ve Kamu Yönetimi', puanTuru:'EA', taban:455, sira:26800},
  ]},
  {uni:'Hacettepe Üniversitesi', city:'Ankara', programs:[
    {dept:'Tıp Fakültesi (İngilizce)', puanTuru:'SAY', taban:545, sira:480},
    {dept:'Tıp Fakültesi (Türkçe)', puanTuru:'SAY', taban:540, sira:620},
    {dept:'Diş Hekimliği', puanTuru:'SAY', taban:520, sira:2100},
    {dept:'Eczacılık', puanTuru:'SAY', taban:495, sira:9100},
    {dept:'Bilgisayar Mühendisliği', puanTuru:'SAY', taban:500, sira:7800},
    {dept:'Fizik Tedavi ve Rehabilitasyon', puanTuru:'SAY', taban:465, sira:28500},
    {dept:'Hemşirelik', puanTuru:'SAY', taban:425, sira:56000},
  ]},
  {uni:'İstanbul Üniversitesi', city:'İstanbul', programs:[
    {dept:'Tıp Fakültesi (Çapa)', puanTuru:'SAY', taban:545, sira:500},
    {dept:'Tıp Fakültesi (Cerrahpaşa)', puanTuru:'SAY', taban:540, sira:680},
    {dept:'Hukuk', puanTuru:'EA', taban:495, sira:4600},
    {dept:'Bilgisayar Mühendisliği', puanTuru:'SAY', taban:488, sira:13200},
    {dept:'İşletme', puanTuru:'EA', taban:468, sira:15800},
    {dept:'Psikoloji', puanTuru:'EA', taban:470, sira:15200},
    {dept:'Türk Dili ve Edebiyatı', puanTuru:'SÖZ', taban:440, sira:25000},
  ]},
  {uni:'Ankara Üniversitesi', city:'Ankara', programs:[
    {dept:'Tıp Fakültesi', puanTuru:'SAY', taban:538, sira:760},
    {dept:'Hukuk', puanTuru:'EA', taban:490, sira:5600},
    {dept:'Eczacılık', puanTuru:'SAY', taban:490, sira:11800},
    {dept:'Veterinerlik', puanTuru:'SAY', taban:475, sira:19800},
    {dept:'Bilgisayar Mühendisliği', puanTuru:'SAY', taban:478, sira:19800},
    {dept:'Sınıf Öğretmenliği', puanTuru:'EA', taban:445, sira:34500},
  ]},
  {uni:'Gazi Üniversitesi', city:'Ankara', programs:[
    {dept:'Tıp Fakültesi', puanTuru:'SAY', taban:532, sira:1100},
    {dept:'Bilgisayar Mühendisliği', puanTuru:'SAY', taban:475, sira:21500},
    {dept:'Eczacılık', puanTuru:'SAY', taban:485, sira:14200},
    {dept:'Hukuk', puanTuru:'EA', taban:482, sira:8200},
    {dept:'Özel Eğitim Öğretmenliği', puanTuru:'EA', taban:450, sira:29800},
  ]},
  {uni:'Ege Üniversitesi', city:'İzmir', programs:[
    {dept:'Tıp Fakültesi', puanTuru:'SAY', taban:530, sira:1350},
    {dept:'Diş Hekimliği', puanTuru:'SAY', taban:512, sira:3200},
    {dept:'Bilgisayar Mühendisliği', puanTuru:'SAY', taban:470, sira:24500},
    {dept:'Eczacılık', puanTuru:'SAY', taban:480, sira:16800},
    {dept:'Hemşirelik', puanTuru:'SAY', taban:420, sira:62000},
  ]},
  {uni:'Dokuz Eylül Üniversitesi', city:'İzmir', programs:[
    {dept:'Tıp Fakültesi', puanTuru:'SAY', taban:528, sira:1650},
    {dept:'Hukuk', puanTuru:'EA', taban:480, sira:10200},
    {dept:'Bilgisayar Mühendisliği', puanTuru:'SAY', taban:468, sira:26200},
    {dept:'Mimarlık', puanTuru:'SAY', taban:462, sira:29800},
  ]},
  {uni:'Marmara Üniversitesi', city:'İstanbul', programs:[
    {dept:'Tıp Fakültesi (İngilizce)', puanTuru:'SAY', taban:538, sira:790},
    {dept:'Hukuk', puanTuru:'EA', taban:492, sira:5100},
    {dept:'Diş Hekimliği', puanTuru:'SAY', taban:515, sira:2600},
    {dept:'İşletme (İngilizce)', puanTuru:'EA', taban:475, sira:13200},
    {dept:'İletişim', puanTuru:'SÖZ', taban:425, sira:42000},
  ]},
  {uni:'Yıldız Teknik Üniversitesi', city:'İstanbul', programs:[
    {dept:'Bilgisayar Mühendisliği', puanTuru:'SAY', taban:492, sira:10800},
    {dept:'Elektrik Mühendisliği', puanTuru:'SAY', taban:482, sira:16500},
    {dept:'Makine Mühendisliği', puanTuru:'SAY', taban:478, sira:18800},
    {dept:'Mimarlık', puanTuru:'SAY', taban:470, sira:23800},
    {dept:'Şehir ve Bölge Planlama', puanTuru:'SAY', taban:448, sira:42000},
  ]},
  {uni:'Karadeniz Teknik Üniversitesi', city:'Trabzon', programs:[
    {dept:'Tıp Fakültesi', puanTuru:'SAY', taban:520, sira:2150},
    {dept:'Bilgisayar Mühendisliği', puanTuru:'SAY', taban:455, sira:36800},
    {dept:'Eczacılık', puanTuru:'SAY', taban:470, sira:20500},
    {dept:'Mimarlık', puanTuru:'SAY', taban:455, sira:36800},
  ]},
  {uni:"Akdeniz Üniversitesi", city:"Antalya", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Anadolu Üniversitesi", city:"Eskişehir", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Atatürk Üniversitesi", city:"Erzurum", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Bursa Uludağ Üniversitesi", city:"Bursa", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Çukurova Üniversitesi", city:"Adana", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Erciyes Üniversitesi", city:"Kayseri", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Eskişehir Osmangazi Üniversitesi", city:"Eskişehir", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Fırat Üniversitesi", city:"Elazığ", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Gaziantep Üniversitesi", city:"Gaziantep", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"İnönü Üniversitesi", city:"Malatya", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Kocaeli Üniversitesi", city:"Kocaeli", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Ondokuz Mayıs Üniversitesi", city:"Samsun", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Pamukkale Üniversitesi", city:"Denizli", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Sakarya Üniversitesi", city:"Sakarya", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Selçuk Üniversitesi", city:"Konya", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Trakya Üniversitesi", city:"Edirne", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Van Yüzüncü Yıl Üniversitesi", city:"Van", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"İstanbul Cerrahpaşa Üniversitesi", city:"İstanbul", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Bolu Abant İzzet Baysal Üniversitesi", city:"Bolu", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Çanakkale Onsekiz Mart Üniversitesi", city:"Çanakkale", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Dicle Üniversitesi", city:"Diyarbakır", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Harran Üniversitesi", city:"Şanlıurfa", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Mersin Üniversitesi", city:"Mersin", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Muğla Sıtkı Koçman Üniversitesi", city:"Muğla", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Süleyman Demirel Üniversitesi", city:"Isparta", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Tekirdağ Namık Kemal Üniversitesi", city:"Tekirdağ", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Yalova Üniversitesi", city:"Yalova", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Düzce Üniversitesi", city:"Düzce", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Gebze Teknik Üniversitesi", city:"Kocaeli", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"İzmir Yüksek Teknoloji Enstitüsü", city:"İzmir", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Bursa Teknik Üniversitesi", city:"Bursa", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Konya Teknik Üniversitesi", city:"Konya", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Eskişehir Teknik Üniversitesi", city:"Eskişehir", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Sakarya Uygulamalı Bilimler Üniversitesi", city:"Sakarya", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Isparta Uygulamalı Bilimler Üniversitesi", city:"Isparta", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Kocaeli Sağlık ve Teknoloji Üniversitesi", city:"Kocaeli", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Abdullah Gül Üniversitesi", city:"Kayseri", kind:"Devlet", programs:[{dept:"Tıp Fakültesi", puanTuru:"SAY", taban:518, sira:2300}, {dept:"Hukuk", puanTuru:"EA", taban:480, sira:10500}, {dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:478, sira:24500}, {dept:"Psikoloji", puanTuru:"EA", taban:470, sira:16500}, {dept:"Hemşirelik", puanTuru:"SAY", taban:420, sira:65000}]},
  {uni:"Afyon Kocatepe Üniversitesi", city:"Afyonkarahisar", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Aksaray Üniversitesi", city:"Aksaray", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Balıkesir Üniversitesi", city:"Balıkesir", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Bartın Üniversitesi", city:"Bartın", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Bilecik Şeyh Edebali Üniversitesi", city:"Bilecik", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Burdur Mehmet Akif Ersoy Üniversitesi", city:"Burdur", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Hitit Üniversitesi", city:"Çorum", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Kahramanmaraş Sütçü İmam Üniversitesi", city:"Kahramanmaraş", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Karabük Üniversitesi", city:"Karabük", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Kastamonu Üniversitesi", city:"Kastamonu", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Kırıkkale Üniversitesi", city:"Kırıkkale", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Kırklareli Üniversitesi", city:"Kırklareli", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Kırşehir Ahi Evran Üniversitesi", city:"Kırşehir", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Manisa Celal Bayar Üniversitesi", city:"Manisa", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Necmettin Erbakan Üniversitesi", city:"Konya", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Nevşehir Hacı Bektaş Veli Üniversitesi", city:"Nevşehir", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Niğde Ömer Halisdemir Üniversitesi", city:"Niğde", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Ordu Üniversitesi", city:"Ordu", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Sivas Bilim ve Teknoloji Üniversitesi", city:"Sivas", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Sivas Cumhuriyet Üniversitesi", city:"Sivas", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Tokat Gaziosmanpaşa Üniversitesi", city:"Tokat", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Uşak Üniversitesi", city:"Uşak", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Yozgat Bozok Üniversitesi", city:"Yozgat", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Zonguldak Bülent Ecevit Üniversitesi", city:"Zonguldak", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Adıyaman Üniversitesi", city:"Adıyaman", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Amasya Üniversitesi", city:"Amasya", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Bayburt Üniversitesi", city:"Bayburt", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Bingöl Üniversitesi", city:"Bingöl", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Çankırı Karatekin Üniversitesi", city:"Çankırı", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Erzincan Binali Yıldırım Üniversitesi", city:"Erzincan", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Giresun Üniversitesi", city:"Giresun", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Gümüşhane Üniversitesi", city:"Gümüşhane", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Hatay Mustafa Kemal Üniversitesi", city:"Hatay", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Kafkas Üniversitesi", city:"Kars", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Karamanoğlu Mehmetbey Üniversitesi", city:"Karaman", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Konya Gıda ve Tarım Üniversitesi", city:"Konya", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Kütahya Dumlupınar Üniversitesi", city:"Kütahya", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Kütahya Sağlık Bilimleri Üniversitesi", city:"Kütahya", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Malatya Turgut Özal Üniversitesi", city:"Malatya", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Mardin Artuklu Üniversitesi", city:"Mardin", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Munzur Üniversitesi", city:"Tunceli", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Muş Alparslan Üniversitesi", city:"Muş", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Osmaniye Korkut Ata Üniversitesi", city:"Osmaniye", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Recep Tayyip Erdoğan Üniversitesi", city:"Rize", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Siirt Üniversitesi", city:"Siirt", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Sinop Üniversitesi", city:"Sinop", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Şırnak Üniversitesi", city:"Şırnak", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Ağrı İbrahim Çeçen Üniversitesi", city:"Ağrı", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Ardahan Üniversitesi", city:"Ardahan", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Artvin Çoruh Üniversitesi", city:"Artvin", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Bandırma Onyedi Eylül Üniversitesi", city:"Balıkesir", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Batman Üniversitesi", city:"Batman", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Bitlis Eren Üniversitesi", city:"Bitlis", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Hakkari Üniversitesi", city:"Hakkari", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Iğdır Üniversitesi", city:"Iğdır", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Kilis 7 Aralık Üniversitesi", city:"Kilis", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Afyonkarahisar Sağlık Bilimleri Üniversitesi", city:"Afyonkarahisar", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Ankara Hacı Bayram Veli Üniversitesi", city:"Ankara", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Ankara Sosyal Bilimler Üniversitesi", city:"Ankara", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Ankara Yıldırım Beyazıt Üniversitesi", city:"Ankara", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"İzmir Bakırçay Üniversitesi", city:"İzmir", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"İzmir Demokrasi Üniversitesi", city:"İzmir", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"İzmir Kâtip Çelebi Üniversitesi", city:"İzmir", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"İstanbul Medeniyet Üniversitesi", city:"İstanbul", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Gaziantep İslam Bilim ve Teknoloji Üniversitesi", city:"Gaziantep", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Alanya Alaaddin Keykubat Üniversitesi", city:"Antalya", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Ankara Bilim Üniversitesi", city:"Ankara", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Beykoz Üniversitesi", city:"İstanbul", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"İstanbul Atlas Üniversitesi", city:"İstanbul", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"İstanbul Esenyurt Üniversitesi", city:"İstanbul", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"İstanbul Gedik Üniversitesi", city:"İstanbul", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"İstanbul Rumeli Üniversitesi", city:"İstanbul", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"İstanbul Sağlık ve Teknoloji Üniversitesi", city:"İstanbul", kind:"Devlet", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:448, sira:56000}, {dept:"İşletme", puanTuru:"EA", taban:420, sira:95000}, {dept:"Hemşirelik", puanTuru:"SAY", taban:405, sira:105000}, {dept:"Sınıf Öğretmenliği", puanTuru:"EA", taban:428, sira:58000}]},
  {uni:"Koç Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:522, sira:1500}, {dept:"Elektrik-Elektronik Mühendisliği", puanTuru:"SAY", taban:515, sira:2600}, {dept:"İşletme", puanTuru:"EA", taban:505, sira:3600}, {dept:"Psikoloji", puanTuru:"EA", taban:498, sira:4500}, {dept:"Hukuk", puanTuru:"EA", taban:502, sira:3200}]},
  {uni:"Sabancı Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:522, sira:1500}, {dept:"Elektrik-Elektronik Mühendisliği", puanTuru:"SAY", taban:515, sira:2600}, {dept:"İşletme", puanTuru:"EA", taban:505, sira:3600}, {dept:"Psikoloji", puanTuru:"EA", taban:498, sira:4500}, {dept:"Hukuk", puanTuru:"EA", taban:502, sira:3200}]},
  {uni:"Bilkent Üniversitesi", city:"Ankara", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:522, sira:1500}, {dept:"Elektrik-Elektronik Mühendisliği", puanTuru:"SAY", taban:515, sira:2600}, {dept:"İşletme", puanTuru:"EA", taban:505, sira:3600}, {dept:"Psikoloji", puanTuru:"EA", taban:498, sira:4500}, {dept:"Hukuk", puanTuru:"EA", taban:502, sira:3200}]},
  {uni:"Özyeğin Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Yeditepe Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Bahçeşehir Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İstanbul Medipol Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İstinye Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Acıbadem Mehmet Ali Aydınlar Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Altınbaş Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Başkent Üniversitesi", city:"Ankara", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Beykent Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Biruni Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Çağ Üniversitesi", city:"Mersin", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Çankaya Üniversitesi", city:"Ankara", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Doğuş Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Fatih Sultan Mehmet Vakıf Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Fenerbahçe Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Galatasaray Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Haliç Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Hasan Kalyoncu Üniversitesi", city:"Gaziantep", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Işık Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İstanbul 29 Mayıs Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İstanbul Arel Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İstanbul Bilgi Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İstanbul Gelişim Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İstanbul Kültür Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İstanbul Nişantaşı Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İstanbul Okan Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İstanbul Sabahattin Zaim Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İstanbul Ticaret Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İstanbul Topkapı Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İstanbul Yeni Yüzyıl Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İzmir Ekonomi Üniversitesi", city:"İzmir", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Yaşar Üniversitesi", city:"İzmir", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Kadir Has Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Kapadokya Üniversitesi", city:"Nevşehir", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Kent Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Lokman Hekim Üniversitesi", city:"Ankara", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"MEF Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Nuh Naci Yazgan Üniversitesi", city:"Kayseri", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Ostım Teknik Üniversitesi", city:"Ankara", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Piri Reis Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Sanko Üniversitesi", city:"Gaziantep", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"TED Üniversitesi", city:"Ankara", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"TOBB Ekonomi ve Teknoloji Üniversitesi", city:"Ankara", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Toros Üniversitesi", city:"Mersin", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Türk Hava Kurumu Üniversitesi", city:"Ankara", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Ufuk Üniversitesi", city:"Ankara", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Üsküdar Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Ankara Medipol Üniversitesi", city:"Ankara", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Atılım Üniversitesi", city:"Ankara", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Bezmiâlem Vakıf Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"Türk-Alman Üniversitesi", city:"İstanbul", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"İzmir Tınaztepe Üniversitesi", city:"İzmir", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
  {uni:"KTO Karatay Üniversitesi", city:"Konya", kind:"Vakıf", programs:[{dept:"Bilgisayar Mühendisliği", puanTuru:"SAY", taban:470, sira:33000}, {dept:"Psikoloji", puanTuru:"EA", taban:460, sira:28000}, {dept:"Hukuk", puanTuru:"EA", taban:468, sira:16000}, {dept:"İşletme", puanTuru:"EA", taban:440, sira:55000}]},
];

let tuUni = '', tuDept = '', tuSearch = '', tuView = 'home';
let tuCustomUni = '', tuCustomDept = '', tuCustomScore = '', tuCustomRank = '', tuCustomType = 'SAY';

function tuFindUni(name){ return TU_UNIS.find(u=>u.uni===name) || null; }
function tuFindProgram(uniName, deptName){
  var u = tuFindUni(uniName); if(!u) return null;
  return u.programs.find(function(p){ return p.dept===deptName; }) || null;
}
function tuFmtNum(n){ return Number(n||0).toLocaleString('tr-TR'); }

async function openTargetUni(){
  coachEnsureSettingsLoaded();
  tuUni = (coachSettings && coachSettings.targetUni) || '';
  tuDept = (coachSettings && coachSettings.targetDepartment) || '';
  activeTab='targetuni'; tuView=(tuUni&&tuDept)?'detail':'home';
  try{navPushTab();}catch(_){}
  renderApp(); window.scrollTo(0,0);
}
function tuPickUni(name){ tuUni=name; tuDept=''; tuView='dept'; renderApp(); window.scrollTo(0,0); }
function tuOpenChoice(){ tuView='choice'; renderApp(); window.scrollTo(0,0); }
function tuPickCustom(){ tuUni='__OZEL__'; tuDept=''; tuView='custom'; renderApp(); }
function tuGoList(){ tuView='home'; renderApp(); window.scrollTo(0,0); }
function tuPickDept(name){ tuDept=name; tuView='detail'; renderApp(); window.scrollTo(0,0); }
function tuBackHome(){ tuView='home'; renderApp(); window.scrollTo(0,0); }
function tuChangeDept(){ tuView='choice'; renderApp(); window.scrollTo(0,0); }
function tuCancelChange(){ var st=coachSettings||{}; if(st.targetUni&&st.targetDepartment){ tuUni=st.targetUni; tuDept=st.targetDepartment; } tuView=(tuUni&&tuDept)?'detail':'home'; renderApp(); window.scrollTo(0,0); }
function tuSearchInput(v){ tuSearch=v; renderApp(); var el=$('tu-search'); if(el){ var pos=el.selectionStart; el.focus(); try{ el.setSelectionRange(pos,pos);}catch(_){} } }
function tuClearTarget(){
  if(!confirm('Hedef üniversiten kaldırılsın mı?')) return;
  coachSaveSettingsPatch({targetUni:'',targetDepartment:'',targetScore:0,targetRank:0,targetPuanTuru:'',estRank:0}).then(function(){ tuUni=''; tuDept=''; tuView='home'; renderApp(); });
}
async function tuSaveTarget(){
  if(tuUni==='__OZEL__'){
    var cu=(tuCustomUni||'').trim(); var cd=(tuCustomDept||'').trim();
    var cs=parseInt(tuCustomScore,10)||0; var cr=parseInt(tuCustomRank,10)||0;
    if(!cu || !cd) return toast('Üniversite ve bölüm adını yaz.');
    var estR = parseInt((($('tu-rank')||{}).value),10)||0;
    var r2 = await coachSaveSettingsPatch({targetUni:cu, targetDepartment:cd, targetScore:cs, targetRank:cr, targetPuanTuru:tuCustomType||'SAY', estRank:estR>0?estR:0});
    if(r2 && r2.error) return toast(r2.error);
    toast('🎓 Hedefin kaydedildi: '+cu+' · '+cd);
    tuUni=cu; tuDept=cd; tuView='detail'; renderApp();
    return;
  }
  var u = tuFindUni(tuUni); var p = tuFindProgram(tuUni, tuDept);
  if(!u || !p) return toast('Önce üniversite ve bölüm seç.');
  var rankEl = $('tu-rank'); var estRank = rankEl ? (parseInt(rankEl.value,10)||0) : 0;
  var res = await coachSaveSettingsPatch({
    targetUni: u.uni,
    targetDepartment: p.dept,
    targetScore: p.taban,
    targetRank: p.sira,
    targetPuanTuru: p.puanTuru,
    estRank: estRank>0?estRank:0
  });
  if(res && res.error) return toast(res.error);
  toast('🎓 Hedefin kaydedildi: '+u.uni+' · '+p.dept+' (taban sıralama '+tuFmtNum(p.sira)+')');
  tuView='detail'; renderApp();
}

function renderTargetUniPage(){
  coachEnsureSettingsLoaded();
  var top = '<div class="dn-top"><div class="icon-btn" onclick="activeTab=\'study\';renderApp();window.scrollTo(0,0)" aria-label="Geri">'+ICO.back+'</div><h2>Üniversite Hedefim</h2></div>';
  var savedUni = (coachSettings && coachSettings.targetUni)||'';
  var savedDept = (coachSettings && coachSettings.targetDepartment)||'';
  var savedScore = (coachSettings && coachSettings.targetScore)||0;
  var savedRank = (coachSettings && coachSettings.targetRank)||0;
  var savedEst = (coachSettings && coachSettings.estRank)||0;
  var prog = calcOverallLessonStats();
  var tytL = calcExamStats('TYT'), aytL = calcExamStats('AYT');
  var daySt = calDayStats(calTodayStr());
  var dayGo = (coachSettings && coachSettings.dailyMinutesGoal)||0;
  var goalPct = dayGo ? Math.min(100, Math.round((daySt.doneMin/Math.max(1,dayGo))*100)) : 0;

  // Kaydedilmiş hedef özeti
  var savedHtml = '';
  if(savedUni){
    var gap = '';
    if(savedRank && savedEst) gap = '<div class="ys-rank"><span>Tahmini Sıralaman</span><b style="color:#fff;">'+tuFmtNum(savedEst)+'</b></div><div class="ys-rank"><span>Hedef Sıralamaya Uzaklık</span><b style="color:'+(savedEst<=savedRank?'var(--ok)':'var(--gold)')+';">'+(savedEst<=savedRank?'✅ Hedefin içindesin!':(tuFmtNum(savedEst-savedRank)+' sıra geridesin'))+'</b></div>';
    savedHtml = '<div class="hm-card"><div class="hm-h">🎯 Kayıtlı Hedefin</div>'
      + '<div class="ys-rank"><span>Üniversite</span><b style="color:#fff;">'+esc(savedUni)+'</b></div>'
      + '<div class="ys-rank"><span>Bölüm</span><b style="color:#fff;">'+esc(savedDept)+'</b></div>'
      + (savedRank?'<div class="ys-rank"><span>Taban Sıralama (yaklaşık 2024-25)</span><b style="color:var(--gold);">'+tuFmtNum(savedRank)+'. sıra</b></div>':'')
      + (savedScore?'<div class="ys-rank"><span>Taban Puan (yaklaşık)</span><b style="color:#fff;">'+savedScore+'</b></div>':'')
      + gap
      + '<div class="hs-note" style="margin-top:8px;font-size:11px;color:var(--mu);">Sıralamalar yaklaşık geçen yıl verisidir; her yıl kontenjan ve talebe göre değişir. Kesin güncel veri için ÖSYM/YÖK Atlas\'a bak.</div>'
      + '<div class="hm-btns" style="margin-top:8px;"><button class="hm-btn" onclick="tuClearTarget()">Hedefi Kaldır</button></div></div>';
  }

  var body = '';
  if(tuView==='dept' && tuUni==='__OZEL__'){ tuView='custom'; }
  if(tuView==='dept' && tuUni && tuUni!=='__OZEL__'){
    var u = tuFindUni(tuUni);
    if(u){
      body = '<div class="hm-card"><div class="hm-h">'+esc(u.uni)+' <span>'+esc(u.city)+'</span></div>'
        + '<div style="font-size:12px;color:var(--mu);margin-bottom:8px;">Bir bölüm seç:</div>'
        + u.programs.map(function(p){
            return '<div class="menu-item" onclick="tuPickDept(\''+p.dept.replace(/'/g,"\\'")+'\')"><div class="menu-left"><span><b style="color:#fff;">'+esc(p.dept)+'</b><br><small style="color:var(--mu);">'+esc(p.puanTuru)+' · Taban ~'+p.taban+' puan · Sıralama ~'+tuFmtNum(p.sira)+'</small></span></div><div class="menu-right">'+ICN.chevron+'</div></div>';
          }).join('')
        + '<div class="hm-btns" style="margin-top:10px;"><button class="hm-btn" onclick="tuBackHome()">← Üniversite Seçimine Dön</button></div></div>';
    }
  } else if(tuView==='detail' && tuUni && tuDept){
    var uu = tuFindUni(tuUni); var pp = tuFindProgram(tuUni, tuDept);
    var uniName = uu?uu.uni:tuUni;
    if(!pp) pp = {dept:tuDept, puanTuru:(coachSettings&&coachSettings.targetPuanTuru)||'SAY', taban:savedScore||0, sira:savedRank||0};
    if(pp){
      var isSaved = savedUni===uniName && savedDept===pp.dept;
      body = '<div class="hm-card"><div class="hm-h">'+esc(uniName)+'</div>'
        + '<div class="ys-rank"><span>Bölüm</span><b style="color:#fff;">'+esc(pp.dept)+'</b></div>'
        + '<div class="ys-rank"><span>Puan Türü</span><b style="color:#fff;">'+esc(pp.puanTuru)+'</b></div>'
        + '<div class="ys-rank"><span>Taban Puan (yaklaşık)</span><b style="color:var(--gold);">'+(pp.taban?pp.taban:'—')+'</b></div>'
        + '<div class="ys-rank"><span>Taban Sıralama (yaklaşık 2024-25)</span><b style="color:var(--gold);">'+(pp.sira?(tuFmtNum(pp.sira)+'. sıra'):'—')+'</b></div>'
        + '<div style="margin-top:12px;"><label class="lbl">Tahmini sıralaman (istersen yaz)</label>'
        + '<input id="tu-rank" type="number" min="1" class="dn-in" placeholder="Örn: 25000" value="'+(savedEst||'')+'">'
        + '<div style="font-size:11px;color:var(--mu);margin-top:4px;">Deneme netlerinden tahmin ettiğin sıralamayı yazarsan, hedefe ne kadar uzak olduğunu hesaplarız.</div></div>'
        + '<div class="hm-btns" style="margin-top:12px;"><button class="hm-btn fill" onclick="tuSaveTarget()">'+(isSaved?'✔ Hedefin Kaydedildi':'🎯 Bu Hedefi Kaydet')+'</button>'
        + '<button class="hm-btn" onclick="tuChangeDept()">🔄 Bölüm Değiştir</button></div></div>';
    }
  } else if(tuView==='choice'){
    body = '<div class="hm-card"><div class="hm-h">Hedefini Nasıl Belirlemek İstersin?</div>'
      + '<div class="menu-item" onclick="tuGoList()"><div class="menu-left"><span><b style="color:#fff;">🎓 Listeden Seç</b><br><small style="color:var(--mu);">'+TU_UNIS.length+' üniversite · bölüm bölüm taban sıralama ile</small></span></div><div class="menu-right">'+ICN.chevron+'</div></div>'
      + '<div class="menu-item" onclick="tuPickCustom()"><div class="menu-left"><span><b style="color:#fff;">✏️ Kendi Hedefimi Yaz</b><br><small style="color:var(--mu);">Listede olmayan üniversite/bölüm ve kendi sıralaman</small></span></div><div class="menu-right">'+ICN.chevron+'</div></div>'
      + '<div class="hm-btns" style="margin-top:10px;"><button class="hm-btn" onclick="tuBackHome()">← Geri</button></div></div>';
  } else if(tuView==='custom'){
    body = '<div class="hm-card"><div class="hm-h">✏️ Kendi Hedefini Yaz</div>'
      + '<label class="lbl" style="font-size:11px;">Üniversite adı</label><input id="tu-cu-uni" class="dn-in" maxlength="80" placeholder="örn: Kendi üniversitem" value="'+esc(tuCustomUni||'')+'" oninput="tuCustomUni=this.value">'
      + '<label class="lbl" style="font-size:11px;margin-top:10px;">Bölüm adı</label><input id="tu-cu-dept" class="dn-in" maxlength="80" placeholder="örn: Bilgisayar Mühendisliği" value="'+esc(tuCustomDept||'')+'" oninput="tuCustomDept=this.value">'
      + '<div style="display:grid;grid-template-columns:1fr 1fr;gap:10px;margin-top:10px;">'
      + '<div><label class="lbl" style="font-size:11px;">Puan türü</label><select id="tu-cu-type" class="dn-in" onchange="tuCustomType=this.value"><option value="SAY"'+(tuCustomType==='SAY'?' selected':'')+'>SAY</option><option value="EA"'+(tuCustomType==='EA'?' selected':'')+'>EA</option><option value="SÖZ"'+(tuCustomType==='SÖZ'?' selected':'')+'>SÖZ</option><option value="DİL"'+(tuCustomType==='DİL'?' selected':'')+'>DİL</option></select></div>'
      + '<div><label class="lbl" style="font-size:11px;">Taban puan (varsa)</label><input id="tu-cu-score" type="number" min="0" max="600" class="dn-in" placeholder="örn: 480" value="'+esc(tuCustomScore||'')+'" oninput="tuCustomScore=this.value"></div>'
      + '</div>'
      + '<div style="margin-top:10px;"><label class="lbl" style="font-size:11px;">Taban sıralama (varsa)</label><input id="tu-cu-rank" type="number" min="1" class="dn-in" placeholder="örn: 35000" value="'+esc(tuCustomRank||'')+'" oninput="tuCustomRank=this.value"></div>'
      + '<div class="hm-btns" style="margin-top:12px;"><button class="hm-btn fill" onclick="tuSaveTarget()">🎯 Bu Hedefi Kaydet</button><button class="hm-btn" onclick="tuGoList()">← Listeye Dön</button></div></div>';
  } else {
    var q = (tuSearch||'').toLocaleLowerCase('tr');
    var list = TU_UNIS.filter(function(u){ return !q || (u.uni+' '+u.city).toLocaleLowerCase('tr').includes(q); });
    body = '<div class="hm-card"><div class="hm-h">Üniversite Seç <span>'+TU_UNIS.length+' üniversite</span></div>'
      + '<div class="hm-btns" style="margin-bottom:10px;"><button class="hm-btn" onclick="tuPickCustom()">✏️ Kendi Hedefimi Yaz</button></div>'
      + '<input id="tu-search" class="hm-in" style="margin-bottom:10px;" maxlength="60" placeholder="Üniversite veya şehir ara... (örn: İTÜ, Ankara)" value="'+esc(tuSearch||'')+'" oninput="tuSearchInput(this.value)">'
      + (list.length ? list.map(function(u){
          var saved = savedUni===u.uni;
          return '<div class="menu-item" onclick="tuPickUni(\''+u.uni.replace(/'/g,"\\'")+'\')"><div class="menu-left"><span><b style="color:#fff;">'+esc(u.uni)+'</b> <small style="color:var(--mu);">'+esc(u.city)+'</small>'+(saved?' <span class="ls-tag ok">Hedefin</span>':'')+'<br><small style="color:var(--mu);">'+u.programs.length+' bölüm listelendi</small></span></div><div class="menu-right">'+ICN.chevron+'</div></div>';
        }).join('') : '<div class="hm-empty">Aramana uygun üniversite bulunamadı.</div>')
      + '<div style="font-size:11px;color:var(--mu);margin-top:8px;line-height:1.6;">Çok istenen üniversiteler için yaklaşık 2024-2025 taban sıralamaları verilmiştir; diğerleri için sıralama alanı boştur, kendi bildiğin sıralamayı yazabilirsin. Kesin veri için ÖSYM/YÖK Atlas kontrol edilmelidir.</div></div>';
  }

  var progressHtml = '<div class="hm-card"><div class="hm-h">📈 Hedefe İlerlemen (gerçek verin)</div>'
    + '<div class="ys-rank"><span>TYT Konu İlerlemesi</span><b style="color:#fff;">'+tytL.completed+'/'+tytL.total+' (%'+tytL.pct+')</b></div><div class="hm-bar"><div style="width:'+tytL.pct+'%"></div></div>'
    + '<div class="ys-rank" style="margin-top:8px;"><span>AYT Konu İlerlemesi</span><b style="color:#fff;">'+aytL.completed+'/'+aytL.total+' (%'+aytL.pct+')</b></div><div class="hm-bar"><div style="width:'+aytL.pct+'%"></div></div>'
    + '<div class="ys-rank" style="margin-top:8px;"><span>Genel İlerleme</span><b style="color:var(--gold);">%'+prog.pct+'</b></div>'
    + '<div class="ys-rank"><span>Bugünkü Çalışma Hedefin</span><b style="color:#fff;">'+daySt.doneMin+' dk'+(dayGo?' / '+dayGo+' dk (%'+goalPct+')':'')+'</b></div>'
    + '<div class="hs-note" style="margin-top:8px;font-size:11px;color:var(--mu);">İlerlemen; derslerde tamamladığın konular ve günlük çalışma sürenle hesaplanır.</div></div>';

  var isDetail = (tuView==='detail' && tuUni && tuDept);
  var backBar = (!isDetail && savedDept) ? '<div class="hm-btns" style="margin-bottom:10px;"><button class="hm-btn fill" onclick="tuCancelChange()">← Seçili Bölüme Dön: '+esc(savedDept)+'</button></div>' : '';
  return '<div class="hm">'+top + backBar + (isDetail ? (body + progressHtml) : (savedHtml + progressHtml + body)) + '</div>';
}
