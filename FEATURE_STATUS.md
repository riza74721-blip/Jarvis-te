# Özellik Durumu (madde 1–112)

Güncelleme: 1.10.0. "Çalışıyor" = kodda var ve bulut testlerinden geçti. **Hiçbiri telefonda denenmedi**;
telefon sonuçları geldikçe bu tablo güncellenir.

Etiketler:
- **Ç** Mevcut ve çalışıyor
- **H** Mevcut fakat hatalı
- **K** Kısmen geliştirilmiş
- **Y** Henüz geliştirilmemiş
- **S** Harici servis gerekli
- **C** Cihaz desteği gerekli
- **A** Android tarafından kısıtlanmış

## 1–37 · İletişim, yazışma tarzı, profiller, LIVE (1.3.0)
| Konu | Durum | Not |
|---|---|---|
| WhatsApp'a onaylı mesaj gönderimi, kişi doğrulama, gönderim kontrolü | Ç | Erişilebilirlik ile; WhatsApp ekranı değişirse gönderilmez ve söylenir |
| Boş alıcı hatası | Ç | Düzeltildi: "Kime göndereyim?" |
| Sohbeti aç, son mesajı oku, özetle, devral, geri ver | Ç | |
| Yazışma tarzı motoru, içe aktarma, kişi başına profil, kaydırıcılar | Ç | Arşiv telefonda şifreli |
| Çıkartmalar, takma adlar, hitaplar, yasak kelimeler | Ç | |
| Taslak altı geri bildirim, düzeltmelerden öğrenme | Ç | Yalnızca izin verilen kişi |
| Otomatik cevap modları | Ç | Varsayılan kapalı, kişi bazında izin |
| CANLI İLETİŞİM ekranı | Ç | |
| Aynı anda konuşma / söz kesme | K, A | 1.5.0: dokunup kesme ve 10 kesinti komutu. JARVIS konuşurken mikrofon açılamıyor (ses tanıyıcı JARVIS'in sesini duraklatıyor) |
| Bildirimden hızlı cevap | K | Yalnızca bildirim duruyorsa |
| Telefon sekreteri | K, A | Duyurur, açar, reddeder; arama içinde konuşma Android'de yok |
| Kulaklığa özel ses kanalı | Ç | Özel bildirimler yalnızca kulaklık bağlıyken sesli |
| JARVIS LIVE ekran farkındalığı | Ç | Varsayılan kapalı; banka ve şifre ekranlarını okumaz |
| Kişilik ve üslup | Ç | 1.4.0'da JARVIS SOUL eklendi |

## 38–49 · JARVIS Vision, mobilyacı modu
| Konu | Durum | Not |
|---|---|---|
| Fotoğrafla görsel analiz | Ç | Mevcut "Jarvis Göz" |
| Canlı kamera oturumu | Ç | 1.6.0: "gözlerini aç"; ön/arka/geniş açı, yakınlaştırma, fener, dokunarak odak, telefonda nesne kutuları (ML Kit), barkod/QR, yazı okuma, hareket izleme, takip. Yapay zekâya kare yalnızca soruda ya da günlük sınır içinde hareket uyarısında gider; her kare gönderilmez. Kayıt yok |
| Kamera ile soru sorma, son görülenler hafızası | Ç | 1.6.0: kısa süreli hafıza; "son gördüğüm" ile "şu an" ayrı söylenir |
| Makro kamera | A | Telefonun makro lensi uygulamalara açık değilse kullanılamıyor; söylenir |
| Pil sıcaklığına göre kare hızı | Ç | 1.6.0: ısınınca analiz seyrekleşir |
| Mobilyacı modu, ölçü tahmini | K, C | 1.6.0: "mobilyacı modu", referans ölçü ("bu kapak 60 cm"). Referans yoksa ölçü söylenmez; tahmin yaklaşık diye belirtilir. Gerçek ölçek AR/derinlik desteğine bağlı; 1.8.0'da AR eklenmedi |
| Eşyanın yerini hatırlama | Ç | 1.6.0: "anahtarımı çekmeceye koydum", "anahtarım nerede"; kamerayla yer tarifi; görülemezse kaydetmez. Şifreli |

## 50–59 · Kamera merkezi, Global Vision
| Konu | Durum | Not |
|---|---|---|
| Telefon kamerası merkezi | K | 1.6.0: kullanıcının eklediği yetkili kameralardan anlık görüntü (HTTP/HTTPS JPEG/PNG), şifre telefonda şifreli, "canlı değil" ve saat etiketi, "dükkân kamerasına bak". Kişi tanıma yok |
| RTSP / ONVIF / WebRTC canlı akış | Y, S | Henüz yok; RTSP adresi eklenirse açıkça desteklenmiyor denir |
| Herkese açık canlı kameralar | K, S | 1.9.0: hazır liste yok; eklediğin kameranın görüntü yaşı söylenir, tarih yoksa canlı olduğu doğrulanamaz denir |

## 60–72 · ATLAS
| Konu | Durum | Not |
|---|---|---|
| Uçuş radarı | K, S | Gerçek OpenSky verisi; 1.4.0'da uydurma uçaklar kaldırıldı; veri yoksa söyler |
| ISS konumu | K, S | open-notify; ulaşılamazsa gösterilmez |
| Deprem | K, S | 1.9.0: AFAD (Türkiye), USGS (dünya); büyüklük, yer, saat, kaynak. Tahmin yapılmaz. Canlı adres burada denenemedi |
| Hava durumu | K, S | 1.9.0: Open-Meteo, şehir adıyla, bugün/yarın/öbür gün; şehir hatırlanır |
| Piyasa | K, S | 1.9.0: döviz TCMB, kripto CoinGecko, veri saatiyle. Altın ve BIST için ücretsiz resmi kaynak yok, uydurulmaz |
| Haber | K, S | 1.9.0: RSS başlıkları kaynak adıyla; kaynak listesi değiştirilebilir; doğrulanmamış diye işaretlenir |
| Gemi | K, S | 1.9.0: aisstream.io, kendi ücretsiz anahtarınla, tanımlı deniz bölgeleri |
| Uydu | Y, S | Yalnızca ISS; yörünge hesabı yok |
| 3B merkez, sesli brifing | Y | Sonraki sürümler |

## 73–92
| # | Modül | Durum | Not |
|---|---|---|---|
| 73 | EVOLUTION | K, A | 1.7.0: "kendini değerlendir": son 14 günün komutları, düzeltmelerin ("yanlış anladın"), tekrar eden hatalar ve başarısız görevlerden gözlem ve öneri; sürüm geçmişi tutulur. Kaynak kodunu okuyup düzeltme önerme, ayrı test ortamı ve kendini geri alma yok (Android uygulaması kendi kodunu değiştiremez). İzin ve güvenlik sınırına dokunmaz |
| 74 | DEEP MEMORY | Ç | 1.4.0: 10 katman, kaynak/tarih/güven, çelişki, şifreli, Hafıza ekranı |
| 75 | PREDICTION | K | 1.7.0: varsayılan kapalı; "alışkanlık tahminini aç" denirse cihazdaki komut ve uygulama açılış saatlerinden en az 3 farklı günde tekrar edeni bulur, "tahminim, kesin değil" diye söyler. Kapatınca uygulama kayıtları silinir. Kendiliğinden öneri henüz yok |
| 76 | HUMAN ANALYSIS | K | 1.6.0: "Elif ile sohbetimizi analiz et": yalnızca içe aktarılmış sohbetlerden sayılar (mesaj sayısı, ortanca cevap süresi, kim başlatıyor, en sık saat). Telefonda hesaplanır, buluta gitmez. Yalan ya da kişilik teşhisi yok. Nitel gözlem henüz yok |
| 77 | DIGITAL TWIN | K, S | 1.7.0: "ben olsam ne yapardım: …": muhtemel seçimin, önerim, en ekonomik, en düşük riskli, uzun vade; yalnızca hafızadaki kayıtlara dayanır, kayıt yoksa "verim yok" der. Yapay zekâ anahtarı gerekir |
| 78 | DREAM | K | 1.7.0: varsayılan kapalı; "gece bakımını aç" denirse 01–06 arası, şarjda, pil ≥ %50, sıcaklık ≤ 38 °C iken hafızayı toparlar, hataları ve bekleyen işleri gözden geçirir, sabah özeti hazırlar ("gece raporu"). Ücretli servis kullanmaz. Uygulama işlemi kapalıysa çalışmaz (WorkManager yok) |
| 79 | FORGE | K, S | 1.8.0: kod yazma, inceleme, hata ve derleme çıktısı analizi, test senaryosu, doküman, uygulama/oyun/site tasarımı (yapay zekâ anahtarı gerekir); herkese açık GitHub depo bilgisi ve özeti. Kodu derlemez, çalıştırmaz; erişimi olmayan sistemde işlem yaptığını söylemez |
| 80 | SENTINEL | K | 1.10.0: bağlantı kontrolü (sahte banka/kargo adı, kısaltılmış adres, IP, punycode, şifresiz http, riskli uzantı), mesajda dolandırıcılık işaretleri (kod/şifre isteme, IBAN değişti, "yanlışlıkla gönderdim", ödül, aciliyet, savcı/MASAK, kargo gümrük, uzaktan erişim uygulaması), cihaz riskleri (yama yaşı, ekran kilidi, USB hata ayıklama, eski Android), izin listesi, Güvenlik merkezi ekranı. Kurala dayalı tahmin, kesin hüküm değil; adresi internetten sorgulamaz. Güvenlik güncellemesini kendisi kurmaz, yaşını söyler |
| 81 | BUSINESS | K | 1.8.0: müşteri, durum, takip hatırlatması, satış fırsatı, stok, gelir-gider, kâr-zarar, tedarikçi fiyat karşılaştırması, alacak ve ödeme hatırlatması; mobilya, yapı market, yazılım, oyun ayrı. 1.9.0: rakip ve müşteri araştırması Brave Search ile (kendi anahtarınla), kaynak bağlantılarıyla |
| 82 | NEGOTIATOR | K | 1.8.0: mobilya maliyeti ve taslak teklif hazır, ama pazarlık bu maliyeti kendiliğinden almaz. 1.6.0: kullanıcının girdiği taban fiyat, indirim sınırı, taksit; gizli rakamlar kulaklık yoksa yalnızca ekranda. Fiyat taahhüdü yok |
| 83 | TRANSLATOR | K | 1.6.0: iki yönlü sesli tercüme, 15 dil, altyazı ekranı, sıra değiştirme. Yapay zekâ bağlantısı gerekir; çevrimdışı yok. Kulaklık/hoparlör ayrımı yok |
| 84 | SMART HOME | K, S | 1.9.0: Home Assistant üzerinden; adla eşleştirme, belirsizse sorar, sonuç doğrulanır, kilit/alarm/garaj her seferinde onay. MQTT/Matter doğrudan yok. Telefonda denenmedi |
| 85 | GHOST HUD | K | 1.6.0: tek dokunuş konuş, uzun bas/çift dokun panel, hızlı komutlar (göz, tercüman, görevler, her şeyi durdur), saydamlık. Taşınabilir, dinleme durumunu gösterir. Telefonda denenmedi |
| 86 | MULTI-AGENT | K, S | 1.7.0: ATLAS, MIDAS, FORGE, NOVA, SENTINEL, MIRA, PRIME, ORACLE. "uzmanlara sor: …" göreve göre 2–3 uzman seçer (PRIME her zaman), her biri ayrı yapay zekâ çağrısı, JARVIS birleştirir; Görevler ekranına adım adım yazılır, cevap vermeyen uzman söylenir. Ayrı programlar değil, aynı modelin ayrı görev tanımları. İnternet araştırması yok |
| 87 | OFFLINE CORE | K, C | 1.10.0: internetsiz Türkçe sesli hesap ("12 artı 5 çarpı 3", "200'ün yüzde 18'i", karekök, üs), not, hatırlatma, alarm, uygulama açma, hafıza, telefonda nesne/yazı tanıma; "internet yokken neler yapabilirsin". RAM ve çekirdek sayısına göre hangi boy yerel modelin uygun olduğunu söyler. Cihaza gömülü dil modeli yok (APK'ya yüzlerce MB ekler), bu yüzden internetsiz sohbet yok |
| 88 | EMOTION | K | Metinden üslup ipucu; 1.5.0: ses seviyesi ve hızından kaba ipucu (duygu tespiti değil, ses kaydı yok) |
| 89 | TIME MACHINE | K | 1.7.0: "geçen haftayla karşılaştır": komut, biten görev ve karar sayıları. 1.8.0: iş defterinin gelir-gider ve müşteri kayıtları zaman çizelgesinde. Hedef gerçekleşmesi yok |
| 90 | IDENTITY | K, C | 1.10.0: Güvenlik merkezinde seçilir (varsayılan kapalı): telefonun kendi kilidi (parmak izi, yüz, ekran kilidi) ya da JARVIS PIN'i (4–8 rakam, PBKDF2 ile özet olarak saklanır, 5 yanlışta 5 dk kilit). Kalıcı hafıza silme, kilit/alarm/garaj gibi güvenlik işlemleri ve gizlilik perdesini kaldırma bunu ister. PIN sesle söylenmez, koruma sesle kapatılmaz. Ses ve kulaklık tanıma, güvenilir cihaz listesi yok. Telefonda denenmedi |
| 91 | REMOTE PC | K, S | 1.9.0: Python yardımcısı, QR eşleştirme, AES-256-GCM, izinli komut/uygulama, iş bitince haber, dosya gönderme, iptal. Uzak masaüstü yok. Bu makinede gerçek yardımcıyla denendi; telefonda denenmedi |
| 92 | MISSION CONTROL | Ç | 1.4.0: görev kaydı, adım, süre, hata, duraklat/iptal, Görevler ekranı |

## 93 · JARVIS CORE
| Konu | Durum | Not |
|---|---|---|
| Tek JARVIS, modül haritası, çökme yalıtımı | Ç | |
| Merkezi hafıza | Ç | 1.4.0 |
| Görev yöneticisi | Ç | 1.4.0 |
| İzin yönetimi (3 seviye, her şeyi durdur) | Ç | 1.4.0 |
| Uyandırma kelimesi | K | Google tanıyıcıya bağlı; bazı telefonlarda Türkçe "hata 7" |
| Etkinlik günlüğü (Aşama 4 kaynağı) | Ç | 1.7.0: telefonda şifreli; mesaj içeriği yazılmaz |

## 94–111
| # | Konu | Durum | Not |
|---|---|---|---|
| 94 | Göstererek öğretme | K | 1.7.0: "Jarvis bunu öğren …" ve "öğrenmeyi bitir"; adımlar isimle kaydedilir, "… makrosunu çalıştır" ile tekrar edilir. Şifre alanı kaydedilmez. Erişilebilirlik kapalıysa kayıt başlamış gibi davranmaz, adım yakalanmazsa boş şablon kaydetmez (önceki sürümlerdeki sahte başarı düzeltildi). Telefonda denenmedi |
| 95 | Görsel işaretleme | K | 1.6.0: "Gönder düğmesini daire içine al", "ayarları ekranda işaretle", "kaydet yazısına ok koy". Yer yalnızca erişilebilirlik ağacındaki gerçek öğeden; bulunamazsa işaretlemez. Erişilebilirlik izni gerekir; oyun/görsel içerikte çalışmaz |
| 96 | Gerçek zamanlı tercüme | K | 1.6.0: bkz. 83 |
| 97 | Fikir motoru | Ç, S | 1.7.0: "fikir: …" kaydeder (şifreli), "fikirlerim", "… fikrini geliştir": pazar, benzer işler, maliyet kalemleri, gelir yolları, riskler, ilk adımlar. Geliştirme için yapay zekâ gerekir ve internet araştırması yapılmadığı söylenir |
| 98 | Kişisel arama | K | 1.7.0: "bul: …" hafıza, not, yapılacak, eşya yeri ve fikirlerde arar, kaynağı ve tarihi söyler. Fotoğraf, belge, e-posta, ekran görüntüsü ve sohbet arşivinde arama yok |
| 99 | Canlı pazarlık | K | 1.6.0: bkz. 82 |
| 100 | Senaryo simülasyonu | Ç | 1.7.0: "senaryo: yatırım 200 bin, aylık gelir 30 bin, aylık gider 12 bin, 2 yıl": iyimser, normal, kötümser; aylık net, geri dönüş süresi, dönem sonu. Senin sayıların ve benim varsayımlarım ayrı söylenir. Cihazda hesaplanır |
| 101 | Mekânsal hafıza | Ç | 1.6.0: bkz. "Eşyanın yerini hatırlama"; şifreli |
| 102 | Mobilya ve mimari tasarım | Ç | 1.8.0: 7 ürün tipi, mm parça ölçüsü, kalınlık, testere payı, damar yönü, bant, aksesuar, plaka optimizasyonu, ön/3B/patlatılmış görünüm, maliyet (senin fiyatlarınla), taslak teklif; PDF, CSV, DXF, OBJ. Mimari (oda planı) yok; çekmece kutusu ve köşe dolap yok |
| 103 | Cihazlar arası devamlılık | K, S | 1.9.0: son 20 konuşma bilgisayardaki sayfada, oradan yazılan JARVIS'e gelir. Yalnızca uygulama açıkken; seviye 3 telefonda onay ister |
| 104 | Doğal konuşma kesintisi | Ç, A | 1.5.0: dur, sus, geç, kısalt, devam et, baştan anlat, orayı tekrar söyle, konuyu değiştir, bir dakika, beni dinle; kesilen ses yeniden başlamaz. Konuşurken sesle kesmek için önce ekrana dokunmak gerekiyor |
| 105 | Kişisel zaman çizelgesi | K | 1.7.0: "bugün / bu hafta / bu ay / bu yıl ne yaptım": komut, biten görev, karar, proje, not, fikir. Gelir-gider ve hatırlatmalar henüz dahil değil |
| 106 | Karar denetimi | K, S | 1.7.0: "karar verdim: …" kararı hafızaya yazar, hafızadaki proje ve geçmiş kararlarla karşılaştırır, çelişkiyi gerekçesiyle söyler. Yapay zekâ gerekir |
| 107 | Akıllı bildirim yönetimi | Ç | 1.5.0: kod/banka bildirimleri sesli okunmaz ve ekranda gizlenir, özel mesaj yalnızca kulaklıkla, sessiz saatler, "ne kaçırdım" özeti |
| 108 | Dinamik arayüz | K | 1.8.0: komuta göre mobilya, iş defteri ya da sonuç ekranı açılır; her görev için yeni arayüz üretmez |
| 109 | INITIATIVE | K | 1.7.0: "gündemin ne": 3 günden eski bekleyen iş, geliştirilmemiş fikir, tekrar eden hata, yarım görev gibi gerçek kayıtlardan konu açar; aynı konu 24 saatte bir kez, "şimdi değil" denince 6 saat susar, sessiz saatte ve durdurulmuşken konuşmaz. Kendiliğinden araya girme henüz yok |
| 110 | Merak | K | 1.7.0: hafızada hedef yoksa günde en fazla bir kez hedefini sorar; "şimdi değil" denirse 3 gün sormaz |
| 111 | JARVIS AR | K, C | 1.10.0: ARCore (isteğe bağlı; desteklemeyen telefonda uygulama yine kurulur). Mobilya ekranında "Odada göster (AR)" ya da sesle "odama yerleştir": zemini bulur, dokununca son tasarlanan mobilyayı gerçek mm ölçüsüyle koyar; döndür, kapak rengi (5 renk), önce/sonra. Üst dolap varsayılan 1450 mm yükseğe konur. Ölçek değiştirme düğmesi bilerek yok. Duvar algılama, kapak modeli ve tezgâh değiştirme, ölçü etiketi ve malzeme maliyetinin AR içinde gösterimi yok. Bulutta derlendi; telefonda denenmedi, Samsung SM-A276B'nin ARCore desteği bilinmiyor |

## 112 · JARVIS SOUL
| Konu | Durum | Not |
|---|---|---|
| Karakter, üslup, itirazda gerekçe arama, kısa cevap | Ç | 1.4.0; yapay zekâ cevabına bağlı, örnek diyaloglar sabit cevap olarak konmadı |
| Bilinç iddiası yok, "efendim" seyrek | Ç | |
| Doğal ses motoru | K | Sinirsel Türkçe ses; 1.5.0: uzun cevaplar parça parça, sonraki parça önceden hazırlanıyor. Gecikme telefonda ölçülmedi |
| Sohbet modu | Ç | 1.5.0: "sohbet modunu aç": uyandırma kelimesi olmadan 60 sn pencereler; dinleme süresi ayarı 8/15/30/60 sn |

## Aşama 7 · Performans, pil, güvenlik (1.10.0)
| Konu | Durum | Not |
|---|---|---|
| Pil koruması | K | Pil eşiğin altına inince (varsayılan %20), sistem tasarrufu açıkken ya da pil 45 °C üstündeyken kendiliğinden uyarılar, gece bakımı ve devamlılık yoklaması yavaşlar; şarjda normal. "pil durumu", "pil korumasını yüzde 30 yap" |
| Küçük APK | Ç | Sürümde ek olarak yalnızca 64 bit ARM (arm64-v8a) APK'sı; çoğu güncel telefon için yeterli |
| "Her şeyi durdur" kalıcı | Ç | Uygulama yeniden açılınca da durdurulmuş kalır; "devam et" ile açılır |
| Gizlilik perdesi (eski Code Black) | Ç | Sahte "donanım arızası" ekranı kaldırıldı. Yerine ne olduğunu söyleyen siyah perde; telefonu kilitlemez |
| Eski akıllı ev cevaplayıcısı | Ç | Home Assistant bağlı değilse ya da komutu onaylamazsa "yapıldı" demez; demo cihaz eklemez |
| Hava hareketi | Ç | Yakınlık sensörü yoksa "yazılım modunda aktif" demez, çalışmadığını söyler |
| Yük testi | Ç | Bulutta, sahte servislerle 5.000 karışık komut ve 1.000 modül hatası. Telefon testi değildir |
| 24 saat kesintisiz çalışma | Y, C | Telefonda yapılmadı; JARVIS 24 saat çalıştığını iddia etmez |
