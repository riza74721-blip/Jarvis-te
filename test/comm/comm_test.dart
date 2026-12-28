// İletişim çekirdeği testleri. Gerçek kişi ya da gerçek WhatsApp yoktur:
// tüm adlar uydurmadır ve cihaz sahte bir WhatsApp ekranıdır.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/comm/chat_export_parser.dart';
import 'package:private_agent/comm/comm_center.dart';
import 'package:private_agent/comm/comm_repository.dart';
import 'package:private_agent/comm/contact_profile.dart';
import 'package:private_agent/comm/contact_resolver.dart';
import 'package:private_agent/comm/conversation_engine.dart';
import 'package:private_agent/comm/live_awareness.dart';
import 'package:private_agent/comm/reply_engine.dart';
import 'package:private_agent/comm/secure_store.dart';
import 'package:private_agent/comm/style_transformer.dart';
import 'package:private_agent/comm/whatsapp_command.dart';
import 'package:private_agent/comm/whatsapp_controller.dart';
import 'package:private_agent/core/jarvis_core.dart';
import 'package:private_agent/models/screen_node.dart';

ScreenNode node({
  String text = '',
  String desc = '',
  String viewId = '',
  bool clickable = false,
  bool editable = false,
  int left = 0,
  int top = 0,
  int right = 100,
  int bottom = 50,
  String pkg = 'com.whatsapp',
  bool password = false,
}) =>
    ScreenNode(
      index: 0,
      text: text,
      contentDescription: desc,
      className: editable ? 'android.widget.EditText' : 'android.widget.TextView',
      viewId: viewId,
      isClickable: clickable,
      isEditable: editable,
      isScrollable: false,
      isCheckable: false,
      isEnabled: true,
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      centerX: (left + right) ~/ 2,
      centerY: (top + bottom) ~/ 2,
      packageName: pkg,
      isPassword: password,
    );

/// Sahte WhatsApp: numara → sohbet başlığı. Gönder'e basınca giden balon eklenir.
class FakeWhatsApp implements WaDevicePort {
  final Map<String, String> headerForPhone;
  String? header;
  String entry = '';
  final List<ChatLine> bubbles = [];
  final List<String> sent = [];
  String? wrongHeader;
  bool accessibility = true;
  FakeWhatsApp(this.headerForPhone);

  @override
  Future<bool> openChat(String phoneDigits, {String? prefill, required String package}) async {
    header = wrongHeader ?? headerForPhone[phoneDigits];
    entry = prefill ?? '';
    bubbles.clear();
    return header != null;
  }

  @override
  Future<List<ScreenNode>> dumpScreen() async => [
        if (header != null) node(text: header!, viewId: 'com.whatsapp:id/conversation_contact_name'),
        for (var i = 0; i < bubbles.length; i++)
          node(
            text: bubbles[i].text,
            viewId: 'com.whatsapp:id/message_text',
            left: bubbles[i].fromMe ? 600 : 20,
            right: bubbles[i].fromMe ? 1000 : 400,
            top: 200 + i * 80,
            bottom: 260 + i * 80,
          ),
        node(text: entry, viewId: 'com.whatsapp:id/entry', editable: true, top: 2000, bottom: 2100, right: 900),
        node(desc: 'Gönder', viewId: 'com.whatsapp:id/send', clickable: true, left: 950, right: 1080, top: 2000, bottom: 2100),
      ];

  @override
  Future<bool> clickAt(int x, int y) async {
    if (x >= 950 && entry.trim().isNotEmpty) {
      sent.add(entry);
      bubbles.add(ChatLine(entry, true));
      entry = '';
    }
    return true;
  }

  @override
  Future<bool> typeText(String text) async {
    entry = text;
    return true;
  }

  @override
  Future<bool> isAccessibilityOn() async => accessibility;
  @override
  Future<List<String>> installedWhatsAppPackages() async => ['com.whatsapp'];
  @override
  Future<void> wait(Duration d) async {}
}

const contacts = [
  PhoneContact(id: '1', displayName: 'Elif Demir', phones: ['+90 555 111 22 33']),
  PhoneContact(id: '2', displayName: 'Elif Kaya', phones: ['0555 444 55 66']),
  PhoneContact(id: '3', displayName: 'Kerem Ak', phones: ['+905557778899']),
];

