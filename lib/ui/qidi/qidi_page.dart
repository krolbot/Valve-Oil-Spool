import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../widgets/color_picker_dialog.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';
import 'valve_oil_material_picker.dart';

import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../core/nfc/flutter_nfc_transport.dart';
import '../../core/nfc/nfc_service.dart';
import '../../core/nfc/nfc_tag_transport.dart';
import '../../core/utils/byte_utils.dart';
import '../../data/qidi/qidi_data.dart';
import '../../data/qidi/qidi_lists_store.dart';
import '../../data/records/record_repository.dart';
import '../../l10n/app_translations.dart';
import '../../services/qidi_tag_service.dart';
import '../nfc/nfc_wait_dialog.dart';

class QidiPage extends StatefulWidget {
  const QidiPage({this.transport, this.initialWrite = false, super.key});
  final bool initialWrite;
  final NfcTagTransport? transport;

  @override
  State<QidiPage> createState() => _QidiPageState();
}

class _QidiPageState extends State<QidiPage> {
  QidiTagData? _readData;
  bool _busy = false;
  String? _readError;
  String? _writeError;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final model = appState.qidiModel;
    final language = appState.language;
    final lists = context.watch<QidiListsStore>();
    final nfc = context.watch<NfcService>();
    final available = nfc.isAvailable;
    final nfcBusy = nfc.isBusy;
    final materials = lists.materialsFor(model);
    final selectedMaterial =
        lists.materialById(
          appState.qidiMaterialId ?? materials.first.id,
          model,
        ) ??
        materials.first;
    final selectedColor =
        qidiColorById(appState.qidiColorId) ?? qidiColors.first;
    final selectedManufacturer =
        qidiManufacturerById(appState.qidiManufacturerId) ??
        qidiManufacturers.first;
    final format = appState.qidiWriteFormat;
    final valveOilMaterial =
        qidiValveOilById(appState.qidiValveOilId ?? 'QFA00') ??
        qidiValveOilCatalog.first;
    final valveOilColors = appState.qidiValveOilColors
        .map(qidiRgbFromHex)
        .toList(growable: false);

    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialWrite ? 1 : 0,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(text: AppTranslations.translate(language, 'Читать')),
              Tab(text: AppTranslations.translate(language, 'Записать')),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildReadTab(model, lists, available, nfcBusy, _readError),
                _buildWriteTab(
                  model: model,
                  lists: lists,
                  materials: materials,
                  selectedMaterial: selectedMaterial,
                  selectedColor: selectedColor,
                  selectedManufacturer: selectedManufacturer,
                  format: format,
                  valveOilMaterial: valveOilMaterial,
                  valveOilColors: valveOilColors,
                  available: available,
                  nfcBusy: nfcBusy,
                  writeError: _writeError,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadTab(
    QidiPrinterModel model,
    QidiListsStore lists,
    bool available,
    bool nfcBusy,
    String? readError,
  ) {
    return VoList(
      children: [
        if (nfcBusy) ...[
          const VoNotice('Выполняется NFC-операция', busy: true),
          const SizedBox(height: 16),
        ],
        const _SectionTitle(
          title: 'Чтение метки',
          subtitle: 'Нажмите «Прочитать метку», затем приложите MIFARE Classic 1K к телефону.',
        ),
        if (!available) ...[
          const SizedBox(height: 12),
          const _HintCard(
            text: 'NFC недоступен — чтение и запись метки выключены.',
          ),
        ],
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _busy || !available || nfcBusy ? null : _read,
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.nfc),
          label: LText(_busy ? 'Читаю…' : 'Прочитать метку'),
        ),
        const SizedBox(height: 16),
        if (readError != null)
          _ErrorCard(message: readError)
        else if (_readData != null)
          _ReadResultCard(
            data: _readData!,
            model: model,
            lists: lists,
            saving: _busy,
            onSave: () => _saveData(_readData!),
          ),
      ],
    );
  }

  Widget _buildWriteTab({
    required QidiPrinterModel model,
    required QidiListsStore lists,
    required List<QidiMaterial> materials,
    required QidiMaterial selectedMaterial,
    required QidiColor selectedColor,
    required QidiManufacturer selectedManufacturer,
    required QidiTagFormat format,
    required QidiValveOilMaterial valveOilMaterial,
    required List<int> valveOilColors,
    required bool available,
    required bool nfcBusy,
    required String? writeError,
  }) {
    if (format == QidiTagFormat.valveOil) {
      return _buildValveOilWriteTab(
        material: valveOilMaterial,
        colors: valveOilColors,
        available: available,
        nfcBusy: nfcBusy,
        writeError: writeError,
      );
    }
    if (!lists.isLoaded || lists.loadFailed) {
      return VoList(
        children: [
          const _FormatSelector(selected: QidiTagFormat.legacy),
          const SizedBox(height: 16),
          if (!lists.isLoaded)
            const Center(child: CircularProgressIndicator())
          else ...[
            const LText('Не удалось загрузить QIDI CFG.'),
            TextButton(
              onPressed: lists.retryLoad,
              child: const LText('Повторить'),
            ),
          ],
        ],
      );
    }
    final preview = QidiTagData(
      materialId: selectedMaterial.id,
      colorId: selectedColor.id,
      manufacturerId: selectedManufacturer.id,
    );

    return VoList(
      children: [
        if (nfcBusy) ...[
          const VoNotice('Выполняется NFC-операция', busy: true),
          const SizedBox(height: 16),
        ],
        const _SectionTitle(
          title: 'Запись QIDI-метки',
          subtitle: 'Для стандартных меток QIDI с индексами материалов.',
        ),
        const SizedBox(height: 16),
        const _FormatSelector(selected: QidiTagFormat.legacy),
        if (!available) ...[
          const SizedBox(height: 12),
          const _HintCard(
            text: 'NFC недоступен — чтение и запись метки выключены.',
          ),
        ],
        if (lists.hasCfg) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Chip(
              avatar: const Icon(Icons.lock_outline, size: 18),
              label: LText(
                'CFG: ${lists.cfgName ?? 'импортированный список'} · '
                '${materials.length} материалов',
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        DropdownButtonFormField<QidiPrinterModel>(
          isExpanded: true,
          key: ValueKey('model-${model.name}'),
          initialValue: model,
          decoration: const InputDecoration(
            label: LText('Модель принтера'),
            border: OutlineInputBorder(),
          ),
          items: QidiPrinterModel.values
              .map(
                (value) =>
                    DropdownMenuItem(value: value, child: LText(value.label)),
              )
              .toList(),
          onChanged: (value) {
            if (value == null) {
              return;
            }
            context.read<AppState>().qidiModel = value;
            final first = lists.materialsFor(value).first;
            context.read<AppState>().qidiMaterialId = first.id;
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          key: ValueKey('material-${model.name}-${selectedMaterial.id}'),
          isExpanded: true,
          initialValue: selectedMaterial.id,
          decoration: const InputDecoration(
            label: LText('Материал'),
            border: OutlineInputBorder(),
          ),
          items: materials
              .map(
                (material) => DropdownMenuItem(
                  value: material.id,
                  child: LText(
                    '${material.name}  ·  ${material.nozzleMin}–${material.nozzleMax} °C',
                  ),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) {
              context.read<AppState>().qidiMaterialId = value;
            }
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          key: ValueKey('color-${selectedColor.id}'),
          isExpanded: true,
          initialValue: selectedColor.id,
          decoration: const InputDecoration(
            label: LText('Цвет'),
            border: OutlineInputBorder(),
          ),
          items: qidiColors
              .map(
                (color) => DropdownMenuItem(
                  value: color.id,
                  child: Row(
                    children: [
                      _ColorDot(color: color),
                      const SizedBox(width: 10),
                      Expanded(child: LText('${color.name}  ·  ${color.id}')),
                    ],
                  ),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) {
              context.read<AppState>().qidiColorId = value;
            }
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          key: ValueKey('manufacturer-${selectedManufacturer.id}'),
          isExpanded: true,
          initialValue: selectedManufacturer.id,
          decoration: const InputDecoration(
            label: LText('Производитель'),
            border: OutlineInputBorder(),
          ),
          items: qidiManufacturers
              .map(
                (manufacturer) => DropdownMenuItem(
                  value: manufacturer.id,
                  child: LText('${manufacturer.name}  ·  ${manufacturer.id}'),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) {
              context.read<AppState>().qidiManufacturerId = value;
            }
          },
        ),
        const SizedBox(height: 16),
        _PreviewCard(data: preview),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _busy || !available || nfcBusy
              ? null
              : () => _write(preview),
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.nfc),
          label: LText(_busy ? 'Записываю…' : 'Записать метку'),
        ),
        if (writeError != null) ...[
          const SizedBox(height: 12),
          _ErrorCard(message: writeError),
        ],
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _saveData(preview),
          icon: const Icon(Icons.save_outlined),
          label: const LText('Сохранить в данные'),
        ),
      ],
    );
  }

  Widget _buildValveOilWriteTab({
    required QidiValveOilMaterial material,
    required List<int> colors,
    required bool available,
    required bool nfcBusy,
    required String? writeError,
  }) {
    final name = context.watch<AppState>().qidiValveOilName ?? material.name;
    final nameValid = name.isNotEmpty && utf8.encode(name).length <= 28;
    final preview = QidiTagData.valveOil(
      filamentId: material.id,
      filamentName: name,
      colors: colors,
    );
    return VoList(
      children: [
        if (nfcBusy) ...[
          const VoNotice('Выполняется NFC-операция', busy: true),
          const SizedBox(height: 16),
        ],
        const _SectionTitle(
          title: 'Запись Valve Oil',
          subtitle: 'Для принтеров с Valve Oil.',
        ),
        const SizedBox(height: 16),
        if (context.watch<AppState>().legacyQidiEnabled)
          const _FormatSelector(selected: QidiTagFormat.valveOil),
        if (!available) ...[
          const SizedBox(height: 12),
          const _HintCard(
            text: 'NFC недоступен — чтение и запись метки выключены.',
          ),
        ],
        const SizedBox(height: 20),
        const LText('Материал'),
        const SizedBox(height: 8),
        ValveOilMaterialPicker(
          selected: material,
          onChanged: (value) {
            final app = context.read<AppState>();
            app.qidiValveOilId = value.id;
            app.qidiValveOilName = value.name;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: ValueKey('valve-oil-name-${material.id}'),
          initialValue: name,
          decoration: InputDecoration(
            label: const LText('Название на метке'),
            errorText: nameValid
                ? null
                : context.tr('Название должно занимать 1–28 байт UTF-8'),
          ),
          onChanged: (value) =>
              context.read<AppState>().qidiValveOilName = value,
        ),
        const SizedBox(height: 16),
        const LText('Цвета (до 4)'),
        const SizedBox(height: 8),
        for (var index = 0; index < colors.length; index++) ...[
          OutlinedButton(
            key: index == 0
                ? const ValueKey('valve-oil-color-picker')
                : ValueKey('valve-oil-color-picker-$index'),
            onPressed: _busy ? null : () => _editValveOilColor(index, colors),
            child: Row(
              children: [
                _RgbDot(color: colors[index]),
                const SizedBox(width: 12),
                Expanded(child: LText(qidiRgbHex(colors[index]))),
                if (index > 0)
                  IconButton(
                    tooltip: context.tr('Переместить цвет вверх'),
                    icon: const Icon(Icons.arrow_upward),
                    onPressed: _busy
                        ? null
                        : () {
                            final next = colors.map(qidiRgbHex).toList();
                            final previous = next[index - 1];
                            next[index - 1] = next[index];
                            next[index] = previous;
                            context.read<AppState>().qidiValveOilColors = next;
                          },
                  ),
                if (colors.length > 1)
                  IconButton(
                    tooltip: context.tr('Удалить цвет'),
                    onPressed: _busy
                        ? null
                        : () => context.read<AppState>().qidiValveOilColors = [
                            ...colors.take(index).map(qidiRgbHex),
                            ...colors.skip(index + 1).map(qidiRgbHex),
                          ],
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                const Icon(Icons.colorize_outlined),
              ],
            ),
          ),
          if (index + 1 < colors.length) const SizedBox(height: 8),
        ],
        if (colors.length < 4) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('valve-oil-add-color'),
            onPressed: _busy
                ? null
                : () => context.read<AppState>().qidiValveOilColors = [
                    ...colors.map(qidiRgbHex),
                    '#FFFFFF',
                  ],
            icon: const Icon(Icons.add),
            label: const LText('Добавить цвет'),
          ),
        ],
        const SizedBox(height: 16),
        VoTechnical(
          title: 'Предпросмотр блока 4',
          text: bytesToHexSpace(preview.toBlock()),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: !nameValid || _busy || !available || nfcBusy
              ? null
              : () => _write(preview),
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.nfc),
          label: LText(_busy ? 'Записываю…' : 'Записать метку'),
        ),
        if (writeError != null) ...[
          const SizedBox(height: 12),
          _ErrorCard(message: writeError),
        ],
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: !nameValid || _busy ? null : () => _saveData(preview),
          icon: const Icon(Icons.save_outlined),
          label: const LText('Сохранить в данные'),
        ),
      ],
    );
  }

  Future<void> _editValveOilColor(int index, List<int> colors) async {
    final hex = await showDialog<String>(
      context: context,
      builder: (_) => ColorPickerDialog(selectedHex: qidiRgbHex(colors[index])),
    );
    if (hex == null || !mounted) return;
    final next = colors.map(qidiRgbHex).toList();
    next[index] = hex;
    context.read<AppState>().qidiValveOilColors = next;
  }

  Future<void> _read() async {
    final nfc = context.read<NfcService>();
    if (!nfc.isAvailable) {
      setState(() => _readError = 'NFC недоступен.');
      return;
    }

    setState(() {
      _busy = true;
      _readError = null;
      _readData = null;
    });

    try {
      final request = nfc.runExclusive(
        (operation) =>
            QidiTagService(widget.transport ?? FlutterNfcTagTransport())
                .read(operation),
      );
      unawaited(showNfcWaitDialog(context, nfc));
      final data = await request;
      if (!mounted) {
        return;
      }
      setState(() => _readData = data);
      _showMessage('Метка прочитана');
    } on NfcWaitCancelledException {
      // Waiting was cancelled before a tag was detected.
    } catch (e) {
      if (mounted) {
        setState(() => _readError = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _write(QidiTagData data) async {
    if (!context.read<AppState>().canWriteQidi(data)) {
      setState(
        () => _writeError = 'Включите «Старые метки QIDI» в настройках.',
      );
      return;
    }
    final nfc = context.read<NfcService>();
    if (!nfc.isAvailable) {
      setState(() => _writeError = 'NFC недоступен.');
      return;
    }

    setState(() {
      _busy = true;
      _writeError = null;
    });

    try {
      final request = nfc.runExclusive(
        (operation) =>
            QidiTagService(widget.transport ?? FlutterNfcTagTransport())
                .write(data, operation),
      );
      unawaited(showNfcWaitDialog(context, nfc));
      await request;
      if (!mounted) {
        return;
      }
      setState(() => _readData = data);
      _showMessage('Метка записана и проверена');
    } on NfcWaitCancelledException {
      // Waiting was cancelled before a tag was detected.
    } catch (e) {
      if (mounted) {
        setState(() => _writeError = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _saveData(QidiTagData data) async {
    final repository = context.read<RecordRepository>();
    final model = context.read<AppState>().qidiModel;
    setState(() => _busy = true);

    try {
      final record = await repository.saveQidi(model: model, data: data);
      if (!mounted) {
        return;
      }
      _showMessage('Сохранено: ${record.name}');
    } catch (e) {
      if (mounted) {
        _showMessage('Не удалось сохранить запись: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: LText(text)));
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LText(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        LText(subtitle, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _ReadResultCard extends StatelessWidget {
  const _ReadResultCard({
    required this.data,
    required this.model,
    required this.lists,
    required this.saving,
    required this.onSave,
  });

  final QidiTagData data;
  final QidiPrinterModel model;
  final QidiListsStore lists;
  final bool saving;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final material = lists.materialById(data.materialId, model);
    final color = qidiColorById(data.colorId);
    final manufacturer = qidiManufacturerById(data.manufacturerId);
    final valveOil = data.isValveOil;
    final valveOilMaterial = data.filamentId == null
        ? null
        : qidiValveOilById(data.filamentId!);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LText(
              'Данные метки',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            _InfoRow(
              label: 'Материал',
              value: valveOil
                  ? data.displayMaterial()
                  : material?.name ?? 'ID ${data.materialId} (неизвестно)',
            ),
            _InfoRow(
              label: valveOil ? 'Бренд' : 'Цвет',
              value: valveOil
                  ? valveOilMaterial?.brand ?? 'Valve Oil'
                  : color == null
                  ? 'ID ${data.colorId} (неизвестно)'
                  : '${color.name} (ID ${color.id})',
              leading: valveOil
                  ? null
                  : color == null
                  ? null
                  : _ColorDot(color: color),
            ),
            if (valveOil)
              _InfoRow(
                label: 'Цвет',
                value: data.colors.map(qidiRgbHex).join(', '),
                leading: data.colors.isEmpty
                    ? null
                    : _RgbDot(color: data.colors.first),
              )
            else
              _InfoRow(
                label: 'Производитель',
                value:
                    manufacturer?.name ??
                    'ID ${data.manufacturerId} (неизвестно)',
              ),
            const Divider(height: 24),
            ExpansionTile(
              title: const LText('Блок 4'),
              children: [
                SelectableText(
                  bytesToHexSpace(data.rawBlock ?? data.toBlock()),
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: saving ? null : onSave,
                icon: const Icon(Icons.save_outlined),
                label: const LText('Сохранить в данные'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.leading});

  final String label;
  final String value;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return VoDataRow(label: label, value: value, leading: leading);
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.data});

  final QidiTagData data;

  @override
  Widget build(BuildContext context) {
    return VoTechnical(
      title: 'Предпросмотр блока 4',
      text: bytesToHexSpace(data.toBlock()),
    );
  }
}

class _FormatSelector extends StatelessWidget {
  const _FormatSelector({required this.selected});
  final QidiTagFormat selected;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: SegmentedButton<QidiTagFormat>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(
          value: QidiTagFormat.valveOil,
          icon: Icon(Icons.oil_barrel_outlined),
          label: LText('Valve Oil'),
        ),
        ButtonSegment(
          value: QidiTagFormat.legacy,
          icon: Icon(Icons.history),
          label: LText('QIDI legacy'),
        ),
      ],
      selected: {selected},
      onSelectionChanged: (value) =>
          context.read<AppState>().qidiWriteFormat = value.first,
    ),
  );
}

class _RgbDot extends StatelessWidget {
  const _RgbDot({required this.color});

  final int color;
  static const double size = 18;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Color(0xFF000000 | color),
        shape: BoxShape.circle,
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color});

  final QidiColor color;

  @override
  Widget build(BuildContext context) {
    final value = int.parse(color.hex.substring(1), radix: 16) | 0xFF000000;
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: Color(value),
        shape: BoxShape.circle,
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
    );
  }
}

class _HintCard extends StatelessWidget {
  const _HintCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.info_outline),
            const SizedBox(width: 12),
            Expanded(child: LText(text)),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: LText(
          message,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onErrorContainer,
          ),
        ),
      ),
    );
  }
}
