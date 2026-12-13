import 'dart:convert';
import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../services/spoolman_client.dart';
import '../../services/spoolman_tag_mapping.dart';
import '../../data/qidi/qidi_data.dart';
import '../../data/openspool/openspool_data.dart';
import '../../core/nfc/nfc_service.dart';
import '../qidi/qidi_page.dart';
import '../qidi/valve_oil_material_picker.dart';
import '../openspool/openspool_page.dart';
import 'spoolman_editor.dart';
import 'read_uid_dialog.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';

class SpoolmanPage extends StatefulWidget {
  const SpoolmanPage({this.clientFactory, super.key});
  final SpoolmanClient Function(String url)? clientFactory;

  @override
  State<SpoolmanPage> createState() => _SpoolmanPageState();
}

class _SpoolmanPageState extends State<SpoolmanPage> {
  SpoolmanClient? _client;
  SpoolmanInventoryPage? _page;
  PrinterSpoolmanState? _printer;
  final _search = TextEditingController();
  String _loadedQuery = '';
  bool _editingConnection = false;
  String? _inventoryError;
  String? _printerError;
  bool _archived = false;
  bool _loading = false;
  bool _connecting = false;
  bool _printerLoading = false;
  bool _openingSpool = false;
  bool _findingTag = false;
  String? _error;
  int _offset = 0;
  int? _selectedId;
  int _revision = 0;
  String? _storedKey;
  bool _restored = false;
  static const _storage = FlutterSecureStorage();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final app = context.read<AppState>();
      try {
        final stored = await _storage.read(key: 'moonraker_connection');
        final connection = stored == null ? null : jsonDecode(stored) as Map;
        final key = connection != null && connection['url'] == app.moonrakerUrl
            ? (connection['key'] as String?)
            : null;
        if (!mounted || _restored) return;
        _storedKey = key;
        _restored = true;
        if (app.moonrakerUrl.isNotEmpty) {
          _resetClient(app.moonrakerUrl, key);
          await _refresh();
        } else {
          setState(() {});
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            _restored = true;
            _error =
                'Не удалось прочитать сохранённый ключ. Подключитесь заново.';
          });
        }
      }
    });
  }

  Future<void> _connect(String url, String? apiKey) async {
    if (_connecting) return;
    setState(() => _connecting = true);
    try {
      final app = context.read<AppState>();
      final checked = SpoolmanClient.validateBaseUrl(url.trim())
          .toString()
          .replaceFirst(RegExp(r'/$'), '');
      _restored = true;
      if (apiKey == null) {
        await _storage.delete(key: 'moonraker_connection');
      } else {
        await _storage.write(
          key: 'moonraker_connection',
          value: jsonEncode({'url': checked, 'key': apiKey}),
        );
      }
      if (!mounted) return;
      _storedKey = apiKey;
      _editingConnection = true;
      _resetClient(checked, apiKey);
      app.moonrakerUrl = checked;
      await _refresh();
      if (mounted && _page != null) {
        setState(() => _editingConnection = false);
      }
    } on ArgumentError catch (error) {
      setState(() => _error = error.message?.toString() ?? '$error');
    } catch (_) {
      if (mounted) setState(() => _error = 'Не удалось сохранить подключение.');
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  void _resetClient(String url, [String? apiKey]) {
    final next = url.isEmpty
        ? null
        : (widget.clientFactory?.call(url) ??
              SpoolmanClient(baseUrl: url, apiKey: apiKey));
    _revision++;
    _client?.close();
    _client = next;
    _page = null;
    _printer = null;
    _selectedId = null;
    _offset = 0;
    _error = null;
    _inventoryError = null;
    _printerError = null;
  }

  @override
  void dispose() {
    _client?.close();
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final client = _client;
    if (client == null) return;
    final generation = ++_revision;
    final query = _search.text.trim();
    setState(() {
      _loading = true;
      _error = null;
      _inventoryError = null;
      _printerError = null;
      _page = null;
      _printer = null;
    });
    try {
      unawaited(_refreshPrinter(client, generation));
      final page = await client.spools(
        search: query,
        includeArchived: _archived,
        offset: _offset,
      );
      if (!mounted || generation != _revision || !identical(client, _client)) {
        return;
      }
      setState(() {
        _loadedQuery = query;
        _page = page;
      });
    } on SpoolmanException catch (error) {
      if (mounted && generation == _revision && identical(client, _client)) {
        setState(() => _inventoryError = error.message);
      }
    } finally {
      if (mounted && generation == _revision && identical(client, _client)) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _refreshPrinter(SpoolmanClient client, int generation) async {
    _printerLoading = true;
    try {
      final printer = await client.printerState();
      if (mounted && generation == _revision && identical(client, _client)) {
        setState(() => _printer = printer);
      }
    } catch (_) {
      if (mounted && generation == _revision && identical(client, _client)) {
        setState(
          () => _printerError = 'Не удалось получить состояние принтера.',
        );
      }
    } finally {
      if (mounted && generation == _revision && identical(client, _client)) {
        setState(() => _printerLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!_restored) return const Center(child: CircularProgressIndicator());
    final setup = _client == null || _editingConnection;
    final busy = _loading || _findingTag || _connecting || _openingSpool;
    final nfc = context.watch<NfcService>();
    return VoList(
      children: [
        Row(
          children: [
            Expanded(
              child: LText(
                setup ? 'Подключение Spoolman' : 'Катушки',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (setup && _client != null)
              IconButton(
                tooltip: context.tr('Отмена'),
                onPressed: busy
                    ? null
                    : () => setState(() {
                        _editingConnection = false;
                        _error = null;
                      }),
                icon: const Icon(Icons.close),
              ),
            if (!setup) ...[
              IconButton(
                tooltip: context.tr('Подключение'),
                onPressed: busy
                    ? null
                    : () => setState(() {
                        _editingConnection = true;
                        _error = null;
                      }),
                icon: const Icon(Icons.settings_outlined),
              ),
              IconButton(
                tooltip: context.tr('Обновить'),
                onPressed: busy ? null : _refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        if (setup) ...[
          const LText(
            'IP-адрес принтера указан в его сетевых настройках. Spoolman должен быть настроен на принтере.',
          ),
          const SizedBox(height: 16),
          _ConnectionCard(
            initialUrl: app.moonrakerUrl,
            initialKey: _storedKey,
            ready: _restored && !busy,
            onConnect: _connect,
          ),
        ] else ...[
          FilledButton.icon(
            onPressed: busy || !nfc.isAvailable || nfc.isBusy
                ? null
                : _findByTag,
            icon: _findingTag
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.nfc),
            label: const LText('Найти по метке'),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('spoolman-search'),
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: busy
                ? null
                : (_) {
                    _offset = 0;
                    _refresh();
                  },
            decoration: InputDecoration(
              hintText: context.tr('Поиск по названию филамента'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                tooltip: context.tr('Найти'),
                icon: const Icon(Icons.arrow_forward),
                onPressed: busy
                    ? null
                    : () {
                        _offset = 0;
                        _refresh();
                      },
              ),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilterChip(
              label: const LText('Включая архив'),
              selected: _archived,
              onSelected: busy
                  ? null
                  : (value) {
                      setState(() {
                        _archived = value;
                        _offset = 0;
                      });
                      _refresh();
                    },
            ),
          ),
        ],
        if (_error != null) _Error(message: _error!),
        if (_inventoryError != null) ...[
          _Error(message: _inventoryError!),
          if (!setup)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: busy ? null : _refresh,
                icon: const Icon(Icons.refresh),
                label: const LText('Повторить'),
              ),
            ),
        ],
        if (_loading || _openingSpool)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (!setup && _page != null) ...[
          if (_page!.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Column(
                children: [
                  Icon(
                    _loadedQuery.isNotEmpty
                        ? Icons.search_off
                        : Icons.inventory_2_outlined,
                    size: 40,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 12),
                  LText(
                    _loadedQuery.isNotEmpty
                        ? 'По запросу ничего не найдено.'
                        : _archived
                        ? 'В Spoolman пока нет катушек.'
                        : 'Нет активных катушек.',
                    textAlign: TextAlign.center,
                  ),
                  if (_loadedQuery.isNotEmpty)
                    TextButton(
                      onPressed: () {
                        _search.clear();
                        _offset = 0;
                        _refresh();
                      },
                      child: const LText('Сбросить поиск'),
                    ),
                ],
              ),
            ),
          if (_page!.items.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final spool in _page!.items) ...[
              _spoolTile(spool),
              const SizedBox(height: 8),
            ],
            if (_page!.total != null)
              Text(
                '${context.tr('Всего катушек')}: ${_page!.total}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
          if (_offset > 0 || _page!.items.length == 30)
            Wrap(
              spacing: 8,
              children: [
                if (_offset > 0)
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () {
                            setState(() => _offset -= 30);
                            _refresh();
                          },
                    child: const LText('Назад'),
                  ),
                if (_page!.items.length == 30)
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () {
                            setState(() => _offset += 30);
                            _refresh();
                          },
                    child: const LText('Далее'),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          if (_printerLoading) const LinearProgressIndicator(),
          if (_printer != null) _StatusCard(state: _printer!),
          if (_printerError != null)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              leading: const Icon(Icons.warning_amber_outlined),
              title: const LText('Состояние принтера недоступно'),
              children: [_Error(message: _printerError!)],
            ),
        ],
      ],
    );
  }

  Widget _spoolTile(Map<String, dynamic> spool) {
    final filament = spool['filament'] is Map
        ? Map<String, dynamic>.from(spool['filament'] as Map)
        : const <String, dynamic>{};
    final id = spool['id'];
    final archived = spool['archived'] == true;
    return Card(
      child: ListTile(
        selected: _selectedId == id,
        leading: _ColorChip(
          hex:
              '${filament['multi_color_hexes'] ?? filament['color_hex'] ?? ''}',
        ),
        title: LText(
          '#$id ${filament['name'] ?? filament['material'] ?? context.tr('Без названия')}',
        ),
        subtitle: LText(
          [
            if (filament['vendor'] is Map &&
                (filament['vendor'] as Map)['name'] != null)
              '${(filament['vendor'] as Map)['name']}',
            if (spool['remaining_weight'] != null)
              '${spool['remaining_weight']} ${context.tr('г')}',
            if (archived) context.tr('В архиве'),
          ].where((value) => value.isNotEmpty).join(' · '),
        ),
        onTap: _loading || _findingTag || _openingSpool
            ? null
            : () => _openSpool(spool),
      ),
    );
  }

  Future<void> _findByTag() async {
    final client = _client;
    if (client == null || _findingTag) return;
    setState(() {
      _findingTag = true;
      _error = null;
    });
    try {
      final uid = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const ReadUidDialog(),
      );
      if (uid == null || !mounted || !identical(client, _client)) return;
      final matches = await client.spools(
        tag: uid,
        includeArchived: true,
        limit: 2,
      );
      if (!mounted || !identical(client, _client)) return;
      if (matches.items.isEmpty) {
        setState(() => _error = 'К этой метке не привязана катушка.');
        return;
      }
      final id = matches.items.first['id'];
      if (matches.items.length != 1 || id is! int || id <= 0) {
        throw SpoolmanException('Spoolman вернул некорректный список катушек.');
      }
      setState(() => _findingTag = false);
      await _openSpool(matches.items.single);
    } on SpoolmanException catch (error) {
      if (mounted && identical(client, _client)) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) setState(() => _findingTag = false);
    }
  }

  Future<void> _openSpool(Map<String, dynamic> summary) async {
    if (_openingSpool) return;
    final client = _client!;
    final id = summary['id'];
    if (id is! int) return;
    setState(() {
      _selectedId = id;
      _openingSpool = true;
      _error = null;
    });
    try {
      final detail = await client.spool(id);
      if (!mounted || !identical(client, _client)) return;
      setState(() => _openingSpool = false);
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        builder: (context) => _SpoolDetail(
          spool: detail,
          client: client,
          printer: _printer,
          onChanged: _refresh,
        ),
      );
    } on SpoolmanException catch (error) {
      if (mounted && identical(client, _client)) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted && identical(client, _client)) {
        setState(() {
          _openingSpool = false;
          _selectedId = null;
        });
      }
    }
  }
}

class _ConnectionCard extends StatefulWidget {
  const _ConnectionCard({
    required this.initialUrl,
    required this.onConnect,
    required this.ready,
    this.initialKey,
  });
  final String? initialKey;
  final bool ready;
  final String initialUrl;
  final Future<void> Function(String url, String? apiKey) onConnect;
  @override
  State<_ConnectionCard> createState() => _ConnectionCardState();
}

class _ConnectionCardState extends State<_ConnectionCard> {
  late final TextEditingController _url = TextEditingController(
    text: widget.initialUrl,
  );
  late final TextEditingController _apiKey = TextEditingController(
    text: widget.initialKey ?? '',
  );
  bool _keyEdited = false;
  bool _connecting = false;
  @override
  void didUpdateWidget(covariant _ConnectionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_keyEdited && oldWidget.initialKey != widget.initialKey) {
      _apiKey.text = widget.initialKey ?? '';
    }
  }

  @override
  void dispose() {
    _url.dispose();
    _apiKey.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            enabled: !_connecting,
            decoration: const InputDecoration(
              label: LText('Адрес Moonraker'),
              hintText: 'http://printer.local:7125',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _apiKey,
            obscureText: true,
            enabled: !_connecting,
            autocorrect: false,
            enableSuggestions: false,
            onChanged: (_) => _keyEdited = true,
            decoration: const InputDecoration(
              label: LText('API-ключ (необязательно)'),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: !widget.ready || _connecting
                  ? null
                  : () async {
                      setState(() => _connecting = true);
                      try {
                        final samePrinter =
                            _url.text.trim().replaceFirst(RegExp(r'/$'), '') ==
                            widget.initialUrl.trim().replaceFirst(
                              RegExp(r'/$'),
                              '',
                            );
                        if (!_keyEdited && !samePrinter) _apiKey.clear();
                        await widget.onConnect(
                          _url.text,
                          _apiKey.text.trim().isEmpty
                              ? null
                              : _apiKey.text.trim(),
                        );
                        if (mounted &&
                            _url.text.trim().replaceFirst(RegExp(r'/$'), '') ==
                                widget.initialUrl) {
                          _keyEdited = false;
                        }
                      } finally {
                        if (mounted) setState(() => _connecting = false);
                      }
                    },
              child: const LText('Подключить'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state});
  final PrinterSpoolmanState state;

  String _slot(BuildContext context, int slot) => slot == 16
      ? context.tr('Внешняя катушка')
      : 'Box ${slot ~/ 4 + 1} · ${slot % 4 + 1}';

  @override
  Widget build(BuildContext context) => ExpansionTile(
    tilePadding: EdgeInsets.zero,
    leading: const Icon(Icons.print_outlined),
    title: const LText('Принтер'),
    subtitle: LText(
      !state.connected
          ? 'Spoolman недоступен'
          : state.activeSpoolId == null
          ? 'Нет активной катушки'
          : '${context.tr('Активная катушка')}: #${state.activeSpoolId}',
    ),
    children: [
      if (state.loadedSlot != null)
        ListTile(
          title: const LText('Слот принтера'),
          subtitle: Text(_slot(context, state.loadedSlot!)),
        ),
      for (final entry in state.slots.entries)
        ListTile(
          title: Text(_slot(context, entry.key)),
          subtitle: Text('${context.tr('Катушка')} #${entry.value}'),
        ),
      if (state.pendingReports.isNotEmpty)
        ListTile(
          title: const LText('Ожидают отправки'),
          subtitle: Text('${state.pendingReports.length}'),
        ),
    ],
  );
}

class _SpoolDetail extends StatefulWidget {
  const _SpoolDetail({
    required this.spool,
    required this.client,
    required this.printer,
    required this.onChanged,
  });
  final Map<String, dynamic> spool;
  final SpoolmanClient client;
  final PrinterSpoolmanState? printer;
  final Future<void> Function() onChanged;
  @override
  State<_SpoolDetail> createState() => _SpoolDetailState();
}

class _SpoolDetailState extends State<_SpoolDetail> {
  Map<String, dynamic> get spool => widget.spool;
  SpoolmanClient get client => widget.client;
  Future<void> Function() get onChanged => widget.onChanged;
  bool _busy = false;
  String? _operationError;
  late PrinterSpoolmanState? _printer = widget.printer;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        shouldCloseOnMinExtent: false,
        initialChildSize: .88,
        minChildSize: .5,
        maxChildSize: .96,
        builder: (context, scroll) => AbsorbPointer(
          absorbing: _busy,
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: LText(
                      '${context.tr('Катушка')} #${spool['id']}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const CloseButton(),
                ],
              ),
              if (spool['archived'] == true)
                const VoNotice('Архивную катушку нельзя назначить принтеру.'),
              if (_busy) const LinearProgressIndicator(),
              if (_operationError != null) _Error(message: _operationError!),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => _prepare(context),
                    icon: const Icon(Icons.nfc),
                    label: const LText('Подготовить метку'),
                  ),
                  OutlinedButton.icon(
                    onPressed: context.watch<NfcService>().isAvailable
                        ? () => _linkUid(context)
                        : null,
                    icon: const Icon(Icons.link),
                    label: const LText('Связать NFC-метку'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _ObjectFields(value: spool),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _edit(context, 'spool', spool),
                    icon: const Icon(Icons.edit_outlined),
                    label: const LText('Изменить катушку'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _measure(context),
                    icon: const Icon(Icons.scale_outlined),
                    label: const LText('Взвесить катушку'),
                  ),
                  if (spool['filament'] is Map)
                    OutlinedButton.icon(
                      onPressed: () => _edit(
                        context,
                        'filament',
                        Map<String, dynamic>.from(spool['filament'] as Map),
                      ),
                      icon: const Icon(Icons.edit_note),
                      label: const LText('Изменить филамент'),
                    ),
                  if (spool['filament'] is Map &&
                      (spool['filament'] as Map)['vendor'] is Map)
                    OutlinedButton.icon(
                      onPressed: () => _edit(
                        context,
                        'vendor',
                        Map<String, dynamic>.from(
                          (spool['filament'] as Map)['vendor'] as Map,
                        ),
                      ),
                      icon: const Icon(Icons.business_outlined),
                      label: const LText('Изменить производителя'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              LText(
                'Слоты принтера',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (_printer?.connected != true) ...[
                const LText('Состояние принтера недоступно'),
                TextButton(
                  onPressed: () => _run(() async {
                    final state = await client.printerState();
                    if (mounted) setState(() => _printer = state);
                  }),
                  child: const LText('Обновить'),
                ),
              ] else ...[
                const LText(
                  'Выберите слот. Повторный выбор назначенного слота убирает связь.',
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var slot = 0; slot <= 16; slot++)
                      OutlinedButton.icon(
                        onPressed:
                            spool['archived'] == true &&
                                _printer?.slots[slot] != spool['id']
                            ? null
                            : () => _bind(context, slot),
                        icon: Icon(
                          _printer?.slots[slot] == spool['id']
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          semanticLabel: _printer?.slots[slot] == spool['id']
                              ? context.tr('Назначено этой катушке')
                              : null,
                        ),
                        label: LText(
                          slot == 16
                              ? 'Внешняя катушка'
                              : 'Box ${slot ~/ 4 + 1} · ${slot % 4 + 1}',
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  Future<bool> _confirm(
    String title,
    String message, {
    String action = 'Подтвердить',
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: LText(title),
          content: LText(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const LText('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: LText(action),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _operationError = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        setState(
          () => _operationError = e is SpoolmanException ? e.message : 'Не удалось выполнить операцию. Обновите данные перед повтором.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _done() async {
    await onChanged();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _bind(BuildContext context, int slot) => _run(() async {
    final state = await client.printerState();
    if (!context.mounted) return;
    final current = state.slots[slot];
    final clear = current == spool['id'];
    final prefix = state.isPrintingOrPaused
        ? '${context.tr('Принтер печатает или приостановлен.')}\n'
        : '';
    final label = slot == 16
        ? context.tr('Внешняя катушка')
        : 'Box ${slot ~/ 4 + 1} · ${slot % 4 + 1}';
    if (!await _confirm(
      clear ? 'Убрать назначение катушки?' : 'Назначить катушку слоту?',
      '$prefix$label: ${current ?? '—'} → ${clear ? '—' : spool['id']}\n${context.tr('Для запоминания NFC-метки сначала дайте Box прочитать её в этом слоте.')}',
      action: clear ? 'Убрать назначение' : 'Назначить',
    )) {
      return;
    }
    if (!mounted) return;
    await client.assignSlot(
      slot: slot,
      spoolId: clear ? null : spool['id'] as int,
      allowDuringPrint: state.isPrintingOrPaused,
      requireUnchanged: true,
      expectedSpoolId: current,
    );
    await _done();
  });

  Future<void> _measure(BuildContext context) => _run(() async {
    final controller = TextEditingController();
    final key = GlobalKey<FormState>();
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const LText('Вес катушки с пластиком, г'),
        content: Form(
          key: key,
          child: TextFormField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (v) {
              final n = double.tryParse((v ?? '').replaceAll(',', '.'));
              return n == null || !n.isFinite || n < 0
                  ? context.tr('Введите допустимое число')
                  : null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const LText('Отмена'),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) {
                Navigator.pop(
                  context,
                  double.parse(controller.text.replaceAll(',', '.')),
                );
              }
            },
            child: const LText('Сохранить'),
          ),
        ],
      ),
    );
    // The route may still animate out while disposing its TextField.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    controller.dispose();
    if (value == null || !mounted) return;
    await client.measure(spool['id'] as int, value);
    await _done();
  });

  Future<void> _edit(
    BuildContext context,
    String entity,
    Map<String, dynamic> item,
  ) => _run(() async {
    final id = item['id'] as int;
    final fresh = switch (entity) {
      'spool' => await client.spool(id),
      'filament' => await client.filament(id),
      _ => await client.vendor(id),
    };
    final definitions = await client.fields(entity);
    if (!mounted) return;
    if (entity != 'spool' &&
        !await _confirm(
          'Изменить общие данные?',
          'Изменение затронет все катушки с этим филаментом или производителем.',
        )) {
      return;
    }
    if (!context.mounted) return;
    final changes = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => SpoolmanEditor(
        entity: entity,
        value: fresh,
        extraDefinitions: definitions,
      ),
    );
    if (changes == null || changes.isEmpty || !mounted) return;
    await client.patch(entity, id, changes, expected: fresh);
    await _done();
  });

  Future<void> _linkUid(BuildContext context) => _run(() async {
    final uid = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const ReadUidDialog(),
    );
    if (uid == null || !context.mounted) return;
    if (!await _confirm(
      'Связать NFC-метку?',
      'UID $uid → #${spool['id']}\n${context.tr('Связь сохраняется в Spoolman. Назначение слоту Valve Oil выполняется отдельно.')}',
    )) {
      return;
    }
    if (!mounted) return;
    await client.linkPhysicalTag(spool['id'] as int, uid);
    await _done();
  });

  Future<void> _prepare(BuildContext context) => _run(() async {
    final fresh = await client.spool(spool['id'] as int);
    if (!context.mounted) return;
    final kind = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const LText('Формат метки'),
        children: [
          for (final name in ['Valve Oil', 'OpenSpool', 'Snapmaker U1'])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, name),
              child: Text(name),
            ),
        ],
      ),
    );
    if (kind == null || !context.mounted) return;
    final app = context.read<AppState>();
    Widget page;
    if (kind == 'Valve Oil') {
      final colors = spoolColors(fresh);
      QidiValveOilMaterial? selected;
      final material = await showDialog<QidiValveOilMaterial>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, update) => AlertDialog(
            title: const LText('Выберите профиль Valve Oil'),
            content: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${spoolFilament(fresh)['name'] ?? ''} · ${spoolFilament(fresh)['material'] ?? ''}',
                  ),
                  ValveOilMaterialPicker(
                    selected: selected,
                    onChanged: (value) => update(() => selected = value),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const LText('Отмена'),
              ),
              FilledButton(
                onPressed: selected == null
                    ? null
                    : () => Navigator.pop(context, selected),
                child: const LText('Выбрать'),
              ),
            ],
          ),
        ),
      );
      if (material == null || !context.mounted) return;
      app.qidiValveOilId = material.id;
      app.qidiValveOilName =
          spoolFilament(fresh)['name']?.toString() ?? material.name;
      app.qidiValveOilColors = colors
          .map((v) => '#${v.substring(0, 6)}')
          .toList();
      app.qidiWriteFormat = QidiTagFormat.valveOil;
      page = const QidiPage(initialWrite: true);
    } else {
      final profile = kind == 'Snapmaker U1'
          ? OpenSpoolProfile.u1
          : OpenSpoolProfile.standard;
      final data = spoolToOpenSpool(fresh, profile);
      app.openspoolProfile = profile;
      app.openspoolTier = profile == OpenSpoolProfile.u1
          ? OpenSpoolTier.all
          : OpenSpoolTier.standard;
      page = OpenSpoolPage(initialData: data);
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text('$kind · #${spool['id']}')),
          body: page,
        ),
      ),
    );
  });
}

