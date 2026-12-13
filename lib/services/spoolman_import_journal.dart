import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'spoolman_client.dart';

class SpoolmanImportProgress {
  const SpoolmanImportProgress({
    this.vendorId,
    this.filamentId,
    this.spoolId,
    this.uncertain = false,
  });

  final int? vendorId;
  final int? filamentId;
  final int? spoolId;
  final bool uncertain;

  SpoolmanImportProgress copyWith({
    int? vendorId,
    int? filamentId,
    int? spoolId,
    bool? uncertain,
  }) => SpoolmanImportProgress(
    vendorId: vendorId ?? this.vendorId,
    filamentId: filamentId ?? this.filamentId,
    spoolId: spoolId ?? this.spoolId,
    uncertain: uncertain ?? this.uncertain,
  );
}

class SpoolmanImportJournal {
  SpoolmanImportJournal(String url, String uid)
    : _key = 'spoolman_import_${sha256.convert(utf8.encode('$url\u0000$uid'))}';

  final String _key;

  Future<SpoolmanImportProgress> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return const SpoolmanImportProgress();
    try {
      final value = jsonDecode(raw) as Map<String, dynamic>;
      return SpoolmanImportProgress(
        vendorId: value['vendorId'] as int?,
        filamentId: value['filamentId'] as int?,
        spoolId: value['spoolId'] as int?,
        uncertain: value['uncertain'] == true,
      );
    } catch (_) {
      throw SpoolmanException(
        'Не удалось прочитать незавершённое добавление катушки.',
      );
    }
  }

  Future<void> save(SpoolmanImportProgress progress) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(
      _key,
      jsonEncode({
        'vendorId': progress.vendorId,
        'filamentId': progress.filamentId,
        'spoolId': progress.spoolId,
        'uncertain': progress.uncertain,
      }),
    )) {
      throw SpoolmanException('Не удалось сохранить ход добавления катушки.');
    }
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove(_key)) {
      throw SpoolmanException('Не удалось завершить сохранение катушки.');
    }
  }
}
