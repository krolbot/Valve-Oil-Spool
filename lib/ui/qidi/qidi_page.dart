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
import '../records/record_detail_page.dart';
import '../tag/tag_review.dart';

import '../../data/qidi/qidi_data.dart';
import '../../data/qidi/qidi_lists_store.dart';
import '../../data/records/record_repository.dart';
import '../../services/qidi_tag_service.dart';
import '../nfc/nfc_wait_dialog.dart';

class ClassicEditor extends StatefulWidget {
  const ClassicEditor({
    required this.format,
    this.spoolName,
    this.spoolColors,
    this.initialData,
    this.expectedUid,
    super.key,
  });
  final QidiTagFormat format;
  final String? spoolName;
  final List<String>? spoolColors;
  final QidiTagData? initialData;
  final String? expectedUid;
  @override
  State<ClassicEditor> createState() => _ClassicEditorState();
}

class _ClassicEditorState extends State<ClassicEditor> {
  bool _busy = false;
  String? _writeError;
  late QidiValveOilMaterial? _material = widget.initialData?.filamentId == null
      ? null
      : qidiValveOilById(widget.initialData!.filamentId!);
  late String? _name = widget.initialData?.filamentName ?? widget.spoolName;
  late List<String>? _colors =
      widget.initialData?.colors.map(qidiRgbHex).toList() ?? widget.spoolColors;
  late int? _materialId = widget.initialData?.materialId;
  late int? _colorId = widget.initialData?.colorId;
  late int? _manufacturerId = widget.initialData?.manufacturerId;
  bool get _fromExisting =>
      widget.initialData != null || widget.spoolColors != null;

