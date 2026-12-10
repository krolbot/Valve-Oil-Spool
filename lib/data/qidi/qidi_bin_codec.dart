import 'dart:typed_data';

import '../../core/utils/byte_utils.dart';
import 'qidi_data.dart';

class QidiBinException implements Exception {
  QidiBinException(this.message);

  final String message;

  @override
  String toString() => message;
}

class QidiBinCodec {
  static const int dumpSize = 1024;
  static const int blockSize = 16;

  static const List<int> _sectorTrailer = [
    0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x07,
    0x80, 0x69, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF,
  ];

  static Uint8List encode(QidiTagData data) {
    final dump = Uint8List(dumpSize);
    final uid = (data.uid?.length == 4) ? data.uid! : _uidFor(data);

    final block0 = Uint8List(blockSize);
    block0.setRange(0, 4, uid);
    block0[4] = calculateBcc(uid);
    block0[5] = 0x08;
    block0[6] = 0x00;
    block0[7] = 0x04;
    block0.setRange(8, 16, const [0x62, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69]);
    dump.setRange(0, blockSize, block0);

    final blocks = data.toBlocks();
    for (var index = 0; index < blocks.length; index++) {
      final offset = (qidiDataBlock + index) * blockSize;
      dump.setRange(offset, offset + blockSize, blocks[index]);
    }

    for (var sector = 0; sector < 16; sector++) {
      final offset = (sector * 4 + 3) * blockSize;
      dump.setRange(offset, offset + blockSize, _sectorTrailer);
    }
    return dump;
  }

  static QidiTagData decode(Uint8List dump) {
    if (dump.length != dumpSize) {
      throw QidiBinException(
        'Ожидался .bin на $dumpSize байт (MIFARE Classic 1K), получено ${dump.length}.',
      );
    }

    final uid = dump.sublist(0, 4);
    final block = dump.sublist(qidiDataBlock * blockSize, (qidiDataBlock + 1) * blockSize);
    final name = dump.sublist(
      qidiValveOilNameFirstBlock * blockSize,
      (qidiValveOilNameLastBlock + 1) * blockSize,
    );
    final data = QidiTagData.fromBlocks(block, nameField: name, uid: uid);

    if (!data.isValveOil && (data.materialId == 0 || data.colorId == 0)) {
      throw QidiBinException('В блоке 4 нет QIDI-данных: материал или цвет равен 0.');
    }
    if (!data.isValveOil && (data.colorId < 1 || data.colorId > 24)) {
      throw QidiBinException('Неизвестный ID цвета QIDI: ${data.colorId}.');
    }
    if (data.isValveOil && data.colors.isEmpty) {
      throw QidiBinException('В блоке Valve Oil нет цвета.');
    }
    return data;
  }

  static Uint8List _uidFor(QidiTagData data) {
    var hash = 0x811C9DC5;
    final identity = data.isValveOil
        ? data.toBlock()
        : [data.materialId, data.colorId, data.manufacturerId];
    for (final byte in identity) {
      hash = ((hash ^ byte) * 0x01000193) & 0xFFFFFFFF;
    }
    return Uint8List.fromList([
      (hash >> 24) & 0xFF,
      (hash >> 16) & 0xFF,
      (hash >> 8) & 0xFF,
      hash & 0xFF,
    ]);
  }
}
