# Özellik Durumu (madde 1–112)

Güncelleme: 1.6.0. "Çalışıyor" = kodda var ve bulut testlerinden geçti. **Hiçbiri telefonda denenmedi**;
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
| Mobilyacı modu, ölçü tahmini | K, C | 1.6.0: "mobilyacı modu", referans ölçü ("bu kapak 60 cm"). Referans yoksa ölçü söylenmez; tahmin yaklaşık diye belirtilir. Gerçek ölçek AR/derinlik desteğine bağlı (Aşama 5) |
| Eşyanın yerini hatırlama | Ç | 1.6.0: "anahtarımı çekmeceye koydum", "anahtarım nerede"; kamerayla yer tarifi; görülemezse kaydetmez. Şifreli |

## 50–59 · Kamera merkezi, Global Vision
| Konu | Durum | Not |
|---|---|---|
| Telefon kamerası merkezi | K | 1.6.0: kullanıcının eklediği yetkili kameralardan anlık görüntü (HTTP/HTTPS JPEG/PNG), şifre telefonda şifreli, "canlı değil" ve saat etiketi, "dükkân kamerasına bak". Kişi tanıma yok |
| RTSP / ONVIF / WebRTC canlı akış | Y, S | Henüz yok; RTSP adresi eklenirse açıkça desteklenmiyor denir |
| Herkese açık canlı kameralar | Y, S | Aşama 6; arşiv görüntüsü canlı diye gösterilmez |

## 60–72 · ATLAS
| Konu | Durum | Not |
|---|---|---|
| Uçuş radarı | K, S | Gerçek OpenSky verisi; 1.4.0'da uydurma uçaklar kaldırıldı; veri yoksa söyler |
| ISS konumu | K, S | open-notify; ulaşılamazsa gösterilmez |
| Uydu, gemi, deprem, hava, haber, piyasa, 3B merkez, sesli brifing | Y, S | Aşama 6; gecikme ve doğrulanmamış bilgi işaretlenecek; deprem tahmini yapılmaz |

