import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/l_text.dart';

import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../data/openspool/openspool_bin_codec.dart';
import '../../data/openspool/openspool_data.dart';
import '../../data/qidi/qidi_bin_codec.dart';
import '../../data/records/record_repository.dart';
import '../../data/records/tag_record.dart';
import '../../l10n/app_translations.dart';
import 'record_detail_page.dart';
import 'record_swatch.dart';
import '../tag/write_tag.dart';

class RecordsPage extends StatefulWidget {
  const RecordsPage({super.key});
  static Future<void> open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const LText('Сохранённые метки')),
        body: const SafeArea(top: false, child: RecordsPage()),
      ),
    ),
  );

  @override
  State<RecordsPage> createState() => _RecordsPageState();
}

class _RecordsPageState extends State<RecordsPage> {
  bool _importing = false;

  @override
  Widget build(BuildContext context) {
    return Consumer<RecordRepository>(
      builder: (context, repository, _) {
        if (!repository.isLoaded) {
          return const Center(child: CircularProgressIndicator());
        }

        if (repository.loadFailed) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const LText(
                    'Не удалось загрузить сохранённые метки. Файл не изменён.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: repository.retryLoad,
                    child: const LText('Повторить'),
                  ),
                ],
              ),
            ),
          );
        }
        final records = repository.records;
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          itemCount: records.isEmpty ? 2 : records.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return OutlinedButton.icon(
                onPressed: _importing ? null : () => _importBin(repository),
                icon: _importing
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.file_open_outlined),
                label: const LText('Импорт .bin'),
              );
            }
            if (records.isEmpty) {
              return Column(
                children: [
                  const SizedBox(height: 40),
                  const LText('Пока нет сохранённых меток'),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => startWrite(context),
                    child: const LText('Создать метку'),
                  ),
                ],
              );
            }
            final record = records[index - 1];
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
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
            );
          },
        );
      },
    );
  }

  Future<void> _importBin(RecordRepository repository) async {
    final appState = context.read<AppState>();
    final model = appState.qidiModel;
    final language = appState.language;
    setState(() => _importing = true);
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: AppTranslations.translate(language, 'Импорт .bin'),
        type: FileType.custom,
        allowedExtensions: const ['bin'],
      );
      if (picked == null) {
        return;
      }

      final bytes = await picked.xFile.readAsBytes();
      final TagRecord record;
      if (bytes.length == QidiBinCodec.dumpSize) {
        final data = QidiBinCodec.decode(bytes);
        record = await repository.saveQidi(model: model, data: data);
      } else if (OpenSpoolBinCodec.isSupportedDumpSize(bytes.length)) {
        final data = OpenSpoolBinCodec.decode(bytes);
        record = await repository.saveOpenSpool(
          data: data,
          profile: data.detectedProfile ?? OpenSpoolProfile.standard,
          tier: data.detectedTier ?? OpenSpoolTier.standard,
        );
      } else {
        throw ArgumentError(
          'Неподдерживаемый размер .bin: ${bytes.length}. '
          'Ожидается 1024 (QIDI), 540 (NTAG215) или 924 (NTAG216).',
        );
      }

      if (!mounted) {
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => RecordDetailPage(record: record),
        ),
      );
    } catch (e) {
      if (mounted) {
        _message('Не удалось импортировать .bin: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _importing = false);
      }
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: LText(text)));
  }
}
