# JARVIS — AZRION Studios

Yapımcı: Rıza. Türkçe, sesli kişisel yapay zekâ yardımcısı.
Temel kodun MIT lisansı LICENSE dosyasında ve uygulamada Ayarlar > Hakkında > Açık kaynak lisansları altında duruyor.

## Neler değişti
- "Seni kim yaptı?" diye sorulunca JARVIS "Beni Rıza yaptı" der. Ayarlar > Hakkında: JARVIS · AZRION Studios · Yapımcı: Rıza.
- Tüm ekranlar, menüler, ayarlar, ilk kurulum, bildirimler ve HUD yazıları Türkçe.
- JARVIS'in sesli cevapları ve yapay zekâ talimatları Türkçe: model her zaman doğal Türkçe cevap verir, "sir" yerine "efendim" der.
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

## Bilinen sınırlar
- Konuşma tanıma Google'ın tanıyıcısına bağlı. Bazı telefonlarda Google tanıyıcı Türkçede "hata 7" verebilir;
  bu sorun bu uygulamada da çıkabilir. Çıkarsa yazarak kullanım tamamen çalışır.
- Tarih biçimi bazı listelerde İngilizce ay adıyla görünebilir (intl Türkçe tarih verisi yüklü değil).
- Örnek profil verileri (ör. form doldurmadaki demo isim) orijinaldeki gibi duruyor.
- Android, uygulamaların arama içinde konuşmasına ve arayanı dinlemesine izin vermez: sekreter yalnızca duyurur, açar ya da reddeder.
- WhatsApp ekran düzeni güncellemeyle değişirse sohbet doğrulaması başarısız olabilir; o zaman mesaj gönderilmez, söylenir.
- Bildirimden hızlı cevap yalnızca bildirim duruyorsa çalışır.
- Telefonda test edilmedi. Sonuçlar bulut derlemesindeki testlerden.

## Derleme
GitHub Actions ile: .github/workflows/build-apk.yml hazır. Depoya yüklenince APK hem "Actions > JARVIS-TR-apk" altında hem de "Releases" sayfasında çıkar. Flutter 3.50.4 için Gradle 9.3.1 ve Android Gradle Plugin 9.1.1 ayarlandı.
Bilgisayarda: Flutter 3.50.4 + Android Studio kur, bu klasörde `flutter pub get` ve `flutter build apk --release` çalıştır.
APK: build/app/outputs/flutter-apk/app-release.apk
