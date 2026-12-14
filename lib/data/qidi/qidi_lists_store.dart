import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'qidi_cfg_parser.dart';
import 'qidi_data.dart';

class QidiListsStore extends ChangeNotifier {
  static const String _cfgTextKey = 'qidi_cfg_text';
  static const String _cfgNameKey = 'qidi_cfg_name';

  List<QidiCfgSlot>? _slots;
  String? _cfgName;
  Future<void>? _loadFuture;
  bool _loaded = false;
  bool _loadFailed = false;
  bool get loadFailed => _loadFailed;

  bool get isLoaded => _loaded;
  bool get hasCfg => _slots != null && _slots!.any((slot) => slot.isActive);
  String? get cfgName => _cfgName;
  List<QidiCfgSlot> get slots => List.unmodifiable(_slots ?? const []);

  Future<void> ensureLoaded() {
    return _loadFuture ??= _load();
  }

  Future<void> retryLoad() async {
    if (!_loadFailed) return;
    _loaded = false;
    _loadFailed = false;
    notifyListeners();
    _loadFuture = _load();
    await _loadFuture;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final text = prefs.getString(_cfgTextKey);
      _cfgName = prefs.getString(_cfgNameKey);
      if (text != null && text.trim().isNotEmpty) {
        final slots = QidiCfgParser.parse(text);
        if (!slots.any((slot) => slot.isActive)) {
          throw const FormatException('В CFG нет активных материалов');
        }
        _slots = slots;
      }
    } catch (e) {
      _loadFailed = true;
      debugPrint('Could not load QIDI CFG: $e');
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  List<QidiMaterial> materialsFor(QidiPrinterModel model) {
    final slots = _slots;
    if (slots != null) {
      final materials = QidiCfgParser.toMaterials(slots);
      if (materials.isNotEmpty) {
        return materials;
      }
    }
    return qidiMaterialsFor(model);
  }

  QidiMaterial? materialById(int id, QidiPrinterModel model) {
    for (final material in materialsFor(model)) {
      if (material.id == id) {
        return material;
      }
    }
    return null;
  }

  Future<void> importCfg(String text, {String? name}) async {
    final slots = QidiCfgParser.parse(text);
    if (!slots.any((slot) => slot.isActive)) {
      throw const FormatException('В CFG нет активных материалов');
    }
    final prefs = await SharedPreferences.getInstance();
    final oldText = prefs.getString(_cfgTextKey);
    final oldName = prefs.getString(_cfgNameKey);
    try {
      if (name != null &&
          name.trim().isNotEmpty &&
          !await prefs.setString(_cfgNameKey, name.trim())) {
        throw StateError(_cfgNameKey);
      }
      if (!await prefs.setString(_cfgTextKey, text)) {
        throw StateError(_cfgTextKey);
      }
    } catch (_) {
      try {
        if (oldName == null) {
          await prefs.remove(_cfgNameKey);
        } else {
          await prefs.setString(_cfgNameKey, oldName);
        }
        if (oldText == null) {
          await prefs.remove(_cfgTextKey);
        } else {
          await prefs.setString(_cfgTextKey, oldText);
        }
      } catch (e) {
        debugPrint('Could not restore QIDI CFG after failed import: $e');
      }
      rethrow;
    }
    if (name != null && name.trim().isNotEmpty) _cfgName = name.trim();
    _slots = slots;
    _loadFailed = false;
    notifyListeners();
  }

  Future<void> clearCfg() async {
    final prefs = await SharedPreferences.getInstance();
    final oldText = prefs.getString(_cfgTextKey);
    final oldName = prefs.getString(_cfgNameKey);
    try {
      if (!await prefs.remove(_cfgNameKey)) throw StateError(_cfgNameKey);
      if (!await prefs.remove(_cfgTextKey)) throw StateError(_cfgTextKey);
    } catch (_) {
      try {
        if (oldName != null) await prefs.setString(_cfgNameKey, oldName);
        if (oldText != null) await prefs.setString(_cfgTextKey, oldText);
      } catch (e) {
        debugPrint('Could not restore QIDI CFG after failed reset: $e');
      }
      rethrow;
    }
    _slots = null;
    _cfgName = null;
    _loadFailed = false;
    notifyListeners();
  }
}
