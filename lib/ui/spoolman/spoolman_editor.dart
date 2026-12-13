import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/l_text.dart';
import '../widgets/color_picker_dialog.dart';
import '../widgets/vo_design.dart';
import '../../services/spoolman_fields.dart';

const spoolmanLabels = <String, String>{
  'id': 'ID',
  'registered': 'Создано',
  'filament': 'Филамент',
  'vendor': 'Производитель',
  'filament_id': 'ID филамента',
  'vendor_id': 'ID производителя',
  'name': 'Название',
  'material': 'Материал',
  'density': 'Плотность, г/см³',
  'diameter': 'Диаметр, мм',
  'price': 'Цена',
  'currency': 'Валюта',
  'weight': 'Номинальный вес пластика, г',
  'initial_weight': 'Начальный вес пластика, г',
  'spool_weight': 'Вес пустой катушки, г',
  'empty_spool_weight': 'Вес пустой катушки, г',
  'added': 'Добавлено',
  'remaining_weight': 'Остаток, г',
  'used_weight': 'Израсходовано, г',
  'remaining_length': 'Остаток, мм',
  'used_length': 'Израсходовано, мм',
  'first_used': 'Первое использование',
  'last_used': 'Последнее использование',
  'comment': 'Комментарий',
  'location': 'Расположение',
  'lot_nr': 'Партия',
  'article_number': 'Артикул',
  'external_id': 'Внешний ID',
  'archived': 'В архиве',
  'color_hex': 'Цвет HEX (RGB/RGBA)',
  'multi_color_hexes': 'Цвета HEX через запятую',
  'multi_color_direction': 'Направление цветов',
  'settings_extruder_temp': 'Температура сопла, °C',
  'settings_bed_temp': 'Температура стола, °C',
  'extra': 'Дополнительные поля',
  'tags': 'Метки',
  'uid': 'UID',
  'format': 'Формат',
  'spool_id': 'ID катушки',
  'last_seen': 'Последнее чтение',
  'color': 'Цвет',
};

String spoolmanLabel(String field) => spoolmanLabels[field] ?? field;

const _integers = {
  'filament_id',
  'vendor_id',
  'settings_extruder_temp',
  'settings_bed_temp',
};
const _numbers = {
  'price',
  'density',
  'diameter',
  'weight',
  'spool_weight',
  'empty_spool_weight',
  'initial_weight',
  'remaining_weight',
  'used_weight',
};
const _dates = {'first_used', 'last_used'};

Object? parseSpoolmanField(String field, String input) {
  final value = input.trim();
  if (value.isEmpty) {
    if (const {
      'filament_id',
      'density',
      'diameter',
      'used_weight',
    }.contains(field)) {
      throw const FormatException('Обязательное поле');
    }
    return null;
  }
  if (_integers.contains(field) || _numbers.contains(field)) {
    final number = _integers.contains(field)
        ? int.tryParse(value)
        : double.tryParse(value.replaceAll(',', '.'));
    if (number == null ||
        !number.isFinite ||
        number < 0 ||
        (const {
              'filament_id',
              'vendor_id',
              'density',
              'diameter',
            }.contains(field) &&
            number <= 0)) {
      throw const FormatException('Введите допустимое число');
    }
    return number;
  }
  if (_dates.contains(field)) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null) {
      throw const FormatException('Дата: YYYY-MM-DD или ISO 8601');
    }
    return parsed.toUtc().toIso8601String();
  }
  if (field == 'color_hex' || field == 'multi_color_hexes') {
    for (final color in value.split(',')) {
      if (!RegExp(r'^(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$')
          .hasMatch(color.trim())) {
        throw const FormatException(
          'Цвет: 6 или 8 шестнадцатеричных цифр без #',
        );
      }
    }
    if (field == 'color_hex' && value.contains(',')) {
      throw const FormatException('Укажите один цвет');
    }
    return value.split(',').map((v) => v.trim().toUpperCase()).join(',');
  }
  return input;
}

/// The extra-field wire format is JSON encoded inside a string, not raw text.
Object? parseSpoolmanExtra(Map<String, dynamic> definition, String input) {
  final type = definition['field_type'];
  if (type == 'text') return input;
  if (type == 'datetime') {
    final date = DateTime.tryParse(input.trim());
    if (date == null) {
      throw const FormatException('Дата: YYYY-MM-DD или ISO 8601');
    }
    return date.toUtc().toIso8601String();
  }
  if (type == 'integer' || type == 'float') {
    final number = type == 'integer'
        ? int.tryParse(input)
        : double.tryParse(input.replaceAll(',', '.'));
    if (number == null || !number.isFinite) {
      throw const FormatException('Введите допустимое число');
    }
    return number;
  }
  if (type == 'integer_range' || type == 'float_range') {
    final parts = input.split('..');
    if (parts.length != 2) {
      throw const FormatException('Диапазон: минимум .. максимум');
    }
    final values = parts
        .map(
          (part) => part.trim().isEmpty
              ? null
              : parseSpoolmanExtra({
                  'field_type': type == 'integer_range' ? 'integer' : 'float',
                }, part.trim()),
        )
        .toList();
    if (values.every((v) => v is num) &&
        (values[0] as num) > (values[1] as num)) {
      throw const FormatException('Минимум больше максимума');
    }
    return values;
  }
  throw const FormatException('Этот тип поля не поддерживается');
}