  void _setColors(List<String> colors) {
    if (!_fromExisting) {
      context.read<AppState>().qidiValveOilColors = colors;
    } else {
      setState(() => _colors = colors);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final model = appState.qidiModel;
    final lists = context.watch<QidiListsStore>();
    final nfc = context.watch<NfcService>();
    final available = nfc.isAvailable;
    final nfcBusy = nfc.isBusy;
    final writeError = _writeError;
    if (widget.format == QidiTagFormat.valveOil) {
      return _valveOil(appState, available, nfcBusy);
    }
    if (!appState.legacyQidiEnabled) {
      return const VoList(
        children: [VoNotice('Включите «Старые метки QIDI» в настройках.')],
      );
    }
    if (!lists.isLoaded || lists.loadFailed) {
      return VoList(
        children: [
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
    final materials = lists.materialsFor(model);
    final selectedMaterialId =
        _materialId ??
        (lists
                .materialById(
                  appState.qidiMaterialId ?? materials.first.id,
                  model,
                )
                ?.id ??
            materials.first.id);
    final selectedMaterial = lists.materialById(selectedMaterialId, model);
    final selectedColor =
        qidiColorById(_colorId ?? appState.qidiColorId) ?? qidiColors.first;
    final selectedManufacturer =
        qidiManufacturerById(_manufacturerId ?? appState.qidiManufacturerId) ??
        qidiManufacturers.first;
    final preview = QidiTagData(
      materialId: selectedMaterialId,
      colorId: selectedColor.id,
      manufacturerId: selectedManufacturer.id,
      uid: widget.initialData?.uid,
    );

    return VoList(
      children: [
        const Text('MIFARE Classic 1K'),
        const SizedBox(height: 16),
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
            if (widget.initialData == null) {
              context.read<AppState>().qidiMaterialId = first.id;
            } else {
              setState(() => _materialId = first.id);
            }
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          key: ValueKey('material-${model.name}-$selectedMaterialId'),
          isExpanded: true,
          initialValue: selectedMaterialId,
          decoration: const InputDecoration(
            label: LText('Материал'),
            border: OutlineInputBorder(),
          ),
          items: [
            if (selectedMaterial == null)
              DropdownMenuItem(
                value: selectedMaterialId,
                child: LText('ID $selectedMaterialId'),
              ),
            ...materials.map(
              (material) => DropdownMenuItem(
                value: material.id,
                child: LText(
                  '${material.name}  ·  ${material.nozzleMin}–${material.nozzleMax} °C',
                ),
              ),
            ),
          ],
          onChanged: (value) {
            if (value != null) {
              if (widget.initialData == null) {
                context.read<AppState>().qidiMaterialId = value;
              } else {
                setState(() => _materialId = value);
              }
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
              if (widget.initialData == null) {
                context.read<AppState>().qidiColorId = value;
              } else {
                setState(() => _colorId = value);
              }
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
              if (widget.initialData == null) {
                context.read<AppState>().qidiManufacturerId = value;
              } else {
                setState(() => _manufacturerId = value);
              }
            }
          },
        ),
        const SizedBox(height: 16),
        ..._actions(preview, available && !nfcBusy, writeError),
      ],
    );
  }

  Widget _valveOil(AppState app, bool available, bool nfcBusy) {
    final fromSpool = _fromExisting;
    final material = fromSpool
        ? _material
        : qidiValveOilById(app.qidiValveOilId ?? 'QFA00') ??
              qidiValveOilCatalog.first;
    final name =
        (fromSpool ? _name : app.qidiValveOilName) ?? material?.name ?? '';
    final colors = (_colors ?? app.qidiValveOilColors)
        .map(qidiRgbFromHex)
        .toList();
    final nameValid = name.trim().isNotEmpty && utf8.encode(name).length <= 28;
    final preview = material == null || !nameValid
        ? null
        : QidiTagData.valveOil(
            filamentId: material.id,
            filamentName: name,
            colors: colors,
            uid: widget.initialData?.uid,
          );
    return VoList(
      children: [
        const Text('MIFARE Classic 1K'),
        const SizedBox(height: 16),
        const LText('Материал'),
        const SizedBox(height: 8),
        ValveOilMaterialPicker(
          selected: material,
          onChanged: (value) {
            if (fromSpool) {
              setState(() => _material = value);
            } else {
              app.qidiValveOilId = value.id;
              app.qidiValveOilName = value.name;
            }
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: ValueKey('valve-oil-name-${material?.id}'),
          initialValue: name,
          decoration: InputDecoration(
            label: const LText('Название на метке'),
            errorText: nameValid
                ? null
                : context.tr('Название должно занимать 1–28 байт UTF-8'),
          ),
          onChanged: (value) {
            if (fromSpool) {
              setState(() => _name = value);
            } else {
              app.qidiValveOilName = value;
            }
          },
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
                            _setColors(next);
                          },
                  ),
                if (colors.length > 1)
                  IconButton(
                    tooltip: context.tr('Удалить цвет'),
                    onPressed: _busy
                        ? null
                        : () => _setColors([
                            ...colors.take(index).map(qidiRgbHex),
                            ...colors.skip(index + 1).map(qidiRgbHex),
                          ]),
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
                : () => _setColors([...colors.map(qidiRgbHex), '#FFFFFF']),
            icon: const Icon(Icons.add),
            label: const LText('Добавить цвет'),
          ),
        ],
        const SizedBox(height: 20),
        ..._actions(preview, available && !nfcBusy, _writeError),
      ],
    );
  }

  List<Widget> _actions(QidiTagData? preview, bool online, String? error) => [
    if (online)
      FilledButton.icon(
        onPressed: _busy || preview == null ? null : () => _write(preview),
        icon: const Icon(Icons.nfc),
        label: const LText('Проверить и записать'),
      )
    else
      const VoNotice('NFC недоступен — чтение и запись метки выключены.'),
    if (error != null) VoNotice(error, error: true),
    const SizedBox(height: 8),
    OutlinedButton.icon(
      onPressed: _busy || preview == null ? null : () => _saveData(preview),
      icon: const Icon(Icons.save_outlined),
      label: const LText('Сохранить на телефоне'),
    ),
  ];
  Future<void> _editValveOilColor(int index, List<int> colors) async {
    final hex = await showDialog<String>(
      context: context,
      builder: (_) => ColorPickerDialog(selectedHex: qidiRgbHex(colors[index])),
    );
    if (hex == null || !mounted) return;
    final next = colors.map(qidiRgbHex).toList();
    next[index] = hex;
    _setColors(next);
  }

  Future<void> _write(QidiTagData data) async {
    final model = context.read<AppState>().qidiModel;
    if (!await confirmTagWrite(
          context,
          TagFormat.classic(data),
          ClassicDetails(data, model),
        ) ||
        !mounted) {
      return;
    }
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
        (operation) => QidiTagService(FlutterNfcTagTransport())
            .write(data, operation: operation, expectedUid: widget.expectedUid),
      );
      unawaited(showNfcWaitDialog(context, nfc));
      await request;
      if (!mounted) {
        return;
      }
      if (widget.expectedUid != null) {
        Navigator.pop(context, data);
      } else {
        _showMessage('Метка записана и проверена');
      }
    } on NfcWaitCancelledException {
      // No error dialog on cancellation.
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
      RecordDetailPage.afterSave(context, record);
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
