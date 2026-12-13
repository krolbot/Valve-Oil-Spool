import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SnapmakerSettingsStore extends ChangeNotifier {
  static const int defaultPort = 7125;
  static const String _hostKey = 'snapmaker_host';
  static const String _portKey = 'snapmaker_port';

  String _host = '';
  int _port = defaultPort;
  Future<void>? _loadFuture;
  bool _loaded = false;

  String get host => _host;
  int get port => _port;
  bool get isLoaded => _loaded;
  bool get configured =>
      _loaded && _host.isNotEmpty && _port > 0 && _port <= 65535;

  Future<void> ensureLoaded() {
    return _loadFuture ??= _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final host = prefs.getString(_hostKey)?.trim() ?? '';
      final port = prefs.getInt(_portKey) ?? defaultPort;
      _host = host.contains('://')
          ? Uri.tryParse(host)?.host ?? ''
          : host.split('/').first.split(':').first;
      _port = port;
      _loaded = true;
      notifyListeners();
    } catch (_) {
      _loadFuture = null;
      notifyListeners();
    }
  }

  Future<void> save({required String host, required int port}) async {
    final trimmed = host.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Host не может быть пустым');
    }
    if (port < 1 || port > 65535) {
      throw ArgumentError('Порт должен быть от 1 до 65535');
    }

    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setInt(_portKey, port)) throw StateError(_portKey);
    try {
      if (!await prefs.setString(_hostKey, trimmed)) throw StateError(_hostKey);
    } catch (_) {
      await prefs.setInt(_portKey, _port);
      rethrow;
    }
    _host = trimmed;
    _port = port;
    _loaded = true;
    notifyListeners();
  }
}
