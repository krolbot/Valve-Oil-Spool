import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/snapmaker/snapmaker_models.dart';
import '../../data/snapmaker/snapmaker_settings.dart';
import '../../services/snapmaker_service.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';

class SnapmakerSettingsPage extends StatefulWidget {
  const SnapmakerSettingsPage({super.key});

  static Future<bool?> open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<bool>(builder: (_) => const SnapmakerSettingsPage()),
  );

  @override
  State<SnapmakerSettingsPage> createState() => _SnapmakerSettingsPageState();
}

class _SnapmakerSettingsPageState extends State<SnapmakerSettingsPage> {
  final _host = TextEditingController();
  final _port = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  SnapmakerService? _checking;
  String? _error;
  List<SnapmakerToolHead>? _heads;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = context.read<SnapmakerSettingsStore>();
    setState(() => _loading = true);
    await store.ensureLoaded();
    if (!mounted) return;
    _host.text = store.host;
    _port.text = '${store.port}';
    setState(() => _loading = false);
  }

  @override
  void dispose() {
    _checking?.close();
    _host.dispose();
    _port.dispose();
    super.dispose();
  }

  void _changed(String _) => setState(() {
    _heads = null;
    _error = null;
  });

  Future<void> _check() async {
    if (_checking != null || _saving) return;
    final store = context.read<SnapmakerSettingsStore>();
    final host = _host.text.trim();
    final port = int.tryParse(_port.text.trim());
    if (!RegExp(r'^[a-zA-Z0-9_-]+(?:\.[a-zA-Z0-9_-]+)*$').hasMatch(host)) {
      setState(() => _error = 'Укажите IP-адрес или имя принтера без порта.');
      return;
    }
    if (port == null || port < 1 || port > 65535) {
      setState(() => _error = 'Порт должен быть от 1 до 65535');
      return;
    }
    final client = SnapmakerService(host: host, port: port);
    setState(() {
      _checking = client;
      _error = null;
      _heads = null;
    });
    try {
      final heads = await client.getToolHeads();
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
      if (host == store.host && port == store.port) {
        _heads = heads;
        return;
      }
      setState(() => _saving = true);
      await store.save(host: host, port: port);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      _error = _saving
          ? 'Не удалось сохранить подключение.'
          : snapmakerFriendlyError(error);
    } finally {
      client.close();
      _checking = null;
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SnapmakerSettingsStore>();
    final busy = _saving || _checking != null;
    final unchanged =
        store.configured &&
        _host.text.trim() == store.host &&
        int.tryParse(_port.text.trim()) == store.port;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Snapmaker U1')),
        body: SafeArea(
          top: false,
          child: VoList(
            children: [
              if (_loading)
                const LinearProgressIndicator()
              else if (!store.isLoaded) ...[
                const VoNotice(
                  'Не удалось загрузить настройки Snapmaker.',
                  error: true,
                ),
                TextButton(onPressed: _load, child: const LText('Повторить')),
              ] else ...[
                const LText(
                  'Подключите телефон и принтер к одной сети Wi-Fi. Данные передаются по HTTP.',
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _host,
                  enabled: !busy,
                  onChanged: _changed,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    label: LText('Адрес принтера'),
                    hintText: 'printer.local',
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _port,
                  enabled: !busy,
                  onChanged: _changed,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(label: LText('Порт')),
                ),
                const SizedBox(height: 20),
                if (_error != null) ...[
                  VoNotice(_error!, error: true),
                  const SizedBox(height: 16),
                ],
                FilledButton(
                  onPressed: busy ? null : _check,
                  child: LText(
                    unchanged
                        ? 'Проверить подключение'
                        : 'Проверить и сохранить',
                  ),
                ),
                if (busy) const LinearProgressIndicator(),
                if (_heads != null) ...[
                  const SizedBox(height: 20),
                  const LText('Связь с U1 установлена'),
                  for (final head in _heads!) _toolHeadCard(head),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolHeadCard(SnapmakerToolHead head) {
    final color = _parseColor(head.colorHex);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor:
            color ?? Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Icon(
          Icons.print_outlined,
          color: color == null ? null : _contrastColor(color),
        ),
      ),
      title: LText('Головка ${head.index}'),
      subtitle: Text(
        head.empty
            ? context.tr('Пусто')
            : '${head.material}'
                  '${head.subtype.isEmpty ? '' : ' · ${head.subtype}'}'
                  '${head.colorHex.isEmpty ? '' : ' · ${head.colorHex}'}',
      ),
    );
  }

  Color? _parseColor(String hex) {
    if (hex.length != 7 || !hex.startsWith('#')) {
      return null;
    }
    final value = int.tryParse(hex.substring(1), radix: 16);
    return value == null ? null : Color(0xFF000000 | value);
  }

  Color _contrastColor(Color color) {
    return color.computeLuminance() > 0.5 ? Colors.black : Colors.white;
  }
}
