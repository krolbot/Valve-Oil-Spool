import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../core/nfc/flutter_nfc_transport.dart';
import '../../core/nfc/nfc_service.dart';
import '../../core/nfc/nfc_tag_transport.dart';
import '../../data/openspool/openspool_data.dart';
import '../../data/openspool/openspool_ntag.dart';
import '../../data/records/record_repository.dart';
import '../../data/snapmaker/snapmaker_models.dart';
import '../../data/snapmaker/snapmaker_settings.dart';
import '../../services/tag_scan.dart';
import '../../services/spoolman_client.dart';
import '../../services/spoolman_import_draft.dart';
import '../nfc/nfc_wait_dialog.dart';
import '../records/record_detail_page.dart';
import '../snapmaker/snapmaker_settings_page.dart';
import '../snapmaker/snapmaker_send_dialog.dart';
import '../spoolman/spoolman_page.dart';
import '../spoolman/spoolman_connection.dart';
import '../spoolman/spoolman_import_page.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';
import 'tag_review.dart';
import 'write_tag.dart';

Future<TagScan?> _scan(BuildContext context) async {
  final nfc = context.read<NfcService>();
  if (nfc.isBusy || !nfc.isAvailable) return null;
  final request = nfc.runExclusive(
    (operation) => TagScan.read(FlutterNfcTagTransport(), operation),
  );
  final dialog = showNfcWaitDialog(context, nfc);
  try {
    return await request;
  } on NfcWaitCancelledException {
    return null;
  } on NfcTagException catch (error) {
    return UnreadableTag(null, error.message);
  } catch (_) {
    return const UnreadableTag(
      null,
      'Не удалось начать чтение. Проверьте NFC и повторите.',
    );
  } finally {
    await dialog;
  }
}

Future<void> readTag(BuildContext context) async {
  final scan = await _scan(context);
  if (!context.mounted) return;
  await _showResult(context, scan);
}

Future<void> readDiscoveredTag(BuildContext context, NFCTag tag) async {
  final nfc = context.read<NfcService>();
  if (nfc.isBusy) {
    await completeDiscoveredTag();
    return;
  }
  final transport = FlutterNfcTagTransport();
  final info = FlutterNfcTagTransport.tagInfo(tag);
  TagScan scan;
  try {
    try {
      scan = await nfc.runExclusive((operation) {
        operation.tagDetected();
        return TagScan.readDetected(transport, info);
      });
    } catch (_) {
      scan = UnreadableTag(
        info.spoolUid,
        'Не удалось прочитать данные. Держите метку у телефона до окончания чтения.',
      );
    }
  } finally {
    await completeDiscoveredTag();
  }
  if (!context.mounted) return;
  await _showResult(context, scan);
}

Future<void> completeDiscoveredTag() async {
  if (Platform.isAndroid) {
    const channel = MethodChannel('io.github.krolbot.vospool/nfc');
    await channel.invokeMethod<void>('completeDiscovery');
  }
}

Future<void> _showResult(BuildContext context, TagScan? scan) async {
  if (scan == null ||
      !context.mounted ||
      ModalRoute.isCurrentOf(context) != true) {
    return;
  }
  final read = _AcceptedScan(scan, context.read<AppState>().moonrakerUrl);
  await Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => _ScanResult(read)),
  );
}

class _AcceptedScan {
  _AcceptedScan(this.scan, this.url);

  final TagScan scan;
  final String url;
  Future<Map<String, dynamic>>? _report;

  Future<Map<String, dynamic>>? get report =>
      scan.uid == null || url.isEmpty ? null : _report ??= _sendReport(url);

  Future<Map<String, dynamic>> _sendReport(String url) async {
    final key = await SpoolmanConnection.savedKey(url);
    final client = SpoolmanClient(baseUrl: url, apiKey: key);
    try {
      final format = switch (scan) {
        ClassicScan(:final data) => data.isValveOil ? 'valve_oil' : 'qidi',
        NtagScan(:final data) =>
          data.detectedProfile == OpenSpoolProfile.u1
              ? 'snapmaker_u1'
              : 'openspool',
        UnreadableTag() => 'unknown',
      };
      return await client.reportScan(scan.uid!, format);
    } finally {
      client.close();
    }
  }
}

class _ScanResult extends StatefulWidget {
  const _ScanResult(this.read);
  final _AcceptedScan read;
  @override
  State<_ScanResult> createState() => _ScanResultState();
}

class _ScanResultState extends State<_ScanResult> {
  late _AcceptedScan _read = widget.read;
  late TagScan scan = widget.read.scan;
  bool saving = false;
  String? _readerStatus;
  int? _matchedSpool;
  int? _matchedFilament;
  int _readRevision = 0;

  @override
  void initState() {
    super.initState();
    _showReport();
  }

  Future<void> _showReport() async {
    final report = _read.report;
    if (report == null) return;
    final generation = ++_readRevision;
    try {
      final result = await report;
      if (!mounted || generation != _readRevision) return;
      setState(() {
        _matchedSpool = result['matched_spool_id'] as int?;
        _matchedFilament = result['matched_filament_id'] as int?;
        _readerStatus =
            '${context.tr('Считыватель Spoolman')}: ${result['reader_id']}';
      });
    } catch (error) {
      if (mounted && generation == _readRevision) {
        setState(
          () => _readerStatus = error is SpoolmanException
              ? error.message
              : 'Не удалось передать чтение в Spoolman.',
        );
      }
    }
  }

