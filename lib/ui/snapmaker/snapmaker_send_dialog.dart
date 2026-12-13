import 'package:material_ui/material_ui.dart';

import '../widgets/l_text.dart';

import 'package:provider/provider.dart';

import '../../data/snapmaker/snapmaker_models.dart';
import '../../data/snapmaker/snapmaker_settings.dart';
import '../../services/snapmaker_service.dart';
import 'snapmaker_settings_page.dart';

Future<void> showSnapmakerSendDialog(
  BuildContext context,
  SnapmakerTagPayload payload, {
  SnapmakerService Function(String host, int port)? serviceFactory,
}) async {
  final sent = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) =>
        _SnapmakerSendDialog(payload: payload, serviceFactory: serviceFactory),
  );
  if (sent == true && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: LText('Данные отправлены в U1')));
  }
}

class _SnapmakerSendDialog extends StatefulWidget {
  const _SnapmakerSendDialog({required this.payload, this.serviceFactory});

  final SnapmakerTagPayload payload;
  final SnapmakerService Function(String host, int port)? serviceFactory;

  @override
  State<_SnapmakerSendDialog> createState() => _SnapmakerSendDialogState();
}

class _SnapmakerSendDialogState extends State<_SnapmakerSendDialog> {
  List<SnapmakerToolHead>? _heads;
  String? _error;
  int? _sending;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = context.read<SnapmakerSettingsStore>();
    setState(() {
      _heads = null;
      _error = null;
    });
    await store.ensureLoaded();
    if (!mounted) return;
    if (!store.configured) {
      setState(() => _error = 'Не удалось загрузить настройки Snapmaker.');
      return;
    }
    final service =
        widget.serviceFactory?.call(store.host, store.port) ??
        SnapmakerService(host: store.host, port: store.port);
    try {
      final heads = await service.getToolHeads();
      if (mounted) setState(() => _heads = heads);
    } catch (error) {
      if (mounted) setState(() => _error = snapmakerFriendlyError(error));
    } finally {
      service.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _sending == null,
      child: AlertDialog(
        scrollable: true,
        title: const LText('Отправить на Snapmaker U1'),
        content: SizedBox(width: 420, child: _buildContent(context)),
        actions: [
          TextButton(
            onPressed: _sending == null
                ? () => Navigator.of(context).pop()
                : null,
            child: const LText('Закрыть'),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (_error != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LText(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: const LText('Повторить'),
          ),
          TextButton(
            onPressed: () async {
              final saved = await SnapmakerSettingsPage.open(context);
              if (mounted && saved == true) await _load();
            },
            child: const LText('Настроить Snapmaker U1'),
          ),
        ],
      );
    }
    if (_heads == null) {
      return const SizedBox(
        height: 120,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: _heads!
          .map(
            (head) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LText(
                    'ToolHead ${head.index}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  LText(head.material.isEmpty ? 'Пусто' : head.material),
                  LText(
                    [
                      if (head.subtype.isNotEmpty) head.subtype,
                      if (head.colorHex.isNotEmpty) head.colorHex,
                    ].join(' · '),
                  ),
                  const SizedBox(height: 8),
                  _sending == head.index
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : OutlinedButton(
                          onPressed: _sending == null
                              ? () => _send(head.index)
                              : null,
                          child: const LText('Отправить'),
                        ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Future<void> _send(int toolHead) async {
    final store = context.read<SnapmakerSettingsStore>();
    setState(() {
      _sending = toolHead;
      _error = null;
    });

    final service =
        widget.serviceFactory?.call(store.host, store.port) ??
        SnapmakerService(host: store.host, port: store.port);
    try {
      final filamentDetected = await service.getFilamentDetected(toolHead);
      if (!mounted) {
        return;
      }
      if (filamentDetected) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: LText('ToolHead $toolHead занят'),
            content: const LText(
              'В ToolHead уже обнаружен филамент. Перезаписать данные?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const LText('Отмена'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const LText('Перезаписать'),
              ),
            ],
          ),
        );
        if (confirmed != true) {
          if (mounted) {
            setState(() => _sending = null);
          }
          return;
        }
      }

      await service.sendTag(toolHead, widget.payload);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      final message = snapmakerFriendlyError(e);
      if (mounted) {
        setState(() {
          _error = message;
          _sending = null;
        });
      }
    } finally {
      service.close();
    }
  }
}
