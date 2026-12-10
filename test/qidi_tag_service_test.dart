import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:nfc_spool/core/nfc/nfc_tag_transport.dart';
import 'package:nfc_spool/data/qidi/qidi_data.dart';
import 'package:nfc_spool/services/qidi_tag_service.dart';

class _FakeQidiTransport implements NfcTagTransport {
  _FakeQidiTransport({Map<int, Uint8List>? blocks})
      : blocks = {
          for (var block = qidiDataBlock;
              block <= qidiValveOilNameLastBlock;
              block++)
            block: Uint8List(qidiBlockSize),
          ...?blocks,
        };

  final Map<int, Uint8List> blocks;
  bool writeResult = true;
  int? corruptWriteBlock;
  int closeCount = 0;

  @override
  Future<NfcTagInfo> open({
    Duration timeout = const Duration(seconds: 20),
  }) async => NfcTagInfo(
    kind: NfcTagKind.mifareClassic,
    uid: Uint8List.fromList([0x12, 0x34, 0x56, 0x78]),
    rawType: 'mifare_classic',
  );

  @override
  Future<void> close() async {
    closeCount++;
  }

  @override
  Future<Uint8List> readMifareBlock(int block, Uint8List keyA) async =>
      Uint8List.fromList(blocks[block]!);

  @override
  Future<void> writeMifareBlock(
    int block,
    Uint8List data,
    Uint8List keyA,
  ) async {
    if (!writeResult) throw NfcTagException('write rejected');
    blocks[block] = Uint8List.fromList(data);
    if (block == corruptWriteBlock) blocks[block]![0] ^= 0x01;
  }

  @override
  Future<Uint8List> transceive(Uint8List command) async => Uint8List(0);
}

void main() {
  for (final block in [4, 5, 6]) {
    test('QidiTagService detects read-back mismatch in block $block', () async {
      final transport = _FakeQidiTransport()..corruptWriteBlock = block;
      await expectLater(
        QidiTagService(transport).write(QidiTagData.valveOil(
          filamentId: 'QFA00',
          filamentName: 'QIDI PLA Basic',
          colors: const [0x112233],
        )),
        throwsA(isA<QidiTagException>()),
      );
      expect(transport.closeCount, 1);
    });
  }

  test('legacy CFG material outside built-in list can be rewritten', () async {
    final transport = _FakeQidiTransport(blocks: {
      qidiDataBlock: const QidiTagData(materialId: 99, colorId: 1, manufacturerId: 0).toBlock(),
    });
    await QidiTagService(transport).write(
      const QidiTagData(materialId: 99, colorId: 2, manufacturerId: 0),
    );
    expect(transport.blocks[qidiDataBlock]![1], 2);
  });
  test('QidiTagService reads legacy block 4', () async {
    final transport = _FakeQidiTransport(
      blocks: {
        qidiDataBlock: Uint8List.fromList([41, 1, 1, ...List<int>.filled(13, 0)]),
      },
    );

    final data = await QidiTagService(transport).read();

    expect(data.isValveOil, isFalse);
    expect(data.materialId, 41);
    expect(data.colorId, 1);
    expect(data.manufacturerId, 1);
    expect(transport.closeCount, 1);
  });

  test('QidiTagService writes and verifies all Valve Oil blocks', () async {
    final transport = _FakeQidiTransport();
    final payload = QidiTagData.valveOil(
      filamentId: 'QFA00',
      filamentName: 'QIDI PLA Basic',
      colors: const [0x112233],
    );

    await QidiTagService(transport).write(payload);

    expect(transport.blocks[qidiDataBlock]!.sublist(0, 6), [0x41, 0, 0x11, 0x11, 0x22, 0x33]);
    expect(transport.blocks[qidiValveOilNameFirstBlock]!.sublist(0, 4), [0x56, 0x4F, 1, 14]);
    expect(transport.closeCount, 1);
  });

  test('QidiTagService clears stale Valve Oil names for legacy writes', () async {
    final name = qidiValveOilNameField('QIDI PLA Basic');
    final transport = _FakeQidiTransport(
      blocks: {
        qidiDataBlock: qidiValveOilBlock('QFA00', const [0xFFFFFF]),
        qidiValveOilNameFirstBlock: Uint8List.sublistView(name, 0, 16),
        qidiValveOilNameLastBlock: Uint8List.sublistView(name, 16, 32),
      },
    );

    await QidiTagService(transport).write(
      const QidiTagData(materialId: 1, colorId: 2, manufacturerId: 0),
    );

    expect(transport.blocks[qidiDataBlock]!.sublist(0, 3), [1, 2, 0]);
    expect(transport.blocks[qidiValveOilNameFirstBlock], Uint8List(16));
    expect(transport.blocks[qidiValveOilNameLastBlock], Uint8List(16));
  });

  test('QidiTagService refuses unrelated data in the writable area', () async {
    final transport = _FakeQidiTransport(
      blocks: {
        qidiValveOilNameFirstBlock: Uint8List.fromList(List.filled(16, 0xA5)),
      },
    );

    expect(
      () => QidiTagService(transport).write(
        const QidiTagData(materialId: 1, colorId: 1, manufacturerId: 1),
      ),
      throwsA(isA<QidiTagException>()),
    );
    expect(transport.blocks[qidiDataBlock], Uint8List(qidiBlockSize));
  });
}
