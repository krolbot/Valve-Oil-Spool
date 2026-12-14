import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../services/spoolman_client.dart';
import '../tag/write_tag.dart';
import '../tag/scan_result.dart';
import '../../core/nfc/nfc_service.dart';
import 'spoolman_connection.dart';
import 'spoolman_editor.dart';
import 'read_uid_dialog.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';

class SpoolmanPage extends StatefulWidget {
  const SpoolmanPage({this.clientFactory, this.uid, super.key});
  final String? uid;

  static Future<void> open(BuildContext context, {String? uid}) async {
    if (context.read<AppState>().moonrakerUrl.isEmpty) {
      final saved = await SpoolmanConnection.open(context);
      if (!context.mounted || saved != true) return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Spoolman')),
          body: SafeArea(top: false, child: SpoolmanPage(uid: uid)),
        ),
      ),
    );
  }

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
  String? _inventoryError;
  String? _printerError;
  bool _archived = false;
  bool _loading = false;
  bool _printerLoading = false;
  bool _openingSpool = false;
  bool _findingTag = false;
  late String? _pendingUid = widget.uid;
  String? _error;
  int _offset = 0;
  int? _selectedId;
  int _revision = 0;
  bool _restored = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _editConnection() async {
    final saved = await SpoolmanConnection.open(context);
    if (!mounted || saved != true) return;
    setState(() => _restored = false);
    await _restore();
  }

  Future<void> _restore() async {
    final url = context.read<AppState>().moonrakerUrl;
    try {
      final key = await SpoolmanConnection.savedKey(url);
      if (!mounted) return;
      _resetClient(url, key);
    } catch (_) {
      if (!mounted) return;
      _client?.close();
      _client = null;
      setState(() {
        _error = 'Не удалось прочитать сохранённый ключ. Подключитесь заново.';
        _restored = true;
      });
      return;
    }
    setState(() => _restored = true);
    await _refresh();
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
    final uid = _pendingUid;
    if (uid != null &&
        mounted &&
        identical(client, _client) &&
        generation == _revision &&
        _page != null &&
        ModalRoute.isCurrentOf(context) == true) {
      await _findByTag(uid);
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
    if (!_restored) return const Center(child: CircularProgressIndicator());
    if (_client == null) {
      return VoList(
        children: [
          if (_error != null) _Error(message: _error!),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _editConnection,
            child: const LText('Подключение Spoolman'),
          ),
        ],
      );
    }
    final busy = _loading || _findingTag || _openingSpool;
    final nfc = context.watch<NfcService>();
    return VoList(
      children: [
        Row(
          children: [
            Expanded(
              child: LText(
                'Катушки',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              tooltip: context.tr('Подключение'),
              onPressed: busy ? null : _editConnection,
              icon: const Icon(Icons.settings_outlined),
            ),
            IconButton(
              tooltip: context.tr('Обновить'),
              onPressed: busy ? null : _refresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed:
              busy || (_pendingUid == null && (!nfc.isAvailable || nfc.isBusy))
              ? null
              : () => _findByTag(_pendingUid),
          icon: _findingTag
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.nfc),
          label: LText(
            _pendingUid == null ? 'Найти по метке' : 'Найти по считанной метке',
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: busy || !nfc.isAvailable || nfc.isBusy
              ? null
              : () => readTag(context),
          icon: const Icon(Icons.add_circle_outline),
          label: const LText('Добавить катушку по NFC'),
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
        if (_error != null) _Error(message: _error!),
        if (_inventoryError != null) ...[
          _Error(message: _inventoryError!),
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
        if (_page != null) ...[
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
    final multi = '${filament['multi_color_hexes'] ?? ''}'.trim();
    return Card(
      child: ListTile(
        selected: _selectedId == id,
        leading: _ColorChip(
          hex: multi.isEmpty ? '${filament['color_hex'] ?? ''}' : multi,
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

  Future<void> _findByTag([String? scannedUid]) async {
    final client = _client;
    if (client == null || _findingTag) return;
    setState(() {
      _findingTag = true;
      _error = null;
    });
    try {
      final uid =
          scannedUid ??
          await showDialog<String>(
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
      _pendingUid = null;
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
      if (!mounted ||
          !identical(client, _client) ||
          ModalRoute.isCurrentOf(context) != true) {
        return;
      }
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

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state});
  final PrinterSpoolmanState state;

  String _slot(BuildContext context, int slot) => slot == 16
      ? context.tr('Внешняя катушка')
      : 'Box ${slot ~/ 4 + 1} · ${slot ~/ 4 + 1}${'ABCD'[slot % 4]}';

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
  bool get _hasAssignment =>
      _printer?.slots.values.contains(spool['id']) == true;
  bool get _canRemove => _printer?.connected == true && !_hasAssignment;

  String _slotName(BuildContext context, int slot) => slot == 16
      ? context.tr('Внешняя катушка')
      : 'Box ${slot ~/ 4 + 1} · ${slot ~/ 4 + 1}${'ABCD'[slot % 4]}';
  List<String> get _linkedUids =>
      (spool['tags'] as List?)
          ?.whereType<Map>()
          .map((tag) => tag['uid'])
          .whereType<String>()
          .toList() ??
      [];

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
              if (_linkedUids.isNotEmpty) ...[
                LText('Метки: ${_linkedUids.join(', ')}'),
                const SizedBox(height: 8),
              ],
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
                    label: LText(
                      _linkedUids.isEmpty
                          ? 'Связать NFC-метку'
                          : 'Добавить ещё NFC-метку',
                    ),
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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: spool['archived'] == true || _canRemove
                        ? _archive
                        : null,
                    icon: Icon(
                      spool['archived'] == true
                          ? Icons.unarchive_outlined
                          : Icons.archive_outlined,
                    ),
                    label: LText(
                      spool['archived'] == true
                          ? 'Вернуть из архива'
                          : 'В архив',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _canRemove ? _delete : null,
                    icon: const Icon(Icons.delete_outline),
                    label: const LText('Удалить катушку'),
                  ),
                ],
              ),
              if (_hasAssignment)
                const VoNotice(
                  'Сначала уберите назначение катушки со всех слотов.',
                ),
              const SizedBox(height: 12),
              LText(
                'Назначение принтеру',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (_printer?.connected != true) ...[
                const LText('Состояние принтера недоступно'),
                TextButton(
                  onPressed: () => _run(() async {
                    await _readPrinter();
                  }),
                  child: const LText('Обновить'),
                ),
              ] else ...[
                if (!_hasAssignment) const LText('Не назначена слоту'),
                for (final entry in _printer!.slots.entries)
                  if (entry.value == spool['id'])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(_slotName(context, entry.key)),
                      subtitle:
                          entry.key != 16 &&
                              !_printer!.onlineBoxes.contains(entry.key ~/ 4)
                          ? const LText('Box отключён')
                          : null,
                      trailing: TextButton(
                        onPressed: () => _bind(entry.key),
                        child: const LText('Убрать назначение'),
                      ),
                    ),
                if (spool['archived'] != true)
                  OutlinedButton.icon(
                    onPressed: _chooseSlot,
                    icon: const Icon(Icons.add_circle_outline),
                    label: LText(
                      _hasAssignment ? 'Изменить слот' : 'Назначить слот',
                    ),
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

  Future<PrinterSpoolmanState> _readPrinter() async {
    setState(() => _printer = null);
    final state = await client.printerState();
    if (mounted) setState(() => _printer = state);
    return state;
  }

  Future<void> _chooseSlot() => _run(() async {
    final state = await _readPrinter();
    if (!state.connected) {
      throw SpoolmanException('Принтер не подключён к Spoolman.');
    }
    if (!mounted) return;
    final slot = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const LText('Выбрать слот'),
        content: SizedBox(
          width: 420,
          height: 440,
          child: ListView(
            children: [
              for (final box in state.onlineBoxes.toList()..sort()) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'Box ${box + 1}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                for (var position = 0; position < 4; position++)
                  _slotChoice(context, state, box * 4 + position),
              ],
              _slotChoice(context, state, 16),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const LText('Отмена'),
          ),
        ],
      ),
    );
    if (slot != null && mounted) await _bindSlot(slot);
  });

  Widget _slotChoice(
    BuildContext context,
    PrinterSpoolmanState state,
    int slot,
  ) {
    final occupant = state.slots[slot];
    return ListTile(
      title: Text(_slotName(context, slot)),
      subtitle: Text(
        [
          occupant == null
              ? context.tr('Нет назначения в Spoolman')
              : '${context.tr('Катушка')} #$occupant',
          if (slot != 16)
            state.insertedSlots.contains(slot)
                ? context.tr('Катушка вставлена')
                : context.tr('Катушка не вставлена'),
        ].join(' · '),
      ),
      enabled: occupant != spool['id'],
      onTap: occupant == spool['id']
          ? null
          : () => Navigator.pop(context, slot),
    );
  }

  Future<void> _requireUnassigned() async {
    final state = await _readPrinter();
    if (!state.connected) {
      throw SpoolmanException(
        'Состояние принтера недоступно. Обновите данные и повторите.',
      );
    }
    if (!mounted) return;
    if (state.slots.values.contains(spool['id'])) {
      throw SpoolmanException(
        'Сначала уберите назначение катушки со всех слотов.',
      );
    }
  }

  Future<void> _archive() => _run(() async {
    final archived = spool['archived'] == true;
    if (!await _confirm(
      archived ? 'Вернуть катушку из архива?' : 'Отправить катушку в архив?',
      archived
          ? 'Катушка #${spool['id']} снова появится среди активных. Назначение слоту не изменится.'
          : 'Катушка #${spool['id']} останется в Spoolman вместе с NFC-связями, но исчезнет из списка активных.',
      action: archived ? 'Вернуть из архива' : 'В архив',
    )) {
      return;
    }
    if (!mounted) return;
    if (!archived) await _requireUnassigned();
    if (!mounted) return;
    final updated = await client.patch('spool', spool['id'] as int, {
      'archived': !archived,
    }, expected: spool);
    if (updated['archived'] != !archived) {
      throw SpoolmanException(
        'Spoolman не подтвердил изменение архива. Обновите данные.',
      );
    }
    await _done();
  });

  Future<void> _delete() => _run(() async {
    if (!await _confirm(
      'Удалить катушку навсегда?',
      'Катушка #${spool['id']} будет удалена из Spoolman без возможности восстановления. Её NFC-связи исчезнут; филамент и производитель останутся.',
      action: 'Удалить катушку',
    )) {
      return;
    }
    if (!mounted) return;
    await _requireUnassigned();
    if (!mounted) return;
    await client.deleteSpool(spool['id'] as int, spool);
    await _done();
  });

  Future<void> _bind(int slot) => _run(() => _bindSlot(slot, clear: true));

  Future<void> _bindSlot(int slot, {bool clear = false}) async {
    final state = await _readPrinter();
    if (!mounted) return;
    if (!state.connected) {
      throw SpoolmanException('Принтер не подключён к Spoolman.');
    }
    final current = state.slots[slot];
    if (clear ? current != spool['id'] : current == spool['id']) {
      throw SpoolmanException(
        'Назначение слота изменилось. Обновите состояние и подтвердите заново.',
      );
    }
    if (!clear && spool['archived'] == true) {
      throw SpoolmanException('Архивную катушку нельзя назначить принтеру.');
    }
    final prefix = state.isPrintingOrPaused
        ? '${context.tr('Принтер печатает или приостановлен.')}\n'
        : '';
    final label = _slotName(context, slot);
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
  }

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
    final owner = await client.tagOwner(uid);
    if (!mounted || !context.mounted) return;
    if (owner != null) {
      throw SpoolmanException(
        owner['kind'] == 'spool'
            ? 'Метка уже связана с катушкой #${owner['id']}.'
            : 'Метка связана с филаментом #${owner['id']}.',
      );
    }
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
    await startWrite(context, spool: fresh);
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
    final colors = hex.split(',').map((part) {
      final raw = part.trim().replaceFirst('#', '');
      if (!RegExp(r'^(?:[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$').hasMatch(raw)) {
        return null;
      }
      final rgb = int.parse(raw.substring(0, 6), radix: 16);
      final alpha = raw.length == 8
          ? int.parse(raw.substring(6), radix: 16)
          : 255;
      return Color((alpha << 24) | rgb);
    }).toList();
    return Semantics(
      label: hex,
      child: SizedBox.square(
        dimension: 40,
        child: ClipOval(
          child: colors.any((color) => color == null)
              ? const ColoredBox(
                  color: VoDesign.inset,
                  child: Icon(Icons.inventory_2_outlined),
                )
              : Row(
                  children: [
                    for (final color in colors)
                      Expanded(
                        child: ColoredBox(
                          color: color!,
                          child: const SizedBox.expand(),
                        ),
                      ),
                  ],
                ),
        ),
      ),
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
