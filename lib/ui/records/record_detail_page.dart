import 'dart:async';

import '../settings/legacy_qidi_page.dart';
import '../snapmaker/snapmaker_settings_page.dart';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/l_text.dart';

import 'package:provider/provider.dart';

import '../../core/nfc/flutter_nfc_transport.dart';
import '../../core/nfc/nfc_service.dart';
import '../../app_state.dart';
import '../spoolman/spoolman_page.dart';
import '../tag/tag_review.dart';
import '../../data/openspool/openspool_bin_codec.dart';
import '../../data/openspool/openspool_data.dart';
import '../../data/openspool/openspool_ntag.dart';
import '../../data/qidi/qidi_bin_codec.dart';
import '../../data/qidi/qidi_data.dart';
import '../../data/records/record_repository.dart';
import '../../data/records/tag_record.dart';
import '../../data/snapmaker/snapmaker_models.dart';
import '../../l10n/app_translations.dart';
import '../../services/openspool_tag_service.dart';
import '../../services/qidi_tag_service.dart';
import '../../data/snapmaker/snapmaker_settings.dart';
import '../snapmaker/snapmaker_send_dialog.dart';
import '../nfc/nfc_wait_dialog.dart';
import '../widgets/vo_design.dart';
import 'record_swatch.dart';

class RecordDetailPage extends StatefulWidget {
  const RecordDetailPage({required this.record, this.scannedUid, super.key});
  final String? scannedUid;

  static void afterSave(BuildContext context, TagRecord record, {String? uid}) {
    if (ModalRoute.isCurrentOf(context) != true) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RecordDetailPage(record: record, scannedUid: uid),
      ),
    );
  }

  final TagRecord record;

  @override
  State<RecordDetailPage> createState() => _RecordDetailPageState();
}

class _RecordDetailPageState extends State<RecordDetailPage> {
  late TagRecord _record = widget.record;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final qidi = _record.qidiData;
    final os = _record.openspoolData;
    final language = context.watch<AppState>().language;
    final nfc = context.watch<NfcService>();
    final available = nfc.isAvailable;
    final nfcBusy = nfc.isBusy;
    final snapmakerBlocked = !context
        .watch<SnapmakerSettingsStore>()
        .configured;

