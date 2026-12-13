import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nfc_spool/app.dart';
import 'package:nfc_spool/ui/settings/settings_page.dart';

void main() {
  const nfcChannel = MethodChannel('flutter_nfc_kit/method');
  const updateChannel = MethodChannel('io.github.krolbot.vospool/updates');
  const packageInfoChannel = MethodChannel(
    'dev.fluttercommunity.plus/package_info',
  );

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          updateChannel,
          (_) async => {'phase': 'idle'},
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(nfcChannel, (call) async {
          if (call.method == 'getNFCAvailability') {
            return 'not_supported';
          }
          return null;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(packageInfoChannel, (call) async {
          if (call.method == 'getAll') {
            return {
              'appName': 'VO Spool',
              'packageName': 'io.github.krolbot.vospool',
              'version': '0.1.0',
              'buildNumber': '1',
              'buildSignature': '',
              'installerStore': null,
              'installTime': null,
              'updateTime': null,
            };
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(updateChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(nfcChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(packageInfoChannel, null);
  });

  testWidgets('app starts on the NFC tab', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'app_language': 'ru',
      'updates_automatic': false,
    });
    await tester.pumpWidget(const NfcSpoolApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('VO Spool'), findsWidgets);
    final theme = tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!;
    expect(theme.brightness, Brightness.dark);
    expect(theme.textTheme.bodyMedium!.fontFamily, 'Montserrat');
    expect(theme.colorScheme.primary, const Color(0xFFF2B05A));
    expect(find.text('Как пользоваться'), findsOneWidget);
    expect(find.text('NFC'), findsWidgets);
    expect(find.text('Метка'), findsOneWidget);
    expect(find.text('Данные'), findsOneWidget);
    expect(find.text('Настройки'), findsOneWidget);
  });

  testWidgets('tag and settings tabs work without NFC', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'app_language': 'ru',
      'updates_automatic': false,
    });
    await tester.pumpWidget(const NfcSpoolApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Метка'));
    await tester.pump();

    expect(find.text('Чтение метки'), findsOneWidget);
    expect(
      find.text('NFC недоступен — чтение и запись метки выключены.'),
      findsWidgets,
    );

    await tester.tap(find.text('Настройки'));
    await tester.pump();

    expect(find.text('Язык / Language'), findsOneWidget);
    expect(find.text('QIDI CFG не импортирован'), findsNothing);
    expect(find.text('Старые метки QIDI'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Обновления приложения'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(SettingsPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Обновления приложения'));
    await tester.pumpAndSettle();
    expect(find.text('Проверить обновления'), findsOneWidget);
  });
}
