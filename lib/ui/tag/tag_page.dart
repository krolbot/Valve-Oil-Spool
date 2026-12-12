import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../data/openspool/openspool_data.dart';
import '../openspool/openspool_page.dart';
import '../qidi/qidi_page.dart';
import '../widgets/l_text.dart';

enum _TagSelection { qidi, openspool, snapmakerU1 }

class TagPage extends StatelessWidget {
  const TagPage({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final selection = switch ((appState.mode, appState.openspoolProfile)) {
      (TagMode.qidi, _) => _TagSelection.qidi,
      (TagMode.openspool, OpenSpoolProfile.u1) => _TagSelection.snapmakerU1,
      _ => _TagSelection.openspool,
    };

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: DropdownButtonFormField<_TagSelection>(
            key: ValueKey(selection),
            initialValue: selection,
            isExpanded: true,
            decoration: const InputDecoration(label: LText('Формат метки')),
            items: const [
              DropdownMenuItem(
                value: _TagSelection.qidi,
                child: LText('Valve Oil'),
              ),
              DropdownMenuItem(
                value: _TagSelection.openspool,
                child: LText('OpenSpool'),
              ),
              DropdownMenuItem(
                value: _TagSelection.snapmakerU1,
                child: LText('Snapmaker U1'),
              ),
            ],
            onChanged: (value) {
              if (value == null) return;
              final state = context.read<AppState>();
              switch (value) {
                case _TagSelection.qidi:
                  state.mode = TagMode.qidi;
                case _TagSelection.openspool:
                  state.mode = TagMode.openspool;
                  state.openspoolProfile = OpenSpoolProfile.standard;
                  if (state.openspoolTier == OpenSpoolTier.all) {
                    state.openspoolTier = OpenSpoolTier.standard;
                  }
                case _TagSelection.snapmakerU1:
                  state.mode = TagMode.openspool;
                  state.openspoolProfile = OpenSpoolProfile.u1;
                  if (state.openspoolTier == OpenSpoolTier.basic) {
                    state.openspoolTier = OpenSpoolTier.standard;
                  }
              }
            },
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: appState.mode == TagMode.qidi ? 0 : 1,
            children: const [QidiPage(), OpenSpoolPage()],
          ),
        ),
      ],
    );
  }
}
