# JARVIS — AZRION Studios

Yapımcı: Rıza. Türkçe, sesli kişisel yapay zekâ yardımcısı.
Temel kodun MIT lisansı LICENSE dosyasında ve uygulamada Ayarlar > Hakkında > Açık kaynak lisansları altında duruyor.

## Neler değişti
- "Seni kim yaptı?" diye sorulunca JARVIS "Beni Rıza yaptı" der. Ayarlar > Hakkında: JARVIS · AZRION Studios · Yapımcı: Rıza.
- Tüm ekranlar, menüler, ayarlar, ilk kurulum, bildirimler ve HUD yazıları Türkçe.
- JARVIS'in sesli cevapları ve yapay zekâ talimatları Türkçe: model her zaman doğal Türkçe cevap verir; "efendim"i seyrek kullanır (1.4.0).
- Sesli komutlar Türkçe de çalışır (İngilizceler de duruyor): "Cervis WhatsApp'ı aç", "annemi ara", "feneri aç",
  "sesi kıs", "sessize al", "ekran görüntüsü al", "yarın saat 5'te toplantıyı hatırlat", "yapılacaklara yumurta ekle",
  "not al ...", "kendini geliştir", "her zaman dinle", "günaydın", "ders modu", "uyku modu" gibi.
  Uyandırma kelimesi: jarvis / cervis / carvis / hey jarvis / merhaba jarvis.
- Konuşma tanıma Türkçe (tr-TR). Telefonun Google konuşma tanıma hizmetini kullanır.
- Ses: varsayılan Microsoft sinirsel Türkçe ses "Ahmet" (tr-TR-AhmetNeural, ücretsiz). Ayarlardan "Emel" (kadın) seçilebilir.
  İnternet yoksa telefonun kendi Türkçe sesi (tr-TR) kullanılır.
- Uygulama kimliği com.privateagent.private_agent.tr: orijinal uygulamayla çakışmaz, yan yana kurulabilir.
- Ücretli hiçbir servis açılmadı. API anahtarları senin, uygulamaya sen girersin.
- 1.2.1: Google'ın kapattığı Gemini modeli (gemini-2.0-flash) yerine kendini güncelleyen "gemini-flash-latest" kullanılıyor.
  Eski model kayıtlıysa açılışta otomatik değişir. Bir model ileride kapanırsa uygulama Google'ın güncel listesinden
  çalışan bir Flash modeli seçip tekrar dener. Hatalar artık ham JSON değil, kısa Türkçe mesaj olarak görünür.
- 1.3.0: JARVIS CORE ve iletişim.
  - Tek JARVIS: WhatsApp, ekran takibi, telefon sekreteri gibi yetenekler arka planda modül; mod seçmek gerekmez.
    Ayarlar > İletişim ve Kişilik > JARVIS CORE modülleri listesinde her modülün gerçek durumu yazar (çalışıyor / kısmen / henüz yok).
  - Bir modül hata verirse uygulama kapanmaz. İsteğe bağlı yedek yapay zekâ sağlayıcısı (kendi anahtarınla).
  - WhatsApp: "Kerem'e mesaj at", "Kerem'e müsait misin diye sor", "Kerem ile sohbeti aç", "Kerem'in son mesajını oku",
    "Kerem'e benim tarzımda cevap hazırla", "Son konuşmayı özetle", "Kerem ile konuşmayı devral", "Konuşmayı bana geri ver".
    Kişi rehberden bulunur, aynı adda birden fazla kişi varsa sorulur, sohbet numarayla açılır, başlık doğrulanır,
    mesaj kutuya yazılır ve yalnızca "evet / gönder" deyince gönderilir. Gönderildi demeden önce giden balon kontrol edilir.
  - Yazışma tarzı: WhatsApp dışa aktarımı (TXT, ZIP, JSON ya da yapıştırma) içe aktarılır; yalnızca senin mesajlarından
    öğrenilir, kişi başına ayrı profil, kaydırıcılar, geri bildirim düğmeleri, test konuşması. Arşiv telefonda şifreli.
  - Otomatik yanıt varsayılan kapalı; yalnızca izin verdiğin kişilere, JARVIS olarak ve sen yazınca durur.
  - CANLI İLETİŞİM ekranı, telefon sekreteri (duyuru + "aç / reddet"), JARVIS LIVE ekran farkındalığı (varsayılan kapalı,
    "Sus biraz" → "Pekâlâ.").
