import 'package:material_ui/material_ui.dart';

import '../../data/openspool/openspool_data.dart';
import '../../services/spoolman_fields.dart';
import 'l_text.dart';

class SingleColorField extends StatelessWidget {
  const SingleColorField({
    required this.controller,
    this.onChanged,
    this.enabled = true,
    this.allowEmpty = false,
    super.key,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final bool allowEmpty;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) => TextFormField(
          controller: controller,
          enabled: enabled,
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.characters,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (input) => allowEmpty && (input ?? '').trim().isEmpty
              ? null
              : singleRgbHex(input ?? '') == null
              ? context.tr('Введите HEX в формате #RRGGBB')
              : null,
          onChanged: onChanged,
          decoration: InputDecoration(
            label: const LText('Цвет'),
            hintText: '#RRGGBB',
            errorMaxLines: 3,
            prefixIcon: Padding(
              padding: const EdgeInsets.all(14),
              child: _ColorSample(singleRgbHex(value.text)),
            ),
            suffixIcon: IconButton(
              tooltip: context.tr('Выбор цвета'),
              icon: const Icon(Icons.palette_outlined),
              onPressed: !enabled
                  ? null
                  : () async {
                      final selected = await showDialog<String>(
                        context: context,
                        builder: (_) =>
                            ColorPickerDialog(selectedHex: controller.text),
                      );
                      if (selected == null || !context.mounted) return;
                      controller.value = TextEditingValue(
                        text: selected,
                        selection: TextSelection.collapsed(
                          offset: selected.length,
                        ),
                      );
                      onChanged?.call(selected);
                    },
            ),
          ),
        ),
      );
}

class ColorPickerDialog extends StatefulWidget {
  const ColorPickerDialog({required this.selectedHex, super.key});
  final String selectedHex;

  @override
  State<ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<ColorPickerDialog> {
  late final _customCtrl = TextEditingController(
    text: singleRgbHex(widget.selectedHex) ?? widget.selectedHex,
  );
  bool _attempted = false;

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = singleRgbHex(_customCtrl.text);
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
            const SizedBox(height: 20),
            TextField(
              controller: _customCtrl,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                label: const LText('Цвет'),
                hintText: '#RRGGBB',
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(14),
                  child: _ColorSample(selected),
                ),
                errorMaxLines: 3,
                errorText: _attempted && selected == null
                    ? context.tr('Введите HEX в формате #RRGGBB')
                    : null,
              ),
              onChanged: (_) => setState(() => _attempted = true),
              onSubmitted: (_) => _apply(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const LText('Отмена'),
        ),
        FilledButton(onPressed: _apply, child: const LText('Применить')),
      ],
    );
  }

  void _apply() {
    final selected = singleRgbHex(_customCtrl.text);
    if (selected == null) {
      setState(() => _attempted = true);
      return;
    }
    Navigator.pop(context, selected);
  }

  Widget _swatch(String hex, String? selected) {
    final color = Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
    final isSelected = hex == selected;
    return Tooltip(
      message: hex,
      child: Semantics(
        button: true,
        selected: isSelected,
        label: hex,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() {
            _customCtrl.text = hex;
            _attempted = false;
          }),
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
}

class _ColorSample extends StatelessWidget {
  const _ColorSample(this.hex);
  final String? hex;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: hex == null
            ? null
            : Color(0xFF000000 | int.parse(hex!.substring(1), radix: 16)),
        shape: BoxShape.circle,
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: hex == null ? const Icon(Icons.question_mark, size: 14) : null,
    ),
  );
}
