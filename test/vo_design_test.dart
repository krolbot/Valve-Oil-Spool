import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_nfc_kit/flutter_nfc_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nfc_spool/app_state.dart';
import 'package:nfc_spool/core/nfc/nfc_service.dart';
import 'package:nfc_spool/data/openspool/openspool_data.dart';
import 'package:nfc_spool/data/qidi/qidi_data.dart';
import 'package:nfc_spool/data/snapmaker/snapmaker_models.dart';
import 'package:nfc_spool/ui/home/home_page.dart';
import 'package:nfc_spool/ui/nfc/nfc_page.dart';
import 'package:nfc_spool/ui/openspool/openspool_page.dart';
import 'package:nfc_spool/ui/qidi/qidi_page.dart';
import 'package:nfc_spool/ui/records/record_detail_page.dart';
import 'package:nfc_spool/ui/records/records_page.dart';
import 'package:nfc_spool/ui/settings/settings_page.dart';
import 'package:nfc_spool/ui/snapmaker/snapmaker_send_dialog.dart';
import 'package:nfc_spool/ui/widgets/alpha_picker_dialog.dart';

import 'support/design_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadDesignFonts);
  setUp(mockPackageInfo);

  for (final language in AppLanguage.values) {
    for (final geometry in [(390.0, 1.0), (320.0, 1.4)]) {
      testWidgets('full surface inventory ${language.name} $geometry', (
        tester,
      ) async {
        final h = DesignHarness(
          tester,
          language: language,
          width: geometry.$1,
          scale: geometry.$2,
        );
        await h.init();
        await h.show(const HomePage(), scaffold: false);
        await h.capture('home-nfc-available');
        await h.tapText('Открыть метку', 'Open tag');
        expect(h.app.homeTab, 1);
        await h.capture('home-tag');
        await h.tapText('Данные', 'Data');
        expect(h.app.homeTab, 2);
        await h.capture('home-records-empty');
        await h.tapText('Настройки', 'Settings');
        expect(h.app.homeTab, 4);
        await h.capture('home-settings');

        for (final availability in [
          NFCAvailability.disabled,
          NFCAvailability.not_supported,
        ]) {
          final temporary = DesignHarness(
            tester,
            language: language,
            width: h.width,
            scale: h.scale,
          );
          await temporary.init(availability: availability);
          await temporary.show(const NfcPage());
          await temporary.capture('nfc-${availability.name}');
          h.manifest.addAll(temporary.manifest);
        }
        final error = DesignHarness(
          tester,
          language: language,
          width: h.width,
          scale: h.scale,
        );
        await error.init(probeError: true);
        await error.show(const NfcPage());
        await error.capture('nfc-error');
        h.manifest.addAll(error.manifest);
        final probe = Completer<NFCAvailability>();
        final pending = DesignHarness(
          tester,
          language: language,
          width: h.width,
          scale: h.scale,
        );
        await pending.init();
        pending.nfc = NfcService(probe: () => probe.future);
        final refresh = pending.nfc.refresh();
        await pending.show(const NfcPage());
        await pending.capture('nfc-checking');
        probe.complete(NFCAvailability.available);
        await refresh;
        h.manifest.addAll(pending.manifest);
        final checking = Completer<void>();
        final operation = h.nfc.runExclusive((_) => checking.future);
        await h.show(const NfcPage());
        await h.capture('nfc-busy');
        checking.complete();
        await operation;

        final transport = FixtureTransport.qidi(fixtureQidi);
        await h.show(QidiPage(transport: transport));
        await h.capture('qidi-read-ready');
        await h.tapText('Прочитать метку', 'Read tag');
        await h.capture('qidi-read-result');
        expect(find.text('QIDI PLA Basic'), findsOneWidget);
        transport.fail = true;
        await h.tapText('Прочитать метку', 'Read tag');
        await h.capture('qidi-read-error');
        transport.fail = false;
        transport.gate = Completer<void>();
        await h.tapText('Прочитать метку', 'Read tag');
        await h.capture('qidi-read-busy');
        final button = tester.widget<FilledButton>(
          find.byType(FilledButton).first,
        );
        expect(button.onPressed, isNull);
        expect(transport.opens, 3);
        transport.gate!.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await h.tapText('Записать', 'Write');
        await h.capture('valve-oil-write');
        await tester.tap(
          find.byKey(const ValueKey('valve-oil-material-picker')),
        );
        await tester.pumpAndSettle();
        await h.capture('material-picker');
        await tester.tap(find.byKey(const ValueKey('valve-oil-brand')));
        await tester.pumpAndSettle();
        await h.capture('material-manufacturer-menu');
        await tester.tap(
          find
              .text(
                language == AppLanguage.ru
                    ? 'Все производители'
                    : 'All manufacturers',
              )
              .last,
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('valve-oil-search')),
          'no-such-material',
        );
        await h.capture('material-picker-empty');
        await tester.enterText(
          find.byKey(const ValueKey('valve-oil-search')),
          'Bambu PLA',
        );
        await h.capture('material-picker-search');
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await h.capture('material-picker-ime-inset');
        tester.view.resetViewInsets();
        await tester.pump();
        await tester.tap(find.byType(CloseButton));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('valve-oil-color-picker')));
        await tester.pumpAndSettle();
        await h.capture('rgb-dialog');
        await tester.enterText(find.byType(TextField).last, 'broken');
        await h.tapText('Применить', 'Apply');
        await h.capture('rgb-dialog-error');
        expect(
          find.text(
            language == AppLanguage.ru ? 'Некорректный HEX' : 'Invalid HEX',
          ),
          findsOneWidget,
        );
        await h.tapText('Отмена', 'Cancel');
        await h.bottom('valve-oil-write-actions');
        transport.gate = Completer<void>();
        await h.tapText('Записать метку', 'Write tag');
        await h.capture('valve-oil-write-busy');
        transport.gate!.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        transport.gate = null;
        transport.fail = true;
        await h.tapText('Записать метку', 'Write tag');
        await h.capture('valve-oil-write-error');
        h.app.legacyQidiEnabled = true;
        h.app.qidiWriteFormat = QidiTagFormat.legacy;
        await h.show(QidiPage(transport: FixtureTransport.qidi(fixtureLegacy)));
        await h.tapText('Записать', 'Write');
        await h.capture('qidi-legacy-write');
        await h.bottom('qidi-legacy-write-actions');

        for (final profile in OpenSpoolProfile.values) {
          h.app.openspoolProfile = profile;
          h.app.openspoolTier = OpenSpoolTier.standard;
          final osTransport = FixtureTransport.os(profile: profile);
          await h.show(OpenSpoolPage(transport: osTransport));
          await h.capture('${profile.name}-read');
          await h.tapText('Прочитать метку', 'Read tag');
          await h.capture('${profile.name}-read-result');
          await h.tapText('JSON', 'JSON');
          await h.capture('${profile.name}-read-json');
          await h.tapText('Записать', 'Write');
          for (final tier
              in profile == OpenSpoolProfile.u1
                  ? [OpenSpoolTier.standard, OpenSpoolTier.all]
                  : [OpenSpoolTier.basic, OpenSpoolTier.standard]) {
            h.app.openspoolTier = tier;
            await tester.pump();
            await h.capture('${profile.name}-${tier.name}-form');
            await h.bottom('${profile.name}-${tier.name}-actions');
          }
        }
        await h.show(const AlphaPickerDialog(selectedAlpha: '80'));
        await h.capture('alpha-dialog');
        await h.tapText('Применить', 'Apply');

        h.records.items.addAll([
          fixtureRecord('vo'),
          fixtureRecord('legacy', legacy: true),
          fixtureRecord('os', os: true),
        ]);
        await h.show(const RecordsPage());
        expect(find.text('Valve Oil'), findsOneWidget);
        expect(find.text('QIDI legacy'), findsOneWidget);
        for (final record in h.records.items) {
          expect(find.text(record.name), findsOneWidget);
          expect(find.text(record.summary), findsNothing);
        }
        await h.capture('records-populated');
        for (final r in h.records.items.toList()) {
          await h.show(RecordDetailPage(record: r), scaffold: false);
          await h.capture('detail-${r.id}');
          await h.bottom('detail-${r.id}-actions');
          if (r.id == 'vo') {
            await tester.tap(find.byIcon(Icons.edit_outlined));
            await tester.pumpAndSettle();
            await h.capture('rename-dialog');
            await tester.enterText(find.byType(TextFormField), 'Draft name');
            await h.tapText('Отмена', 'Cancel');
            expect(h.records.items.first.name, isNot('Draft name'));
            await tester.tap(find.byIcon(Icons.delete_outline));
            await tester.pumpAndSettle();
            await h.capture('delete-dialog');
            await h.tapText('Отмена', 'Cancel');
            expect(h.records.items.length, 3);
          }
        }
        await h.show(const SettingsPage());
        await h.capture('settings-top');
        await h.bottom('settings-about');
        await h.tapText('Сохранить и проверить', 'Save and check');
        await h.capture('settings-printer-connected');
        h.status.fail = true;
        await h.tapText('Сохранить и проверить', 'Save and check');
        await h.capture('settings-printer-error');
        h.status.fail = false;
        await h.lists.importCfg(
          '[fila1]\nfilament = PLA\nmin_temp = 190\nmax_temp = 230\ntype = PLA',
          name: 'fixture.cfg',
        );
        await h.show(const SettingsPage());
        await h.capture('settings-cfg-imported');
        await h.tapText('Сбросить', 'Reset');
        await h.capture('cfg-reset-dialog');
        await h.tapText('Отмена', 'Cancel');
        expect(h.lists.hasCfg, isTrue);
        await h.tapText('Лицензии', 'Licenses');
        await h.capture('licenses');
        await tester.pageBack();
        await tester.pumpAndSettle();

        final printer = FixturePrinter();
        await h.show(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showSnapmakerSendDialog(
                context,
                SnapmakerTagPayload.fromOpenSpool(fixtureOs),
                serviceFactory: (_, _) => printer,
              ),
              child: const Text('OPEN'),
            ),
          ),
        );
        await tester.tap(find.text('OPEN'));
        await tester.pumpAndSettle();
        await h.capture('send-dialog-heads');
        await h.tapText('Отправить', 'Send');
        await h.capture('send-overwrite-confirmation');
        await h.tapText('Отмена', 'Cancel');
        await h.tapText('Отправить', 'Send');
        await h.tapText('Перезаписать', 'Overwrite');
        await h.capture('send-dialog-sending');
        expect(
          tester
              .widget<TextButton>(
                find.widgetWithText(
                  TextButton,
                  language == AppLanguage.ru ? 'Закрыть' : 'Close',
                ),
              )
              .onPressed,
          isNull,
        );
        printer.sendGate.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(find.text('OPEN'));
        await tester.pumpAndSettle();
        await h.tapText('Закрыть', 'Close');
        h.status.fail = true;
        await tester.tap(find.text('OPEN'));
        await tester.pumpAndSettle();
        await h.capture('send-dialog-error');
        await h.tapText('Закрыть', 'Close');
        h.status.fail = false;
        h.status.gate = Completer<bool>();
        await tester.tap(find.text('OPEN'));
        await tester.pump();
        await h.capture('send-dialog-loading');
        h.status.gate!.complete(true);
        await tester.pump();
        await h.tapText('Закрыть', 'Close');
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        if (h.evidence.isNotEmpty) {
          await tester.runAsync(
            () => File('${h.evidence}/manifest-${h.suffix}.json').writeAsString(
              const JsonEncoder.withIndent('  ').convert(h.manifest),
            ),
          );
        }
      });
    }
  }

  testWidgets(
    'disabled and busy read/write stay locked; offline save stays available',
    (tester) async {
      for (final os in [false, true]) {
        final h = DesignHarness(tester);
        await h.init(availability: NFCAvailability.not_supported);
        await h.show(os ? const OpenSpoolPage() : const QidiPage());
        expect(
          tester
              .widget<FilledButton>(find.byType(FilledButton).first)
              .onPressed,
          isNull,
        );
        await h.tapText('Записать', 'Write');
        final write = find.widgetWithText(FilledButton, 'Записать метку');
        await tester.ensureVisible(write);
        expect(tester.widget<FilledButton>(write).onPressed, isNull);
        final save = find.widgetWithText(OutlinedButton, 'Сохранить в данные');
        await tester.ensureVisible(save);
        expect(tester.widget<OutlinedButton>(save).onPressed, isNotNull);
        final gate = Completer<void>();
        final op = h.nfc.runExclusive((_) => gate.future);
        await tester.pump();
        expect(tester.widget<FilledButton>(write).onPressed, isNull);
        gate.complete();
        await op;
      }
    },
  );

  testWidgets(
    'wide navigation retains destination indices and keyboard traversal',
    (tester) async {
      final h = DesignHarness(tester, width: 800);
      await h.init();
      await h.show(const HomePage(), scaffold: false);
      expect(find.byType(NavigationRail), findsOneWidget);
      for (final (label, i) in [
        ('Метка', 1),
        ('Данные', 2),
        ('Spoolman', 3),
        ('Настройки', 4),
        ('NFC', 0),
      ]) {
        await h.tapText(label, label);
        expect(h.app.homeTab, i);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, isNotNull);
      await h.capture('wide-shell');
      if (h.evidence.isNotEmpty) {
        await tester.runAsync(
          () =>
              File('${h.evidence}/manifest-wide.json')
                  .writeAsString(jsonEncode(h.manifest)),
        );
      }
    },
  );
}
