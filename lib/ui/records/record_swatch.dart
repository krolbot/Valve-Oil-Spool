import 'package:material_ui/material_ui.dart';

import '../../data/qidi/qidi_data.dart';
import '../../data/records/tag_record.dart';
import '../widgets/vo_design.dart';

class RecordSwatch extends StatelessWidget {
  const RecordSwatch({required this.record, this.size = 44, super.key});
  final TagRecord record;
  final double size;

  @override
  Widget build(BuildContext context) {
    final qidi = record.qidiData;
    final colors = record.openspoolData != null
        ? [
            record.openspoolData!.colorHex,
            ...record.openspoolData!.additionalColorHexes,
          ]
        : qidi == null
        ? <String>[]
        : qidi.colors.isNotEmpty
        ? qidi.colors.map(qidiRgbHex).toList()
        : [qidiColorById(qidi.colorId)?.hex ?? ''];
    final values = colors
        .map((hex) => int.tryParse(hex.replaceAll('#', ''), radix: 16))
        .whereType<int>()
        .take(4)
        .toList();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: VoDesign.inset,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: VoDesign.line),
        ),
        child: Center(
          child: values.isEmpty
              ? const Icon(Icons.sell_outlined)
              : Wrap(
                  spacing: 2,
                  runSpacing: 2,
                  children: [
                    for (final value in values)
                      Container(
                        width: size * .25,
                        height: size * .25,
                        decoration: BoxDecoration(
                          color: Color(0xFF000000 | value),
                          shape: BoxShape.circle,
                          border: Border.all(color: VoDesign.secondary),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