## 73–92
| # | Modül | Durum | Not |
|---|---|---|---|
| 73 | EVOLUTION | K | Hermes notları var. Uygulama kendi güvenlik sınırını ve iznini değiştiremez (1.4.0'da kodla zorunlu). Öneri motoru Aşama 4 |
| 74 | DEEP MEMORY | Ç | 1.4.0: 10 katman, kaynak/tarih/güven, çelişki, şifreli, Hafıza ekranı |
| 75 | PREDICTION | Y | Aşama 4 |
| 76 | HUMAN ANALYSIS | K | 1.6.0: "Elif ile sohbetimizi analiz et": yalnızca içe aktarılmış sohbetlerden sayılar (mesaj sayısı, ortanca cevap süresi, kim başlatıyor, en sık saat). Telefonda hesaplanır, buluta gitmez. Yalan ya da kişilik teşhisi yok. Nitel gözlem henüz yok |
| 77 | DIGITAL TWIN | Y | Aşama 4 |
| 78 | DREAM | Y | Aşama 4 |
| 79 | FORGE | Y | Aşama 5 |
| 80 | SENTINEL | K | Ağ denetimi var; dolandırıcılık bağlantı kontrolü Aşama 7 |
| 81 | BUSINESS | Y | Aşama 5 |
| 82 | NEGOTIATOR | K | 1.6.0: kullanıcının girdiği taban fiyat, indirim sınırı, taksit; gizli rakamlar kulaklık yoksa yalnızca ekranda. Fiyat taahhüdü yok |
| 83 | TRANSLATOR | K | 1.6.0: iki yönlü sesli tercüme, 15 dil, altyazı ekranı, sıra değiştirme. Yapay zekâ bağlantısı gerekir; çevrimdışı yok. Kulaklık/hoparlör ayrımı yok |
| 84 | SMART HOME | K, S | Home Assistant sunucusu gerekir |
| 85 | GHOST HUD | K | 1.6.0: tek dokunuş konuş, uzun bas/çift dokun panel, hızlı komutlar (göz, tercüman, görevler, her şeyi durdur), saydamlık. Taşınabilir, dinleme durumunu gösterir. Telefonda denenmedi |
| 86 | MULTI-AGENT | Y | Aşama 4 |
| 87 | OFFLINE CORE | Y, C | Telefonun yerel model kapasitesi ölçülmedi; Aşama 7 |
| 88 | EMOTION | K | Metinden üslup ipucu; 1.5.0: ses seviyesi ve hızından kaba ipucu (duygu tespiti değil, ses kaydı yok) |
| 89 | TIME MACHINE | Y | Aşama 4 |
| 90 | IDENTITY | Y, C | Biyometrik doğrulama Aşama 7 |
| 91 | REMOTE PC | Y, S | Bilgisayara yardımcı program gerekir; Aşama 6 |
| 92 | MISSION CONTROL | Ç | 1.4.0: görev kaydı, adım, süre, hata, duraklat/iptal, Görevler ekranı |

## 93 · JARVIS CORE
| Konu | Durum | Not |
|---|---|---|
| Tek JARVIS, modül haritası, çökme yalıtımı | Ç | |
| Merkezi hafıza | Ç | 1.4.0 |
| Görev yöneticisi | Ç | 1.4.0 |
| İzin yönetimi (3 seviye, her şeyi durdur) | Ç | 1.4.0 |
| Uyandırma kelimesi | K | Google tanıyıcıya bağlı; bazı telefonlarda Türkçe "hata 7" |

## 94–111
| # | Konu | Durum | Not |
|---|---|---|---|
| 94 | Göstererek öğretme | K | Makro kaydedici var; Aşama 4 |
| 95 | Görsel işaretleme | K | 1.6.0: "Gönder düğmesini daire içine al", "ayarları ekranda işaretle", "kaydet yazısına ok koy". Yer yalnızca erişilebilirlik ağacındaki gerçek öğeden; bulunamazsa işaretlemez. Erişilebilirlik izni gerekir; oyun/görsel içerikte çalışmaz |
| 96 | Gerçek zamanlı tercüme | K | 1.6.0: bkz. 83 |
| 97 | Fikir motoru | Y | Aşama 4 |
| 98 | Kişisel arama | K | 1.4.0 hafıza araması var; dosya/mesaj genelinde arama Aşama 4 |
| 99 | Canlı pazarlık | K | 1.6.0: bkz. 82 |
| 100 | Senaryo simülasyonu | Y | Aşama 4 |
| 101 | Mekânsal hafıza | Y, C | Aşama 5 |
| 102 | Mobilya ve mimari tasarım | Y | Aşama 5 |
| 103 | Cihazlar arası devamlılık | Y, S | Aşama 6 |
| 104 | Doğal konuşma kesintisi | Ç, A | 1.5.0: dur, sus, geç, kısalt, devam et, baştan anlat, orayı tekrar söyle, konuyu değiştir, bir dakika, beni dinle; kesilen ses yeniden başlamaz. Konuşurken sesle kesmek için önce ekrana dokunmak gerekiyor |
| 105 | Kişisel zaman çizelgesi | Y | Aşama 4 |
| 106 | Karar denetimi | Y | Kararlar 1.4.0'da hafızaya kaydediliyor; denetim Aşama 4 |
| 107 | Akıllı bildirim yönetimi | Ç | 1.5.0: kod/banka bildirimleri sesli okunmaz ve ekranda gizlenir, özel mesaj yalnızca kulaklıkla, sessiz saatler, "ne kaçırdım" özeti |
| 108 | Dinamik arayüz | Y | Aşama 5 |
| 109 | INITIATIVE | K | Kendiliğinden uyarılar var (toplantı, pil, yol); Aşama 4 |
| 110 | Merak | Y | Aşama 4 |
| 111 | JARVIS AR | Y, C | ARCore destekli telefon gerekir; Aşama 5 |

## 112 · JARVIS SOUL
| Konu | Durum | Not |
|---|---|---|
| Karakter, üslup, itirazda gerekçe arama, kısa cevap | Ç | 1.4.0; yapay zekâ cevabına bağlı, örnek diyaloglar sabit cevap olarak konmadı |
| Bilinç iddiası yok, "efendim" seyrek | Ç | |
| Doğal ses motoru | K | Sinirsel Türkçe ses; 1.5.0: uzun cevaplar parça parça, sonraki parça önceden hazırlanıyor. Gecikme telefonda ölçülmedi |
| Sohbet modu | Ç | 1.5.0: "sohbet modunu aç": uyandırma kelimesi olmadan 60 sn pencereler; dinleme süresi ayarı 8/15/30/60 sn |
