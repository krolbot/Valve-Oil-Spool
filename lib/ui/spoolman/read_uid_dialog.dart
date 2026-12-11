import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/nfc/flutter_nfc_transport.dart';
import '../../core/nfc/nfc_service.dart';
import '../../core/nfc/nfc_tag_transport.dart';
import '../widgets/l_text.dart';

class ReadUidDialog extends StatefulWidget {
  const ReadUidDialog({super.key, this.transport});
  final NfcTagTransport? transport;
  @override
  State<ReadUidDialog> createState() => _ReadUidDialogState();
}

class _ReadUidDialogState extends State<ReadUidDialog> {
  late final NfcTagTransport _transport =
      widget.transport ?? FlutterNfcTagTransport();
  bool _cancelled = false;
  bool _ownsSession = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _read());
  }

  Future<void> _read() async {
    if (!mounted) return;
    try {
      final uid = await context.read<NfcService>().runExclusive(() async {
        _ownsSession = true;
        try {
          final tag = await _transport.open();
          if (tag.uid.length < 4 || tag.uid.length > 10) {
            throw NfcTagException('Не удалось прочитать UID метки.');
          }
          return tag.uid
              .map((v) => v.toRadixString(16).padLeft(2, '0'))
              .join()
              .toUpperCase();
        } finally {
          await _transport.close();
          _ownsSession = false;
        }
      });
      if (mounted && !_cancelled) Navigator.pop(context, uid);
    } catch (error) {
      if (mounted && !_cancelled) {
        setState(
          () => _error = error is NfcBusyException
              ? error.toString()
              : 'Не удалось прочитать UID. Приложите метку ещё раз.',
        );
      }
    }
  }

  @override
  void dispose() {
    _cancelled = true;
    if (_ownsSession) unawaited(_transport.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const LText('Приложите метку к телефону'),
    content: LText(
      _error ?? 'Считывается только UID. Данные метки не изменяются.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const LText('Отмена'),
      ),
    ],
  );
}
