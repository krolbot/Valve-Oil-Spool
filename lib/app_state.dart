import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/qidi/qidi_data.dart';

enum AppLanguage { ru, en }

const Set<String> _russianDefaultCountryCodes = {
  'RU',
  'UA',
  'BY',
  'KZ',
  'UZ',
  'AZ',
  'GE',
  'MD',
  'LT',
  'LV',
  'KG',
  'TJ',
  'AM',
  'TM',
  'EE',
};

AppLanguage defaultLanguageForLocale(String localeName) {
  final parts = localeName.replaceAll('-', '_').split('_');
  String? country;
  for (var i = 1; i < parts.length; i++) {
    final part = parts[i];
    if (part.length == 2 && RegExp(r'^[A-Za-z]{2}$').hasMatch(part)) {
      country = part.toUpperCase();
      break;
    }
  }
  if (country != null) {
    return _russianDefaultCountryCodes.contains(country)
        ? AppLanguage.ru
        : AppLanguage.en;
  }

  final language = parts.first.toLowerCase();
  return const {
        'ru',
        'uk',
        'be',
        'kk',
        'uz',
        'az',
        'ka',
        'ro',
        'ky',
        'tg',
        'hy',
        'tk',
      }.contains(language)
      ? AppLanguage.ru
      : AppLanguage.en;
}

class AppState extends ChangeNotifier {
  AppState() {
    _loadFuture = _load();
  }

  static const String _qidiModelKey = 'qidi_model';
  static const String _languageKey = 'app_language';
  static const String _qidiMaterialKey = 'qidi_material_id';
  static const String _qidiColorKey = 'qidi_color_id';
  static const String _qidiManufacturerKey = 'qidi_manufacturer_id';
  static const String _legacyQidiKey = 'legacy_qidi_enabled';
  static const String _otherTagFormatsKey = 'other_tag_formats_enabled';
  static const String _openSpoolKey = 'openspool_enabled';
  static const String _snapmakerU1Key = 'snapmaker_u1_enabled';
  static const String _qidiValveOilIdKey = 'qidi_valve_oil_id';
  static const String _qidiValveOilColorKey = 'qidi_valve_oil_color';
  static const String _qidiValveOilColorsKey = 'qidi_valve_oil_colors_v2';
  static const String _moonrakerUrlKey = 'moonraker_url';
  static const String _qidiValveOilNameKey = 'qidi_valve_oil_name';

  QidiPrinterModel _qidiModel = QidiPrinterModel.plus4;
  AppLanguage _language = defaultLanguageForLocale(Platform.localeName);
  int? _qidiMaterialId;
  int _qidiColorId = 1;
  int _qidiManufacturerId = 1;
  bool _legacyQidiEnabled = false;
  bool _openSpoolEnabled = false;
  bool _snapmakerU1Enabled = false;
  bool savingOpenSpool = false;
  bool savingSnapmakerU1 = false;
  bool savingLegacyQidi = false;
  String? _qidiValveOilId;
  List<String> _qidiValveOilColors = ['#FFFFFF'];
  String _moonrakerUrl = '';
  String? _qidiValveOilName;
  String? get qidiValveOilName => _qidiValveOilName;
  set qidiValveOilName(String? value) {
    if (_qidiValveOilName == value) return;
    _qidiValveOilName = value;
    notifyListeners();
    unawaited(_persist());
  }

  Future<void>? _loadFuture;
  bool _loaded = false;
  bool get isLoaded => _loaded;
  bool _loadFailed = false;
  bool get loadFailed => _loadFailed;

  Future<void> retryLoad() async {
    if (!_loadFailed) return;
    _loaded = false;
    _loadFailed = false;
    notifyListeners();
    _loadFuture = _load();
    await _loadFuture;
  }

  Future<void> ensureLoaded() => _loadFuture ??= _load();

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final modelName = prefs.getString(_qidiModelKey);
      final languageName = prefs.getString(_languageKey);
      _qidiMaterialId = prefs.getInt(_qidiMaterialKey);
      _qidiColorId = prefs.getInt(_qidiColorKey) ?? 1;
      _qidiManufacturerId = prefs.getInt(_qidiManufacturerKey) ?? 1;
      _qidiValveOilId = prefs.getString(_qidiValveOilIdKey);
      _moonrakerUrl = prefs.getString(_moonrakerUrlKey) ?? '';
      _qidiValveOilName = prefs.getString(_qidiValveOilNameKey);
      final persistedColors = prefs.getStringList(_qidiValveOilColorsKey);
      final validColors = persistedColors
          ?.where((value) => RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(value))
          .map((value) => value.toUpperCase())
          .take(4)
          .toList();
      if (validColors != null && validColors.isNotEmpty) {
        _qidiValveOilColors = validColors;
      } else {
        final legacyColor = prefs.getString(_qidiValveOilColorKey);
        _qidiValveOilColors =
            legacyColor != null &&
                RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(legacyColor)
            ? [legacyColor.toUpperCase()]
            : ['#FFFFFF'];
      }
      _legacyQidiEnabled = prefs.getBool(_legacyQidiKey) ?? false;
      final previousFormats = prefs.getBool(_otherTagFormatsKey) ?? false;
      _openSpoolEnabled = prefs.getBool(_openSpoolKey) ?? previousFormats;
      _snapmakerU1Enabled = prefs.getBool(_snapmakerU1Key) ?? previousFormats;

