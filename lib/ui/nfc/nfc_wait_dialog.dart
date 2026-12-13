import 'package:material_ui/material_ui.dart';

import '../../core/nfc/nfc_service.dart';
import '../widgets/l_text.dart';

Future<void> showNfcWaitDialog(BuildContext context, NfcService nfc) {
  if (!nfc.isBusy) return Future.value();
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
    widget.nfc.addListener(_updateOperation);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateOperation());
  }

  @override
  void dispose() {
    widget.nfc.removeListener(_updateOperation);
    super.dispose();
  }

  void _updateOperation() {
    if (!_closing && !widget.nfc.isBusy && mounted) {
      _closing = true;
      Navigator.of(context).pop();
    } else if (mounted && !_closing) {
      setState(() {});
    }
  }

  Future<void> _cancel() async {
    if (!widget.nfc.isWaiting || _closing) return;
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
      title: LText(
        widget.nfc.isWaiting ? 'Ожидание NFC-метки' : 'Работа с меткой',
      ),
      content: LText(
        widget.nfc.isWaiting
            ? 'Приложите метку к телефону или отмените ожидание.'
            : 'Не убирайте метку до завершения операции.',
      ),
      actions: [
        if (widget.nfc.isWaiting)
          TextButton(onPressed: _cancel, child: const LText('Отмена')),
      ],
    ),
  );
}
