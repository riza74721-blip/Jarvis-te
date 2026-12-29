// Aşama 6 komutları JarvisService'te Aşama 3, 4 ve 5'ten SONRA denenir.
// Bu test, belgede yazan Aşama 6 cümlelerinin önceki aşamalara takılmadığını doğrular.
import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/core/core_commands.dart';
import 'package:private_agent/core/deep_memory.dart';
import 'package:private_agent/core/negotiation.dart';
import 'package:private_agent/core/spatial_memory.dart';
import 'package:private_agent/core/stage3_router.dart';
import 'package:private_agent/core/stage4_router.dart';
import 'package:private_agent/core/stage5_router.dart';

import 'stage3_router_test.dart' as s3;
import 'stage4_test.dart' as s4;
import 'stage5_test.dart' as s5;

const stage6Examples = [
  'son depremler', 'dünyada büyük deprem var mı', "İzmir'de hava nasıl", 'yarın yağmur yağacak mı', 'dolar kaç',
  'döviz kurları', 'bitcoin kaç', 'haberleri oku', 'uzay istasyonu nerede', 'İstanbul boğazında kaç gemi var',
  'rakiplerimi araştır: Kadıköy mutfak dolabı', 'potansiyel müşteri bul: Kadıköy kafe', 'internette ara: MDF fiyatları',
  'salon lambasını aç', 'klimayı kapat', 'ev cihazlarını listele', 'mutfak ışığı açık mı',
  'bilgisayar durumu', 'bilgisayarda neler çalıştırabilirsin', "bilgisayarda oyunu_derle'yi çalıştır",
  "bilgisayarda vscode'u aç", 'bilgisayara dosya gönder', 'devamlılığı aç', 'devamlılığı kapat',
  'bilgisayar bağlantısını kaldır', 'bilgisayarı eşleştir', 'cihazlar',
];

void main() {
  test('Aşama 6 cümleleri önceki aşamalara takılmaz', () async {
    final r3 = Stage3Router(
      vision: s3.FakeVision(),
      places: SpatialMemory(persistence: InMemoryPersistence()),
      negotiation: NegotiationState(),
      headset: () async => false,
      clock: () => DateTime(2026, 12, 29, 10),
    );
    final r4 = Stage4Router(s4.FakePort());
    final r5 = Stage5Router(s5.FakePort());
    final caught = <String>[];
    for (final e in stage6Examples) {
      if (parseCoreCommand(e) != null) caught.add('core: $e');
      if (await r3.handle(e) != null) caught.add('3: $e');
      if (await r4.handle(e) != null) caught.add('4: $e');
      if (await r5.handle(e) != null) caught.add('5: $e');
    }
    expect(caught, isEmpty);
  });
}
