import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/utils/byte_utils.dart';
import '../../data/openspool/openspool_data.dart';
import '../../data/qidi/qidi_data.dart';
import '../../data/qidi/qidi_lists_store.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';

enum TagFormat {
  valveOil('Valve Oil', 'MIFARE Classic 1K'),
  openSpool('OpenSpool', 'NTAG215 / 216'),
  snapmaker('Snapmaker U1', 'NTAG215 / 216'),
  legacy('QIDI legacy', 'MIFARE Classic 1K');

  const TagFormat(this.label, this.chip);
  final String label;
  final String chip;

  static TagFormat classic(QidiTagData data) =>
      data.isValveOil ? valveOil : legacy;
  static TagFormat ntag(OpenSpoolProfile profile) =>
      profile == OpenSpoolProfile.u1 ? snapmaker : openSpool;
}

Future<bool> confirmTagWrite(
  BuildContext context,
  TagFormat format,
  Widget details,
) async {
  FocusScope.of(context).unfocus();
  return await showModalBottomSheet<bool>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VoHeading(format.label, subtitle: format.chip),
                const SizedBox(height: 16),
                details,
                const SizedBox(height: 16),
                const LText('Данные на метке будут заменены.'),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(context, true),
                  icon: const Icon(Icons.nfc),
                  label: const LText('Записать на метку'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const LText('Отмена'),
                ),
              ],
            ),
          ),
        ),
      ) ??
      false;
}

class ClassicDetails extends StatelessWidget {
  const ClassicDetails(this.data, this.model, {super.key});
  final QidiTagData data;
  final QidiPrinterModel model;

  @override
  Widget build(BuildContext context) {
    final material = data.isValveOil
        ? data.displayMaterial()
        : context
                  .watch<QidiListsStore>()
                  .materialById(data.materialId, model)
                  ?.name ??
              'ID ${data.materialId}';
    final color = qidiColorById(data.colorId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(material, style: Theme.of(context).textTheme.titleLarge),
        if (data.isValveOil) ...[
          VoDataRow(
            label: 'Бренд',
            value: qidiValveOilById(data.filamentId!)?.brand ?? 'Valve Oil',
          ),
          VoDataRow(label: 'Профиль', value: data.filamentId!),
          for (final rgb in data.colors) _TagColor(qidiRgbHex(rgb)),
        ] else ...[
          VoDataRow(label: 'Цвет', value: color?.name ?? 'ID ${data.colorId}'),
          VoDataRow(
            label: 'Производитель',
            value:
                qidiManufacturerById(data.manufacturerId)?.name ??
                'ID ${data.manufacturerId}',
          ),
        ],
        VoTechnical(
          title: 'Блок 4',
          text: bytesToHexSpace(data.rawBlock ?? data.toBlock()),
        ),
      ],
    );
  }
}

class NtagDetails extends StatelessWidget {
  const NtagDetails(this.data, this.profile, this.tier, {super.key});
  final OpenSpoolTagData data;
  final OpenSpoolProfile profile;
  final OpenSpoolTier tier;

  @override
  Widget build(BuildContext context) {
    final u1 = profile == OpenSpoolProfile.u1;
    final json = data.toJson(profile: profile, tier: tier);
    String range(int? min, int? max) => '${min ?? '—'}–${max ?? '—'} °C';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          [
            if (data.brand?.isNotEmpty == true) data.brand,
            data.type,
            if (u1) json['subtype'],
          ].join(' · '),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        _TagColor(data.colorHex),
        if (u1 && tier == OpenSpoolTier.all)
          for (final color in data.additionalColorHexes)
            _TagColor(normalizeHexColor(color)),
        if (data.minTemp != null || data.maxTemp != null)
          VoDataRow(label: 'Сопло', value: range(data.minTemp, data.maxTemp)),
        if (u1) ...[
          if (data.bedMinTemp != null || data.bedMaxTemp != null)
            VoDataRow(
              label: 'Стол',
              value: range(data.bedMinTemp, data.bedMaxTemp),
            ),
          VoDataRow(label: 'Alpha', value: json['alpha'] as String),
          VoDataRow(label: 'Вес', value: '${json['weight']} г'),
          VoDataRow(
            label: 'Диаметр',
            value: '${(json['diameter'] as int) / 100} мм',
          ),
        ],
        VoTechnical(
          title: 'JSON',
          text: const JsonEncoder.withIndent('  ').convert(json),
        ),
      ],
    );
  }
}

class _TagColor extends StatelessWidget {
  const _TagColor(this.hex);
  final String hex;
  @override
  Widget build(BuildContext context) {
    final rgb = int.tryParse(hex.replaceAll('#', ''), radix: 16);
    return VoDataRow(
      label: 'Цвет',
      value: hex,
      leading: rgb == null
          ? null
          : Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xff000000 | rgb),
                border: Border.all(color: VoDesign.secondary),
              ),
            ),
    );
  }
}