    return Scaffold(
      appBar: AppBar(
        title: const LText('Сохранённая метка'),
        actions: [
          IconButton(
            tooltip: AppTranslations.translate(language, 'Переименовать'),
            onPressed: _busy ? null : _rename,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: AppTranslations.translate(language, 'Удалить'),
            onPressed: _busy ? null : _delete,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: VoList(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RecordSwatch(record: _record, size: 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    _record.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (nfcBusy) ...[
              const VoNotice('Выполняется NFC-операция', busy: true),
              const SizedBox(height: 12),
            ] else if (!available) ...[
              const VoNotice(
                'NFC недоступен — чтение и запись метки выключены.',
              ),
              const SizedBox(height: 12),
            ],
            LText(
              _record.formatLabel,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            LText(
              'Создано: ${_formatDate(_record.createdAt)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (qidi != null) ...[
              const SizedBox(height: 16),
              ClassicDetails(qidi, _record.qidiModel ?? QidiPrinterModel.plus4),
              const SizedBox(height: 16),
              if (!context.watch<AppState>().canWriteQidi(qidi))
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => LegacyQidiPage.open(context),
                  icon: const Icon(Icons.settings_outlined),
                  label: const LText('Настроить запись QIDI'),
                )
              else
                FilledButton.icon(
                  onPressed: _busy || !available || nfcBusy ? null : _writeQidi,
                  icon: _busy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.nfc),
                  label: LText(_busy ? 'Записываю…' : 'Проверить и записать'),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : _exportQidi,
                icon: const Icon(Icons.save_alt),
                label: const LText('Экспорт .bin'),
              ),
            ],
            if (os != null) ...[
              const SizedBox(height: 12),
              Text(os.ntagType.label),
              NtagDetails(
                os,
                _record.openspoolProfile ?? OpenSpoolProfile.standard,
                _record.openspoolTier ?? OpenSpoolTier.standard,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy || !available || nfcBusy
                    ? null
                    : _writeOpenSpool,
                icon: _busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.nfc),
                label: LText(_busy ? 'Записываю…' : 'Проверить и записать'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : _exportOpenSpool,
                icon: const Icon(Icons.save_alt),
                label: LText(
                  os.ntagType == OpenSpoolNtagType.ntag216
                      ? 'Экспорт .bin (924)'
                      : 'Экспорт .bin (540)',
                ),
              ),
              if (_record.openspoolProfile == OpenSpoolProfile.u1) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : snapmakerBlocked
                      ? () => SnapmakerSettingsPage.open(context)
                      : _sendOpenSpool,
                  icon: const Icon(Icons.print_outlined),
                  label: LText(
                    snapmakerBlocked
                        ? 'Настроить Snapmaker U1'
                        : 'Отправить на U1',
                  ),
                ),
              ],
            ],
            if (widget.scannedUid case final uid?) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => SpoolmanPage.open(context, uid: uid),
                icon: const Icon(Icons.search),
                label: const LText('Найти катушку в Spoolman'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _rename() async {
    final repository = context.read<RecordRepository>();
    var draft = _record.name;
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const LText('Имя записи'),
        content: TextFormField(
          initialValue: _record.name,
          autofocus: true,
          decoration: const InputDecoration(label: LText('Имя записи')),
          onChanged: (text) => draft = text,
          onFieldSubmitted: (text) => Navigator.of(context).pop(text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const LText('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(draft),
            child: const LText('Сохранить'),
          ),
        ],
      ),
    );
    if (value == null || value.trim().isEmpty) {
      return;
    }

    try {
      await repository.rename(_record.id, value);
      if (!mounted) {
        return;
      }
      setState(() {
        _record = repository.records.firstWhere(
          (record) => record.id == _record.id,
          orElse: () => _record,
        );
      });
    } catch (e) {
      if (mounted) {
        _message('Не удалось переименовать: $e');
      }
    }
  }

  Future<void> _delete() async {
    final repository = context.read<RecordRepository>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const LText('Удалить запись?'),
        content: LText('«${_record.name}» будет удалена.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const LText('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: const LText('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    try {
      await repository.delete(_record.id);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) _message('Не удалось удалить запись: $e');
    }
  }

  Future<void> _writeQidi() async {
    final qidi = _record.qidiData;
    if (qidi == null) {
      return;
    }
    if (!await confirmTagWrite(
          context,
          TagFormat.classic(qidi),
          ClassicDetails(qidi, _record.qidiModel ?? QidiPrinterModel.plus4),
        ) ||
        !mounted) {
      return;
    }
    if (!context.read<AppState>().canWriteQidi(qidi)) {
      _message('Включите «Старые метки QIDI» в настройках.');
      return;
    }
    if (!context.read<NfcService>().isAvailable) {
      _message('NFC недоступен.');
      return;
    }
    final nfc = context.read<NfcService>();

    setState(() => _busy = true);
    try {
      final request = nfc.runExclusive(
        (operation) =>
            QidiTagService(FlutterNfcTagTransport())
                .write(qidi, operation: operation),
      );
      unawaited(showNfcWaitDialog(context, nfc));
      await request;
      if (mounted) {
        _message('Метка записана и проверена');
      }
    } on NfcWaitCancelledException {
      // No error dialog on cancellation.
    } catch (e) {
      if (mounted) {
        _message(e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _exportQidi() async {
    final qidi = _record.qidiData;
    if (qidi == null) {
      return;
    }
    final language = context.read<AppState>().language;

    setState(() => _busy = true);
    try {
      final bytes = QidiBinCodec.encode(qidi);
      final safeName = _record.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final uri = await FilePicker.saveFile(
        dialogTitle: AppTranslations.translate(language, 'Сохранить QIDI .bin'),
        fileName: '$safeName.bin',
        bytes: bytes,
        mimeType: 'application/octet-stream',
      );
      if (mounted && uri != null) {
        _message('Файл сохранён');
      }
    } catch (e) {
      if (mounted) {
        _message('Не удалось экспортировать .bin: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _writeOpenSpool() async {
    final saved = _record.openspoolData;
    if (saved == null) return;
    final profile = _record.openspoolProfile ?? OpenSpoolProfile.standard;
    final os =
        profile == OpenSpoolProfile.u1 && (saved.id?.trim().isEmpty ?? true)
        ? saved.withId(newOpenSpoolTagId())
        : saved;
    if (!await confirmTagWrite(
          context,
          TagFormat.ntag(profile),
          NtagDetails(
            os,
            profile,
            _record.openspoolTier ?? OpenSpoolTier.standard,
          ),
        ) ||
        !mounted) {
      return;
    }
    if (!context.read<NfcService>().isAvailable) {
      _message('NFC недоступен.');
      return;
    }
    final nfc = context.read<NfcService>();

    final repository = context.read<RecordRepository>();
    setState(() => _busy = true);
    try {
      final request = nfc.runExclusive(
        (operation) => OpenSpoolTagService(FlutterNfcTagTransport()).write(
          os,
          profile: profile,
          tier: _record.openspoolTier ?? OpenSpoolTier.standard,
          operation: operation,
        ),
      );
      unawaited(showNfcWaitDialog(context, nfc));
      final result = await request;
      if (!mounted) {
        return;
      }
      if (result.data.id != saved.id) {
        await repository.updateOpenSpoolData(_record.id, result.data);
        if (!mounted) {
          return;
        }
        setState(() {
          _record = repository.records.firstWhere(
            (record) => record.id == _record.id,
            orElse: () => _record,
          );
        });
      }
      _message(
        profile == OpenSpoolProfile.u1
            ? 'Snapmaker-метка записана и проверена (${result.ntagType.label})'
            : 'OpenSpool-метка записана и проверена (${result.ntagType.label})',
      );
    } on NfcWaitCancelledException {
      // No error dialog on cancellation.
    } catch (e) {
      if (mounted) {
        _message(e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _exportOpenSpool() async {
    final os = _record.openspoolData;
    if (os == null) {
      return;
    }
    final language = context.read<AppState>().language;

    setState(() => _busy = true);
    try {
      final profile = _record.openspoolProfile ?? OpenSpoolProfile.standard;
      final bytes = OpenSpoolBinCodec.encode(
        os,
        profile: profile,
        tier: _record.openspoolTier ?? OpenSpoolTier.standard,
      );
      final safeName = _record.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
      final uri = await FilePicker.saveFile(
        dialogTitle: AppTranslations.translate(
          language,
          'Сохранить OpenSpool .bin',
        ),
        fileName: '$safeName.bin',
        bytes: bytes,
        mimeType: 'application/octet-stream',
      );
      if (mounted && uri != null) {
        _message('Файл сохранён');
      }
    } catch (e) {
      if (mounted) {
        _message('Не удалось экспортировать .bin: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _sendOpenSpool() async {
    final os = _record.openspoolData;
    if (os == null) {
      return;
    }
    await showSnapmakerSendDialog(
      context,
      SnapmakerTagPayload.fromOpenSpool(os),
    );
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: LText(text)));
  }

  String _formatDate(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.day)}.${two(date.month)}.${date.year} '
        '${two(date.hour)}:${two(date.minute)}';
  }
}
