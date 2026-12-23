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

## Bilinen sınırlar
- Konuşma tanıma Google'ın tanıyıcısına bağlı. Bazı telefonlarda Google tanıyıcı Türkçede "hata 7" verebilir;
  bu sorun bu uygulamada da çıkabilir. Çıkarsa yazarak kullanım tamamen çalışır.
- Tarih biçimi bazı listelerde İngilizce ay adıyla görünebilir (intl Türkçe tarih verisi yüklü değil).
- Örnek profil verileri (ör. form doldurmadaki demo isim) orijinaldeki gibi duruyor.
- Telefonda test edilmedi. Kod hatasız derleniyor (flutter analyze: 0 hata), 70/70 test geçiyor.

## Derleme
GitHub Actions ile: .github/workflows/build-apk.yml hazır. Depoya yüklenince APK hem "Actions > JARVIS-TR-apk" altında hem de "Releases" sayfasında çıkar. Flutter 3.50.4 için Gradle 9.3.1 ve Android Gradle Plugin 9.1.1 ayarlandı.
Bilgisayarda: Flutter 3.50.4 + Android Studio kur, bu klasörde `flutter pub get` ve `flutter build apk --release` çalıştır.
APK: build/app/outputs/flutter-apk/app-release.apk