- 1.4.0: Aşama 1 (beyin, hafıza, kişilik, kararlılık).
  - DEEP MEMORY: 10 katman (anlık, kısa süreli, uzun süreli, tercihler, kişiler, projeler, iş, kararlar, yetenekler,
    yarım kalanlar). Her kayıtta kaynak, tarih ve güven düzeyi (sen söyledin / gözlem / tahmin). Çelişen bilgi işaretlenir.
    Telefonda şifreli saklanır. Ayarlar > Hafıza: ara, düzelt, sil, katman sil, hepsini sil. Sesle: "şunu hatırla …",
    "… unut", "hafızanda ne var", "… hakkında ne konuşmuştuk". Anlamsal arama isteğe bağlı (Gemini, varsayılan kapalı).
  - Yetki: 3 seviye. Seviye 2 izinlerini yalnızca sen açarsın; para, satın alma, kalıcı silme gibi seviye 3 işler
    her seferinde onay ister. "Her şeyi durdur" komutu ve düğmesi: görevler, otomatik cevaplar, canlı takip, kendiliğinden
    uyarılar ve konuşma durur. "Görevlere devam et" ile açılır.
  - MISSION CONTROL (Ayarlar > Görevler): ekran görevlerinin durumu, adım sayısı, süre, hata; duraklat / devam / iptal.
    Uygulama kapanırsa görev "yarıda kaldı" olarak görünür. Yapay zekâ istek ve token sayacı (ücret hesaplanmaz).
  - JARVIS SOUL: kendi değerlendirmesini söyler, yalnızca karşı çıkıldı diye fikir değiştirmez, kısa konuşur,
    bilinç iddiası yok. Sabit cevaplardaki "efendim" tekrarları kaldırıldı.
  - Kararlılık: yakalanmayan hatalar uygulamayı kapatmaz, yalnızca hata türü günlüğe yazılır (mesaj içeriği yazılmaz).
  - Uçuş radarındaki uydurma uçak verisi kaldırıldı: veri alınamazsa bunu söyler.
- 1.5.0: Aşama 2 (doğal ses, kesintisiz konuşma, bildirimler).
  - Söz kesme: JARVIS konuşurken ekrana dokun ve söyle: "dur", "sus", "geç", "kısalt", "devam et", "baştan anlat",
    "orayı tekrar söyle", "konuyu değiştir", "bir dakika", "beni dinle". Kesilen konuşma kendiliğinden yeniden başlamaz.
  - Sohbet modu: "sohbet modunu aç" → uyandırma kelimesi demeden konuşma; "sohbet modunu kapat".
  - Ayarlar > Konuşma ve bildirimler: cevaptan sonra dinleme süresi (8/15/30/60 sn), sessiz saatler, komut listesi.
  - Bildirimler: kod, şifre, banka bildirimleri hiç sesli okunmaz ve ekranda rakamları gizlenir; özel mesajlar yalnızca
    kulaklık bağlıyken okunur; "ne kaçırdım?" diye sorabilirsin.
