import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nfc_spool/app_state.dart';

void main() {
  test('migrates one persisted Valve Oil color into ordered colors', () async {
    SharedPreferences.setMockInitialValues({'qidi_valve_oil_color': '#aabbcc'});
    final state = AppState();
    await state.ensureLoaded();
    expect(state.qidiValveOilColors, ['#AABBCC']);
    state.qidiValveOilColors = ['#010203', '#AABBCC', '#040506', '#070809'];
    await Future<void>.delayed(Duration.zero);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('qidi_valve_oil_colors_v2'), [
      '#010203',
      '#AABBCC',
      '#040506',
      '#070809',
    ]);
    expect(prefs.getString('qidi_valve_oil_color'), '#010203');
  });

  test(
    'Valve Oil colors preserve order and never accept more than four',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = AppState();
      await state.ensureLoaded();
      state.qidiValveOilColors = [
        '#111111',
        '#222222',
        '#333333',
        '#444444',
        '#555555',
      ];
      expect(state.qidiValveOilColors, [
        '#111111',
        '#222222',
        '#333333',
        '#444444',
      ]);
    },
  );
}
