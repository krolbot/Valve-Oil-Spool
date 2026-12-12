import 'dart:typed_data';

import '../core/nfc/nfc_service.dart';
import '../core/nfc/nfc_tag_transport.dart';
import '../data/qidi/qidi_data.dart';

class QidiTagException implements Exception {
  QidiTagException(this.message);

  final String message;

  @override
  String toString() => message;
}

class QidiTagService {
  QidiTagService(this.transport);

  final NfcTagTransport transport;

  Future<QidiTagData> read([NfcOperation? operation]) {
    return _withTag((info) async {
      _requireClassic(info);
      final blocks = await _readArea();
      return QidiTagData.fromBlocks(
        blocks[0],
        nameField: Uint8List.fromList([...blocks[1], ...blocks[2]]),
        uid: info.uid.isEmpty ? null : info.uid,
      );
    }, operation: operation);
  }

  Future<void> write(QidiTagData data, [NfcOperation? operation]) {
    final expected = data.toBlocks();
    return _withTag((info) async {
      _requireClassic(info);
      final current = await _readArea();
      if (!_isQidiArea(current)) {
        throw QidiTagException(
          'Метка содержит данные другого формата в блоках 4–6. Запись отменена.',
        );
      }
      for (var index = 0; index < expected.length; index++) {
        await transport.writeMifareBlock(
          qidiDataBlock + index,
          expected[index],
          Uint8List.fromList(qidiDefaultKeyA),
        );
      }
      final readBack = await _readArea();
      for (var index = 0; index < expected.length; index++) {
        if (!_blockMatches(readBack[index], expected[index])) {
          throw QidiTagException('Проверка после записи не совпала.');
        }
      }
    }, operation: operation);
  }

  Future<List<Uint8List>> _readArea() async {
    final blocks = <Uint8List>[];
    for (var block = qidiDataBlock; block <= qidiValveOilNameLastBlock; block++) {
      final value = await transport.readMifareBlock(
        block,
        Uint8List.fromList(qidiDefaultKeyA),
      );
      if (value.length < qidiBlockSize) {
        throw QidiTagException(
          'Метка вернула ${value.length} байт вместо $qidiBlockSize.',
        );
      }
      blocks.add(Uint8List.fromList(value.sublist(0, qidiBlockSize)));
    }
    return blocks;
  }

  bool _isQidiArea(List<Uint8List> blocks) {
    final block = blocks[0];
    final names = Uint8List.fromList([...blocks[1], ...blocks[2]]);
    final qidiBlock = _isBlank(block) ||
        isQidiLegacyBlock(block) ||
        isQidiValveOilBlock(block);
    final qidiNames =
        (_isBlank(blocks[1]) && _isBlank(blocks[2])) ||
        qidiValveOilNameFromField(names) != null;
    return qidiBlock && qidiNames;
  }

  bool _isBlank(Uint8List block) =>
      block.every((byte) => byte == 0 || byte == 0xFF);

  void _requireClassic(NfcTagInfo info) {
    if (info.kind != NfcTagKind.mifareClassic) {
      throw QidiTagException(
        'Это не MIFARE Classic 1K. Приложите QIDI-метку к телефону.',
      );
    }
  }

  Future<T> _withTag<T>(
    Future<T> Function(NfcTagInfo info) action, {
    NfcOperation? operation,
  }) async {
    try {
      operation?.onWaitingCancel(transport.close);
      final info = await _open(operation);
      operation?.throwIfCancelled();
      operation?.tagDetected();
      return await action(info);
    } on NfcWaitCancelledException {
      rethrow;
    } on NfcTagException {
      rethrow;
    } on QidiTagException {
      rethrow;
    } catch (error) {
      if (operation?.isCancelled == true) {
        throw NfcWaitCancelledException();
      }
      throw QidiTagException(
        'Не удалось прочитать или записать QIDI-метку. '
        'Проверьте, что это MIFARE Classic 1K, и держите метку у телефона. '
        'Ошибка: $error',
      );
    } finally {
      await transport.close();
    }
  }

  Future<NfcTagInfo> _open(NfcOperation? operation) {
    final open = transport.open();
    if (operation == null) return open;
    return Future.any([
      open,
      operation.cancelled.then<NfcTagInfo>(
        (_) => throw NfcWaitCancelledException(),
      ),
    ]);
  }

  bool _blockMatches(Uint8List actual, Uint8List expected) {
    if (actual.length < expected.length) return false;
    for (var i = 0; i < expected.length; i++) {
      if (actual[i] != expected[i]) return false;
    }
    return true;
  }
}
