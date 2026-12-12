import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nfc_spool/core/nfc/flutter_nfc_transport.dart';
import 'package:nfc_spool/core/nfc/nfc_tag_transport.dart';
import 'package:nfc_spool/services/qidi_tag_service.dart';
import 'package:nfc_spool/services/openspool_tag_service.dart';
import 'package:nfc_spool/app_state.dart';
import 'package:nfc_spool/l10n/app_translations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_nfc_kit/method');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'poll') {
            throw PlatformException(
              code: '408',
              message: 'Polling tag timeout',
            );
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'format services preserve the translatable timeout without wrapping',
    () async {
      for (final read in <Future<Object> Function()>[
        () => QidiTagService(FlutterNfcTagTransport()).read(),
        () => OpenSpoolTagService(FlutterNfcTagTransport()).read(),
      ]) {
        await expectLater(
          read(),
          throwsA(
            isA<NfcTagException>().having(
              (error) =>
                  AppTranslations.translate(AppLanguage.en, error.toString()),
              'English timeout',
              'No NFC tag was detected. Hold it against your phone and try again.',
            ),
          ),
        );
      }
    },
  );

  test('poll timeout has a localized retry message', () async {
    await expectLater(
      FlutterNfcTagTransport().open(),
      throwsA(
        isA<NfcTagException>().having(
          (error) => error.message,
          'message',
          'Не удалось обнаружить NFC-метку. Приложите её к телефону и повторите.',
        ),
      ),
    );
  });
}