  @override
  void dispose() {
    _readRevision++;
    super.dispose();
  }

  Future<void> _save() async {
    final store = context.read<RecordRepository>();
    final model = context.read<AppState>().qidiModel;
    setState(() => saving = true);
    try {
      final record = await switch (scan) {
        ClassicScan(:final data) => store.saveQidi(model: model, data: data),
        NtagScan(:final data) => store.saveOpenSpool(
          data: data,
          profile: data.detectedProfile ?? OpenSpoolProfile.standard,
          tier: data.detectedTier ?? OpenSpoolTier.standard,
        ),
        UnreadableTag() => throw StateError('No tag data'),
      };
      if (mounted) RecordDetailPage.afterSave(context, record, uid: scan.uid);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: LText('Не удалось сохранить запись: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _editAndWrite() async {
    final updated = await startWrite(context, scan: scan);
    if (updated == null || !mounted) return;
    setState(() => scan = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: LText('Метка записана и проверена')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nfc = context.watch<NfcService>();
    final model = context.watch<AppState>().qidiModel;
    final uid = scan.uid;
    final os = scan is NtagScan ? (scan as NtagScan).data : null;
    final profile = os?.detectedProfile ?? OpenSpoolProfile.standard;
    final draft = SpoolmanImportDraft.fromScan(scan, model);
    final format = switch (scan) {
      ClassicScan(:final data) => TagFormat.classic(data),
      NtagScan() => TagFormat.ntag(profile),
      UnreadableTag() => null,
    };
    final blocked = !context.watch<SnapmakerSettingsStore>().configured;
    return Scaffold(
      appBar: AppBar(title: LText(format?.label ?? 'Чтение метки')),
      body: SafeArea(
        top: false,
        child: VoList(
          key: ObjectKey(scan),
          children: [
            if (uid != null) ...[
              SelectableText(
                '${os == null ? '' : '${os.ntagType.label} · '}UID $uid',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
            ],
            if (scan case ClassicScan(:final data)) ClassicDetails(data, model),
            if (os != null)
              NtagDetails(
                os,
                profile,
                os.detectedTier ?? OpenSpoolTier.standard,
              ),
            if (scan case UnreadableTag(:final message))
              VoNotice(message, error: true),
            if (_readerStatus != null) ...[
              const SizedBox(height: 12),
              VoNotice(_readerStatus!),
            ],
            if (_matchedSpool != null) ...[
              const SizedBox(height: 12),
              VoNotice('Метка уже связана с катушкой #$_matchedSpool.'),
            ],
            if (_matchedFilament != null) ...[
              const SizedBox(height: 12),
              VoNotice('Метка связана с филаментом #$_matchedFilament.'),
            ],
            const SizedBox(height: 20),
            if (format != null) ...[
              FilledButton.icon(
                onPressed: saving ? null : _editAndWrite,
                icon: const Icon(Icons.edit_outlined),
                label: const LText('Изменить и записать'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: saving ? null : _save,
                icon: const Icon(Icons.save_outlined),
                label: const LText('Сохранить на телефоне'),
              ),
              const SizedBox(height: 8),
            ],
            if (uid != null) ...[
              if (draft != null &&
                  _matchedSpool == null &&
                  _matchedFilament == null) ...[
                FilledButton.icon(
                  onPressed: saving
                      ? null
                      : () => SpoolmanImportPage.open(context, draft),
                  icon: const Icon(Icons.add_circle_outline),
                  label: const LText('Добавить катушку в Spoolman'),
                ),
                const SizedBox(height: 8),
              ],
              OutlinedButton.icon(
                onPressed: saving
                    ? null
                    : () => SpoolmanPage.open(context, uid: uid),
                icon: const Icon(Icons.search),
                label: const LText('Найти катушку в Spoolman'),
              ),
              const SizedBox(height: 8),
            ],
            if (os != null && profile == OpenSpoolProfile.u1)
              OutlinedButton.icon(
                onPressed: saving
                    ? null
                    : blocked
                    ? () => SnapmakerSettingsPage.open(context)
                    : () => showSnapmakerSendDialog(
                        context,
                        SnapmakerTagPayload.fromOpenSpool(os),
                      ),
                icon: const Icon(Icons.print_outlined),
                label: LText(
                  blocked ? 'Настроить Snapmaker U1' : 'Отправить на U1',
                ),
              ),
            if (format == null && uid != null)
              OutlinedButton(
                onPressed: () => startWrite(context),
                child: const LText('Записать метку'),
              ),
            TextButton.icon(
              onPressed: saving || nfc.isBusy || !nfc.isAvailable
                  ? null
                  : () async {
                      final next = await _scan(context);
                      if (next != null && mounted) {
                        _readRevision++;
                        setState(() {
                          scan = next;
                          _read = _AcceptedScan(
                            next,
                            context.read<AppState>().moonrakerUrl,
                          );
                          _readerStatus = null;
                          _matchedSpool = null;
                          _matchedFilament = null;
                        });
                        _showReport();
                      }
                    },
              icon: const Icon(Icons.nfc),
              label: LText(
                format == null ? 'Повторить' : 'Прочитать другую метку',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
