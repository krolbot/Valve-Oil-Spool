import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';

import 'package:provider/provider.dart';

import '../../core/nfc/flutter_nfc_transport.dart';
import '../../core/nfc/nfc_service.dart';
import '../records/record_detail_page.dart';
import '../tag/tag_review.dart';
import '../snapmaker/snapmaker_settings_page.dart';
import '../../data/openspool/openspool_data.dart';
import '../../data/openspool/openspool_ntag.dart';
import '../../data/records/record_repository.dart';
import '../../data/snapmaker/snapmaker_models.dart';

import '../../services/openspool_tag_service.dart';
import '../../services/spoolman_fields.dart';
import '../../data/snapmaker/snapmaker_settings.dart';
import '../snapmaker/snapmaker_send_dialog.dart';
import '../nfc/nfc_wait_dialog.dart';
import '../widgets/alpha_picker_dialog.dart';
import '../widgets/color_picker_dialog.dart';

class NtagEditor extends StatefulWidget {
  const NtagEditor({
    required this.profile,
    this.initialData,
    this.expectedUid,
    super.key,
  });
  final OpenSpoolProfile profile;
  final OpenSpoolTagData? initialData;
  final String? expectedUid;
  @override
  State<NtagEditor> createState() => _NtagEditorState();
}

class _NtagEditorState extends State<NtagEditor> {
  late final TextEditingController _colorCtrl = TextEditingController(
    text: '#FFFFFF',
  );
  late final TextEditingController _minCtrl = TextEditingController(
    text: '190',
  );
  late final TextEditingController _maxCtrl = TextEditingController(
    text: '220',
  );
  late final TextEditingController _bedMinCtrl = TextEditingController(
    text: '50',
  );
  late final TextEditingController _bedMaxCtrl = TextEditingController(
    text: '60',
  );
  late final TextEditingController _alphaCtrl = TextEditingController(
    text: 'FF',
  );
  late final TextEditingController _weightCtrl = TextEditingController(
    text: '1000',
  );
  late final TextEditingController _diameterCtrl = TextEditingController(
    text: '1.75',
  );

  String _brand = 'Generic';
  String _material = 'PLA';
  String _subtype = 'Basic';
  String? _u1Id;
  OpenSpoolNtagType _ntagType = OpenSpoolNtagType.ntag215;
  bool _busy = false;
  String? _writeError;

  @override
  void initState() {
    super.initState();
    final data = widget.initialData;
    if (data == null) return;
    _u1Id = data.id;
    _ntagType = data.ntagType;
    _brand = data.brand ?? '';
    _material = data.type;
    _subtype = data.subtype ?? '';
    _colorCtrl.text = data.colorHex;
    _alphaCtrl.text = data.alpha ?? 'FF';
    _minCtrl.text = data.minTemp?.toString() ?? '';
    _maxCtrl.text = data.maxTemp?.toString() ?? '';
    _bedMinCtrl.text = data.bedMinTemp?.toString() ?? '';
    _bedMaxCtrl.text = data.bedMaxTemp?.toString() ?? '';
    _weightCtrl.text = data.weight?.toString() ?? '';
    _diameterCtrl.text = data.diameter?.toString() ?? '';
  }

