import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nfc_spool/services/spoolman_client.dart';

void main() {
  test(
    'proxies inventory through Moonraker with prefix and v2 envelope',
    () async {
      final requests = <http.Request>[];
      final client = SpoolmanClient(
        baseUrl: 'http://printer.invalid/moonraker',
        client: MockClient((request) async {
          requests.add(request);
          return http.Response(
            jsonEncode({
              'result': {
                'response': [],
                'response_headers': {'x-total-count': '0'},
                'error': null,
              },
            }),
            200,
          );
        }),
      );
      final page = await client.spools(search: 'PLA', includeArchived: true);
      expect(page.items, isEmpty);
      expect(page.total, 0);
      expect(requests.single.url.path, '/moonraker/server/spoolman/proxy');
      final body = jsonDecode(requests.single.body) as Map<String, dynamic>;
      expect(body, containsPair('request_method', 'GET'));
      expect(body, containsPair('path', '/v1/spool'));
      expect(body, containsPair('use_v2_response', true));
      expect(body['query'], contains('allow_archived=true'));
      expect(body['query'], contains('filament.name=PLA'));
    },
  );

  test(
    'proxy errors expose status without server addresses or secrets',
    () async {
      final client = SpoolmanClient(
        baseUrl: 'http://printer.invalid/api',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'result': {
                'response': null,
                'error': {'status_code': 401, 'message': 'unauthorized'},
              },
            }),
            200,
          ),
        ),
      );
      await expectLater(
        client.spools(),
        throwsA(
          isA<SpoolmanException>()
              .having((e) => e.message, 'message', contains('Доступ запрещён'))
              .having((e) => e.statusCode, 'status', 401),
        ),
      );
    },
  );

  test('slot assignment preflights, sends only bounded gcode, and verifies exact slot', () async {
    final requests = <http.Request>[];
    var queryCount = 0;
    final client = SpoolmanClient(
      baseUrl: 'http://printer.invalid/prefix',
      client: MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/server/spoolman/proxy')) {
          return http.Response(
            jsonEncode({
              'result': {
                'response': {'id': 7, 'archived': false},
                'error': null,
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/printer/objects/query')) {
          queryCount++;
          return http.Response(
            jsonEncode({
              'result': {
                'status': {
                  'vo_spoolman': {
                    'loaded_slot': 'slot1',
                    'spools': {'slot1': 7},
                  },
                  'print_stats': {'state': 'standby'},
                },
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/server/spoolman/status')) {
          return http.Response(
            jsonEncode({
              'result': {
                'spoolman_connected': true,
                'spool_id': 7,
                'pending_reports': [],
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/printer/gcode/script')) {
          expect(jsonDecode(request.body), {
            'script': 'VO_SPOOLMAN_SLOT SLOT=1 SPOOL=7',
          });
          return http.Response(jsonEncode({'result': 'ok'}), 200);
        }
        throw StateError('unexpected ${request.url}');
      }),
    );
    await client.assignSlot(slot: 1, spoolId: 7);
    expect(queryCount, 2);
    expect(
      requests.where((r) => r.url.path.endsWith('/printer/gcode/script')),
      hasLength(1),
    );
    expect(requests.where((r) => r.method == 'GET'), isNotEmpty);
  });

  test('PATCH retains zero, null dates, and custom JSON wire values', () async {
    late Map<String, dynamic> proxyBody;
    final client = SpoolmanClient(
      baseUrl: 'http://printer.invalid',
      client: MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['request_method'] == 'PATCH') proxyBody = body;
        return http.Response(
          jsonEncode({
            'result': {
              'response': {'id': 2},
              'error': null,
            },
          }),
          200,
        );
      }),
    );
    await client.patch('spool', 2, {
      'price': 0,
      'first_used': null,
      'last_used': '2026-12-12T10:00:00Z',
      'extra': {'choice': '"blue"', 'flag': 'false'},
    });
    expect(proxyBody['request_method'], 'PATCH');
    expect(proxyBody['path'], '/v1/spool/2');
    expect(proxyBody['body'], {
      'price': 0,
      'first_used': null,
      'last_used': '2026-12-12T10:00:00Z',
      'extra': {'choice': '"blue"', 'flag': 'false'},
    });
  });

  test(
    'printer state requires the Valve Oil module instead of inventing slots',
    () async {
      final client = SpoolmanClient(
        baseUrl: 'http://printer.invalid',
        client: MockClient((request) async {
          if (request.url.path.endsWith('/server/spoolman/status')) {
            return http.Response(
              jsonEncode({
                'result': {
                  'spoolman_connected': true,
                  'spool_id': 1,
                  'pending_reports': [],
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'result': {
                'status': {
                  'print_stats': {'state': 'standby'},
                },
              },
            }),
            200,
          );
        }),
      );
      await expectLater(
        client.printerState(),
        throwsA(
          isA<SpoolmanException>().having(
            (e) => e.message,
            'message',
            contains('vo_spoolman'),
          ),
        ),
      );
    },
  );
}
