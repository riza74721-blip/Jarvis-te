# Bilinen Sorunlar

- **Telefonda test yok.** Bütün sonuçlar bulut derlemesindeki otomatik testlerden.
- **İmza:** Her GitHub derlemesi farklı bir geçici anahtarla imzalanıyor. Yeni sürüm eskisinin üzerine kurulamıyor;
  eskisini kaldırmak gerekiyor. Çözüm: kalıcı imza anahtarı (anahtar herkese açık depoya konmaz, GitHub gizli ayarlarına eklenir).
- **Gizlilik perdesi (eski Code Black):** 1.10.0'da sahte "sistem çöktü" ekranı kaldırıldı. Perde yalnızca ekranı gizler, telefonu kilitlemez.
- **Hava hareketi:** yakınlık sensörüyle çalışır (el yaklaşınca/uzaklaşınca). Sensörü olmayan telefonda çalışmadığını söyler.
  Ayarlardaki "dene" düğmeleri yalnızca hareketin ne yapacağını gösterir.
- **Konuşma tanıma:** Google tanıyıcıya bağlı; bazı telefonlarda Türkçe "hata 7".
- **Kullanım sayacı** yalnızca bu telefondan yapılan istekleri sayar; token sayısını sağlayıcı bildirmezse yalnızca istek sayılır; ücret hesaplamaz.
- **Anlamsal hafıza araması** yalnızca Gemini sağlayıcısıyla ve açıkça açılınca çalışır; her kayıt ve arama bir istek harcar.
- **Telefon sekreteri** arama içinde konuşamaz (Android kısıtı).
- **Tarih biçimi** bazı listelerde İngilizce ay adıyla görünebilir.
- **İki JARVIS aynı telefonda** (com.riza.jarvis da kuruluysa) ikisinin otomatik cevabı açıksa aynı mesaja iki cevap gidebilir.
- 24 saat kesintisiz çalışma testi telefonda yapılmadı. 1.10.0'daki yük testi bulutta, sahte servislerle.
- **Konuşurken sesle araya girme yok:** Google ses tanıyıcı açılınca telefonun sesini duraklatıyor. Bu yüzden JARVIS konuşurken
  mikrofon kapalı; araya girmek için ekrana dokunup komutu söylemek gerekiyor.
- **Sohbet modu:** tanıyıcı her sessizlikte yeniden açılıyor; bazı telefonlar her açılışta kısa bir bip sesi çıkarabilir.
- **Ses ipucu** kaba bir tahmin: telefonun mikrofon seviyesine göre eşikler farklı çıkabilir.

- **Canlı kamera** telefonda denenmedi; nesne adları ML Kit'in genel kategorileri (ör. "ev eşyası"), ayrıntılı tanıma için "bu ne" ile yapay zekâya sorulur.
- **Kamera merkezi** yalnızca anlık görüntü adresini (JPEG/PNG) okur; RTSP akışı desteklenmiyor.
- **Tercüman** her cümleyi yapay zekâya gönderir (internet ve sağlayıcı kotası gerekir); dil tanıyıcısı telefonda o dil yoksa çalışmayabilir.
- **Ekranda işaretleme** yalnızca yazısı ya da açıklaması olan öğeleri bulabilir.
- **Gece bakımı** yalnızca uygulama işlemi açıkken çalışır; Android uygulamayı kapatırsa o gece atlanır (WorkManager eklenmedi).
- **Uzman ekibi** aynı yapay zekâ modelinin farklı görev tanımları; her uzman bir istek harcar (3 uzman + birleştirme = 4 istek).
- **EVOLUTION** kaynak kodunu okuyup düzeltme öneremez, değişiklikleri ayrı ortamda deneyemez, kendini geri alamaz.
- **Kişisel arama** fotoğraf, belge, e-posta ve sohbet arşivlerinde aramıyor.
- **INITIATIVE** şimdilik yalnızca "gündemin ne" denince konuşuyor; kendiliğinden araya girmiyor.
- **Mobilya motoru** standart kasa yapısı kullanır (yanlar tabanın dışında, bindirme kapak). Çekmece kutusu parçaları,
  köşe dolap, tezgâh kesimi, cam kapak ve özel birleşimler listelenmez; çekmeceli dolapta bu not ekranda yazar.
- **Plaka yerleşimi** iyi bir yaklaşık çözüm (en kısa kenar uyumu), en iyi çözüm garantisi değil. Kesimden önce kontrol et.
- **DXF** düz çizgi ve yazıdan oluşur (R12); CAD programında katmanlar PLAKA, PARCA, YAZI. Türkçe harfler DXF'te sadeleşir (ş→s).
- **Excel çıktısı** CSV dosyası; Excel'de açılır ama biçimlendirme yok.
- **FORGE** kodu derlemez ve çalıştırmaz; yalnızca herkese açık GitHub depolarına bakar, saatte 60 istek sınırı var.
- **İş defteri** fiyatları senin kaydettiğin günkü fiyatlar. 1.9.0'dan beri müşteri ve rakip araştırması Brave anahtarınla yapılabilir (bkz. aşağı).

### 1.9.0 (Aşama 6)
- **Canlı veri adresleri burada denenemedi.** Derleme ortamının ağı AFAD, USGS, Open-Meteo, TCMB, CoinGecko, ISS, haber
  kaynakları ve aisstream'e izin vermiyor. Ayrıştırıcılar bu servislerin belgelenmiş biçimine göre yazılmış örnek verilerle
  test edildi. Bir servis biçimini değiştirirse o kaynak "veri alınamadı" der, uydurma veri göstermez. Telefonda denenmesi gerekir.
