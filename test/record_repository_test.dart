import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nfc_spool/data/qidi/qidi_data.dart';
import 'package:nfc_spool/data/records/record_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('nfc_spool_records_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getApplicationDocumentsDirectory') {
            return directory.path;
          }
          return null;
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await directory.delete(recursive: true);
  });

  test(
    'corrupt storage is not empty success and cannot be overwritten',
    () async {
      final file = File('${directory.path}/records.json');
      await file.writeAsString('{broken');
      final records = RecordRepository();
      await records.ensureLoaded();
      expect(records.isLoaded, isTrue);
      expect(records.loadFailed, isTrue);
      await expectLater(
        records.saveQidi(
          model: QidiPrinterModel.plus4,
          data: const QidiTagData(materialId: 1, colorId: 1, manufacturerId: 1),
        ),
        throwsA(isA<RecordStorageException>()),
      );
      expect(await file.readAsString(), '{broken');
      await file.writeAsString('[]');
      await records.retryLoad();
      expect(records.loadFailed, isFalse);
      expect(records.records, isEmpty);
    },
  );

  test(
    'concurrent saves and delete-rename serialize complete transactions',
    () async {
      final records = RecordRepository();
      const data = QidiTagData(materialId: 1, colorId: 1, manufacturerId: 1);
      final saved = await Future.wait(
        List.generate(
          8,
          (_) => records.saveQidi(model: QidiPrinterModel.plus4, data: data),
        ),
      );
      expect(records.records, hasLength(8));
      expect(saved.map((record) => record.id).toSet(), hasLength(8));
      expect(saved.map((record) => record.name).toSet(), hasLength(8));
      await Future.wait([
        records.delete(saved.first.id),
        records.rename(saved.first.id, 'renamed'),
      ]);
      final restored = RecordRepository();
      await restored.ensureLoaded();
      expect(restored.records, hasLength(7));
      expect(
        restored.records.any((record) => record.id == saved.first.id),
        isFalse,
      );
    },
  );

  test(
    'a failed write does not publish phantom records and queue recovers',
    () async {
      final records = RecordRepository();
      await records.ensureLoaded();
      // Force the atomic writer's temporary pathname to be a directory.
      final obstacle = await Directory('${directory.path}/records.json.tmp')
          .create();
      const data = QidiTagData(materialId: 1, colorId: 1, manufacturerId: 1);
      await expectLater(
        records.saveQidi(model: QidiPrinterModel.plus4, data: data),
        throwsA(isA<FileSystemException>()),
      );
      expect(records.records, isEmpty);
      await obstacle.delete();
      await records.saveQidi(model: QidiPrinterModel.plus4, data: data);
      expect(records.records, hasLength(1));
    },
  );

  test('Valve Oil defaults do not repeat the material brand', () async {
    final records = RecordRepository();
    final data = QidiTagData.valveOil(
      filamentId: 'QFA00',
      filamentName: 'QIDI PLA Basic',
      colors: const [0x112233],
    );

    final generated = await records.saveQidi(
      model: QidiPrinterModel.plus4,
      data: data,
    );
    final named = await records.saveQidi(
      model: QidiPrinterModel.plus4,
      data: data,
      name: 'QIDI QIDI PLA Basic',
    );

    final restored = RecordRepository();
    await restored.ensureLoaded();

    expect(generated.name, 'QIDI PLA Basic');
    expect(named.name, 'QIDI QIDI PLA Basic');
    expect(restored.records.map((record) => record.name), contains(named.name));
  });
}
