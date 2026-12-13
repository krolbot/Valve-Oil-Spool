import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nfc_spool/services/app_update_service.dart';
import 'package:nfc_spool/services/app_update_controller.dart';

final target = AppRelease(
  version: '0.4.0',
  versionCode: 20,
  size: 100,
  sha256: 'a' * 64,
  url: AppRelease.assetUrl('0.4.0', 'VO-Spool-0.4.0.apk'),
  notes: 'Changes',
);
Map<String, Object?> catalog() => {
  'tag_name': 'v0.4.0',
  'draft': false,
  'prerelease': false,
  'body': 'Changes',
  'assets': [
    {
      'name': 'VO-Spool-0.4.0.apk',
      'size': 100,
      'digest': 'sha256:${target.sha256}',
      'browser_download_url': target.url,
    },
    {
      'name': 'build-info.json',
      'browser_download_url': AppRelease.assetUrl('0.4.0', 'build-info.json'),
    },
  ],
};
Map<String, Object?> metadata() => {
  ...target.toMap(),
  'package': updatePackage,
  'certificateSha256': updateCertificate,
};

class FakeCatalog extends AppUpdateService {
  int calls = 0;
  Future<AppRelease?> Function() respond = () async => target;
  @override
  Future<AppRelease?> latest() {
    calls++;
    return respond();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('io.github.krolbot.vospool/updates');
  final controllers = <AppUpdateController>[];
  late Future<Object?> Function(MethodCall) native;
  late FakeCatalog service;
  Future<AppUpdateController> controller() async {
    final value = AppUpdateController(
      service: service,
      channel: channel,
      supported: true,
      pollInterval: const Duration(hours: 1),
      packageInfo: () async => PackageInfo(
        appName: 'VO Spool',
        packageName: updatePackage,
        version: '0.3.3',
        buildNumber: '9',
      ),
    );
    controllers.add(value);
    await value.initialize();
    return value;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({'updates_automatic': false});
    native = (_) async => {'phase': 'idle'};
    service = FakeCatalog();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) => native(call));
  });
  tearDown(() {
    for (final value in controllers) {
      value.dispose();
    }
    controllers.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'initialization failure can be retried on the same controller',
    () async {
      var attempts = 0;
      final c = AppUpdateController(
        service: service,
        channel: channel,
        supported: true,
        packageInfo: () async {
          if (++attempts == 1) throw StateError('Temporary platform failure');
          return PackageInfo(
            appName: 'VO Spool',
            packageName: updatePackage,
            version: '0.3.3',
            buildNumber: '9',
          );
        },
      );
      controllers.add(c);
      await c.initialize();
      expect(c.phase, UpdatePhase.error);
      await c.retry();
      expect(c.phase, UpdatePhase.idle);
      await c.check();
      expect(c.phase, UpdatePhase.available);
      expect(attempts, 2);
    },
  );
  test('catalog binds release, APK and build info', () async {
    final requests = <Uri>[];
    final api = AppUpdateService(
      client: MockClient((req) async {
        requests.add(req.url);
        return http.Response(
          jsonEncode(req.url.host == 'api.github.com' ? catalog() : metadata()),
          200,
        );
      }),
    );
    final result = await api.latest();
    expect(result!.toMap(), target.toMap());
    expect(requests.length, 2);
    api.close();
  });
  for (final code in [403, 429, 500]) {
    test('catalog HTTP $code is a retryable failure', () async {
      final api = AppUpdateService(
        client: MockClient((_) async => http.Response('', code)),
      );
      await expectLater(api.latest(), throwsA(isA<UpdateException>()));
      api.close();
    });
  }
  test('no published release is not a network error', () async {
    final api = AppUpdateService(
      client: MockClient((_) async => http.Response('', 404)),
    );
    expect(await api.latest(), isNull);
    api.close();
  });
  for (final field in [
    'package',
    'certificateSha256',
    'version',
    'size',
    'sha256',
    'versionCode',
  ]) {
    test('catalog rejects inconsistent $field', () async {
      final data = metadata()..[field] = 'invalid';
      final api = AppUpdateService(
        client: MockClient(
          (req) async => http.Response(
            jsonEncode(req.url.host == 'api.github.com' ? catalog() : data),
            200,
          ),
        ),
      );
      await expectLater(api.latest(), throwsA(isA<UpdateException>()));
      api.close();
    });
  }
  for (final mutate in <void Function(Map<String, Object?>)>[
    (d) => d['prerelease'] = true,
    (d) => d['draft'] = true,
    (d) => d['tag_name'] = 'v0.4.0-beta',
    (d) => d['assets'] = [],
    (d) => (d['assets'] as List)[0]['browser_download_url'] =
        'https://evil.invalid/app.apk',
  ]) {
    test(
      'catalog rejects untrusted or incomplete release before asset fetch',
      () async {
        final data = catalog();
        mutate(data);
        int requests = 0;
        final api = AppUpdateService(
          client: MockClient((_) async {
            requests++;
            return http.Response(jsonEncode(data), 200);
          }),
        );
        await expectLater(api.latest(), throwsA(isA<UpdateException>()));
        expect(requests, 1);
        api.close();
      },
    );
  }
  test('catalog bounds response size and rejects malformed JSON', () async {
    for (final body in ['{', 'x' * (256 * 1024 + 1)]) {
      final api = AppUpdateService(
        client: MockClient((_) async => http.Response(body, 200)),
      );
      await expectLater(api.latest(), throwsA(isA<UpdateException>()));
      api.close();
    }
  });
  test('manual check offers only a strictly newer native version', () async {
    final c = await controller();
    expect(service.calls, 0);
    await c.check();
    expect(c.phase, UpdatePhase.available);
    service.respond = () async =>
        AppRelease.fromMap({...target.toMap(), 'versionCode': 9});
    await c.check();
    expect(c.phase, UpdatePhase.current);
    expect(c.release, isNull);
    service.respond = () async =>
        AppRelease.fromMap({...target.toMap(), 'versionCode': 8});
    await c.check();
    expect(c.phase, UpdatePhase.current);
  });
  test('automatic checking persists opt-out and throttles checks', () async {
    SharedPreferences.setMockInitialValues({});
    final c = await controller();
    expect(service.calls, 1);
    await c.check(automaticCheck: true);
    expect(service.calls, 1);
    await c.setAutomatic(false);
    await c.check(automaticCheck: true);
    expect(service.calls, 1);
    expect(
      (await SharedPreferences.getInstance()).getBool('updates_automatic'),
      false,
    );
    await c.check();
    expect(service.calls, 2);
  });
  test('parallel checks coalesce and cancelled result cannot return', () async {
    final gate = Completer<AppRelease?>();
    service.respond = () => gate.future;
    final c = await controller();
    final pending = c.check();
    await c.check();
    expect(service.calls, lessThanOrEqualTo(1));
    await c.cancel();
    gate.complete(target);
    await pending;
    expect(c.phase, UpdatePhase.idle);
    expect(c.release, isNull);
  });
  test('disposed controller ignores late catalog results', () async {
    final gate = Completer<AppRelease?>();
    service.respond = () => gate.future;
    final c = await controller();
    final pending = c.check();
    c.dispose();
    controllers.remove(c);
    gate.complete(target);
    await pending;
  });
  test(
    'download survives controller recreation and does not enqueue twice',
    () async {
      int downloads = 0;
      native = (call) async {
        if (call.method == 'download') downloads++;
        return {'phase': 'downloading', 'bytes': 40, 'release': target.toMap()};
      };
      final c = await controller();
      expect(c.phase, UpdatePhase.downloading);
      expect(c.progress, 0.4);
      await c.download();
      expect(downloads, 0);
      final restored = await controller();
      expect(restored.progress, 0.4);
    },
  );
  test(
    'download, waiting, permission and installer cancellation are truthful',
    () async {
      var snapshot = <String, Object?>{'phase': 'idle'};
      final calls = <String>[];
      native = (call) async {
        calls.add(call.method);
        if (call.method == 'download') {
          snapshot = {
            'phase': 'waiting',
            'bytes': 0,
            'release': target.toMap(),
          };
        }
        if (call.method == 'permission') {
          snapshot = {'phase': 'permission', 'release': target.toMap()};
        }
        return snapshot;
      };
      final c = await controller();
      await c.check();
      await c.download();
      expect(c.phase, UpdatePhase.waiting);
      snapshot = {
        'phase': 'permission',
        'bytes': 100,
        'release': target.toMap(),
      };
      await c.refresh();
      await c.allowInstallation();
      expect(c.phase, UpdatePhase.permission);
      snapshot = {'phase': 'ready', 'bytes': 100, 'release': target.toMap()};
      await c.refresh();
      await c.install();
      await c.refresh();
      expect(c.phase, UpdatePhase.ready);
      expect(calls.where((m) => m == 'install').length, 1);
    },
  );
  test('late native status cannot overwrite cancellation', () async {
    final c = await controller();
    final gate = Completer<Object?>();
    native = (call) =>
        call.method == 'status' ? gate.future : Future.value({'phase': 'idle'});
    final pending = c.refresh();
    await c.cancel();
    gate.complete({'phase': 'ready', 'release': target.toMap()});
    await pending;
    expect(c.phase, UpdatePhase.idle);
  });
  test(
    'catalog error can be retried without losing application availability',
    () async {
      service.respond = () async => throw const UpdateException('network');
      final c = await controller();
      await c.check();
      expect(c.error, 'network');
      service.respond = () async => target;
      await c.retry();
      expect(c.phase, UpdatePhase.available);
    },
  );
}
