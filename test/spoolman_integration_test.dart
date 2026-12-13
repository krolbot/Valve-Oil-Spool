import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nfc_spool/app_state.dart';
import 'package:nfc_spool/data/openspool/openspool_data.dart';
import 'package:nfc_spool/services/spoolman_client.dart';
import 'package:nfc_spool/services/spoolman_tag_mapping.dart';
import 'package:nfc_spool/ui/openspool/openspool_page.dart';
import 'package:nfc_spool/ui/qidi/qidi_page.dart';
import 'package:nfc_spool/ui/spoolman/spoolman_editor.dart';
import 'package:nfc_spool/ui/spoolman/spoolman_page.dart';

import 'support/design_harness.dart';

Map<String, dynamic> inventorySpool() => {
  'id': 42,
  'archived': false,
  'remaining_weight': 630.5,
  'used_weight': 369.5,
  'filament': {
    'id': 8,
    'name': 'Four-color PLA',
    'material': 'PLA',
    'weight': 1000,
    'density': 1.24,
    'diameter': 1.75,
    'settings_extruder_temp': 210,
    'settings_bed_temp': 60,
    'multi_color_hexes': 'FF0000,00FF00,0000FF,FFFFFF',
    'vendor': {'id': 3, 'name': 'Custom vendor'},
  },
  'extra': {'flag': 'false', 'zero': '0', 'unchanged': '"preserve"'},
  'tags': [],
};

