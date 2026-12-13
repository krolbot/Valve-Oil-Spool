import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_update_service.dart';

enum UpdatePhase {
  idle,
  checking,
  current,
  available,
  downloading,
  waiting,
  ready,
  permission,
  error,
}

class AppUpdateController extends ChangeNotifier with WidgetsBindingObserver {
  AppUpdateController({
    AppUpdateService? service,
    MethodChannel? channel,
    Future<PackageInfo> Function()? packageInfo,
    bool? supported,
    this.pollInterval = const Duration(seconds: 1),
  }) : _service = service ?? AppUpdateService(),
       _channel =
           channel ?? const MethodChannel('io.github.krolbot.vospool/updates'),
       _packageInfo = packageInfo ?? PackageInfo.fromPlatform,
       supported =
           supported ??
           (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  final AppUpdateService _service;
  final MethodChannel _channel;
  final Future<PackageInfo> Function() _packageInfo;
  final bool supported;
  final Duration pollInterval;
  SharedPreferences? _preferences;
  Timer? _timer;
  Future<void>? _initialization;
  bool _disposed = false;
  bool _observing = false;
  bool _refreshing = false;
  bool _foreground = true;
  int _revision = 0;
  int _installedCode = 0;
  bool busy = false;
  bool automatic = true;
  String installedVersion = '—';
  UpdatePhase phase = UpdatePhase.idle;
  AppRelease? release;
  String? error;
  String? preferenceError;
  int downloadedBytes = 0;

  bool get hasDownload => const {
    UpdatePhase.downloading,
    UpdatePhase.waiting,
    UpdatePhase.ready,
    UpdatePhase.permission,
  }.contains(phase);
  bool get canCheck => !busy && !hasDownload && phase != UpdatePhase.checking;
  bool get hasUpdate => release != null && phase != UpdatePhase.current;
  double? get progress =>
      release == null ? null : (downloadedBytes / release!.size).clamp(0, 1);

  Future<void> initialize() => _initialization ??= _initialize();
  Future<void> _initialize() async {
    if (!supported) return;
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    phase = UpdatePhase.idle;
    error = null;
    busy = true;
    _notify();
    try {
      final info = await _packageInfo();
      final code = int.tryParse(info.buildNumber);
      if (code == null || code <= 0 || info.packageName != updatePackage) {
        throw const UpdateException('unavailable');
      }
      _installedCode = code;
      installedVersion = info.version;
      _preferences = await SharedPreferences.getInstance();
      automatic = _preferences!.getBool('updates_automatic') ?? true;
      if (_disposed) return;
      await refresh();
    } catch (_) {
      error = 'unavailable';
      phase = UpdatePhase.error;
    } finally {
      busy = false;
      _notify();
    }
    if (!_disposed && phase == UpdatePhase.idle) {
      await check(automaticCheck: true);
    }
  }

  Future<void> setAutomatic(bool value) async {
    try {
      if (_preferences == null ||
          !await _preferences!.setBool('updates_automatic', value)) {
        throw const UpdateException('storage');
      }
      automatic = value;
      preferenceError = null;
      _notify();
      if (value) await check(automaticCheck: true);
    } catch (_) {
      preferenceError = 'storage';
      _notify();
    }
  }

  Future<void> check({bool automaticCheck = false}) async {
    if (_disposed || !supported || !canCheck || _installedCode == 0) return;
    final now = DateTime.now();
    if (automaticCheck) {
      if (!automatic) return;
      final last = _preferences?.getInt('updates_last_attempt');
      if (last != null &&
          now.difference(DateTime.fromMillisecondsSinceEpoch(last)) <
              const Duration(hours: 6)) {
        return;
      }
    }
    final revision = ++_revision;
    phase = UpdatePhase.checking;
    error = null;
    release = null;
    _notify();
    try {
      await _preferences?.setInt(
        'updates_last_attempt',
        now.millisecondsSinceEpoch,
      );
      final candidate = await _service.latest();
      if (!_current(revision)) return;
      release = candidate != null && candidate.versionCode > _installedCode
          ? candidate
          : null;
      phase = release == null ? UpdatePhase.current : UpdatePhase.available;
    } catch (e) {
      if (!_current(revision)) return;
      error = e is UpdateException ? e.code : 'network';
      phase = UpdatePhase.error;
    }
    if (_current(revision)) _notify();
  }

  Future<void> retry() async {
    if (busy) return;
    if (_installedCode == 0 || _preferences == null) {
      _initialization = null;
      await initialize();
      return;
    }
    if (const {'network', 'rate_limit', 'invalid_release'}.contains(error)) {
      await check();
      return;
    }
    final candidate = release;
    await refresh();
    if (hasDownload) return;
    if (candidate != null) {
      release = candidate;
      await download();
    } else {
      await check();
    }
  }

  Future<void> download() async {
    if (release == null || hasDownload || phase == UpdatePhase.checking) return;
    await _command('download', release!.toMap());
  }

  Future<void> cancel() async {
    if (busy) return;
    await _command('cancel');
  }

  Future<void> install() async {
    if (phase != UpdatePhase.ready) return;
    await _command('install');
  }

  Future<void> allowInstallation() async {
    if (phase != UpdatePhase.permission) return;
    await _command('permission');
  }

  Future<void> _command(String name, [Map<String, Object?>? arguments]) async {
    if (_disposed || busy) return;
    busy = true;
    final revision = ++_revision;
    _timer?.cancel();
    error = null;
    _notify();
    try {
      final result = await _channel
          .invokeMapMethod<String, Object?>(name, arguments)
          .timeout(const Duration(seconds: 60));
      if (_current(revision)) _apply(result);
    } catch (_) {
      if (_current(revision)) {
        phase = UpdatePhase.error;
        error = 'unavailable';
      }
    } finally {
      if (_current(revision)) {
        busy = false;
        _schedule();
        _notify();
      }
    }
  }

  Future<void> refresh() async {
    if (_disposed || !supported || _refreshing) return;
    _refreshing = true;
    final revision = _revision;
    try {
      final result = await _channel
          .invokeMapMethod<String, Object?>('status')
          .timeout(const Duration(seconds: 60));
      if (_current(revision)) {
        // An idle native downloader must not erase a catalog result.
        if (result?['phase'] != 'idle' ||
            hasDownload ||
            phase == UpdatePhase.idle) {
          _apply(result);
        }
      }
    } catch (_) {
      if (_current(revision)) {
        phase = UpdatePhase.error;
        error = 'unavailable';
      }
    } finally {
      _refreshing = false;
      if (_current(revision)) {
        _schedule();
        _notify();
      }
    }
  }

  void _apply(Map<String, Object?>? data) {
    if (data == null) throw const UpdateException('unavailable');
    phase = switch (data['phase']) {
      'idle' => UpdatePhase.idle,
      'downloading' => UpdatePhase.downloading,
      'waiting' => UpdatePhase.waiting,
      'ready' => UpdatePhase.ready,
      'permission' => UpdatePhase.permission,
      'error' => UpdatePhase.error,
      _ => throw const UpdateException('unavailable'),
    };
    final target = data['release'];
    if (target is Map) {
      release = AppRelease.fromMap(Map<String, Object?>.from(target));
    }
    if (phase == UpdatePhase.idle) {
      release = null;
      downloadedBytes = 0;
    }
    downloadedBytes = (data['bytes'] as int?) ?? downloadedBytes;
    error = data['error'] as String?;
  }

  void _schedule() {
    _timer?.cancel();
    if (_foreground &&
        !_disposed &&
        !busy &&
        (phase == UpdatePhase.downloading || phase == UpdatePhase.waiting)) {
      _timer = Timer(pollInterval, refresh);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      _timer?.cancel();
      return;
    }
    unawaited(_resume());
  }

  Future<void> _resume() async {
    await initialize();
    if (busy || phase == UpdatePhase.checking) return;
    await refresh();
    await check(automaticCheck: true);
  }

  bool _current(int revision) => !_disposed && revision == _revision;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _service.close();
    super.dispose();
  }
}
