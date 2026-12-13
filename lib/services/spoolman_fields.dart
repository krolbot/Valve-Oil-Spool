/// Strict RGB input shared by the spool color forms; no fallback color.
String? singleRgbHex(String input) {
  final value = input.trim();
  if (!RegExp(r'^#?[0-9a-fA-F]{6}$').hasMatch(value)) return null;
  return '#${value.replaceFirst('#', '').toUpperCase()}';
}

/// Writable fields in Donkie/Spoolman v0.27.1.
const Map<String, Set<String>> spoolmanWritableFields = {
  'spool': {
    'first_used',
    'last_used',
    'filament_id',
    'price',
    'initial_weight',
    'spool_weight',
    'remaining_weight',
    'used_weight',
    'location',
    'lot_nr',
    'comment',
    'archived',
  },
  'filament': {
    'name',
    'vendor_id',
    'material',
    'price',
    'density',
    'diameter',
    'weight',
    'spool_weight',
    'article_number',
    'comment',
    'settings_extruder_temp',
    'settings_bed_temp',
    'color_hex',
    'multi_color_hexes',
    'multi_color_direction',
    'external_id',
  },
  'vendor': {'name', 'comment', 'empty_spool_weight', 'external_id'},
};
