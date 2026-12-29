# JARVIS — Ana Plan (AZRION Studios)

Proje sahibi: Rıza. Bu dosya geliştirme sırasını ve kuralları özetler. Ayrıntılı durum: FEATURE_STATUS.md.

## Yapı
Tek bir JARVIS vardır (madde 93, JARVIS CORE). Ses, sohbet, karar, hafıza, profil, görev yöneticisi ve izin
yönetimi çekirdektedir. WhatsApp, LIVE, ATLAS, MIDAS, FORGE, VISION gibi yetenekler arka planda modüldür;
kullanıcı mod seçmez. Bir modül çökerse uygulama kapanmaz.

## Yetki seviyeleri (tek izin sistemi)
1. **Bağımsız:** araştırma, hesaplama, analiz, taslak, öneri, yerel görev düzenleme, bilgi kontrolü.
2. **Önceden belirlenmiş:** asistan cevapları, rutinler, zamanlanmış görevler, akıllı ev, cihaz kontrolü.
   Yalnızca kullanıcı açar. JARVIS kendi iznini açamaz ya da genişletemez (madde 73).
3. **Her seferinde onay:** mesaj gönderme, para transferi, hisse işlemi, satın alma, ücretli abonelik,
   kalıcı silme, güvenlik ayarı, hassas paylaşım, geri alınamaz işlemler.
Kullanıcı tek komutla bütün aktif görevleri durdurabilir; 1.10.0'dan beri bu durum uygulama yeniden açılınca da geçerli kalır.
Kimlik koruması açıksa kalıcı silme ve güvenlik işlemleri ayrıca telefon kilidi ya da JARVIS PIN'i ister; ses tek başına yetki sayılmaz (madde 90).

## Aşamalar ve sürümler
| Aşama | Kapsam | Sürüm |
|---|---|---|
| — | WhatsApp, yazışma tarzı, profiller, sekreter, CANLI İLETİŞİM, LIVE, CORE iskeleti (madde 1–37, 93) | 1.3.0 (teslim edildi) |
| 1 | Merkezi beyin, hafıza, kişilik, kararlılık | 1.4.0 (teslim edildi) |
| 2 | Doğal ses, kesintisiz konuşma, WhatsApp geliştirmeleri | 1.5.0 (teslim edildi) |
| 3 | Ekran farkındalığı, kamera, canlı iletişim | 1.6.0 (teslim edildi) |
| 4 | Otonom görevler, uzman ajanlar, evrim | 1.7.0 (teslim edildi) |
| 5 | İş, yazılım, mobilya, AR | 1.8.0 (teslim edildi; AR yok) |
| 6 | ATLAS, küresel gözlem, harici cihazlar | 1.9.0 (teslim edildi; uzak masaüstü yok) |
| 7 | Performans, pil, güvenlik, kapsamlı testler | 1.10.0 (teslim edildi; 24 saat telefon testi yok) |

Her aşama: geliştir → derle → testleri çalıştır → önceki özelliklerin bozulmadığını doğrula → GitHub sürümü →
çalışan APK → gerçek sonuçlarla rapor. Teknik engel yoksa bir sonraki aşamaya geçilir.

## Kurallar
- Önceki 1–72 maddeleri korunur, çalışan özellik kaldırılmaz, proje sıfırdan yazılmaz.
- Tamamlanmayan iş tamamlandı, test edilmeyen iş çalışıyor diye yazılmaz. Sahte yüzde yok.
- Ücretli servis kendiliğinden açılmaz. API anahtarı kaynak koda konmaz.
- Konuşma arşivleri telefonda şifreli durur; ham konuşma GitHub'a ya da izinsiz buluta gitmez; özel mesaj hata kaydına yazılmaz.
- Gerçek kişilere test mesajı gönderilmez; testler sahte mesaj servisiyle yapılır.
- Android güvenlik sınırları ve kilit ekranı aşılmaz. Hesap, başka cihaz ya da donanım gerektiren işler
  "Harici servis gerekli / Cihaz desteği gerekli / Android tarafından kısıtlanmış" olarak işaretlenir, yerine göstermelik ekran konmaz.
- Bulut derlemesindeki testler telefonda denemenin yerini tutmaz; rapor bunu ayrıca belirtir.
