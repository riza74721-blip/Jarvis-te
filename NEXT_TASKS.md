# Sonraki İşler

## Aşama 2 → 1.5.0 (bitti)
Kalan küçük işler: konuşurken sesle araya girme (cihaz kısıtı), telefonda gecikme ölçümü.

## Aşama 3 → 1.6.0 (bitti)
Kalan: RTSP/ONVIF canlı akış, çevrimdışı tercüme, kulaklık/hoparlör ayrımı, sohbetlerden nitel gözlem.

## Aşama 4 → 1.7.0 (bitti)
Kalan: WorkManager ile gece bakımı, kendiliğinden tahmin önerisi ve araya girme (uyandırınca komut gelmezse), fotoğraf/belge/e-posta
araması, zaman çizelgesinde gelir-gider, makro adımlarını düzenleme ekranında hassas adım uyarısı.

## Aşama 5 → 1.8.0 (bitti)
Kalan: AR (ARCore), internetten müşteri ve rakip araştırması (Aşama 6 ile), çekmece kutusu ve köşe dolap, pazarlığın proje
maliyetini kendiliğinden alması, gerçek .xlsx çıktısı.

## Aşama 6 → 1.9.0 (bitti)
Kalan: uydu yörüngeleri (yalnızca ISS var), altın ve BIST için ücretsiz resmi kaynak, uzak masaüstü, uygulama kapalıyken
devamlılık, MQTT/Matter'a doğrudan bağlanma (şimdilik Home Assistant üzerinden), herkese açık canlı kamera listesi.

## Aşama 7 → 1.10.0
Performans, pil, SENTINEL, IDENTITY (biyometrik), OFFLINE CORE, 24 saat çalışma testi, kapsamlı testler.
Önceki aşamalardan bu sürüme alınanlar (sığmazsa sonrakine kalır, nedeni KNOWN_ISSUES.md'ye yazılır):
- **AR (madde 111):** ARCore ile sanal mobilyayı odaya gerçek ölçekte koyma. Plan: yerel bir AR görünümü (SceneView/ARCore,
  Flutter içine gömülü Android görünümü) ve açılışta ArCoreApk ile "bu telefon ARCore destekliyor mu" kontrolü.
  ARCore yalnızca Google'ın onayladığı telefonlarda çalışır; destek yoksa uygulama bunu açıkça söyler, 3B görünümü açar.
  Model 1.8.0'daki OBJ çıktısından, ölçü mm cinsinden. Bulutta AR denenemez; telefonda denenmesi gerekir.
- **Ses motoru (madde 112):** konuşma tanıma ve sesin yeniden düzenlenmesi, konuşurken sesle araya girme.
- **Mobilya:** köşe dolap, çekmece kutusu parçaları, gerçek .xlsx çıktısı, pazarlığın mobilya maliyetini kendiliğinden alması.
- **Kamera:** RTSP/ONVIF canlı akış.
- **Arama ve uzmanlar:** kişisel aramada fotoğraf, belge, e-posta; uzmanların internet araştırması (1.9.0'daki Brave araştırmasıyla).
- **Gece bakımı** WorkManager ile (uygulama kapalıyken).

## Kullanıcıdan beklenen
- Kalıcı imza anahtarı kararı (her sürümün eskisinin üzerine kurulabilmesi için).
- Telefonda deneme sonuçları.
