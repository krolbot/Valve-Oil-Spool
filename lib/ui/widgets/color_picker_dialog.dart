import 'package:material_ui/material_ui.dart';

import '../../data/openspool/openspool_data.dart';
import 'l_text.dart';

class ColorPickerDialog extends StatefulWidget {
  const ColorPickerDialog({required this.selectedHex, super.key});

  final String selectedHex;

  @override
  State<ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<ColorPickerDialog> {
  late final TextEditingController _customCtrl = TextEditingController(
    text: widget.selectedHex.toUpperCase(),
  );
  String? _error;

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selectedHex.toUpperCase();
    return AlertDialog(
      scrollable: true,
      title: const LText('Выбор цвета'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final value in openSpoolDefaultColors)
                  _swatch(value.toUpperCase(), selected),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _customCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                label: const LText('Свой HEX'),
                hintText: '#RRGGBB',
                border: const OutlineInputBorder(),
                error: _error == null ? null : LText(_error!),
              ),
              onChanged: (_) {
                if (_error != null) {
                  setState(() => _error = null);
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const LText('Отмена'),
        ),
        FilledButton(onPressed: _applyCustom, child: const LText('Применить')),
      ],
    );
  }

  void _applyCustom() {
    final raw = _customCtrl.text.trim().replaceAll('#', '');
    if (!RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(raw)) {
      setState(() => _error = 'Некорректный HEX');
      return;
    }
    Navigator.of(context).pop('#${raw.toUpperCase()}');
  }

  Widget _swatch(String hex, String selected) {
    final color = _parseColor(hex);
    final isSelected = hex == selected;
    return Tooltip(
      message: hex,
      child: Semantics(
        button: true,
        selected: isSelected,
        label: hex,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => Navigator.pop(context, hex),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isSelected
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.outline,
                width: isSelected ? 3 : 1,
              ),
            ),
            child: isSelected
                ? Icon(
                    Icons.check,
                    color: color.computeLuminance() > .5
                        ? Colors.black
                        : Colors.white,
                  )
                : null,
          ),
        ),
      ),
    );
  }

  Color _parseColor(String hex) {
    final value = int.tryParse(hex.replaceAll('#', ''), radix: 16) ?? 0xFFFFFF;
    return Color(0xFF000000 | value);
  }
}
