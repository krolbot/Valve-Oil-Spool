import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nfc_spool/app_state.dart';
import 'package:nfc_spool/data/qidi/qidi_data.dart';
import 'package:nfc_spool/ui/qidi/valve_oil_material_picker.dart';

void main() {
  testWidgets('Valve Oil picker searches brands and returns a material', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    QidiValveOilMaterial? selected;
    final appState = AppState();
    await appState.ensureLoaded();
    final initial = qidiValveOilById('QFA00')!;

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: appState,
        child: MaterialApp(
          home: Scaffold(
            body: ValveOilMaterialPicker(
              selected: initial,
              onChanged: (value) => selected = value,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('valve-oil-material-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('valve-oil-brand')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bambu').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('valve-oil-search')),
      'Bambu PLA',
    );
    await tester.pump();

    expect(
      find.descendant(
        of: find.byKey(const ValueKey('valve-oil-material-QFL30')),
        matching: find.text('Bambu PLA'),
      ),
      findsOneWidget,
    );
    expect(find.text('Anycubic ABS'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('valve-oil-material-QFL30')));
    await tester.pumpAndSettle();

    expect(selected?.id, 'QFL30');
    appState.dispose();
  });
}
