import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nfc_spool/app_state.dart';
import 'package:nfc_spool/data/qidi/qidi_data.dart';
import 'package:nfc_spool/services/spoolman_client.dart';
import 'package:nfc_spool/ui/qidi/qidi_page.dart';
import 'package:nfc_spool/ui/records/record_detail_page.dart';
import 'package:nfc_spool/ui/settings/settings_page.dart';
import 'package:nfc_spool/ui/spoolman/spoolman_page.dart';
import 'package:nfc_spool/ui/tag/tag_page.dart';

import 'support/design_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
    'legacy defaults off on upgrade and toggles persist without data loss',
    () async {
      SharedPreferences.setMockInitialValues({
        'qidi_write_format': 'legacy',
        'qidi_material_id': 3,
        'records_fixture': 'preserve',
      });
      final app = AppState();
      await app.ensureLoaded();
      expect(app.legacyQidiEnabled, isFalse);
      expect(app.qidiWriteFormat, QidiTagFormat.valveOil);
      expect(app.canWriteQidi(fixtureLegacy), isFalse);
      expect(app.canWriteQidi(fixtureQidi), isTrue);
      app.qidiWriteFormat = QidiTagFormat.legacy;
      expect(app.qidiWriteFormat, QidiTagFormat.valveOil);
      app.legacyQidiEnabled = true;
      app.qidiWriteFormat = QidiTagFormat.legacy;
      await Future<void>.delayed(Duration.zero);
      final restored = AppState();
      await restored.ensureLoaded();
      expect(restored.legacyQidiEnabled, isTrue);
      expect(restored.qidiWriteFormat, QidiTagFormat.legacy);
      restored.legacyQidiEnabled = false;
      expect(restored.qidiWriteFormat, QidiTagFormat.valveOil);
      await Future<void>.delayed(Duration.zero);
      final disabled = AppState();
      await disabled.ensureLoaded();
      expect(disabled.legacyQidiEnabled, isFalse);
      expect(disabled.qidiMaterialId, 3);
      expect(
        (await SharedPreferences.getInstance()).getString('records_fixture'),
        'preserve',
      );
    },
  );

  for (final language in AppLanguage.values) {
    testWidgets('legacy switch and blocked record fit ${language.name}', (
      tester,
    ) async {
      final h = DesignHarness(
        tester,
        language: language,
        width: 320,
        scale: 1.4,
      );
      await h.init();
      await h.show(const SettingsPage());
      final toggle = find.byType(SwitchListTile);
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      expect(find.text('QIDI CFG не импортирован'), findsNothing);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(h.app.legacyQidiEnabled, isTrue);
      await h.show(const QidiPage(initialWrite: true));
      expect(find.text('QIDI legacy'), findsOneWidget);
      h.app.legacyQidiEnabled = false;
      await tester.pumpAndSettle();
      expect(find.text('QIDI legacy'), findsNothing);
      await h.show(
        RecordDetailPage(record: fixtureRecord('old', legacy: true)),
        scaffold: false,
      );
      final write = find.widgetWithText(
        FilledButton,
        language == AppLanguage.ru ? 'Записать на метку' : 'Write to tag',
      );
      await tester.ensureVisible(write);
      expect(tester.widget<FilledButton>(write).onPressed, isNull);
      await h.bottom('legacy-record-disabled');
      expect(
        find.text(language == AppLanguage.ru ? 'Экспорт .bin' : 'Export .bin'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('legacy can still be read while disabled', (tester) async {
    final h = DesignHarness(tester);
    await h.init();
    await h.show(QidiPage(transport: FixtureTransport.qidi(fixtureLegacy)));
    await h.tapText('Прочитать метку', 'Read tag');
    await tester.pumpAndSettle();
    expect(h.app.legacyQidiEnabled, isFalse);
    expect(find.text('Метка прочитана'), findsOneWidget);
  });

  testWidgets('OpenSpool draft survives format switch', (tester) async {
    final h = DesignHarness(tester);
    await h.init();
    await h.show(const TagPage());
    h.app.mode = TagMode.openspool;
    await tester.pumpAndSettle();
    await h.tapText('Записать', 'Write');
    final field = find.widgetWithText(TextField, 'Сопло min, °C');
    await tester.scrollUntilVisible(
      field,
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .last,
    );
    await tester.enterText(field, '219');
    h.app.mode = TagMode.qidi;
    await tester.pumpAndSettle();
    h.app.mode = TagMode.openspool;
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, '219');
  });

  testWidgets(
    'invalid first URL is visible and typed key survives address edits',
    (tester) async {
      final h = DesignHarness(tester);
      await h.init();
      await h.show(const SpoolmanPage());
      await tester.enterText(find.byType(TextField).at(1), 'fixture-key');
      await tester.enterText(find.byType(TextField).at(0), 'not-a-url');
      expect(
        tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
        'fixture-key',
      );
      await h.tapText('Подключить', 'Connect');
      await tester.pumpAndSettle();
      expect(
        find.text('Укажите адрес Moonraker с http:// или https://.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('spoolman-search')), findsNothing);
    },
  );

  testWidgets('Snapmaker save and check uses current form values', (
    tester,
  ) async {
    final h = DesignHarness(tester);
    await h.init();
    await h.show(const SettingsPage());
    final host = find.widgetWithText(TextField, 'Адрес принтера');
    await tester.scrollUntilVisible(
      host,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(host, '192.0.2.10');
    await tester.enterText(find.widgetWithText(TextField, 'Порт'), '7126');
    await h.tapText('Сохранить и проверить', 'Save and check');
    await tester.pumpAndSettle();
    expect(h.status.checkedHost, '192.0.2.10');
    expect(h.status.checkedPort, 7126);
    expect(find.text('Связь с U1 установлена'), findsOneWidget);
    await tester.ensureVisible(host);
    await tester.enterText(host, '192.0.2.11');
    await tester.pump();
    expect(find.text('Связь с U1 установлена'), findsNothing);
  });

  for (final components in <List<String>>[
    [],
    ['spoolman'],
  ]) {
    test(
      '404 classification checks Moonraker components $components',
      () async {
        final paths = <String>[];
        final client = SpoolmanClient(
          baseUrl: 'http://printer.invalid',
          client: MockClient((req) async {
            paths.add(req.url.path);
            if (req.url.path == '/server/info') {
              return http.Response(
                jsonEncode({
                  'result': {'components': components},
                }),
                200,
              );
            }
            return http.Response('{}', 404);
          }),
        );
        await expectLater(
          client.spools(),
          throwsA(
            isA<SpoolmanException>().having(
              (e) => e.message.contains('Spoolman не настроен'),
              'missing component',
              components.isEmpty,
            ),
          ),
        );
        expect(paths, ['/server/spoolman/proxy', '/server/info']);
        client.close();
      },
    );
  }
}
