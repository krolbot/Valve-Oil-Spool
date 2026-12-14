import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../services/spoolman_client.dart';
import '../../services/spoolman_import_draft.dart';
import '../../services/spoolman_import_journal.dart';
import '../../services/spoolman_fields.dart';
import '../widgets/color_picker_dialog.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';
import 'spoolman_connection.dart';
import 'spoolman_page.dart';

// Spoolman built-ins: github.com/Donkie/Spoolman/blob/bdb92b17935b20cead4469ed57c9b7405edfdf4f/client_v2/src/lib/data/materials.ts
const _materialDensities = <String, double>{
  'pla': 1.24,
  'petg': 1.27,
  'abs': 1.04,
  'asa': 1.05,
  'tpu': 1.21,
  'nylon': 1.52,
  'pc': 1.3,
  'pva': 1.23,
  'hips': 1.03,
  'pp': 0.9,
};

class SpoolmanImportPage extends StatefulWidget {
  const SpoolmanImportPage({required this.draft, super.key});
  final SpoolmanImportDraft draft;

  static Future<void> open(BuildContext context, SpoolmanImportDraft draft) =>
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => SpoolmanImportPage(draft: draft),
        ),
      );

  @override
  State<SpoolmanImportPage> createState() => _SpoolmanImportPageState();
}

class _SpoolmanImportPageState extends State<SpoolmanImportPage> {
  SpoolmanClient? _client;
  SpoolmanImportJournal? _journal;
  SpoolmanImportProgress _progress = const SpoolmanImportProgress();
  Map<String, dynamic>? _owner;
  Map<String, dynamic>? _result;
  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _candidates = [];
  List<Map<String, dynamic>> _filaments = [];
  bool _densityEdited = false;
  String? _densityHint;
  bool _loading = true;
  bool _saving = false;
  bool _confirming = false;
  bool _createNew = false;
  int? _selectedFilamentId;
  int? _selectedVendorId;
  String? _multiColorDirection;
  String? _error;
  int _revision = 0;
  final _form = GlobalKey<FormState>();
  late final _vendor = TextEditingController(text: widget.draft.vendor);
  late final _name = TextEditingController(text: widget.draft.name);
  late final _material = TextEditingController(text: widget.draft.material);
  late final _color = TextEditingController(
    text: widget.draft.colors.join(', '),
  );
  late final _density = TextEditingController();
  late final _diameter = TextEditingController(
    text: widget.draft.diameter?.toString() ?? '',
  );
  late final _weight = TextEditingController(
    text: widget.draft.weight?.toString() ?? '',
  );

