import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../services/spoolman_client.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';

class SpoolmanConnection extends StatefulWidget {
  const SpoolmanConnection({super.key});

  static Future<bool?> open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<bool>(builder: (_) => const SpoolmanConnection()),
  );

  static const _storage = FlutterSecureStorage();
  static const _entry = 'moonraker_connection';

  static Future<String?> savedKey(String url) async {
    final stored = await _storage.read(key: _entry);
    if (stored == null) return null;
    final connection = jsonDecode(stored) as Map;
    return connection['url'] == url ? connection['key'] as String? : null;
  }

  static Future<void> _writeKey(String url, String? key) => key == null
      ? _storage.delete(key: _entry)
      : _storage.write(
          key: _entry,
          value: jsonEncode({'url': url, 'key': key}),
        );

  @override
  State<SpoolmanConnection> createState() => _SpoolmanConnectionState();
}

class _SpoolmanConnectionState extends State<SpoolmanConnection> {
  late final _original = context.read<AppState>().moonrakerUrl;
  late final _url = TextEditingController(text: _original);
  final _key = TextEditingController();
  String? _savedKey;
  String? _error;
  bool _loading = true;
  bool _keyReadFailed = false;
  bool _saving = false;
  SpoolmanClient? _checking;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      _savedKey = await SpoolmanConnection.savedKey(_original);
      if (mounted) _key.text = _savedKey ?? '';
    } catch (_) {
      _keyReadFailed = true;
      _error = 'Не удалось прочитать сохранённый ключ. Подключитесь заново.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _checking?.close();
    _url.dispose();
    _key.dispose();
    super.dispose();
  }

  String get _address => _url.text.trim().replaceFirst(RegExp(r'/$'), '');

  Future<void> _connect() async {
    if (_loading || _checking != null || _saving) return;
    final app = context.read<AppState>();
    try {
      final url = SpoolmanClient.validateBaseUrl(_url.text)
          .toString()
          .replaceFirst(RegExp(r'/$'), '');
      final key = _key.text.trim().isEmpty ? null : _key.text.trim();
      final client = SpoolmanClient(baseUrl: url, apiKey: key);
      setState(() {
        _error = null;
        _checking = client;
      });
      await client.spools(limit: 1);
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
      setState(() => _saving = true);
      if (_keyReadFailed || url != _original || key != _savedKey) {
        await SpoolmanConnection._writeKey(url, key);
        try {
          await app.saveMoonrakerUrl(url);
        } catch (_) {
          await SpoolmanConnection._writeKey(_original, _savedKey);
          rethrow;
        }
      }
      if (mounted) Navigator.pop(context, true);
    } on ArgumentError {
      _error = 'Укажите адрес Moonraker с http:// или https://.';
    } on SpoolmanException catch (error) {
      _error = error.message;
    } catch (_) {
      _error = 'Не удалось сохранить подключение.';
    } finally {
      _checking?.close();
      _checking = null;
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _loading || _checking != null || _saving;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const LText('Подключение Spoolman')),
        body: SafeArea(
          top: false,
          child: VoList(
            children: [
              const LText(
                'IP-адрес принтера указан в его сетевых настройках. Spoolman должен быть настроен на принтере.',
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _url,
                enabled: !busy,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                onChanged: (_) {
                  _key.text = _address == _original ? _savedKey ?? '' : '';
                  if (_error != null) setState(() => _error = null);
                },
                decoration: const InputDecoration(
                  label: LText('Адрес Moonraker'),
                  hintText: 'http://printer.local:7125',
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _key,
                obscureText: true,
                enabled: !busy,
                autocorrect: false,
                enableSuggestions: false,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: const InputDecoration(
                  label: LText('API-ключ (необязательно)'),
                ),
              ),
              const SizedBox(height: 20),
              if (_error != null) ...[
                VoNotice(_error!, error: true),
                const SizedBox(height: 16),
              ],
              FilledButton(
                onPressed: busy ? null : _connect,
                child: const LText('Проверить и сохранить'),
              ),
              if (busy) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
