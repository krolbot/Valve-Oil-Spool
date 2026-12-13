import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../services/app_update_controller.dart';
import '../settings/app_updates_page.dart';
import '../../core/nfc/nfc_service.dart';
import '../../data/records/record_repository.dart';
import '../records/record_detail_page.dart';
import '../records/record_swatch.dart';
import '../records/records_page.dart';
import '../settings/settings_page.dart';
import '../spoolman/spoolman_page.dart';
import '../tag/scan_result.dart';
import '../tag/write_tag.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  static const _discovery = MethodChannel('io.github.krolbot.vospool/nfc');
  StreamSubscription<NFCTag>? _discoveredTags;
  bool _reading = false;
  bool _readingDiscovered = false;
  bool _discoveryEnabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (Platform.isAndroid) {
      _discoveredTags = FlutterNfcKit.tagStream.listen(
        (tag) => unawaited(_readDiscoveredTag(tag)),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!Platform.isAndroid) return;
    final app = context.watch<AppState>();
    final enabled =
        ModalRoute.isCurrentOf(context) == true &&
        app.isLoaded &&
        !app.loadFailed;
    if (enabled == _discoveryEnabled) return;
    _discoveryEnabled = enabled;
    unawaited(_discovery.invokeMethod<void>('setDiscoveryEnabled', enabled));
  }

  Future<void> _runRead(Future<void> Function() read) async {
    if (_reading) return;
    _reading = true;
    try {
      await read();
    } finally {
      _reading = false;
    }
  }

  Future<void> _readDiscoveredTag(NFCTag tag) async {
    if (!mounted) return;
    if (_reading) {
      if (!_readingDiscovered ||
          (ModalRoute.isCurrentOf(context) != true &&
              !context.read<NfcService>().isBusy)) {
        await completeDiscoveredTag();
      }
      return;
    }
    if (ModalRoute.isCurrentOf(context) != true ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        !context.read<AppState>().isLoaded ||
        context.read<AppState>().loadFailed) {
      await completeDiscoveredTag();
      return;
    }
    _readingDiscovered = true;
    try {
      await _runRead(() => readDiscoveredTag(context, tag));
    } finally {
      _readingDiscovered = false;
    }
  }

  @override
  void dispose() {
    if (_discoveryEnabled) {
      unawaited(_discovery.invokeMethod<void>('setDiscoveryEnabled', false));
    }
    _discoveredTags?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final nfc = context.read<NfcService>();
      if (!nfc.isBusy) {
        nfc.refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final updates = context.watch<AppUpdateController?>();
    if (!appState.isLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (appState.loadFailed) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LText('Не удалось загрузить настройки приложения.'),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: appState.retryLoad,
                  child: const LText('Повторить'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final nfc = context.watch<NfcService>();
    final repository = context.watch<RecordRepository>();
    final recent = repository.records.take(3);
    final problem = switch (nfc.status) {
      NfcStatus.available => null,
      NfcStatus.checking => 'Проверка NFC…',
      NfcStatus.disabled => 'Включите NFC в настройках Android.',
      NfcStatus.unsupported => 'NFC не поддерживается',
      NfcStatus.error => 'Не удалось проверить NFC',
    };
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            VoMark(),
            SizedBox(width: 8),
            Flexible(child: Text('VO Spool')),
          ],
        ),
        actions: [
          if (updates?.hasUpdate ?? false)
            IconButton(
              tooltip: context.tr('Доступно обновление'),
              icon: const Icon(Icons.system_update),
              onPressed: () => AppUpdatesPage.open(context),
            ),
          IconButton(
            tooltip: context.tr('Настройки'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => SettingsPage.open(context),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: VoList(
          children: [
            if (problem != null) ...[
              Semantics(
                liveRegion: true,
                child: Row(
                  children: [
                    Expanded(child: LText(problem)),
                    if (!nfc.isChecking && !nfc.isUnsupported)
                      TextButton(
                        onPressed: nfc.isBusy ? null : nfc.refresh,
                        child: const LText('Проверить'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
              ),
              onPressed: nfc.isAvailable && !nfc.isBusy
                  ? () => _runRead(() => readTag(context))
                  : null,
              icon: const Icon(Icons.nfc, size: 28),
              label: const LText('Прочитать метку'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => startWrite(context),
              icon: const Icon(Icons.edit_outlined),
              label: const LText('Записать метку'),
            ),
            const SizedBox(height: 24),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.inventory_2_outlined),
              title: const LText('Сохранённые метки'),
              subtitle: const LText('На телефоне · импорт .bin'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => RecordsPage.open(context),
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.print_outlined),
              title: const Text('Spoolman'),
              subtitle: LText(
                appState.moonrakerUrl.isEmpty
                    ? 'Подключить принтер'
                    : 'Найти катушку',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => SpoolmanPage.open(context),
            ),
            if (recent.isNotEmpty) ...[
              const SizedBox(height: 28),
              LText(
                'Последние метки',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              for (final record in recent)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: RecordSwatch(record: record),
                  title: Text(record.name),
                  subtitle: Text(record.formatLabel),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => RecordDetailPage(record: record),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