  @override
  void initState() {
    super.initState();
    if (widget.draft.colors.length == 1 &&
        RegExp(r'^[0-9A-Fa-f]{6}[fF]{2}$').hasMatch(_color.text)) {
      _color.text = '#${_color.text.substring(0, 6).toUpperCase()}';
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _revision++;
    _client?.close();
    for (final controller in [
      _vendor,
      _name,
      _material,
      _color,
      _density,
      _diameter,
      _weight,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String get uid => widget.draft.uid;

  static int _id(Map<String, dynamic> item) {
    final value = item['id'];
    if (value is! int || value <= 0) {
      throw SpoolmanException(
        'Spoolman вернул запись без номера. Проверьте данные на сервере.',
      );
    }
    return value;
  }

  Future<void> _load() async {
    if (_saving) return;
    final generation = ++_revision;
    _client?.close();
    _client = null;
    _journal = null;
    _owner = null;
    _result = null;
    final url = context.read<AppState>().moonrakerUrl;
    setState(() {
      _loading = true;
      _error = null;
    });
    if (url.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    SpoolmanClient? client;
    try {
      final key = await SpoolmanConnection.savedKey(url);
      if (!mounted || generation != _revision) return;
      client = SpoolmanClient(baseUrl: url, apiKey: key);
      _client = client;
      final journal = SpoolmanImportJournal(url, uid);
      final progress = await journal.read();
      final owner = await client.tagOwner(uid);
      if (!mounted || generation != _revision) return;
      if (owner != null &&
          owner['kind'] == 'spool' &&
          owner['id'] == progress.spoolId) {
        await journal.clear();
      }
      if (!mounted || generation != _revision) return;
      final vendors =
          owner == null && !progress.uncertain && progress.spoolId == null
          ? await client.vendors()
          : <Map<String, dynamic>>[];
      final filaments =
          owner == null && !progress.uncertain && progress.spoolId == null
          ? await client.filaments()
          : <Map<String, dynamic>>[];
      if (!mounted || generation != _revision) return;
      final draft = widget.draft;
      final related = filaments.where((item) {
        final vendor = item['vendor'];
        final vendorName = vendor is Map ? '${vendor['name'] ?? ''}' : '';
        return draft.material.isNotEmpty &&
            '${item['material'] ?? ''}'.toLowerCase() ==
                draft.material.toLowerCase() &&
            (draft.vendor.isEmpty ||
                vendorName.toLowerCase() == draft.vendor.toLowerCase());
      });

      final diameters = related
          .map((item) => item['diameter'])
          .whereType<num>()
          .where((value) => value.isFinite && value > 0)
          .toSet();
      if (_diameter.text.isEmpty && diameters.length == 1) {
        _diameter.text = '${diameters.single}';
      }
      final candidates = filaments.where(_matchesFilament).toList();
      _filaments = filaments;
      _prefillDensity();
      setState(() {
        _journal = journal;
        _progress = owner != null && owner['id'] == progress.spoolId
            ? const SpoolmanImportProgress()
            : progress;
        _owner = owner;
        _vendors = vendors;
        _candidates = candidates;
        _createNew = candidates.isEmpty || progress.vendorId != null;
        _selectedFilamentId = null;
        _loading = false;
      });
    } catch (e) {
      if (mounted && generation == _revision) {
        setState(() {
          _loading = false;
          _error = e is SpoolmanException
              ? e.message
              : 'Не удалось получить данные Spoolman.';
        });
      } else {
        client?.close();
      }
    }
  }

  Future<void> _setup() async {
    final saved = await SpoolmanConnection.open(context);
    if (mounted && saved == true) await _load();
  }

  String? _positive(String? value) {
    final parsed = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
    return parsed == null || !parsed.isFinite || parsed <= 0
        ? context.tr('Введите число больше нуля')
        : null;
  }

  double? _number(String value) =>
      double.tryParse(value.trim().replaceAll(',', '.'));

  String _identity(Object? value) => '${value ?? ''}'.trim().toLowerCase();

  String _colorIdentity(String value) => value
      .split(',')
      .map((part) {
        final raw = part.trim().toUpperCase();
        final hex = raw.startsWith('#') ? raw.substring(1) : raw;
        return RegExp(r'^[0-9A-F]{6}FF$').hasMatch(hex)
            ? hex.substring(0, 6)
            : hex;
      })
      .join(',');

  bool _matchesFilament(Map<String, dynamic> item) {
    final vendor = item['vendor'];
    final vendorName = vendor is Map ? vendor['name'] : null;
    final multi = '${item['multi_color_hexes'] ?? ''}'.trim();
    final colors = multi.isEmpty ? '${item['color_hex'] ?? ''}' : multi;
    return _material.text.trim().isNotEmpty &&
        _identity(item['material']) == _identity(_material.text) &&
        (_vendor.text.trim().isEmpty ||
            _identity(vendorName) == _identity(_vendor.text)) &&
        (_selectedVendorId == null ||
            (vendor is Map && vendor['id'] == _selectedVendorId)) &&
        (_name.text.trim().isEmpty ||
            _identity(item['name']) == _identity(_name.text)) &&
        (_color.text.trim().isEmpty ||
            _colorIdentity(colors) == _colorIdentity(_color.text)) &&
        (_diameter.text.trim().isEmpty ||
            item['diameter'] == _number(_diameter.text)) &&
        (_weight.text.trim().isEmpty ||
            item['weight'] == _number(_weight.text));
  }

  void _prefillDensity() {
    if (_densityEdited) return;
    final densities = _filaments
        .where(
          (item) => _vendor.text.trim().isNotEmpty && _matchesFilament(item),
        )
        .map((item) => item['density'])
        .whereType<num>()
        .where((value) => value.isFinite && value > 0)
        .toSet();
    final preset = _materialDensities[_identity(_material.text)];
    _densityHint = densities.length > 1
        ? 'В Spoolman указаны разные значения. Уточните плотность'
        : densities.isEmpty && preset != null
        ? 'Типовая плотность материала (приблизительно)'
        : null;
    _density.text = densities.length == 1
        ? '${densities.single}'
        : densities.isEmpty && preset != null
        ? '$preset'
        : '';
  }

  void _propertiesChanged(String _) => setState(() {
    _error = null;
    _prefillDensity();
  });

  bool get _protectedColor =>
      widget.draft.colors.length == 1 &&
      RegExp(r'^[0-9A-Fa-f]{8}$').hasMatch(widget.draft.colors.single) &&
      !widget.draft.colors.single.toUpperCase().endsWith('FF');

  List<String> _colors() {
    if (_protectedColor) return widget.draft.colors;
    final raw = _color.text.trim();
    if (widget.draft.colors.length <= 1) {
      if (raw.isEmpty && widget.draft.colors.isEmpty) return [];
      final hex = singleRgbHex(raw);
      if (hex == null) throw SpoolmanException('Введите HEX в формате #RRGGBB');
      return [hex.substring(1)];
    }
    final colors = raw
        .split(',')
        .map(
          (part) => part.trim().replaceFirst(RegExp(r'^#'), '').toUpperCase(),
        )
        .toList();
    if (colors.any(
          (part) => !RegExp(r'^[0-9A-F]{6}([0-9A-F]{2})?$').hasMatch(part),
        ) ||
        colors.length != widget.draft.colors.length) {
      throw SpoolmanException(
        widget.draft.colors.length > 1
            ? 'Укажите цвета HEX через запятую.'
            : 'Укажите цвет HEX.',
      );
    }
    return colors;
  }

  String? _validColor(String? _) {
    try {
      _colors();
      return null;
    } on SpoolmanException catch (error) {
      return error.message;
    }
  }

  Future<void> _commit() async {
    if (_saving ||
        _confirming ||
        _loading ||
        _client == null ||
        _journal == null ||
        _owner != null ||
        _progress.uncertain) {
      return;
    }
    setState(() => _error = null);
    if (_progress.spoolId == null && _progress.filamentId == null) {
      if (_createNew) {
        final invalid = _form.currentState?.validateGranularly();
        if (invalid == null) return;
        if (invalid.isNotEmpty) {
          await Scrollable.ensureVisible(invalid.first.context, alignment: .2);
          return;
        }
      } else if (_selectedFilamentId == null) {
        setState(() => _error = 'Выберите филамент или создайте новый.');
        return;
      }
    }
    if (_createNew &&
        _progress.vendorId == null &&
        _progress.filamentId == null &&
        _vendor.text.trim().isNotEmpty) {
      final matches = _matchingVendors();
      if (matches.length > 1 && _selectedVendorId == null) {
        setState(() => _error = 'Выберите производителя из списка.');
        return;
      }
    }
    final label = _progress.spoolId == null
        ? 'Создать катушку из метки?'
        : 'Связать созданную катушку с меткой?';
    final chosen = _candidates.where(
      (item) => item['id'] == _selectedFilamentId,
    );
    final details = _progress.spoolId != null
        ? 'UID $uid → #${_progress.spoolId}'
        : _progress.filamentId != null
        ? 'UID $uid · ${context.tr('Филамент')} #${_progress.filamentId}'
        : _createNew
        ? 'UID $uid\n${_vendor.text.trim()} ${_material.text.trim()} ${_name.text.trim()}\n${_color.text.trim()} · ${_density.text.trim()} ${context.tr('г/см³')} · ${_diameter.text.trim()} ${context.tr('мм')}${_weight.text.trim().isEmpty ? '' : ' · ${_weight.text.trim()} ${context.tr('г')}'}'
        : 'UID $uid\n${context.tr('Филамент')} #$_selectedFilamentId · ${chosen.first['name'] ?? chosen.first['material']}';
    FocusScope.of(context).unfocus();
    _confirming = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: LText(label),
        content: Text(details),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const LText('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: LText(
              _progress.spoolId == null ? 'Создать катушку' : 'Связать метку',
            ),
          ),
        ],
      ),
    );
    _confirming = false;
    if (confirmed != true || !mounted) return;
    final client = _client!;
    final journal = _journal!;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final owner = await client.tagOwner(uid);
      if (owner != null) {
        if (owner['kind'] == 'spool' && owner['id'] == _progress.spoolId) {
          final result = await client.spool(_progress.spoolId!);
          await journal.clear();
          if (mounted) {
            setState(() {
              _result = result;
              _progress = const SpoolmanImportProgress();
            });
          }
          return;
        }
        if (mounted) {
          setState(() {
            _owner = owner;
            _error = 'Метка уже связана с другой записью.';
          });
        }
        return;
      }
      var progress = _progress;
      final previousSpool = progress.spoolId == null
          ? null
          : await client.spool(progress.spoolId!);
      final previousFilament = previousSpool?['filament'];
      var filamentId =
          progress.filamentId ??
          (previousFilament is Map ? previousFilament['id'] as int? : null) ??
          (_createNew ? null : _selectedFilamentId);
      if (filamentId == null) {
        final vendorName = _vendor.text.trim();
        int? vendorId = progress.vendorId;
        if (vendorId == null && vendorName.isNotEmpty) {
          final exact = (await client.vendors())
              .where(
                (v) =>
                    '${v['name'] ?? ''}'.toLowerCase() ==
                    vendorName.toLowerCase(),
              )
              .toList();
          if (exact.isNotEmpty) {
            if (exact.length != 1 &&
                !exact.any((v) => v['id'] == _selectedVendorId)) {
              throw SpoolmanException('Выберите производителя из списка.');
            }
            vendorId = _selectedVendorId ?? _id(exact.single);
          } else {
            final created = await _createPost(
              () => client.createVendor(vendorName),
              progress,
            );
            vendorId = _id(created);
            progress = progress.copyWith(vendorId: vendorId, uncertain: false);
            await journal.save(progress);
            _progress = progress;
          }
        }
        final colors = _colors();
        final material = _material.text.trim();
        final name = _name.text.trim();
        final body = <String, dynamic>{
          'material': material,
          'density': _number(_density.text),
          'diameter': _number(_diameter.text),
          if (name.isNotEmpty) 'name': name,
          'vendor_id': ?vendorId,
          if (colors.length == 1) 'color_hex': colors.single,
          if (colors.length > 1) 'multi_color_hexes': colors.join(','),
          if (colors.length > 1) 'multi_color_direction': _multiColorDirection,
          'weight': ?_number(_weight.text),
          if (widget.draft.nozzleTemperature != null)
            'settings_extruder_temp': widget.draft.nozzleTemperature,
          if (widget.draft.bedTemperature != null)
            'settings_bed_temp': widget.draft.bedTemperature,
        };
        final created = await _createPost(
          () => client.createFilament(body),
          progress,
        );
        filamentId = _id(created);
        progress = progress.copyWith(filamentId: filamentId, uncertain: false);
        await journal.save(progress);
        _progress = progress;
      } else {
        await client.filament(filamentId);
      }
      if (progress.spoolId == null) {
        final resolvedFilamentId = filamentId;
        final filament = await client.filament(resolvedFilamentId);
        final initialWeight =
            widget.draft.weight != null ||
                (_createNew && _weight.text.trim().isNotEmpty)
            ? filament['weight'] as num?
            : null;
        final created = await _createPost(
          () => client.createSpool(
            resolvedFilamentId,
            initialWeight: initialWeight != null && initialWeight > 0
                ? initialWeight
                : null,
          ),
          progress,
        );
        final spoolId = _id(created);
        progress = progress.copyWith(spoolId: spoolId, uncertain: false);
        await journal.save(progress);
        _progress = progress;
      }
      // A retry only reaches the idempotent link, never another spool create.
      final latest = await client.tagOwner(uid);
      if (latest != null) {
        throw SpoolmanException(
          'Метка уже связана с другой записью. Катушка #${progress.spoolId} создана без связи.',
        );
      }
      final result = await client.linkPhysicalTag(
        progress.spoolId!,
        uid,
        format: widget.draft.format,
      );
      await journal.clear();
      if (mounted) {
        setState(() {
          _result = result;
          _progress = const SpoolmanImportProgress();
        });
      }
    } on SpoolmanException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'Операция прервана. Проверьте Spoolman перед повтором.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<Map<String, dynamic>> _createPost(
    Future<Map<String, dynamic>> Function() action,
    SpoolmanImportProgress progress,
  ) async {
    final journal = _journal!;
    await journal.save(progress.copyWith(uncertain: true));
    _progress = progress.copyWith(uncertain: true);
    try {
      return await action();
    } on SpoolmanException catch (error) {
      if (!error.writeUncertain) {
        await journal.save(progress);
        _progress = progress;
      }
      rethrow;
    }
  }