class SpoolmanEditor extends StatefulWidget {
  const SpoolmanEditor({
    super.key,
    required this.entity,
    required this.value,
    required this.extraDefinitions,
  });
  final String entity;
  final Map<String, dynamic> value;
  final List<Map<String, dynamic>> extraDefinitions;
  @override
  State<SpoolmanEditor> createState() => _SpoolmanEditorState();
}

class _SpoolmanEditorState extends State<SpoolmanEditor> {
  final _form = GlobalKey<FormState>();
  final _text = <String, TextEditingController>{};
  final _extras = <String, Object?>{};
  final _extraOriginal = <String, Object?>{};
  final _cleared = <String>{};
  late final bool _originalArchived;
  late bool _archived;
  String? _error;
  String get _singleColorInput {
    final raw = '${widget.value['color_hex'] ?? ''}'.trim().toUpperCase();
    final rgb = RegExp(r'^[0-9A-F]{6}FF$').hasMatch(raw)
        ? raw.substring(0, 6)
        : raw;
    return singleRgbHex(rgb) ?? rgb;
  }

  bool get _protectedColor =>
      widget.entity == 'filament' &&
      ('${widget.value['multi_color_hexes'] ?? ''}'.trim().isNotEmpty ||
          '${widget.value['multi_color_direction'] ?? ''}'.trim().isNotEmpty ||
          (_singleColorInput.isNotEmpty &&
              singleRgbHex(_singleColorInput) == null));

  List<String> get fields => spoolmanWritableFields[widget.entity]!
      .where(
        (field) =>
            field != 'extra' &&
            field != 'multi_color_hexes' &&
            field != 'multi_color_direction' &&
            !(field == 'color_hex' && _protectedColor),
      )
      .toList();

  @override
  void initState() {
    super.initState();
    _originalArchived = widget.value['archived'] == true;
    _archived = _originalArchived;

    for (final field in fields) {
      final value = _original(field);
      _text[field] = TextEditingController(
        text: field == 'color_hex'
            ? _singleColorInput
            : value?.toString() ?? '',
      );
    }
    final rawExtra = widget.value['extra'];
    for (final definition in widget.extraDefinitions) {
      final key = definition['key'] as String;
      Object? decoded;
      if (rawExtra is Map && rawExtra[key] is String) {
        try {
          decoded = jsonDecode(rawExtra[key] as String);
        } on FormatException {
          decoded = rawExtra[key];
        }
      }
      _extras[key] = decoded;
      _extraOriginal[key] = decoded;
      if (decoded == null) _cleared.add(key);
      final type = definition['field_type'];
      _text['extra.$key'] = TextEditingController(
        text: decoded == null
            ? ''
            : ((type == 'integer_range' || type == 'float_range') &&
                  decoded is List)
            ? decoded.map((v) => v?.toString() ?? '').join(' .. ')
            : decoded.toString(),
      );
    }
  }

  Object? _original(String field) {
    if (field == 'filament_id') {
      return (widget.value['filament'] as Map?)?['id'];
    }
    if (field == 'vendor_id') return (widget.value['vendor'] as Map?)?['id'];
    return widget.value[field];
  }

