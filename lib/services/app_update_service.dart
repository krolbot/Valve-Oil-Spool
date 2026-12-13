import 'dart:convert';
import 'dart:async';

import 'package:http/http.dart' as http;

const updateRepository = 'https://github.com/krolbot/Valve-Oil-Spool';
const updatePackage = 'io.github.krolbot.vospool';
const updateCertificate =
    '1f71687617118ec112b1570bf71d8dc39e78a9d2c9f4dd13f098678897ce2425';

class UpdateException implements Exception {
  const UpdateException(this.code);
  final String code;
}

class AppRelease {
  const AppRelease({
    required this.version,
    required this.versionCode,
    required this.size,
    required this.sha256,
    required this.url,
    required this.notes,
  });

  final String version;
  final int versionCode;
  final int size;
  final String sha256;
  final String url;
  final String notes;

  static String assetUrl(String version, String name) =>
      '$updateRepository/releases/download/v$version/$name';

  factory AppRelease.fromMap(Map<String, Object?> data) {
    final version = data['version'];
    final code = data['versionCode'];
    final size = data['size'];
    final digest = data['sha256'];
    final url = data['url'];
    final notes = data['notes'];
    if (version is! String ||
        !RegExp(r'^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$')
            .hasMatch(version) ||
        code is! int ||
        code <= 0 ||
        code > 2100000000 ||
        size is! int ||
        size <= 0 ||
        size > 512 * 1024 * 1024 ||
        digest is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(digest) ||
        url != assetUrl(version, 'VO-Spool-$version.apk') ||
        notes is! String ||
        notes.length > 20000) {
      throw const UpdateException('invalid_release');
    }
    return AppRelease(
      version: version,
      versionCode: code,
      size: size,
      sha256: digest,
      url: url as String,
      notes: notes,
    );
  }

  Map<String, Object?> toMap() => {
    'version': version,
    'versionCode': versionCode,
    'size': size,
    'sha256': sha256,
    'url': url,
    'notes': notes,
  };
}

class AppUpdateService {
  AppUpdateService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  Future<AppRelease?> latest() async {
    final release = await _json(
      Uri.parse(
        'https://api.github.com/repos/krolbot/Valve-Oil-Spool/releases/latest',
      ),
      allowMissing: true,
    );
    if (release == null) return null;
    final tag = release['tag_name'];
    if (release['draft'] != false ||
        release['prerelease'] != false ||
        tag is! String ||
        !RegExp(r'^v\d+\.\d+\.\d+$').hasMatch(tag)) {
      throw const UpdateException('invalid_release');
    }
    final version = tag.substring(1);
    final assets = release['assets'];
    if (assets is! List) throw const UpdateException('invalid_release');
    Map<String, Object?> asset(String name) {
      final matches = assets.whereType<Map>().where((a) => a['name'] == name);
      if (matches.length != 1) throw const UpdateException('invalid_release');
      final value = Map<String, Object?>.from(matches.single);
      if (value['browser_download_url'] != AppRelease.assetUrl(version, name)) {
        throw const UpdateException('invalid_release');
      }
      return value;
    }

    final apk = asset('VO-Spool-$version.apk');
    final infoAsset = asset('build-info.json');
    final info = await _json(
      Uri.parse(infoAsset['browser_download_url'] as String),
    );
    if (info == null ||
        info['package'] != updatePackage ||
        info['certificateSha256'] != updateCertificate ||
        info['version'] != version ||
        apk['size'] != info['size'] ||
        (apk['digest'] != null &&
            apk['digest'] != 'sha256:${info['sha256']}')) {
      throw const UpdateException('invalid_release');
    }
    final notes = release['body'];
    return AppRelease.fromMap({
      ...info,
      'url': apk['browser_download_url'],
      'notes': notes is String ? notes : '',
    });
  }

  Future<Map<String, Object?>?> _json(
    Uri uri, {
    bool allowMissing = false,
  }) async {
    final abort = Completer<void>();
    try {
      return await (() async {
        final response = await _client.send(
          http.AbortableRequest('GET', uri, abortTrigger: abort.future)
            ..headers['Accept'] = 'application/json',
        );
        if (allowMissing && response.statusCode == 404) return null;
        if (response.statusCode == 403 || response.statusCode == 429) {
          throw const UpdateException('rate_limit');
        }
        if (response.statusCode != 200) throw const UpdateException('network');
        final bytes = <int>[];
        await for (final chunk in response.stream) {
          if (bytes.length + chunk.length > 256 * 1024) {
            throw const UpdateException('invalid_release');
          }
          bytes.addAll(chunk);
        }
        final json = jsonDecode(utf8.decode(bytes));
        if (json is! Map<String, Object?>) {
          throw const UpdateException('invalid_release');
        }
        return json;
      })().timeout(const Duration(seconds: 20));
    } on UpdateException {
      rethrow;
    } on FormatException {
      throw const UpdateException('invalid_release');
    } catch (_) {
      throw const UpdateException('network');
    } finally {
      if (!abort.isCompleted) abort.complete();
    }
  }

  void close() => _client.close();
}
