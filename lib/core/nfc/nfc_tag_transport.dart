import 'dart:typed_data';

import '../utils/byte_utils.dart';
import 'nfc_service.dart';

enum NfcTagKind { mifareClassic, ntag, unknown }

class NfcTagInfo {
  const NfcTagInfo({
    required this.kind,
    required this.uid,
    required this.rawType,
    this.mifareType,
  });

  final NfcTagKind kind;
  final Uint8List uid;
  String? get spoolUid => uid.length >= 4 && uid.length <= 10
      ? bytesToHex(uid).toUpperCase()
      : null;
  final String rawType;
  final String? mifareType;
}

class NfcTagException implements Exception {
  NfcTagException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Call [close] after each session opened with [open].
abstract class NfcTagTransport {
  Future<NfcTagInfo> open({Duration timeout = const Duration(seconds: 20)});

  Future<void> close();

  Future<Uint8List> readMifareBlock(int block, Uint8List keyA);

  Future<void> writeMifareBlock(int block, Uint8List data, Uint8List keyA);

  Future<Uint8List> transceive(Uint8List command);
}

extension TagSession on NfcTagTransport {
  Future<T> withTag<T>(
    NfcOperation? operation,
    Future<T> Function(NfcTagInfo) action,
  ) async {
    try {
      operation?.onWaitingCancel(close);
      final pending = open();
      final tag = operation == null
          ? await pending
          : await Future.any([
              pending,
              operation.cancelled.then<NfcTagInfo>(
                (_) => throw NfcWaitCancelledException(),
              ),
            ]);
      operation?.throwIfCancelled();
      operation?.tagDetected();
      return await action(tag);
    } catch (_) {
      if (operation?.isCancelled == true) throw NfcWaitCancelledException();
      rethrow;
    } finally {
      await close();
    }
  }
}