class _ObjectFields extends StatelessWidget {
  const _ObjectFields({required this.value});
  final dynamic value;
  @override
  Widget build(BuildContext context) {
    if (value is Map) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: (value as Map).entries
            .map(
              (entry) => Padding(
                padding: const EdgeInsets.only(top: 5),
                child: entry.value is Map || entry.value is List
                    ? ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: LText(spoolmanLabel('${entry.key}')),
                        children: [_ObjectFields(value: entry.value)],
                      )
                    : VoDataRow(
                        label: context.tr(spoolmanLabel('${entry.key}')),
                        value: '${entry.value ?? '—'}',
                      ),
              ),
            )
            .toList(),
      );
    }
    if (value is List) {
      return Column(
        children: (value as List)
            .map((item) => _ObjectFields(value: item))
            .toList(),
      );
    }
    return LText('$value');
  }
}

class _ColorChip extends StatelessWidget {
  const _ColorChip({required this.hex});
  final String hex;
  @override
  Widget build(BuildContext context) {
    final raw = hex.split(',').first.replaceAll('#', '');
    final rgb = raw.length >= 6
        ? int.tryParse(raw.substring(0, 6), radix: 16)
        : null;
    return CircleAvatar(
      backgroundColor: rgb == null ? VoDesign.inset : Color(0xFF000000 | rgb),
      child: const Icon(Icons.inventory_2_outlined),
    );
  }
}

class _Error extends StatelessWidget {
  const _Error({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Card(
      color: Theme.of(context).colorScheme.errorContainer,
      child: Padding(padding: const EdgeInsets.all(12), child: LText(message)),
    ),
  );
}
