import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_state.dart';
import '../../services/app_update_controller.dart';
import 'app_updates_page.dart';
import '../../data/openspool/openspool_data.dart';
import '../../data/qidi/qidi_data.dart';
import '../../data/qidi/qidi_lists_store.dart';
import '../../l10n/app_translations.dart';
import '../snapmaker/snapmaker_section.dart';
import '../spoolman/spoolman_page.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  static Future<void> open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const LText('Настройки')),
        body: const SafeArea(top: false, child: SettingsPage()),
      ),
    ),
  );

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _cfgBusy = false;
  late final Future<String> _versionFuture = _loadVersion();

  Future<String> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return info.version;
    } catch (_) {
      return '—';
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lists = context.watch<QidiListsStore>();
    final updates = context.watch<AppUpdateController?>();

    return VoList(
      children: [
        DropdownButtonFormField<AppLanguage>(
          isExpanded: true,
          key: ValueKey('settings-language-${app.language.name}'),
          initialValue: app.language,
          decoration: const InputDecoration(
            label: LText('Язык / Language'),
            border: OutlineInputBorder(),
          ),
          items: const [
            DropdownMenuItem(value: AppLanguage.ru, child: LText('Русский')),
            DropdownMenuItem(value: AppLanguage.en, child: LText('English')),
          ],
          onChanged: (value) {
            if (value != null) {
              context.read<AppState>().language = value;
            }
          },
        ),
        const SizedBox(height: 28),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const LText('Spoolman'),
          subtitle: LText(
            app.moonrakerUrl.isEmpty ? 'Подключить принтер' : app.moonrakerUrl,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => SpoolmanPage.open(context),
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const LText('Старые метки QIDI'),
          value: app.legacyQidiEnabled,
          onChanged: (value) => app.legacyQidiEnabled = value,
        ),
        if (app.legacyQidiEnabled && !lists.isLoaded)
          const Center(child: CircularProgressIndicator()),
        if (app.legacyQidiEnabled && lists.loadFailed) ...[
          const LText('Не удалось загрузить QIDI CFG.'),
          TextButton(
            onPressed: lists.retryLoad,
            child: const LText('Повторить'),
          ),
        ],
        if (app.legacyQidiEnabled && lists.isLoaded && !lists.loadFailed) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.list_alt),
                      const SizedBox(width: 8),
                      Expanded(
                        child: LText(
                          lists.hasCfg
                              ? 'QIDI CFG: ${lists.cfgName ?? 'импортирован'}'
                              : 'QIDI CFG не импортирован',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  LText(
                    lists.hasCfg
                        ? 'Списки материалов заблокированы: '
                              '${lists.slots.where((slot) => slot.isActive).length} '
                              'активных слотов.'
                        : 'Можно импортировать officiall_filas_list.cfg с принтера.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: _cfgBusy ? null : _importCfg,
                        icon: _cfgBusy
                            ? const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.file_open_outlined),
                        label: const LText('Импорт .cfg'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _cfgBusy || !lists.hasCfg ? null : _clearCfg,
                        icon: const Icon(Icons.restart_alt),
                        label: const LText('Сбросить'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
        const Divider(),
        const SizedBox(height: 8),
        const SnapmakerSection(),
        const SizedBox(height: 24),
        const Divider(),
        const SizedBox(height: 8),
        LText('Списки', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        LText(
          'Valve Oil: $qidiValveOilCatalogCount материалов · '
          '${qidiValveOilCatalog.map((item) => item.brand).toSet().length} брендов.',
        ),
        const SizedBox(height: 4),
        if (app.legacyQidiEnabled && lists.isLoaded && !lists.loadFailed)
          LText(
            'QIDI legacy: ${lists.materialsFor(app.qidiModel).length} материалов · '
            '24 цвета · 2 производителя.',
          ),
        const SizedBox(height: 4),
        LText(
          'OpenSpool: ${openSpoolMaterials.length} материалов · '
          '${openSpoolManufacturers.length} производителей.',
        ),
        const SizedBox(height: 4),

        const SizedBox(height: 24),
        const Divider(),
        const SizedBox(height: 8),
        FutureBuilder<String>(
          future: _versionFuture,
          builder: (context, snapshot) {
            final version = snapshot.data ?? '—';
            return Row(
              children: [
                const VoMark(size: 36),
                const SizedBox(width: 8),
                Expanded(
                  child: LText(
                    'VO Spool · $version',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            );
          },
        ),
        if (updates != null && updates.supported)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.system_update),
            title: const LText('Обновления приложения'),
            subtitle: updates.hasUpdate
                ? const LText('Доступна новая версия.')
                : null,
            trailing: const Icon(Icons.chevron_right),
            onTap: () => AppUpdatesPage.open(context),
          ),
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: _openRepository,
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            alignment: Alignment.centerLeft,
          ),
          icon: const Icon(Icons.open_in_new, size: 16),
          label: const LText('Исходный код на GitHub'),
        ),
        TextButton.icon(
          onPressed: () =>
              showLicensePage(context: context, applicationName: 'VO Spool'),
          icon: const Icon(Icons.description_outlined, size: 18),
          label: const LText('Лицензии'),
        ),
      ],
    );
  }

  Future<void> _openRepository() async {
    final uri = Uri.parse('https://github.com/krolbot/Valve-Oil-Spool');
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        _message('Не удалось открыть ссылку');
      }
    } catch (e) {
      if (mounted) {
        _message('Не удалось открыть ссылку: $e');
      }
    }
  }

  Future<void> _importCfg() async {
    final store = context.read<QidiListsStore>();
    final language = context.read<AppState>().language;
    setState(() => _cfgBusy = true);
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: AppTranslations.translate(language, 'Импорт QIDI .cfg'),
        type: FileType.custom,
        allowedExtensions: const ['cfg'],
      );
      if (picked == null) {
        return;
      }
      final bytes = await picked.xFile.readAsBytes();
      final text = utf8.decode(bytes, allowMalformed: true);
      await store.importCfg(text, name: picked.name);
      if (!mounted) {
        return;
      }
      _message('CFG импортирован: ${picked.name}');
    } catch (e) {
      if (mounted) {
        _message('Не удалось импортировать CFG: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _cfgBusy = false);
      }
    }
  }

  Future<void> _clearCfg() async {
    final store = context.read<QidiListsStore>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const LText('Сбросить CFG?'),
        content: const LText(
          'Будут восстановлены встроенные списки QIDI. Сохранённые метки останутся.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const LText('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const LText('Сбросить'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _cfgBusy = true);
    try {
      await store.clearCfg();
      if (mounted) {
        _message('CFG сброшен, используются встроенные списки');
      }
    } catch (_) {
      if (mounted) _message('Не удалось сбросить CFG. Повторите попытку.');
    } finally {
      if (mounted) {
        setState(() => _cfgBusy = false);
      }
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: LText(text)));
  }
}
