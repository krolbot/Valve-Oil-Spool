import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nfc_spool/data/qidi/qidi_bin_codec.dart';
import 'package:nfc_spool/data/qidi/qidi_data.dart';

void main() {
  test('Valve Oil codec carries ID, RGB and exact UTF-8 name', () {
    const name = 'QIDI PLA Basic';
    final data = QidiTagData.valveOil(
      filamentId: 'QFA00',
      filamentName: name,
      colors: const [0x112233, 0xAABBCC],
      uid: Uint8List.fromList([1, 2, 3, 4]),
    );

    final restored = QidiBinCodec.decode(QidiBinCodec.encode(data));

    expect(restored.isValveOil, isTrue);
    expect(restored.filamentId, 'QFA00');
    expect(restored.filamentName, name);
    expect(restored.colors, [0x112233, 0xAABBCC]);
    expect(restored.displayMaterial(), name);
  });

  test('Valve Oil name field rejects overflow instead of truncating', () {
    expect(
      () => qidiValveOilNameField(List.filled(29, 'x').join()),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('stored name overrides a conflicting catalog ID', () {
    final name = qidiValveOilNameField('Custom PLA');
    final data = QidiTagData.fromBlocks(
      qidiValveOilBlock('QFA00', const [0xFFFFFF]),
      nameField: name,
    );

    expect(data.displayMaterial(), 'Custom PLA');
    expect(qidiValveOilById('QFA00')!.name, 'QIDI PLA Basic');
  });

  test('catalog is complete, deduplicated, and limited to tag-safe names', () {
    expect(qidiValveOilCatalogCount, 202);
    expect(qidiValveOilCatalog.map((entry) => entry.id).toSet(),
        hasLength(qidiValveOilCatalogCount));
    expect(
      qidiValveOilCatalog.every(
        (entry) =>
            isQidiValveOilId(entry.id) && entry.name.isNotEmpty &&
            utf8.encode(entry.name).length <= qidiValveOilNameLength,
      ),
      isTrue,
    );
  });
}