- 1.6.0: Aşama 3 (ekran, kamera, canlı iletişim).
  - JARVIS Göz (menü ya da "gözlerini aç"): canlı kamera, telefonda nesne kutuları, barkod/QR, yazı okuma, hareket izleme.
    Sesle: "bu ne", "şunu oku", "şunu çevir", "yakınlaştır", "feneri aç", "ön kameraya geç", "geniş açı", "takip et",
    "izlemeye başla / izlemeyi bırak", "gözlerini kapat". Kayıt yapılmaz; yapay zekâya kare yalnızca soru sorunca gider.
  - Mobilyacı modu: "mobilyacı modunu aç", referans ver: "bu kapak 60 cm". Referans yoksa ölçü söylemez.
  - Eşya yeri: "anahtarımı çekmeceye koydum", "anahtarım nerede", "anahtarı unut".
  - Pazarlık: "pazarlık modunu aç", "en düşük fiyat 4500", "bu fiyat uygun mu 5000". Gizli rakamlar kulaklık yoksa yalnızca ekranda.
  - Canlı tercüman: "canlı tercümanı aç", "karşı taraf Almanca", "sıra onda", "tercümanı kapat". 15 dil, altyazı ekranı.
  - Kamera merkezi (menü): kendi yetkili kameranın anlık görüntü adresini ekle; "dükkân kamerasına bak". Şifre telefonda şifreli.
  - Hayalet HUD: baloncuğa bir dokunuş konuş, uzun bas panel; hızlı komutlar ve saydamlık.
  - Ekranda işaretleme: "Gönder düğmesini daire içine al", "ayarları ekranda işaretle", "kaydet yazısına ok koy", "işaretleri kaldır".
  - Sohbet gözlemi: "Elif ile sohbetimizi analiz et" (yalnızca içe aktarılmış sohbetler, sayılar, telefonda hesaplanır).
- 1.7.0: Aşama 4 (uzman ekibi, fikirler, öngörü, gece bakımı).
  - Uzman ekibi: "uzmanlara sor: mobilya sitesi için bütçe" ya da tek uzman: "MIDAS'a sor: kâr marjım düşük mü".
    Sekiz uzman (ATLAS, MIDAS, FORGE, NOVA, SENTINEL, MIRA, PRIME, ORACLE) aynı yapay zekânın ayrı görev tanımları;
    Görevler ekranında adım adım görünür. İnternette araştırma yapmazlar.
  - Fikirler: "fikir: …", "fikirlerim", "… fikrini geliştir".
  - Senaryo: "senaryo: yatırım 200 bin, aylık gelir 30 bin, aylık gider 12 bin, 2 yıl" → iyimser, normal, kötümser.
  - Ne yaptım: "bugün / bu hafta / bu ay ne yaptım", "geçen haftayla karşılaştır".
  - Kişisel arama: "bul: kamyon sigortası" (hafıza, not, yapılacak, eşya yeri, fikir; kaynak ve tarih söylenir).
  - Karar: "karar verdim: …" hafızaya yazar ve hedeflerinle karşılaştırır; "ben olsam ne yapardım: …".
  - "kendini değerlendir": düzeltmelerin ve tekrar eden hatalardan gözlem ve öneri. JARVIS kendi kodunu ve iznini değiştirmez.
  - Alışkanlık tahmini (varsayılan kapalı): "alışkanlık tahminini aç", "alışkanlıklarım".
  - Gece bakımı (varsayılan kapalı): "gece bakımını aç", sabah "gece raporu". Uygulama açık ve telefon şarjdayken çalışır.
  - "gündemin ne": bekleyen işler ve geliştirilmemiş fikirlerden konu açar; "şimdi değil" denince susar.
  - Göstererek öğretme: "Jarvis bunu öğren fatura ödeme", adımları yap, "öğrenmeyi bitir"; sonra "fatura ödeme makrosunu çalıştır".
