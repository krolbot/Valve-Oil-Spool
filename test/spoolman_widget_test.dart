import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:nfc_spool/app_state.dart';
import 'package:nfc_spool/ui/spoolman/spoolman_page.dart';

import 'support/design_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadDesignFonts);
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  for (final language in AppLanguage.values) {
    testWidgets(
      'Spoolman connection screen fits narrow large text in ${language.name}',
      (tester) async {
        final harness = DesignHarness(
          tester,
          language: language,
          width: 320,
          scale: 1.5,
        );
        await harness.init();
        await harness.show(const SpoolmanPage());
        expect(
          find.text(
            language == AppLanguage.ru
                ? 'Подключение Spoolman'
                : 'Connect Spoolman',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
