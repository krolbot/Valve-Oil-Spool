import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class SpoolmanException implements Exception {
  SpoolmanException(
    this.message, {
    this.statusCode,
    this.writeUncertain = false,
    this.fromSpoolman = false,
  });
  final String message;
  final int? statusCode;
  final bool writeUncertain;
  final bool fromSpoolman;
  @override
  String toString() => message;
}

class SpoolmanInventoryPage {
  const SpoolmanInventoryPage({required this.items, required this.total});
  final List<Map<String, dynamic>> items;
  final int? total;
}

class PrinterSpoolmanState {
  const PrinterSpoolmanState({
    required this.connected,
    required this.activeSpoolId,
    required this.pendingReports,
    required this.printState,
    this.loadedSlot,
    this.slots = const {},
    this.onlineBoxes = const {},
    this.insertedSlots = const {},
  });
  final bool connected;
  final int? activeSpoolId;
  final List<dynamic> pendingReports;
  final String? printState;
  final int? loadedSlot;
  final Map<int, int> slots;
  final Set<int> onlineBoxes;
  final Set<int> insertedSlots;

  bool canAssign(int slot) =>
      slot == 16 || (slot >= 0 && slot < 16 && onlineBoxes.contains(slot ~/ 4));

  bool get isPrintingOrPaused =>
      printState == 'printing' || printState == 'paused';
}

/// Routes Spoolman requests through the printer's Moonraker.
class SpoolmanClient {
  SpoolmanClient({required String baseUrl, this.apiKey, http.Client? client})
    : _base = validateBaseUrl(baseUrl),
      _client = client ?? http.Client();

  final Uri _base;
  final String? apiKey;
  final http.Client _client;
  bool _closed = false;