  @override
  void dispose() {
    _colorCtrl.dispose();
    _minCtrl.dispose();
    _maxCtrl.dispose();
    _bedMinCtrl.dispose();
    _bedMaxCtrl.dispose();
    _alphaCtrl.dispose();
    _weightCtrl.dispose();
    _diameterCtrl.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final isU1 = profile == OpenSpoolProfile.u1;
    final tier = isU1 ? OpenSpoolTier.all : OpenSpoolTier.standard;
    final nfc = context.watch<NfcService>();
    final original = widget.initialData;
    if (original != null && original.additionalColorHexes.isNotEmpty) {
      return VoList(
        children: [
          NtagDetails(original, profile, OpenSpoolTier.all),
          const SizedBox(height: 16),
          const VoNotice(
            'Многоцветную метку нельзя менять в одноцветной форме. Сохраните исходную метку на телефоне для записи или экспорта.',
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () => _saveData(original, profile, OpenSpoolTier.all),
            icon: const Icon(Icons.save_outlined),
            label: const LText('Сохранить на телефоне'),
          ),
        ],
      );
    }
    final blocked = !context.watch<SnapmakerSettingsStore>().configured;
    final data = _buildData();
    final error = _validationError(isU1);
    final disabled = error != null || data == null || _busy;
    return VoList(
      children: [
        const Text('NTAG215 / 216'),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          key: ValueKey('os-material-$_material'),
          isExpanded: true,
          initialValue: _material,
          decoration: const InputDecoration(
            label: LText('Материал'),
            border: OutlineInputBorder(),
          ),
          items: {...openSpoolMaterials.map((v) => v.name), _material}
              .map(
                (material) =>
                    DropdownMenuItem(value: material, child: LText(material)),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) {
              _applyPreset(value);
            }
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: ValueKey('os-brand-$_brand'),
          isExpanded: true,
          initialValue: _brand,
          decoration: const InputDecoration(
            label: LText('Бренд'),
            border: OutlineInputBorder(),
          ),
          items: {...openSpoolManufacturers.map((v) => v.name), _brand}
              .map(
                (brand) => DropdownMenuItem(value: brand, child: LText(brand)),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() => _brand = value);
            }
          },
        ),
        if (isU1) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey('os-subtype-$_subtype'),
            isExpanded: true,
            initialValue: _subtype,
            decoration: const InputDecoration(
              label: LText('Подтип'),
              border: OutlineInputBorder(),
            ),
            items:
                [
                      ...openSpoolDefaultSubtypes,
                      if (!openSpoolDefaultSubtypes.contains(_subtype))
                        _subtype,
                    ]
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: LText(value.isEmpty ? 'Нет' : value),
                      ),
                    )
                    .toList(),
            onChanged: (value) {
              if (value != null) {
                setState(() => _subtype = value);
              }
            },
          ),
        ],
        const SizedBox(height: 12),
        SingleColorField(
          controller: _colorCtrl,
          enabled: !_busy,
          onChanged: _rebuild,
        ),
        const SizedBox(height: 16),
        ExpansionTile(
          title: LText(
            isU1 ? 'Температура и параметры катушки' : 'Температура сопла',
          ),
          tilePadding: EdgeInsets.zero,
          maintainState: true,
          children: [
            if (isU1)
              LText(
                'Температура сопла',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            const SizedBox(height: 12),
            VoFieldPair(
              first: _Field(
                controller: _minCtrl,
                label: 'Сопло min, °C',
                keyboardType: TextInputType.number,
                onChanged: _rebuild,
              ),
              second: _Field(
                controller: _maxCtrl,
                label: 'Сопло max, °C',
                keyboardType: TextInputType.number,
                onChanged: _rebuild,
              ),
            ),
            if (isU1) ...[
              const SizedBox(height: 12),
              _AlphaField(controller: _alphaCtrl, onTap: _pickAlpha),
              const SizedBox(height: 12),
              VoFieldPair(
                first: _Field(
                  controller: _bedMinCtrl,
                  label: 'Стол min, °C',
                  keyboardType: TextInputType.number,
                  onChanged: _rebuild,
                ),
                second: _Field(
                  controller: _bedMaxCtrl,
                  label: 'Стол max, °C',
                  keyboardType: TextInputType.number,
                  onChanged: _rebuild,
                ),
              ),
            ],
            if (isU1) ...[
              const SizedBox(height: 24),
              LText('Катушка', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 12),
              VoFieldPair(
                first: _Field(
                  controller: _weightCtrl,
                  label: 'Вес, г',
                  keyboardType: TextInputType.number,
                  onChanged: _rebuild,
                ),
                second: _Field(
                  controller: _diameterCtrl,
                  label: 'Диаметр, мм',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: _rebuild,
                ),
              ),
            ],
          ],
        ),

        const SizedBox(height: 16),
        if (error != null) ...[
          VoNotice(error, error: true),
          const SizedBox(height: 12),
        ],
        if (_writeError != null) ...[
          VoNotice(_writeError!, error: true),
          const SizedBox(height: 12),
        ],
        if (nfc.isAvailable)
          FilledButton.icon(
            onPressed: disabled || nfc.isBusy
                ? null
                : () => _write(data, profile, tier),
            icon: const Icon(Icons.nfc),
            label: const LText('Проверить и записать'),
          )
        else
          const VoNotice('NFC недоступен — чтение и запись метки выключены.'),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: disabled ? null : () => _saveData(data, profile, tier),
          icon: const Icon(Icons.save_outlined),
          label: const LText('Сохранить на телефоне'),
        ),
        if (isU1) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : blocked
                ? () => SnapmakerSettingsPage.open(context)
                : disabled
                ? null
                : () => _sendToU1(data),
            icon: const Icon(Icons.print_outlined),
            label: LText(
              blocked ? 'Настроить Snapmaker U1' : 'Отправить на U1',
            ),
          ),
          if (_u1Id != null)
            TextButton(
              onPressed: _busy ? null : _resetU1Form,
              child: const LText('Новая метка'),
            ),
        ],
      ],
    );
  }

  String? _validationError(bool u1) {
    for (final (min, max) in [
      (_minCtrl, _maxCtrl),
      if (u1) (_bedMinCtrl, _bedMaxCtrl),
    ]) {
      final low = _intOrNull(min.text);
      final high = _intOrNull(max.text);
      if ((min.text.trim().isNotEmpty && low == null) ||
          (max.text.trim().isNotEmpty && high == null) ||
          (low != null && high != null && low > high)) {
        return 'Проверьте диапазон температур.';
      }
    }
    if (!u1) return null;
    final diameter = _doubleOrNull(_diameterCtrl.text);
    if ((_intOrNull(_weightCtrl.text) ?? 0) <= 0 ||
        diameter == null ||
        !(diameter * 100).isFinite ||
        (diameter * 100).round() <= 0) {
      return 'Укажите вес и диаметр больше нуля.';
    }

    return null;
  }

  void _rebuild(String _) => setState(() {});

  Future<void> _pickAlpha() async {
    final selected = await showDialog<String>(
      context: context,
      builder: (_) => AlphaPickerDialog(selectedAlpha: _alphaCtrl.text),
    );
    if (selected != null && mounted) {
      setState(() => _alphaCtrl.text = selected);
    }
  }

  void _applyPreset(String name) {
    final preset = openSpoolMaterialByName(name);
    if (preset == null) {
      return;
    }
    setState(() {
      _material = preset.name;
      _minCtrl.text = '${preset.nozzleMin}';
      _maxCtrl.text = '${preset.nozzleMax}';
      _bedMinCtrl.text = '${preset.bedMin}';
      _bedMaxCtrl.text = '${preset.bedMax}';
    });
  }

  void _resetU1Form() {
    setState(() {
      _brand = 'Generic';
      _material = 'PLA';
      _subtype = 'Basic';
      _colorCtrl.text = '#FFFFFF';
      _minCtrl.text = '190';
      _maxCtrl.text = '220';
      _bedMinCtrl.text = '50';
      _bedMaxCtrl.text = '60';
      _alphaCtrl.text = 'FF';
      _weightCtrl.text = '1000';
      _diameterCtrl.text = '1.75';

      _u1Id = null;
      _ntagType = OpenSpoolNtagType.ntag215;
      _writeError = null;
    });
  }

  OpenSpoolTagData? _buildData() {
    final color = singleRgbHex(_colorCtrl.text);
    if (color == null) return null;
    return OpenSpoolTagData(
      brand: _brand,
      type: _material,
      subtype: _subtype.trim().isEmpty ? null : _subtype.trim(),
      colorHex: color,
      alpha: _alphaCtrl.text,
      minTemp: _intOrNull(_minCtrl.text),
      maxTemp: _intOrNull(_maxCtrl.text),
      bedMinTemp: _intOrNull(_bedMinCtrl.text),
      bedMaxTemp: _intOrNull(_bedMaxCtrl.text),
      weight: _intOrNull(_weightCtrl.text),
      diameter: _doubleOrNull(_diameterCtrl.text),

      id: _u1Id,
      ntagType: _ntagType,
      uid: widget.initialData?.uid,
    );
  }

  Future<void> _write(
    OpenSpoolTagData data,
    OpenSpoolProfile profile,
    OpenSpoolTier tier,
  ) async {
    if (profile == OpenSpoolProfile.u1 && (data.id?.trim().isEmpty ?? true)) {
      data = data.withId(newOpenSpoolTagId());
    }
    if (!await confirmTagWrite(
          context,
          TagFormat.ntag(profile),
          NtagDetails(data, profile, tier),
        ) ||
        !mounted) {
      return;
    }
    final refreshed = widget.expectedUid == null
        ? null
        : OpenSpoolTagData.fromJson(data.toJson(profile: profile, tier: tier))
              .withUid(widget.initialData?.uid);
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
        (operation) => OpenSpoolTagService(FlutterNfcTagTransport()).write(
          data,
          profile: profile,
          tier: tier,
          operation: operation,
          expectedUid: widget.expectedUid,
        ),
      );
      unawaited(showNfcWaitDialog(context, nfc));
      final result = await request;
      if (!mounted) {
        return;
      }
      setState(() {
        _ntagType = result.ntagType;
        _u1Id = result.data.id;
      });
      if (widget.expectedUid != null) {
        Navigator.pop(context, refreshed!.withNtagType(result.ntagType));
      } else {
        _showMessage(
          profile == OpenSpoolProfile.u1
              ? 'Snapmaker-метка записана и проверена (${result.ntagType.label})'
              : 'OpenSpool-метка записана и проверена (${result.ntagType.label})',
        );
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

  Future<void> _sendToU1(OpenSpoolTagData data) async {
    await showSnapmakerSendDialog(
      context,
      SnapmakerTagPayload.fromOpenSpool(data),
    );
  }

  Future<void> _saveData(
    OpenSpoolTagData data,
    OpenSpoolProfile profile,
    OpenSpoolTier tier,
  ) async {
    final repository = context.read<RecordRepository>();
    setState(() => _busy = true);

    try {
      final record = await repository.saveOpenSpool(
        data: data,
        profile: profile,
        tier: tier,
      );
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

  int? _intOrNull(String text) {
    final value = int.tryParse(text.trim());
    return value;
  }

  double? _doubleOrNull(String text) {
    return double.tryParse(text.trim().replaceAll(',', '.'));
  }
}

class _AlphaField extends StatelessWidget {
  const _AlphaField({required this.controller, required this.onTap});

  final TextEditingController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      readOnly: true,
      onTap: onTap,
      decoration: InputDecoration(
        label: const LText('Alpha'),
        hintText: 'FF',
        border: const OutlineInputBorder(),
        suffixIcon: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Center(
            widthFactor: 1,
            child: LText(controller.text.toUpperCase()),
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,

    this.keyboardType,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;

  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: onChanged,
      decoration: InputDecoration(
        label: LText(label),

        border: const OutlineInputBorder(),
      ),
    );
  }
}
