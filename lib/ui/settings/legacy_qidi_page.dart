import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../data/qidi/qidi_lists_store.dart';
import '../../l10n/app_translations.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';

class LegacyQidiPage extends StatefulWidget {
  const LegacyQidiPage({super.key});

  static Future<void> open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => const LegacyQidiPage()),
  );

  @override
  State<LegacyQidiPage> createState() => _LegacyQidiPageState();
}

class _LegacyQidiPageState extends State<LegacyQidiPage> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lists = context.watch<QidiListsStore>();
    return Scaffold(
      appBar: AppBar(title: const LText('Старые метки QIDI')),
      body: SafeArea(
        top: false,
        child: VoList(
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const LText('Разрешить запись QIDI'),
              subtitle: const LText(
                'Valve Oil работает независимо от этой настройки.',
              ),
              value: app.legacyQidiEnabled,
              onChanged: _busy ? null : _setEnabled,
            ),
            if (_busy) const LinearProgressIndicator(),
            if (app.legacyQidiEnabled) ...[
              const SizedBox(height: 24),
              LText(
                'Материалы QIDI',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (!lists.isLoaded)
                const Center(child: CircularProgressIndicator())
              else if (lists.loadFailed) ...[
                const LText('Не удалось загрузить QIDI CFG.'),
                TextButton(
                  onPressed: lists.retryLoad,
                  child: const LText('Повторить'),
                ),
              ] else ...[
                if (lists.hasCfg)
                  Text(lists.cfgName ?? context.tr('Импортированный список'))
                else
                  const LText('Встроенный список'),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: _busy ? null : _importCfg,
                  icon: const Icon(Icons.file_open_outlined),
                  label: LText(
                    lists.hasCfg ? 'Заменить CFG' : 'Импортировать CFG',
                  ),
                ),
                if (lists.hasCfg) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busy ? null : _clearCfg,
                    child: const LText('Вернуть встроенный список'),
                  ),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _setEnabled(bool enabled) async {
    setState(() => _busy = true);
    try {
      await context.read<AppState>().setLegacyQidiEnabled(enabled);
    } catch (_) {
      if (mounted) {
        _message('Не удалось сохранить настройку. Повторите попытку.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importCfg() async {
    final store = context.read<QidiListsStore>();
    final language = context.read<AppState>().language;
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: AppTranslations.translate(language, 'Импорт QIDI .cfg'),
        type: FileType.custom,
        allowedExtensions: const ['cfg'],
      );
      if (picked == null || !mounted) return;
      final text = utf8.decode(
        await picked.xFile.readAsBytes(),
        allowMalformed: true,
      );
      if (!mounted) return;
      await store.importCfg(text, name: picked.name);
    } on FormatException {
      if (mounted) _message('В CFG нет подходящих материалов.');
    } catch (_) {
      if (mounted) _message('Не удалось импортировать CFG. Проверьте файл.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clearCfg() async {
    final store = context.read<QidiListsStore>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const LText('Вернуть встроенный список?'),
        content: const LText(
          'Импортированный CFG будет удалён. Сохранённые метки останутся.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const LText('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const LText('Вернуть'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await store.clearCfg();
    } catch (_) {
      if (mounted) _message('Не удалось сбросить CFG. Повторите попытку.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: LText(text)));
}