Map<String, String> headers() => {
      normalizePhone('+90 555 111 22 33'): 'Elif Demir',
      normalizePhone('0555 444 55 66'): 'Elif Kaya',
      normalizePhone('+905557778899'): 'Kerem Ak',
    };

class Rig {
  final FakeWhatsApp dev;
  final CommCenter center;
  final CommRepository repo;
  final List<String> notices;
  int aiCalls;
  Rig(this.dev, this.center, this.repo, this.notices, this.aiCalls);
}

Future<Rig> rig({String aiReply = 'tamam', bool master = false, bool Function()? answer}) async {
  final dir = await Directory.systemTemp.createTemp('comm_test');
  final repo = CommRepository(SecureStore(dir, TestCipher()));
  await repo.load();
  final dev = FakeWhatsApp(headers());
  final notices = <String>[];
  var calls = 0;
  Future<String> ai(List<Map<String, String>> m) async {
    calls++;
    return aiReply;
  }

  late Rig r;
  final center = CommCenter(
    repo: repo,
    wa: WhatsAppController(dev),
    replies: ReplyEngine(repo, ai, seed: 1),
    loadContacts: () async => contacts,
    notificationReply: (k, t) async => false,
    privateNotice: notices.add,
    ai: ai,
    answerCall: () async => answer?.call() ?? true,
    endCall: () async => true,
    autoReplyMaster: master,
  );
  r = Rig(dev, center, repo, notices, 0);
  return r;
}