      if (modelName != null) {
        _qidiModel =
            QidiPrinterModel.values
                .where((value) => value.name == modelName)
                .firstOrNull ??
            _qidiModel;
      }
      if (languageName != null) {
        _language =
            AppLanguage.values
                .where((value) => value.name == languageName)
                .firstOrNull ??
            _language;
      }
      _loaded = true;
      notifyListeners();
    } catch (e) {
      _loadFailed = true;
      debugPrint('Could not load app settings: $e');
      _loaded = true;
      notifyListeners();
    }
  }

  Future<void> _persist() async {
    if (!_loaded || _loadFailed) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_qidiModelKey, _qidiModel.name);
      await prefs.setInt(_qidiColorKey, _qidiColorId);
      await prefs.setInt(_qidiManufacturerKey, _qidiManufacturerId);
      await prefs.setStringList(_qidiValveOilColorsKey, _qidiValveOilColors);
      if (_qidiValveOilName == null) {
        await prefs.remove(_qidiValveOilNameKey);
      } else {
        await prefs.setString(_qidiValveOilNameKey, _qidiValveOilName!);
      }
      // Retain a compatible first color for older versions of the app.
      await prefs.setString(_qidiValveOilColorKey, _qidiValveOilColors.first);
      if (_qidiValveOilId == null) {
        await prefs.remove(_qidiValveOilIdKey);
      } else {
        await prefs.setString(_qidiValveOilIdKey, _qidiValveOilId!);
      }
      if (_qidiMaterialId == null) {
        await prefs.remove(_qidiMaterialKey);
      } else {
        await prefs.setInt(_qidiMaterialKey, _qidiMaterialId!);
      }
    } catch (e) {
      debugPrint('Could not save app settings: $e');
    }
  }

  QidiPrinterModel get qidiModel => _qidiModel;

  set qidiModel(QidiPrinterModel value) {
    if (_qidiModel == value) {
      return;
    }
    _qidiModel = value;
    unawaited(_persist());
    notifyListeners();
  }

  AppLanguage get language => _language;

  bool savingLanguage = false;
  bool languageSaveFailed = false;

  set language(AppLanguage value) {
    if (_language == value || savingLanguage) return;
    unawaited(_saveLanguage(value));
  }

  Future<void> _saveLanguage(AppLanguage value) async {
    final previous = _language;
    _language = value;
    savingLanguage = true;
    languageSaveFailed = false;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_languageKey, value.name)) {
        throw StateError(_languageKey);
      }
    } catch (_) {
      _language = previous;
      languageSaveFailed = true;
    } finally {
      savingLanguage = false;
      notifyListeners();
    }
  }

  int? get qidiMaterialId => _qidiMaterialId;

  set qidiMaterialId(int? value) {
    if (_qidiMaterialId == value) {
      return;
    }
    _qidiMaterialId = value;
    unawaited(_persist());
    notifyListeners();
  }

  int get qidiColorId => _qidiColorId;

  set qidiColorId(int value) {
    if (_qidiColorId == value) {
      return;
    }
    _qidiColorId = value;
    unawaited(_persist());
    notifyListeners();
  }

  int get qidiManufacturerId => _qidiManufacturerId;

  bool get legacyQidiEnabled => _legacyQidiEnabled;

  bool get openSpoolEnabled => _openSpoolEnabled;
  bool get snapmakerU1Enabled => _snapmakerU1Enabled;

  Future<void> setOpenSpoolEnabled(bool value) async {
    if (savingOpenSpool || value == _openSpoolEnabled) return;
    savingOpenSpool = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setBool(_openSpoolKey, value)) {
        throw StateError(_openSpoolKey);
      }
      _openSpoolEnabled = value;
    } finally {
      savingOpenSpool = false;
      notifyListeners();
    }
  }

  Future<void> setSnapmakerU1Enabled(bool value) async {
    if (savingSnapmakerU1 || value == _snapmakerU1Enabled) return;
    savingSnapmakerU1 = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setBool(_snapmakerU1Key, value)) {
        throw StateError(_snapmakerU1Key);
      }
      _snapmakerU1Enabled = value;
    } finally {
      savingSnapmakerU1 = false;
      notifyListeners();
    }
  }

  Future<void> setLegacyQidiEnabled(bool value) async {
    if (savingLegacyQidi || value == _legacyQidiEnabled) return;
    savingLegacyQidi = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setBool(_legacyQidiKey, value)) {
        throw StateError(_legacyQidiKey);
      }
      _legacyQidiEnabled = value;
    } finally {
      savingLegacyQidi = false;
      notifyListeners();
    }
  }

  bool canWriteQidi(QidiTagData data) => data.isValveOil || _legacyQidiEnabled;

  String? get qidiValveOilId => _qidiValveOilId;

  set qidiValveOilId(String? value) {
    if (_qidiValveOilId == value) return;
    _qidiValveOilId = value;
    unawaited(_persist());
    notifyListeners();
  }

  List<String> get qidiValveOilColors => List.unmodifiable(_qidiValveOilColors);

  String get moonrakerUrl => _moonrakerUrl;

  Future<void> saveMoonrakerUrl(String url) async {
    if (_moonrakerUrl == url) return;
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_moonrakerUrlKey, url)) {
      throw StateError(_moonrakerUrlKey);
    }
    _moonrakerUrl = url;
    notifyListeners();
  }

  String get qidiValveOilColor => _qidiValveOilColors.first;

  set qidiValveOilColor(String value) {
    qidiValveOilColors = [value];
  }

  set qidiValveOilColors(List<String> value) {
    final normalized = value
        .where((color) => RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(color))
        .map((color) => color.toUpperCase())
        .take(4)
        .toList();
    if (normalized.isEmpty ||
        normalized.length == _qidiValveOilColors.length &&
            listEquals(normalized, _qidiValveOilColors)) {
      return;
    }
    _qidiValveOilColors = normalized;
    unawaited(_persist());
    notifyListeners();
  }

  set qidiManufacturerId(int value) {
    if (_qidiManufacturerId == value) {
      return;
    }
    _qidiManufacturerId = value;
    unawaited(_persist());
    notifyListeners();
  }
}
