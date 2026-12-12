import 'package:material_ui/material_ui.dart';

import '../../data/qidi/qidi_data.dart';
import '../widgets/l_text.dart';

class ValveOilMaterialPicker extends StatelessWidget {
  const ValveOilMaterialPicker({
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final QidiValveOilMaterial? selected;
  final ValueChanged<QidiValveOilMaterial> onChanged;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      key: const ValueKey('valve-oil-material-picker'),
      onPressed: () async {
        final material = await showModalBottomSheet<QidiValveOilMaterial>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => _ValveOilMaterialSheet(selected: selected),
        );
        if (material != null) onChanged(material);
      },
      child: Row(
        children: [
          const Icon(Icons.inventory_2_outlined),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LText(
                  selected?.name ?? 'Выбрать профиль',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (selected != null)
                  Text(
                    '${selected!.brand} · ${selected!.material} · '
                    '${selected!.nozzleMin}–${selected!.nozzleMax} °C',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          const Icon(Icons.search),
        ],
      ),
    );
  }
}

class _ValveOilMaterialSheet extends StatefulWidget {
  const _ValveOilMaterialSheet({required this.selected});

  final QidiValveOilMaterial? selected;

  @override
  State<_ValveOilMaterialSheet> createState() => _ValveOilMaterialSheetState();
}

class _ValveOilMaterialSheetState extends State<_ValveOilMaterialSheet> {
  final _search = TextEditingController();
  String _brand = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final matches = qidiValveOilCatalog.where((material) {
      final haystack =
          '${material.brand} ${material.name} ${material.material} ${material.id}'
              .toLowerCase();
      return (_brand.isEmpty || material.brand == _brand) &&
          query.split(RegExp(r'\s+')).every(haystack.contains);
    }).toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: .72,
          minChildSize: .45,
          maxChildSize: .94,
          builder: (context, controller) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 8, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: LText(
                        'Материал',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    const CloseButton(),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: DropdownButtonFormField<String>(
                  key: const ValueKey('valve-oil-brand'),
                  initialValue: _brand,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    label: LText('Производитель'),
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: LText('Все производители'),
                    ),
                    for (final brand
                        in (qidiValveOilCatalog
                            .map((entry) => entry.brand)
                            .toSet()
                            .toList()
                          ..sort()))
                      DropdownMenuItem(value: brand, child: Text(brand)),
                  ],
                  onChanged: (value) => setState(() => _brand = value ?? ''),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: TextField(
                  key: const ValueKey('valve-oil-search'),
                  controller: _search,

                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    label: LText('Материал или бренд'),
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              Expanded(
                child: matches.isEmpty
                    ? const Center(child: LText('Ничего не найдено'))
                    : ListView.separated(
                        controller: controller,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        itemCount: matches.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final material = matches[index];
                          return ListTile(
                            key: ValueKey('valve-oil-material-${material.id}'),
                            selected: material.id == widget.selected?.id,
                            title: Text(material.name),
                            subtitle: Text(
                              '${material.brand} · ${material.material} · '
                              '${material.nozzleMin}–${material.nozzleMax} °C',
                            ),
                            trailing: material.id == widget.selected?.id
                                ? const Icon(Icons.check)
                                : null,
                            onTap: () => Navigator.of(context).pop(material),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
