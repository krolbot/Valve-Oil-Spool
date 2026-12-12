import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';

typedef NfcAvailabilityProbe = Future<NFCAvailability> Function();

enum NfcStatus { checking, available, disabled, unsupported, error }

class NfcWaitCancelledException implements Exception {
  @override
  String toString() => 'Ожидание NFC-метки отменено.';
}

class NfcOperation {
  NfcOperation(this._onChanged);

  final VoidCallback _onChanged;
  final _cancelledSignal = Completer<void>();
  FutureOr<void> Function()? _cancelWaiting;
  bool _waiting = true;
  bool _cancelled = false;

  bool get isWaiting => _waiting;
  bool get isCancelled => _cancelled;
  Future<void> get cancelled => _cancelledSignal.future;

  void onWaitingCancel(FutureOr<void> Function() cancel) {
    _cancelWaiting = cancel;
    if (_cancelled) unawaited(Future.sync(cancel));
  }

  void tagDetected() {
    if (!_waiting) return;
    _waiting = false;
    _cancelWaiting = null;
    _onChanged();
  }

  Future<void> cancelWaiting() async {
    if (!_waiting || _cancelled) return;
    _cancelled = true;
    _waiting = false;
    _cancelledSignal.complete();
    _onChanged();
    final cancel = _cancelWaiting;
    if (cancel != null) await Future.sync(cancel);
  }

  void throwIfCancelled() {
    if (_cancelled) throw NfcWaitCancelledException();
  }
}

class NfcBusyException implements Exception {
  NfcBusyException();

  @override
  String toString() =>
      'Уже выполняется другая NFC-операция. Дождитесь завершения.';
}

class NfcService extends ChangeNotifier {
  NfcService({NfcAvailabilityProbe? probe})
    : _probe = probe ?? (() => FlutterNfcKit.nfcAvailability);

  final NfcAvailabilityProbe _probe;
  NFCAvailability? _availability;
  NfcStatus _status = NfcStatus.checking;
  Object? _error;
  bool _checking = false;
  bool _busy = false;
  NfcOperation? _operation;
  Future<void>? _loadFuture;

  NFCAvailability? get availability => _availability;

  NfcStatus get status => _status;

  Object? get error => _error;

  bool get isChecking => _checking;

  bool get isBusy => _busy;

  bool get isWaiting => _operation?.isWaiting ?? false;

  bool get isAvailable => _status == NfcStatus.available;

  bool get isUnsupported => _status == NfcStatus.unsupported;

  Future<void> ensureLoaded() => _loadFuture ??= refresh();

  /// Runs one NFC session at a time. Calls from other screens are rejected
  /// while a tag is being read or written.
  Future<T> runExclusive<T>(
    Future<T> Function(NfcOperation operation) action,
  ) async {
    if (_busy) {
      throw NfcBusyException();
    }
    final operation = NfcOperation(notifyListeners);
    _busy = true;
    _operation = operation;
    notifyListeners();
    try {
      return await action(operation);
    } finally {
      if (identical(_operation, operation)) _operation = null;
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> cancelWaiting() async {
    await _operation?.cancelWaiting();
  }

  Future<void> refresh() async {
    if (_checking) {
      return;
    }
    _checking = true;
    _status = NfcStatus.checking;
    _error = null;
    notifyListeners();
    try {
      final availability = await _probe();
      _availability = availability;
      _status = switch (availability) {
        NFCAvailability.available => NfcStatus.available,
        NFCAvailability.disabled => NfcStatus.disabled,
        NFCAvailability.not_supported => NfcStatus.unsupported,
      };
    } catch (error) {
      _availability = null;
      _status = NfcStatus.error;
      _error = error;
    } finally {
      _checking = false;
      notifyListeners();
    }
  }
}
