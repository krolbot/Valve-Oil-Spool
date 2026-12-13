import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nfc_spool/app_state.dart';
import 'package:nfc_spool/services/spoolman_client.dart';
import 'package:nfc_spool/ui/spoolman/spoolman_page.dart';

import 'support/design_harness.dart';

const channel = MethodChannel('flutter_nfc_kit/method');
const uid = '04A2B3C4D5E6F7';
final tag = jsonEncode({
  'type': 'mifare_classic',
  'id': uid,
  'standard': 'ISO 14443-3A',
});
http.Response reply(Object? result) =>
    http.Response(jsonEncode({'result': result}), 200);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Completer<String> poll;
  late List<Map<String, String>> lookups;
  late Map<String, dynamic> spool;
  int? failure;
  late bool found;
  Completer<http.Response>? delayedLookup;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    lookups = [];
    spool = {
      'id': 42,
      'archived': false,
      'filament': {'id': 8, 'name': 'Tagged PLA'},
      'tags': [
        {'uid': uid},
      ],
    };
    failure = null;
    found = true;
    delayedLookup = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'poll') return poll.future;
          expect(call.method, 'finish');
          return null;
        });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  Future<DesignHarness> showPage(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.en,
  }) async {
    poll = Completer<String>();
    final h = DesignHarness(tester, language: language, width: 390, scale: 1);
    await h.init();
    h.app.moonrakerUrl = 'http://printer.invalid/prefix';
    await h.show(
      SpoolmanPage(
        clientFactory: (url) => SpoolmanClient(
          baseUrl: url,
          client: MockClient((req) async {
            if (req.url.path.endsWith('/server/spoolman/proxy')) {
              final body = jsonDecode(req.body) as Map;
              expect(body['request_method'], 'GET');
              if (body['path'] == '/v1/spool') {
                final query = Uri.splitQueryString(body['query'] as String);
                if (query.containsKey('tag')) {
                  lookups.add(query);
                  expect(query['tag'], uid);
                  expect(query['allow_archived'], 'true');
                  expect(query['offset'], '0');
                  expect(query.containsKey('filament.name'), isFalse);
                  if (delayedLookup != null) return delayedLookup!.future;
                  return reply({
                    'response': found ? [spool] : [],
                    'error': failure == null ? null : {'status_code': failure},
                  });
                }
                return reply({'response': [], 'error': null});
              }
              expect(body['path'], '/v1/spool/42');
              return reply({'response': spool, 'error': null});
            }
            if (req.url.path.endsWith('/server/spoolman/status')) {
              return reply({'spoolman_connected': true});
            }
            expect(req.url.path, '/prefix/printer/objects/query');
            return reply({
              'status': {
                'vo_spoolman': {'spools': {}},
                'print_stats': {'state': 'standby'},
              },
            });
          }),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.text(language == AppLanguage.en ? 'Find by tag' : 'Найти по метке'),
    );
    return h;
  }

  for (final archived in [false, true]) {
    testWidgets(
      'NFC lookup opens the exact ${archived ? 'archived' : 'active'} spool independently of text search',
      (tester) async {
        spool['archived'] = archived;
        await showPage(tester);
        await tester.enterText(
          find.byKey(const ValueKey('spoolman-search')),
          'another filament',
        );
        await tester.ensureVisible(find.text('Find by tag'));
        await tester.tap(find.text('Find by tag'));
        await tester.pump();
        poll.complete(tag);
        await tester.pumpAndSettle();
        expect(find.text('Spool #42'), findsOneWidget);
        expect(lookups, hasLength(1));
        if (archived) {
          expect(
            find.text('Archived spools cannot be assigned.'),
            findsOneWidget,
          );
        }
      },
    );
  }

  for (final language in AppLanguage.values) {
    testWidgets('unlinked UID shows a localized message in ${language.name}', (
      tester,
    ) async {
      found = false;
      final h = await showPage(tester, language: language);
      await h.tapText('Найти по метке', 'Find by tag');
      poll.complete(tag);
      await tester.pumpAndSettle();
      expect(
        find.text(
          language == AppLanguage.en
              ? 'No spool is linked to this tag.'
              : 'К этой метке не привязана катушка.',
        ),
        findsOneWidget,
      );
      expect(find.text('Spool #42'), findsNothing);
      expect(h.nfc.isBusy, isFalse);
    });
  }

  testWidgets('server errors are not mistaken for an unknown UID', (
    tester,
  ) async {
    failure = 403;
    await showPage(tester);
    await tester.tap(find.text('Find by tag'));
    await tester.pump();
    poll.complete(tag);
    await tester.pumpAndSettle();
    expect(find.text('No spool is linked to this tag.'), findsNothing);
    expect(find.textContaining('API'), findsWidgets);
    expect(find.text('Spool #42'), findsNothing);
    expect(lookups, hasLength(1));
  });

  testWidgets('Back cancels without a lookup and a subsequent scan works', (
    tester,
  ) async {
    final h = await showPage(tester);
    await tester.tap(find.text('Find by tag'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    expect(
      find.text('Only the UID is read. Tag contents are unchanged.'),
      findsOneWidget,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(h.nfc.isBusy, isFalse);
    poll.complete(tag);
    await tester.pumpAndSettle();
    expect(lookups, isEmpty);
    poll = Completer<String>();
    await tester.tap(find.text('Find by tag'));
    await tester.pump();
    poll.complete(tag);
    await tester.pumpAndSettle();
    expect(find.text('Spool #42'), findsOneWidget);
  });

  testWidgets('leaving the page drops a late server lookup', (tester) async {
    delayedLookup = Completer<http.Response>();
    await showPage(tester);
    await tester.tap(find.text('Find by tag'));
    await tester.pump();
    poll.complete(tag);
    await tester.pump(const Duration(milliseconds: 400));
    expect(lookups, hasLength(1));
    await tester.pumpWidget(const SizedBox());
    delayedLookup!.complete(
      reply({
        'response': [spool],
        'error': null,
      }),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Spool #42'), findsNothing);
  });

  test('invalid hardware UIDs never reach Moonraker', () async {
    final c = SpoolmanClient(
      baseUrl: 'http://printer.invalid',
      client: MockClient(
        (_) async => throw StateError('unexpected network request'),
      ),
    );
    addTearDown(c.close);
    for (final invalid in [
      '',
      '123',
      'GG112233',
      '04:AA:BB:CC',
      '0011223344556677889900',
    ]) {
      await expectLater(c.spools(tag: invalid), throwsArgumentError);
    }
  });
}
