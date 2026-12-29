# Test Sonuçları

Testler bulutta çalışır; gerçek kişilere mesaj gitmez (sahte WhatsApp ve sahte depolarla).
**Telefonda deneme sonuçları henüz yok.**

## 1.10.0 (29.12.2026)
- `dart analyze`: 0 hata (yalnızca eski koddan kalan uyarılar).
- `flutter test`: **359 / 359 geçti** (atlanan 1: canlı bilgisayar testi). Yeni: test/core/sentinel_test.dart 17,
  test/core/stage7_test.dart 19 (hesap makinesi, PIN kuralları ve kilitlenme, kritik işlem listesi, pil kararı, model kademesi,
  sesli komutlar, başka komutları yakalamama, kalıcı durdurma), test/core/load_test.dart 3, AR 7 (stage5_test), akıllı evde
  kimlik 2 (stage6_test), Aşama 7 cümlelerinin önceki aşamalara takılmaması 1.
- Güncellenen eski testler: AR artık "henüz yok" değil, desteklenmeyen telefonda "desteklemiyor" der; eski akıllı ev testi
  bağlantı yokken başarı dememesini sınar; Code Black testi gizlilik perdesine göre adlandırıldı.
- Yük testi (bulut, sahte servisler): 5.000 karışık komut yaklaşık 2,1 saniyede, hiç çökme yok; 1.000 kez hata veren modül
  uygulamayı durdurmadı; 50.000 iç içe parantez ve 20.000 karakterlik girdide hesap ve güvenlik kontrolü çökmedi.
  Bu bir telefon testi ya da 24 saat testi değildir.
- AR, cihaz bilgisi ve kimlik penceresi (Kotlin) GitHub'da derlendi; kamera ve parmak izi bulutta denenemez.

## 1.9.0 (29.12.2026)
- `dart analyze`: 0 hata (yalnızca eski koddan kalan uyarılar).
- `flutter test`: **310 / 310 geçti** (254 eski + 56 yeni: test/core/stage6_test.dart 55, test/core/cross_stage_test.dart 1).
  Bir eski test güncellendi: Aşama 5 artık "rakip analizi yap" cümlesini bırakıyor, çünkü araştırma Aşama 6'da.
  Canlı deneme testi (test/core/pc_live_test.dart) normal koşuda ve CI'da atlanır.
- Belgedeki örnekler: OKU-TR.md'de yazan 25 Aşama 6 cümlesinin hepsinin karşılandığı ve hiçbirinin önceki aşamalara
  (çekirdek komutlar, Aşama 3, 4, 5) takılmadığı test ediliyor. Bu test iki gerçek hata buldu ve düzeltildi:
  "devamlılığı aç" yakalanmıyordu, araştırma cümleleri Aşama 5'te "henüz yok" cevabına takılıyordu.
- Yeni testler: AFAD, USGS, Open-Meteo, TCMB, CoinGecko, RSS, ISS, AIS, Brave ve Home Assistant örnek verilerinin
  ayrıştırılması; sahte ağla sesli ATLAS komutları (veri gelmeyince uydurmama dahil); akıllı ev (izin yoksa sorma, "evet"
  sonrası yapma, Home Assistant hata verince "yapıldı" dememe, kilitte her seferinde onay, belirsiz cihazda tahmin etmeme,
  Türkçe ekli adlar); bilgisayar bağlantısı (Python ile üretilmiş şifreli örneğin Dart'ta açılması ve tersi, bozulmuş ya da
  yanlış anahtarlı mesajın reddi, eski ve başka isteğe ait cevabın reddi, izinli komut ve iş takibi); kamera görüntü yaşı;
  telefon komutlarıyla çakışma listesi ("alarmı kapat", "ekranı kilitle", "wifi aç", "bilgisayar nedir" gibi cümleler).
- Burada canlı deneme: pc-yardimci/jarvis_pc.py bu makinede çalıştırıldı, uygulamanın kendi bağlantı kodu ona bağlandı:
  ping, komut listesi, izinli komutu çalıştırıp çıktısını alma, izinsiz komutun reddi, kaldığın yer gönderimi ve sayfada
  görünmesi, yanlış anahtarın reddi çalıştı. Telefonla ve gerçek ağla denenmedi.
- Canlı veri servislerine bu ortamdan ulaşılamadı (ağ engeli); telefonda denenmesi gerekir.

## 1.8.0
- `dart analyze lib test`: 0 hata.
- `flutter test`: **254 / 254 geçti** (bulut). Telefonda denenmedi.
- Yeni testler (test/core/stage5_test.dart, 27): plaka yerleşiminde çakışma olmaması, testere payı ve kırpma, damarlı parçanın
  döndürülmemesi, sığmayan parça, alt dolap ve gardırop parça ölçüleri (18 ve 16 mm), menteşe ve ray seçimi, iç kapı ölçüleri,
  bant metrajı, maliyette eksik fiyatın ayrı kalması, konuşmadan ölçü ve fiyat ayrıştırma, CSV/DXF/OBJ biçimi, Türkçe yazı tipiyle
  PDF üretimi, iş defteri tarih ve kâr-zarar hesabı, FORGE komutları, yönlendiricide rakamların kulaklık yokken sesli
  okunmaması, teklifin gönderilmemesi, başka komutların (arama, müzik, pazarlık, senaryo) yanlışlıkla yakalanmaması.
