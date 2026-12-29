# Bilinen Sorunlar

- **Telefonda test yok.** Bütün sonuçlar bulut derlemesindeki otomatik testlerden.
- **İmza:** Her GitHub derlemesi farklı bir geçici anahtarla imzalanıyor. Yeni sürüm eskisinin üzerine kurulamıyor;
  eskisini kaldırmak gerekiyor. Çözüm: kalıcı imza anahtarı (anahtar herkese açık depoya konmaz, GitHub gizli ayarlarına eklenir).
- **Code Black ekranı:** orijinal koddan gelen sahte "sistem çöktü" görüntüsü ve sahte günlükler gösteriyor. Gerçek bir güvenlik
  işlevi yok; yanıltıcı. Aşama 7'de kaldırılacak ya da gerçek bir kilitle değiştirilecek.
- **Hava hareketi (air gesture):** yazılım düğmeleriyle benzetim; gerçek yakınlık sensörü kontrolü değil. Aşama 7'de gözden geçirilecek.
- **Konuşma tanıma:** Google tanıyıcıya bağlı; bazı telefonlarda Türkçe "hata 7".
- **"Her şeyi durdur"** uygulama yeniden açılınca sıfırlanır (kendiliğinden uyarılar yeniden başlar).
- **Kullanım sayacı** yalnızca bu telefondan yapılan istekleri sayar; token sayısını sağlayıcı bildirmezse yalnızca istek sayılır; ücret hesaplamaz.
- **Anlamsal hafıza araması** yalnızca Gemini sağlayıcısıyla ve açıkça açılınca çalışır; her kayıt ve arama bir istek harcar.
- **Telefon sekreteri** arama içinde konuşamaz (Android kısıtı).
- **Tarih biçimi** bazı listelerde İngilizce ay adıyla görünebilir.
- **İki JARVIS aynı telefonda** (com.riza.jarvis da kuruluysa) ikisinin otomatik cevabı açıksa aynı mesaja iki cevap gidebilir.
- 24 saat kesintisiz çalışma testi yapılmadı.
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
- **AR yok:** ARCore eklentisi bu sürümde eklenmedi; sanal mobilyayı odaya ölçekli yerleştirme yok.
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
  eski akıllı ev cevaplayıcısı denetlemeden "tamam" diyordu ve demo cihaz ekliyordu; 1.9.0'da sesli komutlar artık önce
  yeni denetimli yoldan geçiyor, eski ekran ise hâlâ duruyor (Aşama 7'de gözden geçirilecek). MQTT ve Matter'a doğrudan bağlantı yok.
- **Bilgisayar (REMOTE PC):** bilgisayarda pc-yardimci/jarvis_pc.py çalışmalı, telefonla aynı ağda olmalı. Yalnızca
  config.json'a senin yazdığın komutlar ve uygulamalar çalışır. Uzak masaüstü (ekranı görme, fare) yok. Bağlantı yerel ağda
  HTTP üzerinden ama her istek AES-256-GCM ile şifreli; eski ya da tekrar eden istek reddedilir. İptal: telefonda
  "bilgisayar bağlantısını kaldır" ya da bilgisayarda `--eslesmeyi-kaldir`.
- **Devamlılık:** yalnızca JARVIS uygulaması açıkken çalışır; bilgisayardan yazılan mesajlar 10 saniyede bir alınır.
  Seviye 3 işler bilgisayardan istense de telefonda onay ister.
- **Herkese açık kameralar:** liste yok. Eklediğin kameranın görüntüsünde tarih yoksa canlı olup olmadığı doğrulanamaz denir.