- 1.8.0: Aşama 5 (mobilya tasarımı, iş defteri, FORGE). Menüde "Mobilya tasarımı" ve "İş defteri".
  - Mobilya: "alt dolap 80x72x56 2 kapaklı", "gardırop 180x240x60", "üst dolap", "banyo dolabı", "TV ünitesi", "vestiyer",
    "iç kapı 90x210". Cm ya da mm söylenebilir. Parça ölçüleri malzeme kalınlığından, kapak boşluğundan ve testere payından
    hesaplanır; damar yönü, PVC bant, aksesuar (menteşe, ray, kulp, ayak, konfirmat…) ve plaka yerleşimi çıkar.
  - "kesim listesi", "kaç plaka", "malzeme ayarı gövde 16 mm", "plaka ölçüsü 3660x1830", "testere payı 3", "damarlı".
  - Fiyatları sen girersin: "plaka fiyatı 1850", "menteşe fiyatı 45", "kapak bandı metresi 20", "işçilik 1500".
    "mobilya maliyeti" bilinen tutarı ve fiyatı eksik kalemleri söyler; kulaklık yoksa tutarı sesli okumaz, ekrana yazar.
  - "Elif için teklif hazırla kâr yüzde 30": taslak teklif. JARVIS teklifi göndermez, fiyat taahhüt etmez.
  - "pdf olarak paylaş", "excel olarak paylaş", "dxf olarak paylaş", "3b model olarak paylaş": dosya oluşur, paylaşım penceresi açılır.
  - Ekranda: ölçü girişi, kesim tablosu, her plakanın yerleşim çizimi, ön görünüş, 3B ve patlatılmış görünüm, birim fiyat girişi.
  - İş defteri: "müşteri ekle: Elif, mutfak dolabı istiyor", "Elif teklif verildi", "Elif'i 3 gün sonra ara",
    "müşterilerim", "satış fırsatları", "stok ekle 12 plaka beyaz sunta", "8 plaka beyaz sunta kullandım",
    "beyaz sunta en az 5 olsun", "stok durumu", "gelir: 15 bin, mobilya, mutfak", "gider: 2 bin boya",
    "bu ay kâr zarar", "fiyat kaydet: Kerem Kereste, beyaz sunta 1850", "beyaz sunta fiyatları",
    "fatura hatırlat: Kerem 8 bin 15 ocak", "Kerem ödedi", "alacaklarım". Mobilya, yapı market, yazılım ve oyun ayrı tutulur.
  - FORGE (yapay zekâ anahtarı gerekir): "kod yaz: …", "panodaki kodu incele", "hatayı analiz et" (panodaki hata),
    "derleme hatasını analiz et", "test senaryosu yaz: …", "doküman yaz: …", "oyun tasarla: …",
    "github incele sahip/depo" (herkese açık depo bilgisi ve özet). Kodu derlemez ve çalıştırmaz; öyle söyler.
  - AR o sürümde yoktu; 1.10.0'da eklendi (aşağıya bak).
- 1.9.0: Aşama 6 (ATLAS, akıllı ev, bilgisayar, araştırma). Menüde "Cihazlar".
  - ATLAS: "son depremler", "dünyada büyük deprem var mı", "İzmir'de hava nasıl", "yarın yağmur yağacak mı", "dolar kaç",
    "döviz kurları", "bitcoin kaç", "haberleri oku", "uzay istasyonu nerede", "İstanbul boğazında kaç gemi var" (gemi için
    aisstream.io ücretsiz anahtarı Cihazlar ekranına). Her cevapta kaynak ve saat. Deprem tahmini yapmaz; altın ve borsa için
    ücretsiz resmi kaynak olmadığını söyler.
  - Araştırma (Brave Search anahtarı Cihazlar ekranına): "rakiplerimi araştır: Kadıköy mutfak dolabı",
    "potansiyel müşteri bul: …", "internette ara: …". Kaynak bağlantılarıyla.
  - Akıllı ev: Cihazlar ekranına Home Assistant adresi ve uzun süreli erişim jetonu. "Salon lambasını aç", "klimayı kapat",
    "ev cihazlarını listele". İlk seferde izin sorar; kilit, alarm ve garaj her seferinde onay ister.
  - Bilgisayar: pc-yardimci klasöründeki jarvis_pc.py.
    1. Bilgisayara Python kur, `pip install cryptography qrcode psutil` (qrcode ve psutil isteğe bağlı).
    2. `python jarvis_pc.py` çalıştır; ekranda QR çıkar. Telefon ile bilgisayar aynı Wi-Fi'de olmalı.
    3. Telefonda Cihazlar > Bilgisayarı eşleştir > QR'ı okut (ya da yazan satırı yapıştır).
    4. Çalıştırılacak komutları ve uygulamaları bilgisayarda config.json'a kendin yaz ("komutlar", "uygulamalar").
       JARVIS yalnızca bunları çalıştırır.
    Komutlar: "bilgisayar durumu", "bilgisayarda neler çalıştırabilirsin", "bilgisayarda derle'yi çalıştır",
    "bilgisayarda chrome'u aç", "bilgisayara dosya gönder", "bilgisayar bağlantısını kaldır".
    Devamlılık: "devamlılığı aç" deyince son konuşma bilgisayarda http://127.0.0.1:8765/ sayfasında görünür, oradan yazabilirsin.
