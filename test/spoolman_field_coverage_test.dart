import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nfc_spool/services/spoolman_fields.dart';
import 'package:nfc_spool/ui/spoolman/spoolman_editor.dart';

void main() {
  test('pinned Spoolman field coverage is complete', () {
    final inventory = jsonDecode(
      File('test/fixtures/spoolman-fields.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    for (final entity in ['Spool', 'Filament', 'Vendor', 'Tag']) {
      final expected = (inventory[entity] as Map).keys.toSet();
      expect(
        spoolmanLabels.keys.toSet(),
        containsAll(expected),
        reason: entity,
      );
    }
    expect(
      spoolmanWritableFields['spool'],
      (inventory['SpoolParameters'] as Map).keys.toSet()..remove('extra'),
    );
    expect(
      spoolmanWritableFields['filament'],
      (inventory['FilamentParameters'] as Map).keys.toSet()..remove('extra'),
    );
    expect(
      spoolmanWritableFields['vendor'],
      (inventory['VendorParameters'] as Map).keys.toSet()..remove('extra'),
    );
  });
}
