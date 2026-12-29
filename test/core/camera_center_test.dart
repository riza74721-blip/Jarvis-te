import 'package:flutter_test/flutter_test.dart';
import 'package:private_agent/core/camera_center.dart';
import 'package:private_agent/core/deep_memory.dart';
import 'package:private_agent/core/negotiation.dart';
import 'package:private_agent/core/spatial_memory.dart';
import 'package:private_agent/core/stage3_router.dart';

import 'stage3_router_test.dart' show FakeVision;

void main() {
  test('komutlar', () {
    expect(parseCameraCommand('Jarvis dükkâna bir bak')?.name, 'dukkana');
    expect(parseCameraCommand('atölye kamerasına bak')?.name, 'atolye');
    expect(parseCameraCommand('kameraları göster')?.kind, CameraCmdKind.list);
    expect(parseCameraCommand('şuna bak'), isNull);
    expect(parseCameraCommand('bugün hava nasıl'), isNull);
  });

  test('ad eşleşmesi ekleri yok sayar; kayıtsız ad eşleşmez', () async {
    final c = CameraCenter(persistence: InMemoryPersistence());
    await c.add(name: 'Dükkân', url: 'http://10.0.0.5/snap.jpg', username: 'admin', password: 'gizli');
    expect(c.find('dukkana')?.name, 'Dükkân');
    expect(c.find('dükkândaki'), isNotNull);
    expect(c.find('ev'), isNull);
  });

  test('şifre ekranda gösterilen adreste yok; yeniden yüklenir', () async {
    final p = InMemoryPersistence();
    final c = CameraCenter(persistence: p);
    final cam = await c.add(name: 'Atölye', url: 'http://user:pw@10.0.0.6/snap.jpg', username: 'u', password: 'p');
    expect(cam.safeUrl.contains('pw'), isFalse);
    expect(cam.authHeaders['Authorization'], startsWith('Basic '));
    final c2 = CameraCenter(persistence: p);
    await c2.load();
    expect(c2.items.single.password, 'p');
  });

  test('RTSP adresi anlık görüntü sayılmaz', () {
    const c = CameraSource(id: '1', name: 'x', url: 'rtsp://10.0.0.1/stream');
    expect(c.isRtsp, isTrue);
    expect(c.isSnapshot, isFalse);
  });

  test('anlık görüntü istemi canlı olmadığını ve saati söyler, kimlik belirlemez', () {
    final p = buildSnapshotPrompt('Dükkân', DateTime(2026, 12, 29, 9, 5));
    expect(p, contains('09:05'));
    expect(p, contains('canlı video değil'));
    expect(p, contains('kim olduğunu söyleme'));
  });

  test('yönlendirici: kayıtlı kameraya bakar, kayıtsız ad komut sayılmaz', () async {
    final cams = CameraCenter(persistence: InMemoryPersistence());
    await cams.add(name: 'Dükkân', url: 'http://10.0.0.5/snap.jpg');
    final looked = <String>[];
    final r = Stage3Router(
      vision: FakeVision(),
      places: SpatialMemory(persistence: InMemoryPersistence()),
      negotiation: NegotiationState(),
      headset: () async => false,
      cameras: cams,
      lookAtCamera: (c) async {
        looked.add(c.name);
        return '${c.name}: kimse yok';
      },
    );
    expect((await r.handle('dükkâna bir bak'))!.speak, 'Dükkân: kimse yok');
    expect(looked, ['Dükkân']);
    expect(await r.handle('eve bir bak'), isNull);
    expect((await r.handle('kameraları göster'))!.openCameras, isTrue);
  });
}
