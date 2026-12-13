import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../data/openspool/openspool_data.dart';
import '../../data/qidi/qidi_data.dart';
import '../../services/spoolman_tag_mapping.dart';
import '../openspool/openspool_page.dart';
import '../qidi/qidi_page.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';
import 'tag_review.dart';

Future<void> startWrite(
  BuildContext context, {
  Map<String, dynamic>? spool,
}) async {
  final legacy = spool == null && context.read<AppState>().legacyQidiEnabled;
  final format = await showModalBottomSheet<TagFormat>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: VoHeading('Формат метки'),
            ),
            for (final format in TagFormat.values)
              if (format != TagFormat.legacy || legacy)
                ListTile(
                  title: LText(format.label),
                  subtitle: Text(format.chip),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(context, format),
                ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const LText('Отмена'),
            ),
          ],
        ),
      ),
    ),
  );
  if (format == null || !context.mounted) return;
  final Widget editor;
  if (format == TagFormat.valveOil || format == TagFormat.legacy) {
    editor = ClassicEditor(
      format: format == TagFormat.legacy
          ? QidiTagFormat.legacy
          : QidiTagFormat.valveOil,
      spoolName: spool == null
          ? null
          : spoolFilament(spool)['name']?.toString(),
      spoolColors: spool == null
          ? null
          : spoolColors(spool)
                .map((value) => '#${value.substring(0, 6)}')
                .toList(),
    );
  } else {
    final profile = format == TagFormat.snapmaker
        ? OpenSpoolProfile.u1
        : OpenSpoolProfile.standard;
    editor = NtagEditor(
      profile: profile,
      initialData: spool == null ? null : spoolToOpenSpool(spool, profile),
    );
  }
  await Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(
          title: Text(
            [
              context.tr(format.label),
              if (spool != null) '#${spool['id']}',
            ].join(' · '),
          ),
        ),
        body: SafeArea(top: false, child: editor),
      ),
    ),
  );
}
