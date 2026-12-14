import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../data/openspool/openspool_data.dart';
import '../../data/qidi/qidi_data.dart';
import '../../services/spoolman_tag_mapping.dart';
import '../../services/tag_scan.dart';
import '../openspool/openspool_page.dart';
import '../qidi/qidi_page.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';
import 'tag_review.dart';

Future<TagScan?> startWrite(
  BuildContext context, {
  Map<String, dynamic>? spool,
  TagScan? scan,
}) async {
  final classic = scan is ClassicScan ? scan.data : null;
  final ntag = scan is NtagScan ? scan.data : null;
  final settings = context.read<AppState>();
  final legacy = spool == null && settings.legacyQidiEnabled;
  final openSpool = settings.openSpoolEnabled;
  final snapmaker = settings.snapmakerU1Enabled;
  final format = classic != null
      ? TagFormat.classic(classic)
      : ntag != null
      ? TagFormat.ntag(ntag.detectedProfile ?? OpenSpoolProfile.standard)
      : !legacy && !openSpool && !snapmaker
      ? TagFormat.valveOil
      : await showModalBottomSheet<TagFormat>(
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
                    if ((format != TagFormat.legacy || legacy) &&
                        (format != TagFormat.openSpool || openSpool) &&
                        (format != TagFormat.snapmaker || snapmaker))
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
  if (format == null || !context.mounted) return null;
  final Widget editor;
  if (format == TagFormat.valveOil || format == TagFormat.legacy) {
    editor = ClassicEditor(
      format: format == TagFormat.legacy
          ? QidiTagFormat.legacy
          : QidiTagFormat.valveOil,
      initialData: classic,
      expectedUid: classic == null ? null : scan?.uid,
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
      initialData:
          ntag ?? (spool == null ? null : spoolToOpenSpool(spool, profile)),
      expectedUid: ntag == null ? null : scan?.uid,
    );
  }
  final written = await Navigator.push<Object?>(
    context,
    MaterialPageRoute<Object?>(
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
  return switch (written) {
    QidiTagData data when scan?.uid != null => ClassicScan(scan!.uid, data),
    OpenSpoolTagData data when scan?.uid != null => NtagScan(scan!.uid, data),
    _ => null,
  };
}