- 1.10.0: Aşama 7 (güvenlik, internetsiz, pil, AR). Menüde "Güvenlik merkezi".
  - AR: mobilyayı tasarla, sonra "Odada göster (AR)" ya da "odama yerleştir". Telefonu zemine doğru tutup gezdir, nokta
    bulutu çıkınca zemine dokun. Döndür, Renk, Önce/Sonra düğmeleri var. "AR destekleniyor mu" diye de sorabilirsin.
    Ölçü ARCore'a dayanır; kesimden önce metreyle doğrula.
  - Güvenlik: "panodaki bağlantıyı kontrol et", "bu bağlantı güvenli mi: …", "panodaki mesajı kontrol et",
    "bu mesaj dolandırıcılık mı: …", "güvenlik durumu", "izinlerimi kontrol et", "güvenlik güncellemesi var mı".
    Cevap bir tahmindir, kesin hüküm değil.
  - Kimlik koruması (Güvenlik merkezi, varsayılan kapalı): telefon kilidi ya da JARVIS PIN'i. Açıksa hafızayı silmek,
    kilit/alarm/garaj ve gizlilik perdesini kaldırmak doğrulama ister. PIN'i sesle söyleme; ekrandan gir.
  - İnternetsiz: "12 artı 5 çarpı 3 kaç eder", "hesapla 200'ün yüzde 18'i", "internet yokken neler yapabilirsin",
    "internet var mı", "yerel model". Telefona gömülü dil modeli yok; internetsiz sohbet yok.
  - Pil: "pil durumu", "pil korumasını kapat", "pil korumasını yüzde 30 yap".
  - "Her şeyi durdur" artık uygulama yeniden açılınca da geçerli; "devam et" ile açılır.
  - Code Black kaldırıldı; yerine "gizlilik perdesi" (ekranı gizler, telefonu kilitlemez).
  - Sürümde iki APK var: app-release.apk her telefona, app-arm64-v8a-release.apk daha küçük, çoğu güncel telefona.

## Bilinen sınırlar
- Konuşma tanıma Google'ın tanıyıcısına bağlı. Bazı telefonlarda Google tanıyıcı Türkçede "hata 7" verebilir;
  bu sorun bu uygulamada da çıkabilir. Çıkarsa yazarak kullanım tamamen çalışır.
- Tarih biçimi bazı listelerde İngilizce ay adıyla görünebilir (intl Türkçe tarih verisi yüklü değil).
- Örnek profil verileri (ör. form doldurmadaki demo isim) orijinaldeki gibi duruyor.
- Android, uygulamaların arama içinde konuşmasına ve arayanı dinlemesine izin vermez: sekreter yalnızca duyurur, açar ya da reddeder.
- WhatsApp ekran düzeni güncellemeyle değişirse sohbet doğrulaması başarısız olabilir; o zaman mesaj gönderilmez, söylenir.
- Bildirimden hızlı cevap yalnızca bildirim duruyorsa çalışır.
- JARVIS konuşurken mikrofon kapalı: araya girmek için önce ekrana dokun (telefonun ses tanıyıcısı JARVIS'in sesini duraklatıyor).
- 24 saat kesintisiz çalışma testi telefonda yapılmadı.
- AR yalnızca ARCore destekleyen telefonlarda çalışır.
- Telefonda test edilmedi. Sonuçlar bulut derlemesindeki testlerden.
- Durum takibi için: JARVIS_MASTER_PLAN.md, FEATURE_STATUS.md, DEVELOPMENT_PROGRESS.md, TEST_RESULTS.md, KNOWN_ISSUES.md, NEXT_TASKS.md.

## Derleme
GitHub Actions ile: .github/workflows/build-apk.yml hazır. Depoya yüklenince APK hem "Actions > JARVIS-TR-apk" altında hem de "Releases" sayfasında çıkar. Flutter 3.50.4 için Gradle 9.3.1 ve Android Gradle Plugin 9.1.1 ayarlandı.
Bilgisayarda: Flutter 3.50.4 + Android Studio kur, bu klasörde `flutter pub get` ve `flutter build apk --release` çalıştır.
APK: build/app/outputs/flutter-apk/app-release.apk