  @override
  void dispose() {
    for (final controller in _text.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    try {
      final changed = <String, dynamic>{};
      for (final field in fields) {
        if (field == 'archived') {
          if (_archived != _originalArchived) changed[field] = _archived;
          continue;
        }
        if (field == 'color_hex') {
          final input = _text[field]!.text;
          if ((singleRgbHex(input) ?? input.trim()) != _singleColorInput) {
            changed[field] = input.trim().isEmpty
                ? null
                : singleRgbHex(input)!.substring(1);
          }
          continue;
        }
        if (_text[field]!.text == (_original(field)?.toString() ?? '')) {
          continue;
        }
        changed[field] = parseSpoolmanField(field, _text[field]!.text);
      }
      if (changed.containsKey('used_weight') &&
          changed.containsKey('remaining_weight')) {
        throw const FormatException(
          'Измените либо остаток, либо израсходованный вес, но не оба сразу',
        );
      }
      final extraPatch = <String, String?>{};
      for (final definition in widget.extraDefinitions) {
        final key = definition['key'] as String;
        final type = definition['field_type'];
        final original = _extraOriginal[key];
        if (type == 'datetime' &&
            !_cleared.contains(key) &&
            _text['extra.$key']!.text == original?.toString()) {
          continue;
        }
        Object? value;
        if (!_cleared.contains(key)) {
          value = type == 'boolean' || type == 'choice'
              ? _extras[key]
              : parseSpoolmanExtra(definition, _text['extra.$key']!.text);
          if (value == null) {
            throw const FormatException(
              'Выберите значение дополнительного поля',
            );
          }
        }
        final equal = value is List && original is List
            ? listEquals(value, original)
            : value == original;
        if (!equal) extraPatch[key] = value == null ? null : jsonEncode(value);
      }
      if (extraPatch.isNotEmpty) changed['extra'] = extraPatch;
      Navigator.pop(context, changed);
    } on FormatException catch (error) {
      setState(() => _error = error.message);
    }
  }

  Widget _field(String field) {
    if (field == 'archived') {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: LText(spoolmanLabel(field)),
        value: _archived,
        onChanged: (v) => setState(() => _archived = v),
      );
    }
    if (field == 'color_hex') {
      return SingleColorField(
        controller: _text[field]!,
        allowEmpty: _singleColorInput.isEmpty,
      );
    }
    return TextFormField(
      controller: _text[field],
      decoration: InputDecoration(
        labelText: context.tr(spoolmanLabel(field)),
        hintText: _dates.contains(field) ? 'YYYY-MM-DD' : null,
        errorMaxLines: 3,
      ),
      keyboardType: _numbers.contains(field) || _integers.contains(field)
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      maxLines: field == 'comment' ? 3 : 1,
      validator: (value) {
        if (value == (_original(field)?.toString() ?? '')) return null;
        try {
          parseSpoolmanField(field, value ?? '');
          return null;
        } on FormatException catch (e) {
          return context.tr(e.message);
        }
      },
    );
  }

  Widget _extra(Map<String, dynamic> definition) {
    final key = definition['key'] as String;
    final type = definition['field_type'];
    final choices = (definition['choices'] as List? ?? []).cast<String>();
    final unit = definition['unit'];
    final label =
        '${definition['name'] ?? key}${unit == null ? '' : ', $unit'}';
    final enabled = !_cleared.contains(key);
    Widget control;
    if (type == 'boolean') {
      control = SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        value: _extras[key] == true,
        onChanged: enabled ? (v) => setState(() => _extras[key] = v) : null,
      );
    } else if (type == 'choice' && definition['multi_choice'] == true) {
      final selected = (_extras[key] as List? ?? []).cast<String>();
      control = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label),
          Wrap(
            spacing: 8,
            children: choices
                .map(
                  (choice) => FilterChip(
                    label: Text(choice),
                    selected: selected.contains(choice),
                    onSelected: enabled
                        ? (on) => setState(
                            () => _extras[key] = on
                                ? [...selected, choice]
                                : selected.where((v) => v != choice).toList(),
                          )
                        : null,
                  ),
                )
                .toList(),
          ),
        ],
      );
    } else if (type == 'choice') {
      control = DropdownButtonFormField<String>(
        initialValue: choices.contains(_extras[key])
            ? _extras[key] as String
            : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: choices
            .map(
              (choice) => DropdownMenuItem(value: choice, child: Text(choice)),
            )
            .toList(),
        onChanged: enabled ? (v) => setState(() => _extras[key] = v) : null,
      );
    } else {
      control = TextFormField(
        controller: _text['extra.$key'],
        enabled: enabled,
        decoration: InputDecoration(
          labelText: label,
          hintText: type == 'datetime'
              ? 'YYYY-MM-DD'
              : type.toString().endsWith('_range')
              ? 'min .. max'
              : null,
        ),
        validator: (v) {
          if (!enabled) return null;
          try {
            parseSpoolmanExtra(definition, v ?? '');
            return null;
          } on FormatException catch (e) {
            return context.tr(e.message);
          }
        },
      );
    }
    return Column(
      children: [
        control,
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: LText('Не задано'),
          value: !enabled,
          onChanged: (clear) => setState(() {
            if (clear == true) {
              _cleared.add(key);
            } else {
              _cleared.remove(key);
              if (type == 'boolean') _extras[key] ??= false;
              if (type == 'choice' && definition['multi_choice'] == true) {
                _extras[key] ??= <String>[];
              }
            }
          }),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: LText('Изменить данные'),
    content: SizedBox(
      width: 520,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_protectedColor) ...[
              for (final field in [
                'color_hex',
                'multi_color_hexes',
                'multi_color_direction',
              ])
                if ('${widget.value[field] ?? ''}'.isNotEmpty)
                  VoDataRow(
                    label: spoolmanLabel(field),
                    value: '${widget.value[field]}',
                  ),
              const SizedBox(height: 12),
              const VoNotice(
                'Цвета и прозрачность останутся без изменений. Для их правки откройте филамент в Spoolman.',
              ),
              const SizedBox(height: 20),
            ],
            for (final field in fields)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _field(field),
              ),
            for (final definition in widget.extraDefinitions)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _extra(definition),
              ),
            if (_error != null)
              LText(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: LText('Отмена'),
      ),
      FilledButton(onPressed: _save, child: LText('Сохранить')),
    ],
  );
}