  static Uri validateBaseUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw ArgumentError('Укажите адрес Moonraker с http:// или https://.');
    }
    return uri;
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _client.close();
  }

  Future<SpoolmanInventoryPage> spools({
    String search = '',
    String? tag,
    bool includeArchived = false,
    int limit = 30,
    int offset = 0,
  }) async {
    final query = <String, String>{
      'limit': '$limit',
      'offset': '$offset',
      'allow_archived': '$includeArchived',
      'sort': 'id:desc',
    };
    if (search.trim().isNotEmpty) query['filament.name'] = search.trim();
    if (tag != null) {
      _validateTagUid(tag);
      query['tag'] = tag.toUpperCase();
    }
    final result = await _proxy('GET', '/v1/spool', query: query);
    final items = result.response;
    if (items is! List) {
      throw SpoolmanException('Spoolman вернул некорректный список катушек.');
    }
    final headers = result.headers;
    return SpoolmanInventoryPage(
      items: items
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(),
      total: int.tryParse(headers['x-total-count'] ?? ''),
    );
  }

  Future<Map<String, dynamic>> spool(int id) async =>
      _object(await _proxy('GET', '/v1/spool/$id'));

  Future<void> deleteSpool(int id, Map<String, dynamic> expected) async {
    if (id <= 0 || expected['id'] != id) {
      throw ArgumentError('Invalid spool ID or snapshot.');
    }
    final current = await spool(id);
    if (!_sameSnapshot(current, expected)) {
      throw SpoolmanException(
        'Данные изменились на сервере. Обновите катушку перед удалением.',
      );
    }
    try {
      await _proxy('DELETE', '/v1/spool/$id');
    } on SpoolmanException {
      // The write response may be lost after the server has deleted the spool.
    }
    try {
      final found = await spool(id);
      if (found['id'] != id) {
        throw SpoolmanException('Spoolman вернул некорректные данные.');
      }
    } on SpoolmanException catch (error) {
      if (error.fromSpoolman && error.statusCode == 404) return;
      throw SpoolmanException(
        'Не удалось проверить удаление. Обновите список в Spoolman перед повтором.',
        writeUncertain: true,
      );
    }
    throw SpoolmanException(
      'Катушка осталась в Spoolman. Обновите данные перед повтором.',
    );
  }

  static bool _sameSnapshot(Object? a, Object? b) {
    if (a is Map && b is Map) {
      return a.length == b.length &&
          a.keys.every(
            (key) => b.containsKey(key) && _sameSnapshot(a[key], b[key]),
          );
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var index = 0; index < a.length; index++) {
        if (!_sameSnapshot(a[index], b[index])) return false;
      }
      return true;
    }
    return a == b;
  }

  Future<Map<String, dynamic>> filament(int id) async =>
      _object(await _proxy('GET', '/v1/filament/$id'));
  Future<Map<String, dynamic>> vendor(int id) async =>
      _object(await _proxy('GET', '/v1/vendor/$id'));

  static Future<String> readerId() async {
    const key = 'spoolman_reader_id';
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(key);
    if (saved != null && RegExp(r'^vo-spool-[0-9a-f]{24}$').hasMatch(saved)) {
      return saved;
    }
    final random = Random.secure();
    final id =
        'vo-spool-${List.generate(12, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
    if (!await prefs.setString(key, id)) {
      throw SpoolmanException('Не удалось сохранить номер NFC-считывателя.');
    }
    return id;
  }

  Future<Map<String, dynamic>> reportScan(String uid, String format) async {
    _validateTagUid(uid);
    final id = await readerId();
    return _object(
      await _proxy(
        'POST',
        '/v1/tag/scan',
        body: {
          'uid': uid,
          'format': format,
          'reader_id': id,
          'name': 'VO Spool',
          'create': false,
        },
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _inventory(
    String entity, {
    Map<String, String>? query,
  }) async {
    final all = <Map<String, dynamic>>[];
    while (true) {
      final result = await _proxy(
        'GET',
        '/v1/$entity',
        query: {...?query, 'limit': '100', 'offset': '${all.length}'},
      );
      final value = result.response;
      if (value is! List || value.any((item) => item is! Map)) {
        throw SpoolmanException('Spoolman вернул некорректный список.');
      }
      all.addAll(value.map((item) => Map<String, dynamic>.from(item as Map)));
      if (value.length < 100) return all;
      if (all.length >= 10000) {
        throw SpoolmanException(
          'Слишком много филаментов или производителей. Уточните данные в Spoolman.',
        );
      }
    }
  }

  Future<List<Map<String, dynamic>>> vendors() => _inventory('vendor');
  Future<List<Map<String, dynamic>>> filaments() => _inventory('filament');

  Future<Map<String, dynamic>?> tagOwner(String uid) async {
    _validateTagUid(uid);
    final spoolsByUid = await spools(tag: uid, includeArchived: true, limit: 2);
    final filamentsByUid = await _inventory('filament', query: {'tag': uid});
    if (spoolsByUid.items.length > 1 ||
        filamentsByUid.length > 1 ||
        (spoolsByUid.items.isNotEmpty && filamentsByUid.isNotEmpty)) {
      throw SpoolmanException(
        'Метка связана с несколькими записями. Проверьте Spoolman.',
      );
    }
    if (spoolsByUid.items.isNotEmpty) {
      return {'kind': 'spool', 'id': spoolsByUid.items.single['id']};
    }
    if (filamentsByUid.isNotEmpty) {
      return {'kind': 'filament', 'id': filamentsByUid.single['id']};
    }
    return null;
  }

  Future<Map<String, dynamic>> createVendor(String name) =>
      _objectFromCreate('vendor', {'name': name});

  Future<Map<String, dynamic>> createFilament(Map<String, dynamic> body) =>
      _objectFromCreate('filament', body);

  Future<Map<String, dynamic>> createSpool(
    int filamentId, {
    num? initialWeight,
  }) => _objectFromCreate('spool', {
    'filament_id': filamentId,
    'initial_weight': ?initialWeight,
  });

  Future<Map<String, dynamic>> _objectFromCreate(
    String entity,
    Map<String, dynamic> body,
  ) => _objectFromProxy('POST', '/v1/$entity', body);

  Future<Map<String, dynamic>> _objectFromProxy(
    String method,
    String path,
    Map<String, dynamic> body,
  ) async {
    final result = await _proxy(method, path, body: body);
    if (result.response is! Map || (result.response as Map)['id'] is! int) {
      throw SpoolmanException(
        'Сервер не подтвердил номер созданной записи. Проверьте Spoolman.',
        writeUncertain: true,
      );
    }
    return _object(result);
  }

  Future<List<Map<String, dynamic>>> fields(String entity) async {
    final result = await _proxy('GET', '/v1/field/$entity');
    final value = result.response;
    if (value is! List) {
      throw SpoolmanException(
        'Spoolman вернул некорректные описания дополнительных полей.',
      );
    }
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<Map<String, dynamic>> patch(
    String entity,
    int id,
    Map<String, dynamic> body, {
    Map<String, dynamic>? expected,
  }) async {
    if (body.isEmpty) throw ArgumentError('Nothing changed.');
    if (!const {'spool', 'filament', 'vendor'}.contains(entity) || id <= 0) {
      throw ArgumentError('Invalid entity.');
    }
    if (expected != null) {
      final current = _object(await _proxy('GET', '/v1/$entity/$id'));
      for (final key in body.keys) {
        final before = const {'filament_id', 'vendor_id'}.contains(key)
            ? _map(expected[key.substring(0, key.length - 3)])['id']
            : expected[key];
        final now = const {'filament_id', 'vendor_id'}.contains(key)
            ? _map(current[key.substring(0, key.length - 3)])['id']
            : current[key];
        if (key == 'extra') {
          for (final extraKey in (body[key] as Map).keys) {
            if ((before as Map?)?[extraKey] != (now as Map?)?[extraKey]) {
              throw SpoolmanException(
                'Данные изменились на сервере. Обновите катушку перед редактированием.',
              );
            }
          }
        } else if (before != now) {
          throw SpoolmanException(
            'Данные изменились на сервере. Обновите катушку перед редактированием.',
          );
        }
      }
    }
    await _proxy('PATCH', '/v1/$entity/$id', body: body);
    return _object(await _proxy('GET', '/v1/$entity/$id'));
  }

  Future<Map<String, dynamic>> measure(int spoolId, double grossWeight) async {
    if (!grossWeight.isFinite || grossWeight < 0) {
      throw SpoolmanException('Вес должен быть неотрицательным числом.');
    }
    await _proxy(
      'PUT',
      '/v1/spool/$spoolId/measure',
      body: {'weight': grossWeight},
    );
    return spool(spoolId);
  }

  Future<Map<String, dynamic>> linkPhysicalTag(
    int spoolId,
    String uid, {
    String? format,
  }) async {
    _validateTagUid(uid);
    await _proxy(
      'POST',
      '/v1/spool/$spoolId/tag',
      body: {
        'uid': uid,
        if (format != null && format.isNotEmpty) 'format': format,
      },
    );
    final verified = await spool(spoolId);
    final tags = verified['tags'];
    if (tags is! List ||
        !tags.any((tag) => tag is Map && tag['uid'] == uid.toUpperCase())) {
      throw SpoolmanException('Spoolman не подтвердил привязку метки.');
    }
    return verified;
  }

  static void _validateTagUid(String uid) {
    if (!RegExp(r'^(?:[0-9A-Fa-f]{2}){4,10}$').hasMatch(uid)) {
      throw ArgumentError('The NFC UID must be hexadecimal.');
    }
  }

  Future<PrinterSpoolmanState> printerState() async {
    final status = await _moonraker('GET', '/server/spoolman/status');
    final objects = await _moonraker(
      'GET',
      '/printer/objects/query?vo_spoolman&print_stats&multi_color_controller&box_extras',
    );
    final statusMap = _map(status);
    final objectStatus = _map(_map(objects)['status']);
    final vo = objectStatus['vo_spoolman'];
    if (vo is! Map) {
      throw SpoolmanException('На принтере не найден модуль vo_spoolman.');
    }
    final voMap = Map<String, dynamic>.from(vo);
    if (voMap['spools'] is! Map) {
      throw SpoolmanException(
        'Не удалось проверить слоты принтера. Повторите попытку.',
      );
    }
    final printStats = objectStatus['print_stats'];
    if (printStats is! Map || printStats['state'] is! String) {
      throw SpoolmanException('Не удалось получить состояние принтера.');
    }
    final controller = objectStatus['multi_color_controller'];
    final extras = objectStatus['box_extras'];
    final count = controller is Map ? controller['box_count'] : null;
    final boxes = extras is Map ? extras['boxes'] : null;
    if (count is! int ||
        count < 0 ||
        count > 4 ||
        boxes is! List ||
        boxes.length != 4) {
      throw SpoolmanException(
        'Не удалось проверить подключённые Box. Обновите состояние принтера.',
      );
    }
    final onlineBoxes = <int>{};
    final insertedSlots = <int>{};
    for (var box = 0; box < boxes.length; box++) {
      final data = boxes[box];
      final online = data is Map ? data['is_online'] : null;
      if (online != 0 && online != 1) {
        throw SpoolmanException(
          'Не удалось проверить подключённые Box. Обновите состояние принтера.',
        );
      }
      if (online == 1) {
        onlineBoxes.add(box);
        if (data['slots'] is! List || (data['slots'] as List).length != 4) {
          throw SpoolmanException(
            'Не удалось проверить позиции Box. Обновите состояние принтера.',
          );
        }
        for (var position = 0; position < 4; position++) {
          final inserted = data['box_inserted_$position'];
          if (inserted != 0 && inserted != 1) {
            throw SpoolmanException(
              'Не удалось проверить позиции Box. Обновите состояние принтера.',
            );
          }
          if (inserted == 1) insertedSlots.add(box * 4 + position);
        }
      }
    }
    if (onlineBoxes.length != count) {
      throw SpoolmanException(
        'Число подключённых Box не совпадает с состоянием принтера.',
      );
    }
    final rawSlots = _map(voMap['spools']);
    final slots = <int, int>{};
    for (final entry in rawSlots.entries) {
      final slot = int.tryParse(entry.key.replaceFirst(RegExp(r'^slot'), ''));
      final spool = entry.value is int
          ? entry.value as int
          : int.tryParse('${entry.value}');
      if (slot == null ||
          slot < 0 ||
          slot > 16 ||
          (entry.value != null && (spool == null || spool < 0))) {
        throw SpoolmanException(
          'Не удалось проверить слоты принтера. Повторите попытку.',
        );
      }
      if (spool != null && spool > 0) {
        slots[slot] = spool;
      }
    }
    final loadedRaw = voMap['loaded_slot'];
    final loadedSlot = loadedRaw is String
        ? int.tryParse(loadedRaw.replaceFirst(RegExp(r'^slot'), ''))
        : loadedRaw is int
        ? loadedRaw
        : null;
    return PrinterSpoolmanState(
      connected: statusMap['spoolman_connected'] == true,
      activeSpoolId: _asInt(statusMap['spool_id']),
      pendingReports: statusMap['pending_reports'] is List
          ? statusMap['pending_reports'] as List
          : const [],
      printState: printStats['state'] as String,
      loadedSlot: loadedSlot,
      slots: slots,
      onlineBoxes: onlineBoxes,
      insertedSlots: insertedSlots,
    );
  }

  Future<void> assignSlot({
    required int slot,
    int? spoolId,
    bool allowDuringPrint = false,
    bool requireUnchanged = false,
    int? expectedSpoolId,
  }) async {
    if (slot < 0 || slot > 16 || (spoolId != null && spoolId <= 0)) {
      throw ArgumentError('Invalid slot or spool ID.');
    }
    if (spoolId != null) {
      final current = await spool(spoolId);
      if (current['archived'] == true) {
        throw SpoolmanException('Архивную катушку нельзя назначить принтеру.');
      }
    }
    final before = await printerState();
    if (requireUnchanged && before.slots[slot] != expectedSpoolId) {
      throw SpoolmanException(
        'Назначение слота изменилось. Обновите состояние и подтвердите заново.',
      );
    }
    if (!before.connected) {
      throw SpoolmanException('Принтер не подключён к Spoolman.');
    }
    if (spoolId != null && !before.canAssign(slot)) {
      throw SpoolmanException(
        'Этот Box больше не подключён. Обновите состояние принтера.',
      );
    }
    if (before.isPrintingOrPaused && !allowDuringPrint) {
      throw SpoolmanException(
        'Принтер печатает или приостановлен. Обновите состояние и подтвердите назначение.',
      );
    }
    await _moonraker(
      'POST',
      '/printer/gcode/script',
      body: {'script': 'VO_SPOOLMAN_SLOT SLOT=$slot SPOOL=${spoolId ?? 0}'},
    );
    final verified = await printerState();
    if (verified.slots[slot] != spoolId) {
      throw SpoolmanException('Принтер не подтвердил назначение катушки.');
    }
  }

  Future<_ProxyResult> _proxy(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    if (!RegExp(r'^/v1/').hasMatch(path) || method == 'GET' && body != null) {
      throw ArgumentError('Invalid Spoolman proxy request.');
    }
    final payload = <String, dynamic>{
      'use_v2_response': true,
      'request_method': method,
      'path': path,
      if (query != null && query.isNotEmpty)
        'query': Uri(queryParameters: query).query,
    };
    if (body != null) {
      payload['body'] = body;
    }
    final result = await _moonraker(
      'POST',
      '/server/spoolman/proxy',
      body: payload,
    );
    if (result is! Map ||
        !result.containsKey('response') ||
        !result.containsKey('error')) {
      return _ProxyResult(result, const {});
    }
    final map = _map(result);
    final error = _mapOrNull(map['error']);
    if (map['error'] != null) {
      throw SpoolmanException(
        _statusMessage(_asInt(error?['status_code'])),
        statusCode: _asInt(error?['status_code']),
        fromSpoolman: true,
      );
    }
    return _ProxyResult(map['response'], _stringMap(map['response_headers']));
  }

  Future<dynamic> _moonraker(
    String method,
    String endpoint, {
    Map<String, dynamic>? body,
  }) async {
    if (_closed) throw StateError('Client is closed.');
    final write = method != 'GET' && body?['request_method'] != 'GET';
    final endpointUri = Uri.parse(endpoint);
    final path =
        '${_base.path.replaceFirst(RegExp(r'/$'), '')}${endpointUri.path}';
    final uri = _base.replace(
      path: path,
      query: endpointUri.hasQuery ? endpointUri.query : null,
    );
    try {
      final response = await _client
          .send(
            http.Request(method, uri)
              ..followRedirects = false
              ..headers.addAll({
                'accept': 'application/json',
                if (body != null) 'content-type': 'application/json',
                if (apiKey != null && apiKey!.isNotEmpty) 'X-Api-Key': apiKey!,
              })
              ..body = body == null ? '' : jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));
      final bytes = <int>[];
      await response.stream
          .map((chunk) {
            if (bytes.length + chunk.length > 4 * 1024 * 1024) {
              throw SpoolmanException('Ответ сервера слишком большой.');
            }
            bytes.addAll(chunk);
            return chunk.length;
          })
          .drain<void>()
          .timeout(const Duration(seconds: 10));
      Object? decoded;
      try {
        decoded = jsonDecode(utf8.decode(bytes));
      } on FormatException {
        if (response.statusCode >= 200 && response.statusCode < 300) rethrow;
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (response.statusCode == 404 &&
            endpoint.startsWith('/server/spoolman/')) {
          final info = await _moonraker('GET', '/server/info');
          final components = _map(info)['components'];
          if (components is List && !components.contains('spoolman')) {
            throw SpoolmanException(
              'Spoolman не настроен в Moonraker. Настройте Spoolman на принтере, затем повторите подключение.',
              statusCode: 404,
            );
          }
        }
        throw SpoolmanException(
          _statusMessage(response.statusCode),
          statusCode: response.statusCode,
        );
      }
      if (decoded is! Map) {
        throw SpoolmanException(
          'Moonraker вернул некорректный ответ.',
          writeUncertain: write,
        );
      }
      final map = Map<String, dynamic>.from(decoded);
      if (map['error'] != null) {
        throw SpoolmanException(
          _statusMessage(_asInt(_map(map['error'])['code'])),
        );
      }
      return map.containsKey('result') ? map['result'] : map;
    } on TimeoutException {
      throw SpoolmanException(
        method == 'GET' || body?['request_method'] == 'GET'
            ? 'Принтер не ответил вовремя.'
            : 'Ответ на запись не получен. Обновите данные перед повтором: изменение могло сохраниться.',
        writeUncertain: write,
      );
    } on FormatException {
      throw SpoolmanException(
        'Принтер вернул некорректный ответ.',
        writeUncertain: write,
      );
    } on SpoolmanException {
      rethrow;
    } catch (_) {
      throw SpoolmanException(
        'Не удалось подключиться к принтеру. Проверьте адрес Moonraker.',
        writeUncertain: write,
      );
    }
  }

  static Map<String, dynamic> _object(_ProxyResult result) {
    if (result.response is! Map) {
      throw SpoolmanException('Spoolman вернул некорректные данные.');
    }
    return Map<String, dynamic>.from(result.response as Map);
  }

  static Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};
  static Map<String, dynamic>? _mapOrNull(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : null;
  static Map<String, String> _stringMap(dynamic value) => value is Map
      ? value.map((key, item) => MapEntry('$key'.toLowerCase(), '$item'))
      : const {};
  static int? _asInt(dynamic value) =>
      value is int ? value : int.tryParse('$value');
  static String _statusMessage(int? code) => switch (code) {
    401 || 403 => 'Доступ запрещён. Проверьте API-ключ Moonraker.',
    404 =>
      'Объект или функция не найдены. Проверьте версии Spoolman и Valve Oil.',
    409 => 'Эта NFC-метка уже связана с другой катушкой. Связь не изменена.',
    422 => 'Spoolman отклонил значения полей. Проверьте введённые данные.',
    _ => 'Запрос не выполнен${code == null ? '' : ' (HTTP $code)'}.',
  };
}

class _ProxyResult {
  const _ProxyResult(this.response, this.headers);
  final dynamic response;
  final Map<String, String> headers;
}
