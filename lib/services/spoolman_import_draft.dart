import 'dart:convert';

import '../data/openspool/openspool_data.dart';
import '../data/qidi/qidi_data.dart';
import 'tag_scan.dart';

class SpoolmanImportDraft {
  const SpoolmanImportDraft({
    required this.uid,
    required this.format,
    required this.vendor,
    required this.name,
    required this.material,
    required this.colors,
    this.diameter,
    this.weight,
    this.nozzleTemperature,
    this.bedTemperature,
  });

  final String uid;
  final String format;
  final String vendor;
  final String name;
  final String material;
  final List<String> colors;
  final double? diameter;
  final int? weight;
  final int? nozzleTemperature;
  final int? bedTemperature;

  static SpoolmanImportDraft? fromScan(TagScan scan, QidiPrinterModel model) {
    final uid = scan.uid;
    if (uid == null || !RegExp(r'^(?:[0-9A-Fa-f]{2}){4,10}$').hasMatch(uid)) {
      return null;
    }
    if (scan case ClassicScan(:final data)) {
      if (data.isValveOil) {
        final known = qidiValveOilById(data.filamentId!);
        return SpoolmanImportDraft(
          uid: uid,
          format: 'valve_oil',
          vendor: known?.brand ?? '',
          name: data.filamentName ?? known?.name ?? '',
          material: known?.material ?? '',
          colors: [
            for (final color in data.colors) qidiRgbHex(color).substring(1),
          ],
          diameter: 1.75,
          nozzleTemperature: known?.nozzleMax,
        );
      }
      final material = qidiMaterialById(data.materialId, model);
      final color = qidiColorById(data.colorId);
      return SpoolmanImportDraft(
        uid: uid,
        format: 'qidi',
        vendor: qidiManufacturerById(data.manufacturerId)?.name ?? '',
        name: material?.name ?? '',
        material: material?.name ?? '',
        colors: color == null ? [] : [color.hex.substring(1)],
        diameter: 1.75,
        nozzleTemperature: material?.nozzleMax,
      );
    }
    if (scan case NtagScan(:final data)) {
      final raw = data.rawJson == null ? null : jsonDecode(data.rawJson!);
      final hasColor =
          raw is Map &&
          raw['color_hex'] is String &&
          (raw['color_hex'] as String).trim().isNotEmpty;
      final alpha = data.detectedProfile == OpenSpoolProfile.u1
          ? normalizeAlphaHex(data.alpha)
          : 'FF';
      String colorValue(String color) {
        final rgb = color.replaceAll('#', '').toUpperCase();
        return alpha == 'FF' ? rgb : '$rgb$alpha';
      }

      final colors = <String>[
        if (hasColor) colorValue(data.colorHex),
        for (final color in data.additionalColorHexes) colorValue(color),
      ];
      return SpoolmanImportDraft(
        uid: uid,
        format: data.detectedProfile == OpenSpoolProfile.u1
            ? 'snapmaker_u1'
            : 'openspool',
        vendor: data.brand?.trim() ?? '',
        name: data.subtype?.trim() ?? '',
        material: data.type.trim(),
        colors: colors,
        diameter: data.diameter,
        weight: data.weight,
        nozzleTemperature: data.maxTemp,
        bedTemperature: data.bedMaxTemp,
      );
    }
    return null;
  }
}