- **AFAD saat dilimi:** AFAD sorgusu bitiş saatine 3 saat pay eklenerek yapılıyor (saat dilimi belirsizliği yüzünden son
  depremlerin kaçmaması için). Saatler AFAD'ın verdiği gibi gösterilir.
- **Deprem tahmini yok.** "Deprem olacak mı" sorusuna bilimsel olarak tahmin yapılamadığı söylenir.
- **Altın ve BIST:** ücretsiz resmi bir kaynak bulunamadı; JARVIS fiyat uydurmaz, bunu söyler. Döviz TCMB'den (gün içinde
  bir kez güncellenir), kripto CoinGecko'dan. JARVIS alım satım yapmaz.
- **Uydu:** yalnızca Uluslararası Uzay İstasyonu konumu. Diğer uyduların yörünge hesabı yok.
- **Gemiler:** aisstream.io ücretsiz anahtarını senin girmen gerekir; yalnızca birkaç deniz bölgesi tanımlı.
- **Araştırma (rakip, müşteri, internette ara):** Brave Search anahtarını senin girmen gerekir; anahtar yoksa genel sorular
  eski Wikipedia yoluyla cevaplanır. Sonuçlar kaynak bağlantılarıyla verilir; bağlantılarda yazmayan bilgi "doğrulanmamış" sayılır.
- **Akıllı ev:** yalnızca Home Assistant üzerinden. Cihaz adla eşleşir; birden fazla cihaz uyarsa sorar, tahmin etmez.
  Kilit, alarm, kapı ve garaj her seferinde onay ister. Home Assistant hata verirse "yapıldı" denmez. Orijinal koddan gelen
  eski akıllı ev cevaplayıcısı denetlemeden "tamam" diyordu ve demo cihaz ekliyordu; 1.10.0'da bu da düzeltildi. MQTT ve Matter'a doğrudan bağlantı yok.
- **Bilgisayar (REMOTE PC):** bilgisayarda pc-yardimci/jarvis_pc.py çalışmalı, telefonla aynı ağda olmalı. Yalnızca
  config.json'a senin yazdığın komutlar ve uygulamalar çalışır. Uzak masaüstü (ekranı görme, fare) yok. Bağlantı yerel ağda
  HTTP üzerinden ama her istek AES-256-GCM ile şifreli; eski ya da tekrar eden istek reddedilir. İptal: telefonda
  "bilgisayar bağlantısını kaldır" ya da bilgisayarda `--eslesmeyi-kaldir`.
- **Devamlılık:** yalnızca JARVIS uygulaması açıkken çalışır; bilgisayardan yazılan mesajlar 10 saniyede bir alınır.
  Seviye 3 işler bilgisayardan istense de telefonda onay ister.
- **Herkese açık kameralar:** liste yok. Eklediğin kameranın görüntüsünde tarih yoksa canlı olup olmadığı doğrulanamaz denir.

### 1.10.0 (Aşama 7)
- **AR telefonda denenmedi.** Kod bulutta derlendi; kamera ve hareket takibi bulutta çalıştırılamaz. ARCore yalnızca Google'ın
  onayladığı telefonlarda çalışır; Samsung SM-A276B listede mi bilmiyorum. Desteklemiyorsa JARVIS bunu söyler, 3B görünüm kalır.
  İlk açılışta Google Play'den "Google Play Services for AR" yüklemesi istenebilir (ücretsiz).
- **AR ölçüsü** ARCore'un zemin ve mesafe tahminine dayanır, birkaç cm sapabilir. Kesimden önce metreyle doğrula. Duvar algılama,
  kapak modeli/tezgâh değiştirme, ölçü etiketi ve malzeme maliyetinin AR içinde gösterimi yok; kapak rengi değişiyor.
  Kesin ölçü uydurmamak için ölçek değiştirme düğmesi konmadı.
- **SENTINEL** kurallarla çalışır: tanıdığı marka listesi (bankalar, kargo, e-Devlet, büyük mağazalar) ve bilinen dolandırıcılık
  kalıpları. Adresi internetten sorgulamaz, yeni bir dolandırıcılık türünü kaçırabilir, zararsız bir mesajı "orta" bulabilir.
  Her cevapta "tahmin, kesin hüküm değil" der. Uygulama yüklemeyi engellemez, mesajları kendiliğinden taramaz: sen "panodaki
  mesajı kontrol et" dersin.
- **Güvenlik güncellemesi:** telefonun yama tarihini okur ve eskiyse söyler; güncellemeyi kendisi kuramaz.
- **IDENTITY** varsayılan kapalı. Telefon kilidi seçeneği için telefonda ekran kilidi kurulu olmalı. PIN unutulursa: Güvenlik
  merkezinde PIN'i değiştirmek eski PIN'i ister; unuttuysan uygulama verilerini silmek gerekir (hafıza da silinir).
  Ses tanıma, kulaklık tanıma ve güvenilir cihaz listesi yok. WhatsApp gönderimi gibi her seferinde "evet" isteyen işler
  ayrıca kimlik sormaz; yalnızca kalıcı silme ve güvenlik işlemleri sorar.
- **OFFLINE CORE:** telefona gömülü dil modeli yok; internet yokken sohbet ve yapay zekâ cevabı yok. Hesap, not, hatırlatma,
  alarm, uygulama açma, hafıza ve telefondaki tanıma internetsiz çalışır.
- **Pil koruması** kontrolü 3 dakikada bir yapılır; uygulama kapalıyken etkisi yok.
- **İki APK:** sürümde biri tüm telefonlar için (büyük), biri yalnızca 64 bit ARM için (küçük). Eski 32 bit telefonda küçüğü kurulmaz.
