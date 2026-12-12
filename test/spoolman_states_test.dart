import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nfc_spool/app_state.dart';
import 'package:nfc_spool/services/spoolman_client.dart';
import 'package:nfc_spool/ui/spoolman/spoolman_page.dart';

import 'support/design_harness.dart';

http.Response result(Object value) =>
    http.Response(jsonEncode({'result': value}), 200);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadDesignFonts);
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  for (final language in AppLanguage.values) {
    testWidgets(
      'inventory states and connection cancellation in ${language.name}',
      (tester) async {
        final h = DesignHarness(
          tester,
          language: language,
          width: 320,
          scale: 1.4,
        );
        await h.init();
        h.app.moonrakerUrl = 'http://printer.invalid';
        var items = <Map<String, dynamic>>[];
        var inventoryFails = false;
        var printerFails = false;
        final seenQueries = <String>[];
        final page = SpoolmanPage(
          clientFactory: (url) => SpoolmanClient(
            baseUrl: url,
            client: MockClient((req) async {
              if (req.url.path.endsWith('proxy')) {
                final body = jsonDecode(req.body) as Map;
                seenQueries.add('${body['query']}');
                if (inventoryFails) return http.Response('{}', 503);
                return result({'response': items, 'error': null});
              }
              if (printerFails) return http.Response('{}', 503);
              if (req.url.path.endsWith('status')) {
                return result({'spoolman_connected': true});
              }
              return result({
                'status': {
                  'vo_spoolman': {'spools': {}},
                  'print_stats': {'state': 'standby'},
                },
              });
            }),
          ),
        );
        await h.show(page);
        await tester.pumpAndSettle();
        expect(
          find.text(
            language == AppLanguage.ru
                ? 'Нет активных катушек.'
                : 'No active spools.',
          ),
          findsOneWidget,
        );
        expect(
          find.byType(TextField),
          findsOneWidget,
        ); // Search, not connection fields.
        await h.capture('spoolman-empty');
        await tester.enterText(
          find.byKey(const ValueKey('spoolman-search')),
          'missing',
        );
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        expect(
          find.text(
            language == AppLanguage.ru
                ? 'По запросу ничего не найдено.'
                : 'No matching spools.',
          ),
          findsOneWidget,
        );
        await h.capture('spoolman-filtered-empty');
        await h.tapText('Сбросить поиск', 'Clear search');
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('spoolman-search')))
              .controller!
              .text,
          isEmpty,
        );
        await tester.tap(find.byType(FilterChip));
        await tester.pumpAndSettle();
        expect(
          find.text(
            language == AppLanguage.ru
                ? 'В Spoolman пока нет катушек.'
                : 'No spools in Spoolman yet.',
          ),
          findsOneWidget,
        );
        items = [
          {
            'id': 42,
            'filament': {'name': 'Fixture PLA', 'color_hex': 'FF0000'},
          },
        ];
        await tester.tap(
          find.byTooltip(language == AppLanguage.ru ? 'Обновить' : 'Refresh'),
        );
        await tester.pumpAndSettle();
        expect(find.text('#42 Fixture PLA'), findsOneWidget);
        await h.capture('spoolman-inventory');
        inventoryFails = true;
        await tester.tap(
          find.byTooltip(language == AppLanguage.ru ? 'Обновить' : 'Refresh'),
        );
        await tester.pumpAndSettle();
        expect(find.text('#42 Fixture PLA'), findsNothing);
        expect(
          find.text(language == AppLanguage.ru ? 'Повторить' : 'Retry'),
          findsOneWidget,
        );
        await h.capture('spoolman-inventory-error');
        inventoryFails = false;
        printerFails = true;
        await h.tapText('Повторить', 'Retry');
        await tester.pumpAndSettle();
        expect(find.text('#42 Fixture PLA'), findsOneWidget);
        await h.bottom('spoolman-printer-error');
        expect(
          find.text(
            language == AppLanguage.ru
                ? 'Состояние принтера недоступно'
                : 'Printer status unavailable',
          ),
          findsOneWidget,
        );
        final settings = find.byTooltip(
          language == AppLanguage.ru ? 'Подключение' : 'Connection',
        );
        await tester.ensureVisible(settings);
        await tester.tap(settings);
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsNWidgets(2));
        await tester.enterText(
          find.byType(TextField).first,
          'http://different.invalid',
        );
        await h.capture('spoolman-edit-connection');
        await tester.tap(
          find.byTooltip(language == AppLanguage.ru ? 'Отмена' : 'Cancel'),
        );
        await tester.pumpAndSettle();
        expect(h.app.moonrakerUrl, 'http://printer.invalid');
        expect(find.text('#42 Fixture PLA'), findsOneWidget);
        expect(seenQueries, isNotEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'unknown printer slots are not displayed as unassigned in detail',
    (tester) async {
      final h = DesignHarness(tester, language: AppLanguage.en);
      await h.init();
      h.app.moonrakerUrl = 'http://printer.invalid';
      var printerFails = true;
      final statusGate = Completer<http.Response>();
      final spool = {
        'id': 8,
        'filament': {'name': 'PLA'},
      };
      await h.show(
        SpoolmanPage(
          clientFactory: (url) => SpoolmanClient(
            baseUrl: url,
            client: MockClient((req) async {
              if (req.url.path.endsWith('proxy')) {
                final body = jsonDecode(req.body) as Map;
                return result({
                  'response': body['path'] == '/v1/spool' ? [spool] : spool,
                  'error': null,
                });
              }
              if (printerFails) return http.Response('{}', 503);
              if (req.url.path.endsWith('status')) {
                return statusGate.future;
              }
              return result({
                'status': {
                  'vo_spoolman': {
                    'spools': {'slot0': 8},
                  },
                  'print_stats': {'state': 'standby'},
                },
              });
            }),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await h.tapText('#8 PLA', '#8 PLA');
      await tester.pumpAndSettle();
      final refresh = find.text('Refresh');
      await tester.scrollUntilVisible(
        refresh,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Box 1 · 1'), findsNothing);
      printerFails = false;
      await tester.tap(refresh);
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
      await tester.drag(
        find.byType(DraggableScrollableSheet),
        const Offset(0, 700),
      );
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
      statusGate.complete(result({'spoolman_connected': true}));
      await tester.pumpAndSettle();
      expect(find.text('Box 1 · 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('inventory can load while printer status is still pending', (
    tester,
  ) async {
    final h = DesignHarness(tester, language: AppLanguage.en);
    await h.init();
    h.app.moonrakerUrl = 'http://printer.invalid';
    final inventory = Completer<http.Response>();
    final printer = Completer<http.Response>();
    await h.show(
      SpoolmanPage(
        clientFactory: (url) => SpoolmanClient(
          baseUrl: url,
          client: MockClient((req) async {
            if (req.url.path.endsWith('proxy')) return inventory.future;
            if (req.url.path.endsWith('status')) return printer.future;
            return result({
              'status': {
                'vo_spoolman': {'spools': {}},
                'print_stats': {'state': 'standby'},
              },
            });
          }),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('No active spools.'), findsNothing);
    inventory.complete(
      result({
        'response': [
          {
            'id': 8,
            'filament': {'name': 'PLA'},
          },
        ],
        'error': null,
      }),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('#8 PLA'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.refresh))
          .onPressed,
      isNotNull,
    );
    printer.complete(result({'spoolman_connected': true}));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
