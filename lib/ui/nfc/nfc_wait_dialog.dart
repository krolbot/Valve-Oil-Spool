import 'package:flutter/material.dart';

import '../../core/nfc/nfc_service.dart';
import '../widgets/l_text.dart';

Future<void> showNfcWaitDialog(BuildContext context, NfcService nfc) {
  if (!nfc.isWaiting) return Future.value();
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _NfcWaitDialog(nfc: nfc),
  );
}

class _NfcWaitDialog extends StatefulWidget {
  const _NfcWaitDialog({required this.nfc});

  final NfcService nfc;

  @override
  State<_NfcWaitDialog> createState() => _NfcWaitDialogState();
}

class _NfcWaitDialogState extends State<_NfcWaitDialog> {
  var _closing = false;

  @override
  void initState() {
    super.initState();
    widget.nfc.addListener(_closeWhenDetected);
    WidgetsBinding.instance.addPostFrameCallback((_) => _closeWhenDetected());
  }

  @override
  void dispose() {
    widget.nfc.removeListener(_closeWhenDetected);
    super.dispose();
  }

  void _closeWhenDetected() {
    if (!_closing && !widget.nfc.isWaiting && mounted) {
      _closing = true;
      Navigator.of(context).pop();
    }
  }

  Future<void> _cancel() async {
    _closing = true;
    Navigator.of(context).pop();
    await widget.nfc.cancelWaiting();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _cancel();
    },
    child: AlertDialog(
      title: const LText('Ожидание NFC-метки'),
      content: const LText('Приложите метку к телефону или отмените ожидание.'),
      actions: [TextButton(onPressed: _cancel, child: const LText('Отмена'))],
    ),
  );
}
