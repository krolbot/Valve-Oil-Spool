import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nfc_spool/app_state.dart';
import 'package:nfc_spool/services/app_update_controller.dart';
import 'package:nfc_spool/services/app_update_service.dart';
import 'package:nfc_spool/ui/settings/app_updates_page.dart';
import 'package:nfc_spool/ui/widgets/vo_design.dart';

void main() {
  for (final language in AppLanguage.values) {
    for (final phase in UpdatePhase.values) {
      testWidgets('update $phase fits narrow enlarged ${language.name}', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({});
        final app = AppState();
        await app.ensureLoaded();
        app.language = language;
        final updates = AppUpdateController(supported: true)
          ..phase = phase
          ..installedVersion = '0.3.4'
          ..error = phase == UpdatePhase.error ? 'invalid_apk' : null;
        if (phase != UpdatePhase.idle &&
            phase != UpdatePhase.checking &&
            phase != UpdatePhase.current) {
          updates.release = AppRelease(
            version: '0.4.0',
            versionCode: 20,
            size: 60000000,
            sha256: 'a' * 64,
            url: AppRelease.assetUrl('0.4.0', 'VO-Spool-0.4.0.apk'),
            notes: 'Release notes',
          );
        }
        tester.view.physicalSize = const Size(320, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: app),
              ChangeNotifierProvider.value(value: updates),
            ],
            child: MaterialApp(
              theme: VoDesign.theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(1.5)),
                child: child!,
              ),
              home: const AppUpdatesPage(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 350));
        expect(tester.takeException(), isNull);
        expect(
          find.text(
            language == AppLanguage.ru
                ? 'Обновления приложения'
                : 'App updates',
          ),
          findsOneWidget,
        );
        if (language == AppLanguage.en) {
          final texts = tester
              .widgetList<Text>(find.byType(Text))
              .map((w) => w.data ?? '')
              .join(' ');
          expect(RegExp(r'[А-Яа-я]').hasMatch(texts), isFalse);
        }
        await tester.pumpWidget(const SizedBox());
        updates.dispose();
        app.dispose();
      });
    }
  }
}
