import 'dart:async';

import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nfc_spool/core/nfc/nfc_service.dart';

void main() {
  test('NFC availability is checked', () async {
    final service = NfcService(probe: () async => NFCAvailability.available);
    await service.ensureLoaded();

    expect(service.isAvailable, isTrue);
    expect(service.status, NfcStatus.available);
    expect(service.isChecking, isFalse);

    service.dispose();
  });

  test('disabled NFC is reported', () async {
    final service = NfcService(probe: () async => NFCAvailability.disabled);
    await service.ensureLoaded();

    expect(service.isAvailable, isFalse);
    expect(service.availability, NFCAvailability.disabled);
    expect(service.status, NfcStatus.disabled);

    service.dispose();
  });

  test('failed probe is reported as error and can be retried', () async {
    var fail = true;
    final service = NfcService(
      probe: () async {
        if (fail) {
          throw Exception('no plugin');
        }
        return NFCAvailability.available;
      },
    );
    await service.ensureLoaded();

    expect(service.status, NfcStatus.error);
    expect(service.isAvailable, isFalse);
    expect(service.isUnsupported, isFalse);
    expect(service.error, isNotNull);

    fail = false;
    await service.refresh();

    expect(service.status, NfcStatus.available);
    expect(service.isAvailable, isTrue);
    expect(service.error, isNull);

    service.dispose();
  });

  test('exclusive NFC operations cannot overlap', () async {
    final service = NfcService(probe: () async => NFCAvailability.available);
    final started = Completer<void>();
    final release = Completer<void>();

    final first = service.runExclusive((_) async {
      started.complete();
      await release.future;
      return 1;
    });

    await started.future;
    expect(service.isBusy, isTrue);

    await expectLater(
      service.runExclusive((_) async => 2),
      throwsA(isA<NfcBusyException>()),
    );

    release.complete();
    expect(await first, 1);
    expect(service.isBusy, isFalse);

    service.dispose();
  });

  test('exclusive lock resets after an error', () async {
    final service = NfcService(probe: () async => NFCAvailability.available);

    await expectLater(
      service.runExclusive<void>((_) async => throw Exception('write failed')),
      throwsA(isA<Exception>()),
    );

    expect(service.isBusy, isFalse);
    expect(await service.runExclusive((_) async => 3), 3);

    service.dispose();
  });

  test(
    'cancelled wait fences late polling and keeps the lock through cleanup',
    () async {
      final service = NfcService(probe: () async => NFCAvailability.available);
      final poll = Completer<void>();
      final close = Completer<void>();
      var closeCalls = 0;
      var published = false;

      final request = service.runExclusive((operation) async {
        operation.onWaitingCancel(() async {
          closeCalls++;
          await close.future;
        });
        await poll.future;
        operation.throwIfCancelled();
        published = true;
      });

      final cancel = service.cancelWaiting();
      expect(service.isWaiting, isFalse);
      expect(service.isBusy, isTrue);
      await expectLater(
        service.runExclusive((_) async {}),
        throwsA(isA<NfcBusyException>()),
      );

      close.complete();
      await cancel;
      poll.complete();
      await expectLater(request, throwsA(isA<NfcWaitCancelledException>()));
      expect(closeCalls, 1);
      expect(published, isFalse);
      expect(service.isBusy, isFalse);
      await service.runExclusive((_) async {});

      service.dispose();
    },
  );

  test(
    'wait cancellation cannot interrupt work after a tag is detected',
    () async {
      final service = NfcService(probe: () async => NFCAvailability.available);
      final write = Completer<void>();
      var writes = 0;

      final request = service.runExclusive((operation) async {
        operation.tagDetected();
        await write.future;
        writes++;
      });

      await service.cancelWaiting();
      expect(service.isBusy, isTrue);
      write.complete();
      await request;
      expect(writes, 1);

      service.dispose();
    },
  );
}
