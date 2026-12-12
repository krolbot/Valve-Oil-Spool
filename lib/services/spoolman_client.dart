import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class SpoolmanException implements Exception {
  SpoolmanException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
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
  });
  final bool connected;
  final int? activeSpoolId;
  final List<dynamic> pendingReports;
  final String? printState;
  final int? loadedSlot;
  final Map<int, int> slots;

  bool get isPrintingOrPaused =>
      printState == 'printing' || printState == 'paused';
}

/// Moonraker-only Spoolman transport. It deliberately never calls a Spoolman
/// host directly, so the inventory chosen here is the printer's inventory.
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
  Future<Map<String, dynamic>> filament(int id) async =>
      _object(await _proxy('GET', '/v1/filament/$id'));
  Future<Map<String, dynamic>> vendor(int id) async =>
      _object(await _proxy('GET', '/v1/vendor/$id'));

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
      '/printer/objects/query?vo_spoolman&print_stats',
    );
    final statusMap = _map(status);
    final objectStatus = _map(_map(objects)['status']);
    final vo = objectStatus['vo_spoolman'];
    if (vo is! Map) {
      throw SpoolmanException('На принтере не найден модуль vo_spoolman.');
    }
    final voMap = Map<String, dynamic>.from(vo);
    final rawSlots = _map(voMap['spools']);
    final slots = <int, int>{};
    for (final entry in rawSlots.entries) {
      final slot = int.tryParse(entry.key.replaceFirst(RegExp(r'^slot'), ''));
      final spool = entry.value is int
          ? entry.value as int
          : int.tryParse('${entry.value}');
      if (slot != null &&
          spool != null &&
          slot >= 0 &&
          slot <= 16 &&
          spool > 0) {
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
      printState: _map(objectStatus['print_stats'])['state'] as String?,
      loadedSlot: loadedSlot,
      slots: slots,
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
        throw SpoolmanException('Moonraker вернул некорректный ответ.');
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
      );
    } on FormatException {
      throw SpoolmanException('Принтер вернул некорректный ответ.');
    } on SpoolmanException {
      rethrow;
    } catch (_) {
      throw SpoolmanException(
        'Не удалось подключиться к принтеру. Проверьте адрес Moonraker.',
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
