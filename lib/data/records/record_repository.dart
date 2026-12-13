import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/utils/atomic_file.dart';
import '../openspool/openspool_data.dart';
import '../qidi/qidi_data.dart';
import 'tag_record.dart';

class RecordStorageException implements Exception {
  const RecordStorageException();
  @override
  String toString() =>
      'Не удалось прочитать сохранённые метки. Откройте «Сохранённые метки» и повторите загрузку.';
}

class RecordRepository extends ChangeNotifier {
  final List<TagRecord> _records = [];
  Future<void>? _loadFuture;
  File? _file;
  Future<void> _mutations = Future.value();
  bool _loaded = false;
  bool _loadFailed = false;
  bool get loadFailed => _loadFailed;

  List<TagRecord> get records => List.unmodifiable(_records);
  bool get isLoaded => _loaded;

  Future<void> ensureLoaded() {
    return _loadFuture ??= _load();
  }

  Future<void> _load() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      _file = File('${directory.path}${Platform.pathSeparator}records.json');
      await AtomicFileWriter.recover(_file!);
      if (!await _file!.exists()) return;
      final decoded = jsonDecode(await _file!.readAsString());
      if (decoded is! List) throw const RecordStorageException();
      final loaded = <TagRecord>[];
      for (final item in decoded) {
        final record = item is Map
            ? TagRecord.fromJson(Map<String, dynamic>.from(item))
            : null;
        if (record == null) throw const RecordStorageException();
        loaded.add(record);
      }
      _records
        ..clear()
        ..addAll(loaded);
      _records.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      var migrated = false;
      for (var i = 0; i < _records.length; i++) {
        final record = _records[i];
        final data = record.openspoolData;
        if (record.type == TagRecordType.openspool &&
            record.openspoolProfile == OpenSpoolProfile.u1 &&
            data != null &&
            (data.id == null || data.id!.trim().isEmpty)) {
          _records[i] = record.copyWith(
            openspoolData: data.withId(newOpenSpoolTagId()),
            touch: false,
          );
          migrated = true;
        }
      }
      if (migrated) {
        await _persist();
      }
    } catch (e) {
      _loadFailed = true;
      _records.clear();
      debugPrint('Could not load records: $e');
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  Future<void> retryLoad() async {
    if (!_loadFailed) return;
    _loadFuture = null;
    _loaded = false;
    _loadFailed = false;
    notifyListeners();
    await ensureLoaded();
  }

  Future<T> _mutate<T>(Future<T> Function() action) {
    final result = _mutations.then((_) => action());
    _mutations = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  Future<void> _requireWritable() async {
    await ensureLoaded();
    if (_loadFailed) throw const RecordStorageException();
  }

  Future<TagRecord> saveQidi({
    required QidiPrinterModel model,
    required QidiTagData data,
    String? name,
  }) => _mutate(() async {
    await _requireWritable();

    final generated = name?.trim().isNotEmpty == true
        ? name!.trim()
        : _qidiName(model, data);
    final uniqueName = _uniqueName(generated);

    final now = DateTime.now();
    final record = TagRecord(
      id: now.microsecondsSinceEpoch.toString(),
      name: uniqueName,
      type: TagRecordType.qidi,
      createdAt: now,
      updatedAt: now,
      qidiModel: model,
      qidiData: data,
    );

    await _commit([record, ..._records]);
    return record;
  });

  Future<TagRecord> saveOpenSpool({
    required OpenSpoolTagData data,
    required OpenSpoolProfile profile,
    required OpenSpoolTier tier,
    String? name,
  }) => _mutate(() async {
    await _requireWritable();

    final normalizedData =
        profile == OpenSpoolProfile.u1 &&
            (data.id == null || data.id!.trim().isEmpty)
        ? data.withId(newOpenSpoolTagId())
        : data;
    final generated = name?.trim().isNotEmpty == true
        ? name!.trim()
        : _openSpoolName(normalizedData);
    final uniqueName = _uniqueName(generated);

    final now = DateTime.now();
    final record = TagRecord(
      id: now.microsecondsSinceEpoch.toString(),
      name: uniqueName,
      type: TagRecordType.openspool,
      createdAt: now,
      updatedAt: now,
      openspoolProfile: profile,
      openspoolTier: tier,
      openspoolData: normalizedData,
    );

    await _commit([record, ..._records]);
    return record;
  });

  Future<void> updateOpenSpoolData(String id, OpenSpoolTagData data) =>
      _mutate(() async {
        await _requireWritable();
        final index = _records.indexWhere((record) => record.id == id);
        if (index < 0) {
          return;
        }
        final next = [..._records];
        next[index] = next[index].copyWith(openspoolData: data);
        await _commit(next);
      });

  Future<void> rename(String id, String name) => _mutate(() async {
    await _requireWritable();
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Имя не может быть пустым');
    }

    final index = _records.indexWhere((record) => record.id == id);
    if (index < 0) {
      return;
    }
    final next = [..._records];
    next[index] = next[index].copyWith(
      name: _uniqueName(trimmed, excludeId: id),
    );
    await _commit(next);
  });

  Future<void> delete(String id) => _mutate(() async {
    await _requireWritable();
    await _commit(_records.where((record) => record.id != id).toList());
  });

  Future<void> _commit(List<TagRecord> next) async {
    await _persist(next);
    _records
      ..clear()
      ..addAll(next);
    notifyListeners();
  }

  Future<void> _persist([List<TagRecord>? records]) async {
    final file = _file;
    if (file == null) throw const RecordStorageException();
    await AtomicFileWriter.writeString(
      file,
      jsonEncode(
        (records ?? _records).map((record) => record.toJson()).toList(),
      ),
    );
  }

  String _qidiName(QidiPrinterModel model, QidiTagData data) {
    if (data.isValveOil) {
      final brand = data.filamentId == null
          ? 'Valve Oil'
          : qidiValveOilById(data.filamentId!)?.brand ?? 'Valve Oil';
      final material = data.displayMaterial();
      return material.startsWith('$brand ') ? material : '$brand $material';
    }
    final material = qidiMaterialById(data.materialId, model);
    final color = qidiColorById(data.colorId);
    final printer = model == QidiPrinterModel.q2 ? 'Q2' : 'Plus 4';
    return 'QIDI $printer ${material?.name ?? 'Material ${data.materialId}'} '
        '${color?.name ?? 'Color ${data.colorId}'}';
  }

  String _openSpoolName(OpenSpoolTagData data) {
    final color = data.colorHex.replaceAll('#', '');
    return 'OpenSpool ${data.displayName} #$color';
  }

  String _uniqueName(String base, {String? excludeId}) {
    var candidate = base;
    var index = 2;
    while (_records.any(
      (record) => record.name == candidate && record.id != excludeId,
    )) {
      candidate = '$base $index';
      index++;
    }
    return candidate;
  }
}
