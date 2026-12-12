import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:nfc_spool/core/nfc/nfc_service.dart';
import 'package:nfc_spool/core/nfc/nfc_tag_transport.dart';
import 'package:nfc_spool/services/qidi_tag_service.dart';

class _LatePollTransport implements NfcTagTransport {
  final poll = Completer<NfcTagInfo>();
  var reads = 0;
  var closes = 0;

  @override
  Future<NfcTagInfo> open({Duration timeout = const Duration(seconds: 20)}) =>
      poll.future;

  @override
  Future<void> close() async {
    closes++;
  }

  @override
  Future<Uint8List> readMifareBlock(int block, Uint8List keyA) async {
    reads++;
    return Uint8List(16);
  }

  @override
  Future<void> writeMifareBlock(
    int block,
    Uint8List data,
    Uint8List keyA,
  ) async {}

  @override
  Future<Uint8List> transceive(Uint8List command) async => Uint8List(0);
}

void main() {
  test('cancelled wait ignores a late QIDI poll result', () async {
    final transport = _LatePollTransport();
    final operation = NfcOperation(() {});
    final read = QidiTagService(transport).read(operation);

    await operation.cancelWaiting();
    await expectLater(read, throwsA(isA<NfcWaitCancelledException>()));
    transport.poll.complete(
      NfcTagInfo(
        kind: NfcTagKind.mifareClassic,
        uid: Uint8List.fromList([0x12, 0x34, 0x56, 0x78]),
        rawType: 'mifare_classic',
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(transport.reads, 0);
    expect(transport.closes, greaterThanOrEqualTo(1));
  });
}
