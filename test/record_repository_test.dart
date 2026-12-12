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