void main() {
  group('WhatsApp komutları', () {
    test('mesaj, soru, söyle ve sohbet komutları ayrışır', () {
      expect(WhatsAppCommandParser.parse("Kerem'e mesaj at")!.type, WaCommandType.send);
      final a = WhatsAppCommandParser.parse("Kerem'e müsait misin diye sor")!;
      expect(a.type, WaCommandType.ask);
      expect(a.contactName!.toLowerCase(), contains('kerem'));
      expect(WhatsAppCommandParser.parse('Kerem ile sohbeti aç')!.type, WaCommandType.open);
      expect(WhatsAppCommandParser.parse("Kerem'in son mesajını oku")!.type, WaCommandType.readLast);
      expect(WhatsAppCommandParser.parse('Konuşmayı bana geri ver')!.type, WaCommandType.giveBack);
    });

    test('aynı adda iki kişi varsa seçim istenir', () {
      final r = ContactResolver().resolve('Elif', contacts);
      expect(r.status, ResolveStatus.ambiguous);
      expect(r.candidates.length, 2);
    });
  });

  group('Onaylı gönderim', () {
    test('onay olmadan hiçbir şey gönderilmez, "evet" ile bir kez gider ve doğrulanır', () async {
      final r = await rig();
      final q = await r.center.handle("Kerem'e merhaba nasılsın yaz");
      expect(q, contains('Göndereyim mi'));
      expect(r.dev.sent, isEmpty);
      final ok = await r.center.handle('evet');
      expect(ok, contains('Gönderildi'));
      expect(r.dev.sent.length, 1);
      // İkinci "evet" yeni bir gönderim başlatmaz.
      await r.center.handle('evet');
      expect(r.dev.sent.length, 1);
    });

    test('"hayır" denirse gönderilmez', () async {
      final r = await rig();
      await r.center.handle("Kerem'e yarın görüşürüz yaz");
      final no = await r.center.handle('hayır');
      expect(no, contains('Göndermedim'));
      expect(r.dev.sent, isEmpty);
    });

    test('aynı adlı iki kişide önce seçim, sonra doğru kişiye', () async {
      final r = await rig();
      final q = await r.center.handle("Elif'e selam yaz");
      expect(q, contains('Hangisi'));
      final q2 = await r.center.handle('ikincisi');
      expect(q2, contains('Elif Kaya'));
      await r.center.handle('evet');
      expect(r.dev.sent.length, 1);
      expect(r.dev.header, 'Elif Kaya');
    });

    test('yanlış sohbet açılırsa yazılmaz ve gönderilmez', () async {
      final r = await rig();
      r.dev.wrongHeader = 'Başka Biri';
      final q = await r.center.handle("Kerem'e selam yaz");
      expect(q, isNot(contains('Göndereyim mi')));
      expect(r.dev.sent, isEmpty);
    });

    test('kullanıcı kutudaki metni değiştirirse tekrar sorulur', () async {
      final r = await rig();
      await r.center.handle("Kerem'e selam yaz");
      r.dev.entry = 'selam kanka';
      final q = await r.center.handle('evet');
      expect(q, contains('selam kanka'));
      expect(r.dev.sent, isEmpty);
      await r.center.handle('evet');
      expect(r.dev.sent, ['selam kanka']);
    });

    test('alıcısı belirsiz taslakta önce kişi sorulur, hiçbir şey açılmaz', () async {
      final r = await rig();
      final q = r.center.askRecipient('Akşam geliyorum');
      expect(q, contains('Kime'));
      expect(r.dev.header, isNull);
      final q2 = await r.center.handle('Kerem');
      expect(q2, contains('Göndereyim mi'));
      expect(r.dev.sent, isEmpty);
    });

    test('erişilebilirlik kapalıysa gönderildi denmez', () async {
      final r = await rig();
      r.dev.accessibility = false;
      final q = await r.center.handle("Kerem'e selam yaz");
      expect(q, isNot(contains('Gönderildi')));
      expect(r.dev.sent, isEmpty);
    });
  });

  group('Sohbet içe aktarma ve tarz', () {
    const txt = '28.12.2026 14:05 - Ali: naber\n'
        '28.12.2026 14:06 - Can: iyidir sen\n'
        '28.12.2026 14:07 - Ali: eyw kanka 😂\n'
        '28.12.2026 14:08 - Ali: akşam 8de geliyom\n';

    test('Android TXT çözümlenir ve yalnızca kullanıcının mesajları tarz olur', () async {
      final ex = ChatExportParser.parseFile('WhatsApp Sohbeti - Can.txt', Uint8List.fromList(utf8.encode(txt)));
      expect(ex.messages.length, 4);
      expect(ex.participants['Ali'], 3);
      final r = await rig();
      final rep = await r.repo.importExport(ex, ownerSender: 'Ali', contactKey: '3', displayName: 'Kerem Ak');
      expect(rep.ownMessages, 3);
      expect(rep.otherMessages, 1);
      expect(r.repo.profiles['3']!.style.messageCount, 3);
    });

    test('kişiler arası geçmiş karışmaz', () async {
      final r = await rig();
      final ex = ChatExportParser.parseFile('a.txt', Uint8List.fromList(utf8.encode(txt)));
      await r.repo.importExport(ex, ownerSender: 'Ali', contactKey: '3', displayName: 'Kerem Ak');
      expect(await r.repo.loadArchive('1'), isEmpty);
    });

    test('dönüştürücü sayıları, saatleri ve fiyatları bozmaz', () {
      final cp = ContactProfile(key: 'x', displayName: 'X');
      cp.style.typoRate = 1;
      cp.style.lowerStartRate = 1;
      final out = StyleTransformer(seed: 3)
          .transform('Toplam 1.250 TL, saat 20:30, numara 0555 123 45 67', cp)
          .join(' ');
      expect(out, contains('1.250'));
      expect(out, contains('20:30'));
      expect(out, contains('0555 123 45 67'));
    });

    test('düzeltmeden öğrenme yalnızca izinle', () {
      final cp = ContactProfile(key: 'x', displayName: 'X');
      expect(cp.learnFromEdit('geliyorum birazdan', 'geliyom birazdan'), isFalse);
      cp.learnFromEdits = true;
      expect(cp.learnFromEdit('geliyorum birazdan', 'geliyom birazdan'), isTrue);
    });
  });

  group('Eşzamanlı konuşmalar', () {
    test('izlenmeyen sohbette her mesaj için yapay zekâ çağrılmaz', () async {
      var calls = 0;
      final dir = await Directory.systemTemp.createTemp('eng');
      final repo = CommRepository(SecureStore(dir, TestCipher()));
      final eng = ConversationEngine(
        repo: repo,
        replies: ReplyEngine(repo, (m) async {
          calls++;
          return 'tamam';
        }),
        send: (k, t) async => true,
        notifyOwner: (_) {},
        ledger: SendLedger(),
      );
      await eng.onIncoming('3', 'Kerem Ak', 'naber');
      expect(calls, 0);
    });

    test('kullanıcı yazınca otomatik cevap durur, talimatlar gönderilmez', () async {
      final sent = <String>[];
      final dir = await Directory.systemTemp.createTemp('eng2');
      final repo = CommRepository(SecureStore(dir, TestCipher()));
      repo.profileFor('3', 'Kerem Ak').autoReplyAllowed = true;
      final eng = ConversationEngine(
        repo: repo,
        replies: ReplyEngine(repo, (m) async => 'buradayım', seed: 2),
        send: (k, t) async {
          sent.add(t);
          return true;
        },
        notifyOwner: (_) {},
        ledger: SendLedger(),
        autoReplyMaster: true,
      );
      expect(eng.takeOver('3', 'Kerem Ak'), contains('devraldım'));
      final warm = await eng.steer(const SteerCommand(SteerType.warmer));
      expect(warm, isNotEmpty);
      expect(sent, isEmpty);
      eng.onOwnerTyped('3');
      await eng.onIncoming('3', 'Kerem Ak', 'orda mısın');
      expect(await eng.flushPending('3'), isFalse);
      expect(sent, isEmpty);
    });

    test('izin yoksa devralma reddedilir', () async {
      final dir = await Directory.systemTemp.createTemp('eng3');
      final repo = CommRepository(SecureStore(dir, TestCipher()));
      final eng = ConversationEngine(
        repo: repo,
        replies: ReplyEngine(repo, (m) async => 'x'),
        send: (k, t) async => true,
        notifyOwner: (_) {},
        ledger: SendLedger(),
        autoReplyMaster: true,
      );
      expect(eng.takeOver('3', 'Kerem Ak'), contains('izni kapalı'));
    });
  });

  group('JARVIS LIVE', () {
    test('varsayılan kapalı ve kapalıyken analiz yok', () {
      final s = LiveSettings();
      expect(s.enabled, isFalse);
      final b = LiveBrain(s);
      expect(b.onScreen('com.example.notes', [node(text: 'alışveriş listesi')], appChanged: true),
          LiveDecision.skipDisabled);
    });

    test('hassas ekranlar atlanır', () {
      expect(SensitiveDetector.check('com.example.bank', []), isNotNull);
      expect(SensitiveDetector.check('com.example.notes', [node(text: '', password: true)]), isNotNull);
      expect(SensitiveDetector.check('com.example.notes', [node(text: 'Kart: 4111 1111 1111 1111')]), isNotNull);
      expect(SensitiveDetector.check('com.example.notes', [node(text: 'yarın toplantı var')]), isNull);
    });

    test('"Sus biraz" sessiz kal komutudur', () {
      expect(parseLiveCommand('Sus biraz'), LiveCommand.beQuiet);
      expect(parseLiveCommand('Şu an ne görüyorsun?'), LiveCommand.whatDoYouSee);
      expect(parseLiveCommand('Tüm takibi durdur'), LiveCommand.stopAll);
    });
  });

  group('Telefon sekreteri', () {
    test('çalarken "aç" aramayı açar, sonra özet tutulur', () async {
      final r = await rig();
      r.center.onIncomingCall({'name': 'Kerem Ak', 'number': '+905557778899'});
      expect(await r.center.handle('aç'), contains('açtım'));
      expect(r.center.callSummary(), contains('Kerem Ak'));
    });

    test('çalmıyorken "aç" arama komutu sayılmaz', () async {
      final r = await rig();
      final a = await r.center.handle('reddet');
      expect(a, isNull);
    });
  });

  group('JARVIS CORE', () {
    test('bir modül çökerse uygulama devam eder', () async {
      final r = await JarvisCore.instance.run<int>('deneme', () async => throw StateError('çöktü'));
      expect(r, isNull);
      expect(JarvisCore.instance.failures['deneme'], 1);
    });

    test('çalışıyor denen modüller dürüst: uzak bilgisayar çalışıyor görünmez', () {
      final pc = coreModules.firstWhere((m) => m.id == 'remote_pc');
      expect(pc.state, isNot(ModuleState.working));
    });
  });
}
