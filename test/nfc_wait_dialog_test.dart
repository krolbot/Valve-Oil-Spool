import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:nfc_spool/app_state.dart';
import 'package:nfc_spool/core/nfc/nfc_service.dart';
import 'package:nfc_spool/ui/nfc/nfc_wait_dialog.dart';

void main() {
  Future<(NfcService, Future<void>, Completer<void>)> startWaiting() async {
    final service = NfcService(probe: () async => NFCAvailability.available);
    final poll = Completer<void>();
    final request = service.runExclusive((operation) async {
      operation.onWaitingCancel(() {});
      await poll.future;
      operation.throwIfCancelled();
    });
    return (service, request, poll);
  }

  Future<void> show(WidgetTester tester, NfcService service) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppState(),
        child: MaterialApp(
          home: Builder(
            builder: (context) => FilledButton(
              onPressed: () => showNfcWaitDialog(context, service),
              child: const Text('start'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('start'));
    await tester.pump();
    expect(find.byType(AlertDialog), findsOneWidget);
  }

  testWidgets(
    'detected tag keeps a non-cancellable modal until work completes',
    (tester) async {
      final service = NfcService();
      final complete = Completer<void>();
      late NfcOperation operation;
      final request = service.runExclusive((op) async {
        operation = op;
        await complete.future;
      });
      await show(tester, service);
      operation.tagDetected();
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byType(TextButton), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(operation.isCancelled, isFalse);
      complete.complete();
      await request;
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      service.dispose();
    },
  );

  testWidgets('explicit cancel closes NFC waiting dialog', (tester) async {
    final (service, request, poll) = await startWaiting();
    await show(tester, service);

    await tester.tap(find.byType(TextButton));
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(service.isWaiting, isFalse);

    poll.complete();
    await expectLater(request, throwsA(isA<NfcWaitCancelledException>()));
    service.dispose();
  });

  testWidgets('system Back cancels NFC waiting dialog', (tester) async {
    final (service, request, poll) = await startWaiting();
    await show(tester, service);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(service.isWaiting, isFalse);

    poll.complete();
    await expectLater(request, throwsA(isA<NfcWaitCancelledException>()));
    service.dispose();
  });
}
