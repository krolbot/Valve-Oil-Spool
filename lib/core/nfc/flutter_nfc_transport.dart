import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';

import 'nfc_tag_transport.dart';

class FlutterNfcTagTransport implements NfcTagTransport {
  static const _discovery = MethodChannel('io.github.krolbot.vospool/nfc');
  bool _open = false;
  Future<void>? _closing;

  @override
  Future<NfcTagInfo> open({
    Duration timeout = const Duration(seconds: 20),
  }) async {
    _open = true;
    if (Platform.isAndroid) {
      await _discovery.invokeMethod<void>('beginPoll');
    }
    return tagInfo(await _poll(timeout));
  }

  static NfcTagInfo tagInfo(NFCTag tag) => NfcTagInfo(
    kind: switch (tag.type) {
      NFCTagType.mifare_classic => NfcTagKind.mifareClassic,
      NFCTagType.mifare_ultralight => NfcTagKind.ntag,
      _ => NfcTagKind.unknown,
    },
    uid: _parseUid(tag.id),
    rawType: tag.type.name,
    mifareType: tag.mifareInfo?.type,
  );

  Future<NFCTag> _poll(Duration timeout) async {
    try {
      return await FlutterNfcKit.poll(
        timeout: timeout,
        androidCheckNDEF: false,
        readIso14443B: false,
        readIso15693: false,
      );
    } on PlatformException catch (error) {
      if (error.code == '408') {
        throw NfcTagException(
          'Не удалось обнаружить NFC-метку. Приложите её к телефону и повторите.',
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> close() {
    final closing = _closing;
    if (closing != null) return closing;
    if (!_open) return Future.value();
    _open = false;
    return _closing = _finish();
  }

  Future<void> _finish() async {
    try {
      await FlutterNfcKit.finish();
    } catch (_) {
      // The tag can already be gone; closing is best-effort.
    } finally {
      try {
        if (Platform.isAndroid) {
          await _discovery.invokeMethod<void>('endPoll');
        }
      } finally {
        _closing = null;
      }
    }
  }

  @override
  Future<Uint8List> readMifareBlock(int block, Uint8List keyA) async {
    final authenticated = await FlutterNfcKit.authenticateSector(
      block ~/ 4,
      keyA: keyA,
    );
    if (!authenticated) {
      throw NfcTagException(
        'Не удалось аутентифицировать сектор ${block ~/ 4}.',
      );
    }
    return FlutterNfcKit.readBlock(block);
  }

  @override
  Future<void> writeMifareBlock(
    int block,
    Uint8List data,
    Uint8List keyA,
  ) async {
    final authenticated = await FlutterNfcKit.authenticateSector(
      block ~/ 4,
      keyA: keyA,
    );
    if (!authenticated) {
      throw NfcTagException(
        'Не удалось аутентифицировать сектор ${block ~/ 4}.',
      );
    }
    await FlutterNfcKit.writeBlock(block, data);
  }

  @override
  Future<Uint8List> transceive(Uint8List command) {
    return FlutterNfcKit.transceive<Uint8List>(command);
  }

  static Uint8List _parseUid(String id) {
    final normalized = id.replaceAll(RegExp(r'[:\s-]'), '');
    if (normalized.isEmpty ||
        normalized.length.isOdd ||
        !RegExp(r'^[0-9a-fA-F]+$').hasMatch(normalized)) {
      return Uint8List(0);
    }
    return Uint8List.fromList([
      for (var i = 0; i < normalized.length; i += 2)
        int.parse(normalized.substring(i, i + 2), radix: 16),
    ]);
  }
}
