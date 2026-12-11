import 'package:flutter/material.dart';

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
    final hex =
        record.openspoolData?.colorHex ??
        (qidi != null && qidi.colors.isNotEmpty
            ? qidiRgbHex(qidi.colors.first)
            : qidiColorById(qidi?.colorId ?? -1)?.hex);
    final value = int.tryParse((hex ?? '').replaceAll('#', ''), radix: 16);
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
          child: value == null
              ? const Icon(Icons.sell_outlined)
              : Container(
                  width: size * .5,
                  height: size * .5,
                  decoration: BoxDecoration(
                    color: Color(0xFF000000 | value),
                    shape: BoxShape.circle,
                    border: Border.all(color: VoDesign.secondary),
                  ),
                ),
        ),
      ),
    );
  }
}