  List<Map<String, dynamic>> _matchingVendors() => _vendors
      .where(
        (item) =>
            '${item['name'] ?? ''}'.toLowerCase() ==
            _vendor.text.trim().toLowerCase(),
      )
      .toList();

  Future<void> _clearUncertain() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const LText('Проверили Spoolman?'),
        content: const LText(
          'Сервер мог сохранить часть данных. Проверьте производителей, филаменты и катушки перед новым добавлением.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const LText('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const LText('Начать заново'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _journal!.clear();
      if (mounted) await _load();
    } on SpoolmanException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(title: const LText('Добавить катушку в Spoolman')),
      body: SafeArea(
        top: false,
        child: VoList(
          children: [
            SelectableText(
              'UID $uid',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 16),
            if (_loading || _saving) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 16),
            ],
            if (_error != null) ...[
              VoNotice(_error!, error: true),
              const SizedBox(height: 20),
            ],
            if (_loading) const SizedBox(height: 32),
            if (!_loading && _client == null) ...[
              const LText(
                'Подключите Spoolman, чтобы добавить считанную катушку.',
              ),
              FilledButton(
                onPressed: _setup,
                child: const LText('Подключить Spoolman'),
              ),
            ] else if (!_loading && _error != null && _journal == null)
              TextButton(onPressed: _load, child: const LText('Повторить'))
            else if (!_loading && _result != null) ...[
              LText(
                'Катушка #${_result!['id']} добавлена и связана с NFC-меткой.',
              ),
              FilledButton(
                onPressed: () => SpoolmanPage.open(context, uid: uid),
                child: const LText('Открыть катушку'),
              ),
            ] else if (!_loading && _owner != null) ...[
              LText(
                _owner!['kind'] == 'spool'
                    ? 'Эта метка уже связана с катушкой #${_owner!['id']}.'
                    : 'Эта метка уже связана с филаментом #${_owner!['id']}.',
              ),
              if (_progress.spoolId != null &&
                  _owner!['id'] != _progress.spoolId)
                LText(
                  'Катушка #${_progress.spoolId} создана без связи. Проверьте её в Spoolman.',
                ),
              if (_owner!['kind'] == 'spool')
                OutlinedButton(
                  onPressed: () => SpoolmanPage.open(context, uid: uid),
                  child: const LText('Открыть катушку'),
                ),
            ] else if (!_loading && _progress.uncertain) ...[
              const LText(
                'Ответ на создание не получен. Не повторяйте добавление, пока не проверите Spoolman.',
              ),
              if (_progress.spoolId != null)
                LText('Подтверждена катушка #${_progress.spoolId}.'),
              OutlinedButton(
                onPressed: _clearUncertain,
                child: const LText('Проверил, начать заново'),
              ),
            ] else if (!_loading && _journal != null) ...[
              if (_progress.spoolId != null) ...[
                LText(
                  'Катушка #${_progress.spoolId} создана. Осталось связать метку.',
                ),
                FilledButton(
                  onPressed: _saving ? null : _commit,
                  child: const LText('Связать метку'),
                ),
              ] else if (_progress.filamentId != null) ...[
                LText(
                  'Филамент #${_progress.filamentId} создан. Осталось создать катушку.',
                ),
                FilledButton(
                  onPressed: _saving ? null : _commit,
                  child: const LText('Создать катушку'),
                ),
              ] else ...[
                if (_progress.vendorId != null)
                  LText('Производитель #${_progress.vendorId} создан.'),
                if (_candidates.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const LText('Подходящие филаменты в Spoolman'),
                  for (final item in _candidates)
                    ListTile(
                      selected: !_createNew && _selectedFilamentId == _id(item),
                      leading: Icon(
                        !_createNew && _selectedFilamentId == _id(item)
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                      ),
                      title: Text(
                        '#${item['id']} ${item['name'] ?? item['material'] ?? ''}',
                      ),
                      subtitle: Text(
                        '${(item['vendor'] as Map?)?['name'] ?? '—'} · ${item['diameter']} мм · ${item['density']} г/см³',
                      ),
                      onTap: _saving || _progress.vendorId != null
                          ? null
                          : () => setState(() {
                              _createNew = false;
                              _selectedFilamentId = _id(item);
                              _error = null;
                            }),
                    ),
                  TextButton(
                    onPressed: _saving || _progress.vendorId != null
                        ? null
                        : () => setState(() {
                            _createNew = true;
                            _selectedFilamentId = null;
                            _error = null;
                          }),
                    child: const LText('Создать новый филамент'),
                  ),
                ],
                if (_createNew)
                  Form(
                    key: _form,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _vendor,
                          enabled: !_saving && _progress.vendorId == null,
                          maxLength: 64,
                          decoration: InputDecoration(
                            counterText: '',
                            labelText: context.tr('Производитель'),
                            helperText: context.tr('Необязательно'),
                          ),
                          onChanged: (_) {
                            _selectedVendorId = null;
                            _propertiesChanged('');
                          },
                        ),
                        if (_matchingVendors().length > 1) ...[
                          const LText(
                            'Выберите производителя с таким названием',
                          ),
                          for (final vendor in _matchingVendors())
                            ListTile(
                              title: Text('#${vendor['id']} ${vendor['name']}'),
                              selected: _selectedVendorId == _id(vendor),
                              onTap: () => setState(() {
                                _selectedVendorId = _id(vendor);
                                _prefillDensity();
                              }),
                            ),
                        ],
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _material,
                          enabled: !_saving,
                          onChanged: _propertiesChanged,
                          validator: (value) => (value ?? '').trim().isEmpty
                              ? context.tr('Укажите материал')
                              : null,
                          maxLength: 64,
                          decoration: InputDecoration(
                            counterText: '',
                            labelText: context.tr('Материал'),
                            errorMaxLines: 3,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _name,
                          enabled: !_saving,
                          onChanged: _propertiesChanged,
                          maxLength: 64,
                          decoration: InputDecoration(
                            counterText: '',
                            labelText: context.tr('Название филамента'),
                            helperText: context.tr('Необязательно'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_protectedColor) ...[
                          VoDataRow(
                            label: 'Цвет',
                            value: widget.draft.colors.single,
                          ),
                          const VoNotice(
                            'Цвет и прозрачность сохранятся без изменений. Выбор RGB не поддерживает прозрачность этой метки.',
                          ),
                        ] else if (widget.draft.colors.length <= 1)
                          SingleColorField(
                            controller: _color,
                            enabled: !_saving,
                            allowEmpty: widget.draft.colors.isEmpty,
                            onChanged: _propertiesChanged,
                          )
                        else
                          TextFormField(
                            controller: _color,
                            enabled: !_saving,
                            validator: _validColor,
                            onChanged: _propertiesChanged,
                            decoration: InputDecoration(
                              labelText: context.tr('Цвета HEX через запятую'),
                              errorMaxLines: 3,
                            ),
                          ),
                        if (widget.draft.colors.length > 1) ...[
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: _multiColorDirection,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: context.tr('Расположение цветов'),
                            ),
                            items: [
                              DropdownMenuItem(
                                value: 'longitudinal',
                                child: LText('По длине'),
                              ),
                              DropdownMenuItem(
                                value: 'coaxial',
                                child: LText('По сечению'),
                              ),
                            ],
                            validator: (value) => value == null
                                ? context.tr('Выберите расположение цветов')
                                : null,
                            onChanged: _saving
                                ? null
                                : (value) => setState(
                                    () => _multiColorDirection = value,
                                  ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        TextFormField(
                          controller: _density,
                          enabled: !_saving,
                          onChanged: (_) => setState(() {
                            _densityEdited = true;
                            _densityHint = null;
                          }),
                          validator: _positive,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: context.tr('Плотность, г/см³'),
                            helperText: _densityHint == null
                                ? null
                                : context.tr(_densityHint!),
                            helperMaxLines: 3,
                            errorMaxLines: 3,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _diameter,
                          enabled: !_saving,
                          onChanged: _propertiesChanged,
                          validator: _positive,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: context.tr('Диаметр, мм'),
                            errorMaxLines: 3,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _weight,
                          enabled: !_saving,
                          onChanged: _propertiesChanged,
                          validator: (value) => (value ?? '').trim().isEmpty
                              ? null
                              : _positive(value),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: context.tr('Вес пластика, г'),
                            helperText: context.tr('Необязательно'),
                            errorMaxLines: 3,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _commit,
                  child: LText(_saving ? 'Сохраняю…' : 'Создать катушку'),
                ),
              ],
            ],
          ],
        ),
      ),
    ),
  );
}
