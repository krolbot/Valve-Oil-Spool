import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'JetBrains Mono',
    ], await rootBundle.loadString('assets/fonts/JetBrainsMono-OFL.txt'));
    yield LicenseEntryWithLineBreaks([
      'Montserrat',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  runApp(const NfcSpoolApp());
}
