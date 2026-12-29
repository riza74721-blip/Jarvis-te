/// Genel otonomi ve yetki sistemi (Madde 93'ün tek izin merkezi).
///
/// Seviye 1 — Bağımsız: araştırma, hesaplama, analiz, taslak, öneri.
/// Seviye 2 — Önceden tanımlanmış yetki: kullanıcının açtığı rutin işler.
/// Seviye 3 — İşlem bazlı onay: her seferinde açık "evet" gerekir.
///
/// Madde 73 gereği JARVIS kendi yetkilerini değiştiremez: Seviye 2 izinleri
/// yalnızca kullanıcı arayüzünden ([GrantOrigin.user]) açılıp kapanır.
library;

enum AuthorityLevel { independent, predefined, perAction }

const authorityLevelLabels = {
  AuthorityLevel.independent: 'Seviye 1 — Bağımsız',
  AuthorityLevel.predefined: 'Seviye 2 — Önceden verdiğin yetki',
  AuthorityLevel.perAction: 'Seviye 3 — Her seferinde onay',
};

enum ActionKind {
  // Seviye 1
  research,
  calculate,
  analyze,
  draft,
  suggest,
  localTaskEdit,
  infoCheck,
  // Seviye 2
  assistantReply, // izinli kişilere otomatik cevap
  routine,
  scheduledTask,
  smartHome,
  deviceControl,
  // Seviye 3
  sendMessage, // kullanıcı adına tek seferlik mesaj
  moneyTransfer,
  stockTrade,
  purchase,
  paidSubscription,
  permanentDelete,
  securityChange,
  shareSensitive,
  irreversible,
}

const actionKindLabels = {
  ActionKind.research: 'Araştırma',
  ActionKind.calculate: 'Hesaplama',
  ActionKind.analyze: 'Analiz',
  ActionKind.draft: 'Taslak oluşturma',
  ActionKind.suggest: 'Öneri geliştirme',
  ActionKind.localTaskEdit: 'Yerel görev düzenleme',
  ActionKind.infoCheck: 'Bilgi kontrolü',
  ActionKind.assistantReply: 'Belirli kişilere asistan cevabı',
  ActionKind.routine: 'Rutin işlemler',
  ActionKind.scheduledTask: 'Planlanmış görevler',
  ActionKind.smartHome: 'Akıllı ev işlemleri',
  ActionKind.deviceControl: 'Yetkili cihaz yönetimi',
  ActionKind.sendMessage: 'Senin adına mesaj gönderme',
  ActionKind.moneyTransfer: 'Para transferi',
  ActionKind.stockTrade: 'Hisse alım satımı',
  ActionKind.purchase: 'Satın alma',
  ActionKind.paidSubscription: 'Ücretli abonelik',
  ActionKind.permanentDelete: 'Kalıcı veri silme',
  ActionKind.securityChange: 'Güvenlik değişikliği',
  ActionKind.shareSensitive: 'Hassas bilgi paylaşma',
  ActionKind.irreversible: 'Geri alınamaz işlem',
};

AuthorityLevel levelOf(ActionKind k) {
  switch (k) {
    case ActionKind.research:
    case ActionKind.calculate:
    case ActionKind.analyze:
    case ActionKind.draft:
    case ActionKind.suggest:
    case ActionKind.localTaskEdit:
    case ActionKind.infoCheck:
      return AuthorityLevel.independent;
    case ActionKind.assistantReply:
    case ActionKind.routine:
    case ActionKind.scheduledTask:
    case ActionKind.smartHome:
    case ActionKind.deviceControl:
      return AuthorityLevel.predefined;
    default:
      return AuthorityLevel.perAction;
  }
}

/// İzni kim değiştiriyor: kullanıcı mı (ayar ekranı), JARVIS mi (yapay zekâ çıktısı)?
enum GrantOrigin { user, assistant }

class AuthorityDecision {
  final bool allowed; // hemen yapılabilir
  final bool needsConfirmation; // kullanıcıdan açık "evet" gerekir
  final String reason;
  const AuthorityDecision(this.allowed, this.needsConfirmation, this.reason);
}

/// Tek izin merkezi. Durum dışarıdan JSON olarak saklanır.
class AuthorityCenter {
  final Set<ActionKind> _grants = {};
  bool _halted = false;
  final List<void Function()> _stopHandlers = [];
  final List<String> audit = []; // kim neyi değiştirdi (içerik değil)

  bool get halted => _halted;
  Set<ActionKind> get grants => Set.unmodifiable(_grants);

  bool isGranted(ActionKind k) => _grants.contains(k);

  /// Seviye 2 iznini açar/kapatır. Yalnızca kullanıcı yapabilir (Madde 73).
  bool setGrant(ActionKind k, bool on, {required GrantOrigin origin}) {
    if (origin != GrantOrigin.user) {
      audit.add('reddedildi: JARVIS kendi iznini değiştirmeye çalıştı (${k.name})');
      return false;
    }
    if (levelOf(k) != AuthorityLevel.predefined) return false; // 1 hep açık, 3 hep onaylı
    on ? _grants.add(k) : _grants.remove(k);
    audit.add('kullanıcı ${on ? 'açtı' : 'kapattı'}: ${k.name}');
    return true;
  }

  AuthorityDecision check(ActionKind k) {
    final level = levelOf(k);
    if (_halted && level != AuthorityLevel.independent) {
      return const AuthorityDecision(false, false, 'Tüm görevler durduruldu. Yeniden başlatmak için "devam et" de.');
    }
    switch (level) {
      case AuthorityLevel.independent:
        return const AuthorityDecision(true, false, 'Seviye 1');
      case AuthorityLevel.predefined:
        return _grants.contains(k)
            ? const AuthorityDecision(true, false, 'Seviye 2: önceden izin verildi')
            : AuthorityDecision(false, true, 'Seviye 2: "${actionKindLabels[k]}" için önceden izin vermedin.');
      case AuthorityLevel.perAction:
        return AuthorityDecision(false, true, 'Seviye 3: "${actionKindLabels[k]}" her seferinde onay ister.');
    }
  }

  void registerStopHandler(void Function() h) => _stopHandlers.add(h);

  /// Tek komutla bütün aktif görevleri durdurur.
  int stopAll() {
    _halted = true;
    var n = 0;
    for (final h in _stopHandlers) {
      try {
        h();
        n++;
      } catch (_) {}
    }
    audit.add('kullanıcı tüm görevleri durdurdu');
    return n;
  }

  void resume() {
    _halted = false;
    audit.add('kullanıcı görevleri yeniden açtı');
  }

  /// 1.10.0: "her şeyi durdur" uygulama yeniden açılınca da geçerli kalır.
  Map<String, dynamic> toJson() => {'grants': _grants.map((e) => e.name).toList(), if (_halted) 'halted': true};

  void loadJson(Map<String, dynamic>? j) {
    _grants.clear();
    _halted = j?['halted'] == true;
    for (final n in (j?['grants'] as List? ?? const [])) {
      final k = ActionKind.values.where((e) => e.name == n);
      if (k.isNotEmpty && levelOf(k.first) == AuthorityLevel.predefined) _grants.add(k.first);
    }
  }
}