- Dışarıdan denetim: örnek projenin DXF dosyası ezdxf ile hatasız açıldı (AC1009); PDF pdftotext ile Türkçe harfleriyle okundu;
  OBJ köşe numaraları geçerli.
- Mobilya ve iş ekranları, paylaşım penceresi ve GitHub depo özeti telefonda denenmeli.

## 1.7.0
- `dart analyze lib`: 0 hata.
- `flutter test`: **227 / 227 geçti** (bulut). Telefonda denenmedi.
- Yeni testler (test/core/stage4_test.dart, 27): etkinlik günlüğünde mesaj içeriğinin kısaltılması, düzeltme tanıma,
  evrim bulguları ve veri yokken uydurmama, alışkanlık bulma (en az 3 gün), Türkçe sayı ayrıştırma, senaryo hesabı ve eksik
  veride hesap yapmama, fikir bulma, kişisel aramada kaynak/tarih, zaman çizelgesi sayıları, uzman seçimi, uzmanlar cevap
  vermezse başarısız sayılması, karar denetimi, gece bakımı koşulları (şarj, saat, sıcaklık, durdurulmuş), inisiyatifin sessiz
  saatte ve "şimdi değil" sonrası susması, merak sıklığı.
- Değişen test: makro kaydedici artık erişilebilirlik kanalı yokken kayıt başlamış gibi davranmıyor; boş kayıt şablon üretmiyor.
- Gece bakımının uygulama açıkken zamanlayıcıyla çalışması ve "bunu öğren" kaydı telefonda denenmeli.

## 1.6.0
- `flutter test`: 199 / 199 geçti (bulut). Telefonda denenmedi.
- Yeni testler: kamera komutları, referans ölçü, hareket algılama, yapay zekâ bütçesi, eşya yeri hafızası, pazarlık,
  Aşama 3 yönlendirici (kamera kapalıyken davranış, kulaklık yokken gizli rakam), tercüman komutları ve cevap çözümleme,
  kamera merkezi (komut, kayıt, şifre), ekranda işaretleme komutları, sohbet gözlemi sayıları.
- Kamera görüntüsü, ML Kit tespiti ve erişilebilirlik çizimi bulutta çalıştırılamaz; bunlar telefonda denenmeli.

## 1.5.0 (29.12.2026)
- `dart analyze`: 0 hata.
- `flutter test`: **142 / 142 geçti** (116 eski + 26 yeni, test/core/stage2_test.dart).
- Yeni testler: cevabı parçalara bölme (sayılar bölünmez), 10 kesinti komutunun tanınması ve başka cümlelerle karışmaması,
  devam et / geç / baştan / tekrar / kısalt / konu değiştir planları, kod ve banka bildirimlerinin gizlenmesi, kulaklık ve
  sessiz saat kuralları, bildirim özetinde içeriğin kulaklık yokken okunmaması, ses ipucu eşikleri.
- Ses çalma sırası (kesilen parçaların yeniden çalmaması) yerel ses servisine bağlı olduğu için bulutta otomatik test edilmedi;
  telefonda denenmesi gerekiyor.

## 1.4.0 (29.12.2026)
- `dart analyze`: 0 hata (yalnızca eski koddan kalan uyarılar).
- `flutter test`: **116 / 116 geçti** (93 eski + 23 yeni). Aynı testler GitHub Actions derlemesinde de çalışır;
  derleme ancak hepsi geçerse APK üretir.
- Yeni testler (test/core/core_test.dart):
  - Hafıza: kaynak/tarih/güven ile saklama ve yeniden yükleme, tekrar sayımı, çelişki tespiti ve çözümü,
    kısa süreli kayıtların süresi, düzeltme/silme/unutma, Türkçe ekli kelimelerle arama, anlamsal aramanın yalnızca
    gömme servisiyle çalışması, anlık hafızanın dosyaya yazılmaması, konuşmadan yalnızca açık ifadelerin alınması.
  - Yetki: JARVIS kendi iznini değiştiremez; seviye 3 izinle bile otomatiğe alınamaz; her şeyi durdur (bir durdurucu çökse de
    diğerleri çalışır); izinlerin kaydı.
  - Görevler: adım, hata, sonuç; yeniden açılışta "yarıda kaldı"; duraklat/iptal.
  - Kişilik: istem kuralları, kısa cevap ipucu, itirazda yeni gerekçe kontrolü.
  - Komutlar: "her şeyi durdur", "görevlere devam et", hafıza komutları, "hatırlat" ile karışmama.
  - Kararlılık: hata günlüğüne mesaj içeriği yazılmaması, kullanım sayacı, modül haritasının dürüstlüğü.

## 1.3.0
- `flutter test`: 93 / 93 geçti. GitHub Actions derlemesi başarılı.
