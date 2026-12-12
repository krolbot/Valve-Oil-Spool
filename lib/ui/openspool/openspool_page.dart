import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';

import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../core/nfc/flutter_nfc_transport.dart';
import '../../core/nfc/nfc_service.dart';
import '../../core/nfc/nfc_tag_transport.dart';
import '../../data/openspool/openspool_data.dart';
import '../../data/openspool/openspool_ntag.dart';
import '../../data/records/record_repository.dart';
import '../../data/snapmaker/snapmaker_models.dart';
import '../../l10n/app_translations.dart';
import '../../services/openspool_tag_service.dart';
import '../../services/snapmaker_status_service.dart';
import '../snapmaker/snapmaker_send_dialog.dart';
import '../nfc/nfc_wait_dialog.dart';
import '../widgets/alpha_picker_dialog.dart';
import '../widgets/color_picker_dialog.dart';

class OpenSpoolPage extends StatefulWidget {
  const OpenSpoolPage({this.transport, this.initialData, super.key});
  final OpenSpoolTagData? initialData;
  final NfcTagTransport? transport;

  @override
  State<OpenSpoolPage> createState() => _OpenSpoolPageState();
}

class _OpenSpoolPageState extends State<OpenSpoolPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 2,
    vsync: this,
    initialIndex: widget.initialData == null ? 0 : 1,
  );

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
  late final TextEditingController _extraCtrl = TextEditingController();

  String _brand = 'Generic';
  String _material = 'PLA';
  String _subtype = 'Basic';
  String? _u1Id;
  OpenSpoolTagData? _readData;
  OpenSpoolNtagType _ntagType = OpenSpoolNtagType.ntag215;
  bool _busy = false;
  String? _readError;
  String? _writeError;

  @override
  void initState() {
    super.initState();
    final data = widget.initialData;
    if (data == null) return;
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
    _extraCtrl.text = data.additionalColorHexes.join(', ');
  }

  @override
  void dispose() {
    _tabController.dispose();
    _colorCtrl.dispose();
    _minCtrl.dispose();
    _maxCtrl.dispose();
    _bedMinCtrl.dispose();
    _bedMaxCtrl.dispose();
    _alphaCtrl.dispose();
    _weightCtrl.dispose();
    _diameterCtrl.dispose();
    _extraCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final profile = appState.openspoolProfile;
    final tier = appState.openspoolTier;
    final language = appState.language;
    final nfc = context.watch<NfcService>();
    final available = nfc.isAvailable;
    final nfcBusy = nfc.isBusy;
    final snapmaker = context.watch<SnapmakerStatusService>();
    final snapmakerBlocked = snapmaker.isBlocked;
    final snapmakerHint = snapmaker.status == SnapmakerStatus.unknown
        ? 'Snapmaker не проверен — откройте Настройки → Snapmaker U1 и нажмите «Проверить».'
        : 'Snapmaker недоступен — проверьте подключение в Настройках.';

    return Column(
      children: [
        TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: AppTranslations.translate(language, 'Читать')),
            Tab(text: AppTranslations.translate(language, 'Записать')),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildReadTab(
                profile,
                available,
                nfcBusy,
                snapmakerBlocked,
                snapmakerHint,
                _readError,
              ),
              _buildWriteTab(
                profile,
                tier,
                available,
                nfcBusy,
                snapmakerBlocked,
                snapmakerHint,
                _writeError,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReadTab(
    OpenSpoolProfile profile,
    bool available,
    bool nfcBusy,
    bool snapmakerBlocked,
    String snapmakerHint,
    String? readError,
  ) {
    return VoList(
      children: [
        if (nfcBusy) ...[
          const VoNotice('Выполняется NFC-операция', busy: true),
          const SizedBox(height: 16),
        ],
        _SectionTitle(
          title: profile == OpenSpoolProfile.u1
              ? 'Чтение Snapmaker U1'
              : 'Чтение OpenSpool',
          subtitle: 'Нажмите «Прочитать метку», затем приложите NTAG215 или NTAG216 к телефону. NTAG213 не поддерживается.',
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
            profile: profile,
            saving: _busy,
            onSave: () => _saveData(
              _readData!,
              _readData!.detectedProfile,
              _readData!.detectedTier,
            ),
            onSend: () => _sendToU1(_readData!),
            showSend: profile == OpenSpoolProfile.u1,
            sendEnabled: !snapmakerBlocked,
            sendHint: snapmakerBlocked ? snapmakerHint : null,
          ),
      ],
    );
  }

  Widget _buildWriteTab(
    OpenSpoolProfile profile,
    OpenSpoolTier tier,
    bool available,
    bool nfcBusy,
    bool snapmakerBlocked,
    String snapmakerHint,
    String? writeError,
  ) {
    final isU1 = profile == OpenSpoolProfile.u1;
    final showPhysicals = isU1;
    final showAdditionalColors = isU1 && tier == OpenSpoolTier.all;
    final data = _buildData();

    return VoList(
      children: [
        if (nfcBusy) ...[
          const VoNotice('Выполняется NFC-операция', busy: true),
          const SizedBox(height: 16),
        ],
        _SectionTitle(
          title: profile == OpenSpoolProfile.u1
              ? 'Запись Snapmaker U1'
              : 'Запись OpenSpool',
          subtitle: 'NTAG215 или NTAG216. NTAG213 не поддерживается.',
        ),
        if (!available) ...[
          const SizedBox(height: 12),
          const _HintCard(
            text:
                'NFC недоступен — чтение и запись метки выключены. '
                'Сохранение и отправка на U1 работают.',
          ),
        ],
        if (isU1)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _busy ? null : _resetU1Form,
              icon: const Icon(Icons.add_circle_outline),
              label: const LText('Новая метка'),
            ),
          ),
        const SizedBox(height: 12),
        DropdownButtonFormField<OpenSpoolTier>(
          isExpanded: true,
          key: ValueKey('os-tier-${profile.name}-${tier.name}'),
          initialValue: tier,
          decoration: const InputDecoration(
            label: LText('Версия данных'),
            border: OutlineInputBorder(),
          ),
          items:
              (isU1
                      ? const [OpenSpoolTier.standard, OpenSpoolTier.all]
                      : const [OpenSpoolTier.basic, OpenSpoolTier.standard])
                  .map(
                    (value) => DropdownMenuItem(
                      value: value,
                      child: LText(_tierLabel(value)),
                    ),
                  )
                  .toList(),
          onChanged: (value) {
            if (value != null) {
              context.read<AppState>().openspoolTier = value;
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
        const SizedBox(height: 12),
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
        _ColorField(controller: _colorCtrl, onTap: _pickColor),
        const SizedBox(height: 12),
        const SizedBox(height: 12),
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
        if (showPhysicals) ...[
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
        if (showAdditionalColors) ...[
          const SizedBox(height: 12),
          _Field(
            controller: _extraCtrl,
            label: 'Доп. цвета через запятую',
            hint: '#FFFFFF, #000000',
            onChanged: _rebuild,
          ),
        ],
        const SizedBox(height: 16),
        _PreviewCard(data: data, profile: profile, tier: tier),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _busy || !available || nfcBusy
              ? null
              : () => _write(data, profile, tier),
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
        if (isU1) ...[
          OutlinedButton.icon(
            onPressed: _busy || snapmakerBlocked ? null : () => _sendToU1(data),
            icon: const Icon(Icons.print_outlined),
            label: const LText('Отправить на U1'),
          ),
          if (snapmakerBlocked) ...[
            const SizedBox(height: 4),
            LText(snapmakerHint, style: const TextStyle(fontSize: 12)),
          ],
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _saveData(data, profile, tier),
          icon: const Icon(Icons.save_outlined),
          label: const LText('Сохранить в данные'),
        ),
      ],
    );
  }

  void _rebuild(String _) => setState(() {});

  Future<void> _pickColor() async {
    final selected = await showDialog<String>(
      context: context,
      builder: (_) => ColorPickerDialog(selectedHex: _colorCtrl.text),
    );
    if (selected != null && mounted) {
      setState(() => _colorCtrl.text = selected);
    }
  }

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
      _extraCtrl.text = '';
      _u1Id = null;
      _ntagType = OpenSpoolNtagType.ntag215;
      _readData = null;
      _readError = null;
      _writeError = null;
    });
  }

  OpenSpoolTagData _buildData() {
    return OpenSpoolTagData(
      brand: _brand,
      type: _material,
      subtype: _subtype.trim().isEmpty ? null : _subtype.trim(),
      colorHex: normalizeHexColor(_colorCtrl.text),
      alpha: _alphaCtrl.text,
      minTemp: _intOrNull(_minCtrl.text),
      maxTemp: _intOrNull(_maxCtrl.text),
      bedMinTemp: _intOrNull(_bedMinCtrl.text),
      bedMaxTemp: _intOrNull(_bedMaxCtrl.text),
      weight: _intOrNull(_weightCtrl.text),
      diameter: _doubleOrNull(_diameterCtrl.text),
      additionalColorHexes: _extraCtrl.text
          .split(',')
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty)
          .toList(),
      id: _u1Id,
      ntagType: _ntagType,
    );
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
            OpenSpoolTagService(widget.transport ?? FlutterNfcTagTransport())
                .read(operation),
      );
      unawaited(showNfcWaitDialog(context, nfc));
      final data = await request;
      if (!mounted) {
        return;
      }
      final detectedProfile = data.detectedProfile;
      final detectedTier = data.detectedTier;
      if (detectedProfile != null) {
        context.read<AppState>().openspoolProfile = detectedProfile;
      }
      if (detectedTier != null) {
        context.read<AppState>().openspoolTier = detectedTier;
      }
      setState(() {
        _readData = data;
        _ntagType = data.ntagType;
        _u1Id = data.id;
      });
      _showMessage(
        detectedProfile == OpenSpoolProfile.u1
            ? 'Snapmaker-метка прочитана'
            : 'OpenSpool-метка прочитана',
      );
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

  Future<void> _write(
    OpenSpoolTagData data,
    OpenSpoolProfile profile,
    OpenSpoolTier tier,
  ) async {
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
        (operation) => OpenSpoolTagService(
          widget.transport ?? FlutterNfcTagTransport(),
        ).write(data, profile: profile, tier: tier, operation: operation),
      );
      unawaited(showNfcWaitDialog(context, nfc));
      final result = await request;
      if (!mounted) {
        return;
      }
      setState(() {
        _ntagType = result.ntagType;
        _u1Id = result.data.id;
        _readData = result.data;
      });
      _showMessage(
        profile == OpenSpoolProfile.u1
            ? 'Snapmaker-метка записана и проверена (${result.ntagType.label})'
            : 'OpenSpool-метка записана и проверена (${result.ntagType.label})',
      );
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

  Future<void> _sendToU1(OpenSpoolTagData data) async {
    await showSnapmakerSendDialog(
      context,
      SnapmakerTagPayload.fromOpenSpool(data),
    );
  }

  Future<void> _saveData(
    OpenSpoolTagData data, [
    OpenSpoolProfile? profile,
    OpenSpoolTier? tier,
  ]) async {
    final appState = context.read<AppState>();
    final repository = context.read<RecordRepository>();
    setState(() => _busy = true);

    try {
      final record = await repository.saveOpenSpool(
        data: data,
        profile: profile ?? appState.openspoolProfile,
        tier: tier ?? appState.openspoolTier,
      );
      if (!mounted) {
        return;
      }
      setState(() => _u1Id = record.openspoolData?.id ?? _u1Id);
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

  String _tierLabel(OpenSpoolTier tier) {
    return switch (tier) {
      OpenSpoolTier.basic => 'Basic',
      OpenSpoolTier.standard => 'Standard',
      OpenSpoolTier.all => 'All (U1)',
    };
  }

  int? _intOrNull(String text) {
    final value = int.tryParse(text.trim());
    return value;
  }

  double? _doubleOrNull(String text) {
    return double.tryParse(text.trim().replaceAll(',', '.'));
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

class _ColorField extends StatelessWidget {
  const _ColorField({required this.controller, required this.onTap});

  final TextEditingController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final raw = controller.text.replaceAll('#', '');
    final value = int.tryParse(raw, radix: 16);
    final color = value == null ? null : Color(0xFF000000 | value);

    return TextField(
      controller: controller,
      readOnly: true,
      onTap: onTap,
      decoration: InputDecoration(
        label: const LText('Цвет'),
        hintText: '#RRGGBB',
        border: const OutlineInputBorder(),
        suffixIcon: Padding(
          padding: const EdgeInsets.all(12),
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color:
                  color ??
                  Theme.of(context).colorScheme.surfaceContainerHighest,
              shape: BoxShape.circle,
              border: Border.all(color: Theme.of(context).colorScheme.outline),
            ),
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
    this.hint,
    this.keyboardType,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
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
        hintText: hint == null
            ? null
            : AppTranslations.translate(
                context.watch<AppState>().language,
                hint!,
              ),
        border: const OutlineInputBorder(),
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.data,
    required this.profile,
    required this.tier,
  });

  final OpenSpoolTagData data;
  final OpenSpoolProfile profile;
  final OpenSpoolTier tier;

  @override
  Widget build(BuildContext context) {
    final json = const JsonEncoder.withIndent('  ')
        .convert(data.toJson(profile: profile, tier: tier));

    return VoTechnical(title: 'JSON для записи', text: json);
  }
}

class _ReadResultCard extends StatelessWidget {
  const _ReadResultCard({
    required this.data,
    required this.profile,
    required this.saving,
    required this.onSave,
    required this.onSend,
    required this.showSend,
    required this.sendEnabled,
    this.sendHint,
  });

  final OpenSpoolTagData data;
  final OpenSpoolProfile profile;
  final bool saving;
  final VoidCallback onSave;
  final VoidCallback onSend;
  final bool showSend;
  final bool sendEnabled;
  final String? sendHint;

  @override
  Widget build(BuildContext context) {
    final json = const JsonEncoder.withIndent('  ')
        .convert(data.toJson(profile: profile, tier: OpenSpoolTier.all));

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
            _InfoRow(label: 'Метка', value: data.ntagType.label),
            _InfoRow(label: 'Бренд', value: data.brand ?? '—'),
            _InfoRow(label: 'Материал', value: data.type),
            _InfoRow(label: 'Подтип', value: data.subtype ?? '—'),
            _InfoRow(label: 'Цвет', value: data.colorHex),
            _InfoRow(
              label: 'Сопло',
              value: '${data.minTemp ?? '—'}–${data.maxTemp ?? '—'} °C',
            ),
            if (data.alpha != null)
              _InfoRow(label: 'Alpha', value: data.alpha!),
            if (data.weight != null)
              _InfoRow(label: 'Вес', value: '${data.weight} г'),
            if (data.diameter != null)
              _InfoRow(label: 'Диаметр', value: '${data.diameter} мм'),
            if (data.additionalColorHexes.isNotEmpty)
              _InfoRow(
                label: 'Доп. цвета',
                value: data.additionalColorHexes.join(', '),
              ),
            const Divider(height: 24),
            ExpansionTile(
              title: const LText('JSON'),
              children: [
                SelectableText(
                  json,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.start,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (showSend)
                  OutlinedButton.icon(
                    onPressed: saving || !sendEnabled ? null : onSend,
                    icon: const Icon(Icons.print_outlined),
                    label: const LText('Отправить на U1'),
                  ),
                FilledButton.tonalIcon(
                  onPressed: saving ? null : onSave,
                  icon: const Icon(Icons.save_outlined),
                  label: const LText('Сохранить в данные'),
                ),
              ],
            ),
            if (showSend && !sendEnabled && sendHint != null) ...[
              const SizedBox(height: 8),
              LText(sendHint!, style: const TextStyle(fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return VoDataRow(label: label, value: value);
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
