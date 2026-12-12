import 'dart:async';

import 'package:material_ui/material_ui.dart';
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
      final nfc = context.read<NfcService>();
      final uid = await nfc.runExclusive((operation) async {
        _ownsSession = true;
        try {
          operation.onWaitingCancel(_transport.close);
          final open = _transport.open();
          final tag = await Future.any([
            open,
            operation.cancelled.then<NfcTagInfo>(
              (_) => throw NfcWaitCancelledException(),
            ),
          ]);
          operation.throwIfCancelled();
          operation.tagDetected();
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
    } on NfcWaitCancelledException {
      // Waiting was cancelled before a tag was detected.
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

  Future<void> _cancel() async {
    _cancelled = true;
    await context.read<NfcService>().cancelWaiting();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _cancel();
    },
    child: AlertDialog(
      title: const LText('Приложите метку к телефону'),
      content: LText(
        _error ?? 'Считывается только UID. Данные метки не изменяются.',
      ),
      actions: [TextButton(onPressed: _cancel, child: const LText('Отмена'))],
    ),
  );
}
