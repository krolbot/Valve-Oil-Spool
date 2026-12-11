import '../data/openspool/openspool_data.dart';
import 'spoolman_client.dart';

Map<String, dynamic> spoolFilament(Map<String, dynamic> spool) =>
    Map<String, dynamic>.from(spool['filament'] as Map);

List<String> spoolColors(
  Map<String, dynamic> spool, {
  bool allowAlpha = false,
}) {
  final filament = spoolFilament(spool);
  final multi = filament['multi_color_hexes']?.toString().trim() ?? '';
  final raw = multi.isNotEmpty
      ? multi
      : filament['color_hex']?.toString().trim() ?? '';
  if (raw.isEmpty) {
    throw SpoolmanException(
      'У филамента не задан цвет. Укажите его в Spoolman перед переносом.',
    );
  }
  final colors = raw.split(',').map((v) => v.trim().toUpperCase()).toList();
  if (colors.length > 4) {
    throw SpoolmanException(
      'Формат метки поддерживает не больше четырёх цветов.',
    );
  }
  for (final color in colors) {
    if (!RegExp(r'^(?:[0-9A-F]{6}|[0-9A-F]{8})$').hasMatch(color)) {
      throw SpoolmanException('Некорректный цвет в Spoolman.');
    }
    if (!allowAlpha && color.length == 8 && color.substring(6) != 'FF') {
      throw SpoolmanException(
        'Valve Oil не хранит прозрачность цвета. Измените цвет или используйте OpenSpool U1.',
      );
    }
  }
  return colors;
}

OpenSpoolTagData spoolToOpenSpool(
  Map<String, dynamic> spool,
  OpenSpoolProfile profile,
) {
  final filament = spoolFilament(spool);
  final colors = spoolColors(spool, allowAlpha: profile == OpenSpoolProfile.u1);
  if (profile == OpenSpoolProfile.standard && colors.length > 1) {
    throw SpoolmanException(
      'Стандартный OpenSpool хранит один цвет. Выберите профиль U1 для многоцветного пластика.',
    );
  }
  final alphas = colors
      .map((v) => v.length == 8 ? v.substring(6) : 'FF')
      .toSet();
  if (alphas.length > 1) {
    throw SpoolmanException(
      'OpenSpool U1 хранит одну прозрачность для всех цветов.',
    );
  }
  final material = filament['material']?.toString().trim() ?? '';
  if (material.isEmpty) {
    throw SpoolmanException('У филамента не задан материал.');
  }
  final nominalWeight = filament['weight'];
  final diameter = filament['diameter'];
  if (profile == OpenSpoolProfile.u1 &&
      (nominalWeight is! num ||
          nominalWeight <= 0 ||
          diameter is! num ||
          diameter <= 0)) {
    throw SpoolmanException(
      'Для U1 укажите номинальный вес филамента и диаметр в Spoolman.',
    );
  }
  final data = OpenSpoolTagData(
    type: material,
    colorHex: '#${colors.first.substring(0, 6)}',
    additionalColorHexes: colors
        .skip(1)
        .map((v) => '#${v.substring(0, 6)}')
        .toList(),
    brand: (filament['vendor'] as Map?)?['name'] as String?,
    subtype: filament['name'] as String?,
    alpha: alphas.single,
    minTemp: (filament['settings_extruder_temp'] as num?)?.round(),
    maxTemp: (filament['settings_extruder_temp'] as num?)?.round(),
    bedMinTemp: (filament['settings_bed_temp'] as num?)?.round(),
    bedMaxTemp: (filament['settings_bed_temp'] as num?)?.round(),
    weight: (nominalWeight as num?)?.round(),
    diameter: (diameter as num?)?.toDouble(),
  );
  // Use the existing decoder to preserve the selected profile/tier on import.
  return OpenSpoolTagData.fromJson(
    data.toJson(profile: profile, tier: OpenSpoolTier.all),
  );
}
