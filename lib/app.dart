import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'core/nfc/nfc_service.dart';
import 'data/qidi/qidi_lists_store.dart';
import 'data/records/record_repository.dart';
import 'data/snapmaker/snapmaker_settings.dart';
import 'services/snapmaker_status_service.dart';
import 'services/app_update_controller.dart';
import 'ui/home/home_page.dart';
import 'ui/widgets/vo_design.dart';

class NfcSpoolApp extends StatelessWidget {
  const NfcSpoolApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(lazy: false, create: (_) => AppUpdateController()..initialize()),
        ChangeNotifierProvider(create: (_) => NfcService()..ensureLoaded()),
        ChangeNotifierProvider(create: (_) => AppState()..ensureLoaded()),
        ChangeNotifierProvider(create: (_) => QidiListsStore()..ensureLoaded()),
        ChangeNotifierProvider(
          create: (_) => RecordRepository()..ensureLoaded(),
        ),
        ChangeNotifierProvider(create: (_) => SnapmakerSettingsStore()),
        ChangeNotifierProvider(create: (_) => SnapmakerStatusService()),
      ],
      child: MaterialApp(
        title: 'VO Spool',
        debugShowCheckedModeBanner: false,
        theme: VoDesign.theme,
        themeMode: ThemeMode.dark,
        home: const HomePage(),
      ),
    );
  }
}
