import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nfc_spool/app_state.dart';
import 'package:nfc_spool/data/qidi/qidi_data.dart';
import 'package:nfc_spool/data/records/record_repository.dart';
import 'package:nfc_spool/ui/records/records_page.dart';
import 'package:provider/provider.dart';
import 'package:nfc_spool/data/qidi/qidi_lists_store.dart';
import 'package:nfc_spool/data/snapmaker/snapmaker_settings.dart';
import 'package:nfc_spool/ui/home/home_page.dart';
import 'package:nfc_spool/ui/qidi/qidi_page.dart';
import 'package:nfc_spool/ui/settings/settings_page.dart';
import 'package:nfc_spool/ui/snapmaker/snapmaker_section.dart';

import 'support/design_harness.dart';

class PendingAppState extends AppState {
  bool ready = false;
  @override
  bool get isLoaded => ready;
  void finish() {
    ready = true;
    notifyListeners();
  }
}

class FailedRecords extends RecordRepository {
  bool failed = true;
  @override
  bool get isLoaded => true;
  @override
  bool get loadFailed => failed;
  @override
  Future<void> retryLoad() async {
    failed = false;
    notifyListeners();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadDesignFonts);
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  testWidgets('startup waits for preferences before exposing any navigation', (
    tester,
  ) async {
    final h = DesignHarness(tester);
    await h.init();
    final pending = PendingAppState();
    await pending.ensureLoaded();
    h.app = pending;
    await h.show(const HomePage(), scaffold: false);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pending.finish();
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final language in AppLanguage.values) {
    testWidgets(
      'record error is distinct from empty and retry recovers in ${language.name}',
      (tester) async {
        final h = DesignHarness(
          tester,
          language: language,
          width: 320,
          scale: 1.4,
        );
        await h.init();
        final records = FailedRecords();
        await h.show(
          ChangeNotifierProvider<RecordRepository>.value(
            value: records,
            child: const RecordsPage(),
          ),
        );
        final error = find.text(
          language == AppLanguage.ru
              ? 'Не удалось загрузить сохранённые метки. Файл не изменён.'
              : 'Could not load saved tags. The file has not been changed.',
        );
        expect(error, findsOneWidget);
        await h.capture('records-load-error');
        await h.tapText('Повторить', 'Retry');
        expect(error, findsNothing);
        expect(records.loadFailed, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('settings load failure is recoverable in ${language.name}', (
      tester,
    ) async {
      final h = DesignHarness(
        tester,
        language: language,
        width: 320,
        scale: 1.4,
      );
      await h.init();
      SharedPreferences.setMockInitialValues({'tag_mode': 7});
      h.app = AppState();
      await h.app.ensureLoaded();
      expect(h.app.loadFailed, isTrue);
      h.app.language = language;
      await h.show(const HomePage(), scaffold: false);
      expect(find.byType(NavigationBar), findsNothing);
      expect(
        find.text(
          language == AppLanguage.ru
              ? 'Не удалось загрузить настройки приложения.'
              : 'Could not load app settings.',
        ),
        findsOneWidget,
      );
      await h.capture('startup-error');
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('tag_mode');
      await h.tapText('Повторить', 'Retry');
      await tester.pumpAndSettle();
      expect(h.app.loadFailed, isFalse);
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets(
      'corrupt CFG does not silently permit a legacy draft in ${language.name}',
      (tester) async {
        final h = DesignHarness(
          tester,
          language: language,
          width: 320,
          scale: 1.4,
        );
        await h.init();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('qidi_cfg_text', 'broken config');
        h.lists = QidiListsStore();
        await h.lists.ensureLoaded();
        expect(h.lists.loadFailed, isTrue);
        h.app.legacyQidiEnabled = true;
        h.app.qidiWriteFormat = QidiTagFormat.legacy;
        await h.show(const SettingsPage());
        await h.capture('cfg-load-error');
        await h.show(const QidiPage(initialWrite: true));
        expect(
          find.text(
            language == AppLanguage.ru
                ? 'Не удалось загрузить QIDI CFG.'
                : 'Could not load QIDI CFG.',
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            language == AppLanguage.ru ? 'Сохранить в данные' : 'Save to data',
          ),
          findsNothing,
        );
        // Independent Valve Oil capability stays available.
        h.app.qidiWriteFormat = QidiTagFormat.valveOil;
        await tester.pumpAndSettle();
        expect(
          find.text(
            language == AppLanguage.ru
                ? 'Не удалось загрузить QIDI CFG.'
                : 'Could not load QIDI CFG.',
          ),
          findsNothing,
        );
        h.app.qidiWriteFormat = QidiTagFormat.legacy;
        await tester.pumpAndSettle();
        await prefs.remove('qidi_cfg_text');
        await h.tapText('Повторить', 'Retry');
        expect(h.lists.loadFailed, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Snapmaker preference failure offers retry without editable defaults in ${language.name}',
      (tester) async {
        final h = DesignHarness(
          tester,
          language: language,
          width: 320,
          scale: 1.4,
        );
        await h.init();
        SharedPreferences.setMockInitialValues({'snapmaker_host': 7});
        h.settings = SnapmakerSettingsStore();
        await h.show(const SingleChildScrollView(child: SnapmakerSection()));
        expect(
          find.text(
            language == AppLanguage.ru
                ? 'Не удалось загрузить настройки Snapmaker.'
                : 'Could not load Snapmaker settings.',
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<TextField>(find.byType(TextField).first).enabled,
          isFalse,
        );
        await h.capture('snapmaker-load-error');
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('snapmaker_host', 'printer.invalid');
        await h.tapText('Повторить', 'Retry');
        expect(
          tester.widget<TextField>(find.byType(TextField).first).enabled,
          isTrue,
        );
        expect(
          tester
              .widget<TextField>(find.byType(TextField).first)
              .controller!
              .text,
          'printer.invalid',
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