http.Response response(Object? result) =>
    http.Response(jsonEncode({'result': result}), 200);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadDesignFonts);
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('saved credentials stay bound to the normalized printer URL', (
    tester,
  ) async {
    final h = DesignHarness(
      tester,
      language: AppLanguage.en,
      width: 390,
      scale: 1,
    );
    await h.init();
    final page = SpoolmanPage(
      clientFactory: (url) => SpoolmanClient(
        baseUrl: url,
        client: MockClient((req) async {
          if (req.url.path.endsWith('proxy')) {
            return response({'response': [], 'error': null});
          }
          if (req.url.path.endsWith('status')) {
            return response({'spoolman_connected': true});
          }
          return response({
            'status': {
              'vo_spoolman': {'spools': {}},
              'print_stats': {'state': 'standby'},
            },
          });
        }),
      ),
    );
    await h.show(page);
    await tester.enterText(
      find.byType(TextField).at(0),
      'http://printer.invalid/prefix/',
    );
    await tester.enterText(
      find.byType(TextField).at(1),
      'fixture-only-not-a-real-key',
    );
    await h.tapText('Подключить', 'Connect');
    final stored = jsonDecode(
      (await const FlutterSecureStorage().read(key: 'moonraker_connection'))!,
    ) as Map;
    expect(stored['url'], h.app.moonrakerUrl);
    expect(stored['key'], 'fixture-only-not-a-real-key');
    await h.show(page);
    await tester.tap(find.byTooltip('Connection'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
      'fixture-only-not-a-real-key',
    );
    await tester.enterText(
      find.byType(TextField).at(0),
      'http://another-printer.invalid',
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
      'fixture-only-not-a-real-key',
    );
    await h.tapText('Подключить', 'Connect');
    expect(
      await const FlutterSecureStorage().read(key: 'moonraker_connection'),
      isNull,
    );
    await tester.tap(find.byTooltip('Connection'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
      isEmpty,
    );
  });

  test(
    'mapping preserves four colors and nominal weight, rejects silent losses',
    () {
      final spool = inventorySpool();
      expect(spoolColors(spool), ['FF0000', '00FF00', '0000FF', 'FFFFFF']);
      final u1 = spoolToOpenSpool(spool, OpenSpoolProfile.u1);
      expect(u1.weight, 1000);
      expect(u1.diameter, 1.75);
      expect(u1.additionalColorHexes, ['#00FF00', '#0000FF', '#FFFFFF']);
      expect(u1.toJson(profile: OpenSpoolProfile.u1)['diameter'], 175);
      expect(
        () => spoolToOpenSpool(spool, OpenSpoolProfile.standard),
        throwsA(isA<SpoolmanException>()),
      );
      (spool['filament'] as Map)['multi_color_hexes'] = 'FF000080';
      expect(() => spoolColors(spool), throwsA(isA<SpoolmanException>()));
      expect(spoolToOpenSpool(spool, OpenSpoolProfile.u1).alpha, '80');
      (spool['filament'] as Map)['multi_color_hexes'] = List.filled(
        5,
        'FFFFFF',
      ).join(',');
      expect(() => spoolColors(spool), throwsA(isA<SpoolmanException>()));
    },
  );

  test(
    'field parsing preserves numeric zero, nullable dates, ranges and UTC',
    () {
      expect(parseSpoolmanField('price', '0'), 0);
      expect(parseSpoolmanField('empty_spool_weight', '250'), 250);
      expect(parseSpoolmanField('first_used', ''), null);
      expect(
        parseSpoolmanField('first_used', '2026-12-12T13:00:00+03:00'),
        '2026-12-12T10:00:00.000Z',
      );
      expect(() => parseSpoolmanField('density', 'NaN'), throwsFormatException);
      expect(
        () => parseSpoolmanField('vendor_id', '1.5'),
        throwsFormatException,
      );
      expect(parseSpoolmanExtra({'field_type': 'integer_range'}, ' .. 10'), [
        null,
        10,
      ]);
      expect(parseSpoolmanExtra({'field_type': 'float'}, '-0.5'), -0.5);
      expect(parseSpoolmanExtra({'field_type': 'text'}, ''), '');
    },
  );

  test(
    'v1 proxy response, mutation readback and optimistic conflict guards',
    () async {
      final methods = <String>[];
      final client = SpoolmanClient(
        baseUrl: 'http://printer.invalid',
        client: MockClient((req) async {
          final body = jsonDecode(req.body) as Map;
          methods.add(body['request_method'] as String);
          if (body['path'] == '/v1/spool') return response([inventorySpool()]);
          return response({'id': 42, 'price': 15});
        }),
      );
      expect((await client.spools()).items.single['id'], 42);
      await client.patch('spool', 42, {'price': 15});
      expect(methods, ['GET', 'PATCH', 'GET']);
      await expectLater(
        client.patch(
          'spool',
          42,
          {'price': 20},
          expected: {'id': 42, 'price': 10},
        ),
        throwsA(isA<SpoolmanException>()),
      );
      expect(methods.where((v) => v == 'PATCH'), hasLength(1));
      client.close();
    },
  );

  for (final printing in [true, false]) {
    test(
      'slot preflight rejects ${printing ? 'unconfirmed printing' : 'offline server'} without gcode',
      () async {
        var writes = 0;
        final client = SpoolmanClient(
          baseUrl: 'http://printer.invalid',
          client: MockClient((request) async {
            if (request.url.path.endsWith('proxy')) {
              return response({'response': inventorySpool(), 'error': null});
            }
            if (request.url.path.endsWith('status')) {
              return response({
                'spoolman_connected': printing,
                'spool_id': 42,
                'pending_reports': [],
              });
            }
            if (request.url.path.endsWith('query')) {
              return response({
                'status': {
                  'vo_spoolman': {'spools': {}},
                  'print_stats': {'state': printing ? 'printing' : 'standby'},
                },
              });
            }
            writes++;
            return response('ok');
          }),
        );
        await expectLater(
          client.assignSlot(slot: 0, spoolId: 42),
          throwsA(isA<SpoolmanException>()),
        );
        expect(writes, 0);
      },
    );
  }

  test(
    'physical UID link reads exact spool back and never writes NFC content',
    () async {
      final methods = <String>[];
      final client = SpoolmanClient(
        baseUrl: 'http://printer.invalid',
        client: MockClient((request) async {
          final body = jsonDecode(request.body) as Map;
          methods.add(body['request_method'] as String);
          if (body['request_method'] == 'POST') {
            expect(body['path'], '/v1/spool/42/tag');
            expect(body['body'], {'uid': 'AABBCCDD'});
            return response({
              'response': {'uid': 'AABBCCDD'},
              'error': null,
            });
          }
          return response({
            'response': {
              'id': 42,
              'tags': [
                {'uid': 'AABBCCDD', 'format': null},
              ],
            },
            'error': null,
          });
        }),
      );
      await client.linkPhysicalTag(42, 'AABBCCDD');
      expect(methods, ['POST', 'GET']);
    },
  );

  for (final language in AppLanguage.values) {
    testWidgets(
      'inventory, tag selection and shared editor render in ${language.name}',
      (tester) async {
        final h = DesignHarness(
          tester,
          language: language,
          width: 320,
          scale: 1.4,
        );
        await h.init();
        h.app.moonrakerUrl = 'http://printer.invalid';
        final requests = <Map>[];
        await h.show(
          SpoolmanPage(
            clientFactory: (url) => SpoolmanClient(
              baseUrl: url,
              client: MockClient((request) async {
                if (request.url.path.endsWith('status')) {
                  return response({
                    'spoolman_connected': true,
                    'spool_id': 42,
                    'pending_reports': [],
                  });
                }
                if (request.url.path.endsWith('query')) {
                  return response({
                    'status': {
                      'vo_spoolman': {
                        'loaded_slot': 'slot0',
                        'spools': {'slot0': 42},
                      },
                      'print_stats': {'state': 'standby'},
                    },
                  });
                }
                final body = jsonDecode(request.body) as Map;
                requests.add(body);
                return response({
                  'response': body['path'] == '/v1/spool'
                      ? [inventorySpool()]
                      : inventorySpool(),
                  'error': null,
                });
              }),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await h.bottom('spoolman-inventory');
        await h.tapText('#42 Four-color PLA', '#42 Four-color PLA');
        await tester.pumpAndSettle();
        await h.capture('spoolman-detail');
        await h.tapText('Подготовить метку', 'Prepare tag');
        await h.tapText('Valve Oil', 'Valve Oil');
        await h.capture('spoolman-profile-choice');
        await tester.tap(
          find.byKey(const ValueKey('valve-oil-material-picker')),
        );
        await tester.pump(const Duration(milliseconds: 350));
        await tester.enterText(
          find.byKey(const ValueKey('valve-oil-search')),
          'Anycubic PLA',
        );
        await tester.pump();
        final chosenProfile = find.byKey(
          const ValueKey('valve-oil-material-QFX13'),
        );
        await tester.ensureVisible(chosenProfile);
        await tester.pump(const Duration(milliseconds: 350));
        expect(chosenProfile.hitTestable(), findsOneWidget);
        await tester.tap(chosenProfile);
        await tester.pump(const Duration(milliseconds: 350));
        await h.tapText('Выбрать', 'Select');
        expect(find.byType(QidiPage), findsOneWidget);
        expect(h.app.qidiValveOilId, 'QFX13');
        expect(h.app.qidiValveOilName, 'Four-color PLA');
        expect(h.app.qidiValveOilColors, [
          '#FF0000',
          '#00FF00',
          '#0000FF',
          '#FFFFFF',
        ]);
        await h.capture('spoolman-vo-draft');
        expect(requests.every((r) => r['request_method'] == 'GET'), isTrue);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'four colors, editable name and custom U1 brand fit ${language.name}',
      (tester) async {
        final h = DesignHarness(
          tester,
          language: language,
          width: 320,
          scale: 1.4,
        );
        await h.init();
        h.app.qidiValveOilColors = ['#FF0000', '#00FF00', '#0000FF', '#FFFFFF'];
        h.app.qidiValveOilName = 'Custom PLA';
        await h.show(const QidiPage(initialWrite: true));
        await h.bottom('four-colors');
        expect(tester.takeException(), isNull);
        h.app.openspoolProfile = OpenSpoolProfile.u1;
        h.app.openspoolTier = OpenSpoolTier.all;
        await h.show(
          OpenSpoolPage(
            initialData: spoolToOpenSpool(
              inventorySpool(),
              OpenSpoolProfile.u1,
            ),
          ),
        );
        await h.capture('spoolman-u1-draft');
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'unchanged editor emits no PATCH and keeps extra JSON false/zero',
    (tester) async {
      final h = DesignHarness(
        tester,
        language: AppLanguage.en,
        width: 390,
        scale: 1,
      );
      await h.init();
      Map<String, dynamic>? result;
      await h.show(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showDialog<Map<String, dynamic>>(
                context: context,
                builder: (_) => SpoolmanEditor(
                  entity: 'spool',
                  value: inventorySpool(),
                  extraDefinitions: const [
                    {'key': 'flag', 'name': 'Flag', 'field_type': 'boolean'},
                    {'key': 'zero', 'name': 'Zero', 'field_type': 'integer'},
                  ],
                ),
              );
            },
            child: const Text('edit'),
          ),
        ),
      );
      await tester.tap(find.text('edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(result, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
