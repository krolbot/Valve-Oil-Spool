import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_state.dart';
import '../../data/snapmaker/snapmaker_settings.dart';
import '../../services/app_update_controller.dart';
import '../snapmaker/snapmaker_settings_page.dart';
import '../spoolman/spoolman_connection.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';
import 'app_updates_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static Future<void> open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
  );

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final printer = context.watch<SnapmakerSettingsStore>();
    final updates = context.watch<AppUpdateController>();
    final moonraker = Uri.tryParse(app.moonrakerUrl)?.host ?? '';
    final heading = Theme.of(context).textTheme.titleSmall
        ?.copyWith(color: VoDesign.amber);
    return Scaffold(
      appBar: AppBar(title: const LText('Настройки')),
      body: SafeArea(
        top: false,
        child: VoList(
          children: [
            LText('Подключения', style: heading),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('Spoolman'),
              subtitle: moonraker.isEmpty
                  ? const LText('Настроить Moonraker')
                  : Text(moonraker),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => SpoolmanConnection.open(context),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.print_outlined),
              title: const Text('Snapmaker U1'),
              subtitle: printer.configured
                  ? Text('${printer.host}:${printer.port}')
                  : const LText('Настроить отправку по Wi-Fi'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => SnapmakerSettingsPage.open(context),
            ),
            const Divider(height: 32),
            LText('Метки', style: heading),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('OpenSpool'),
              subtitle: const LText('Показывать при записи метки'),
              value: app.openSpoolEnabled,
              onChanged: app.savingOpenSpool
                  ? null
                  : (enabled) async {
                      try {
                        await app.setOpenSpoolEnabled(enabled);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: LText(
                                'Не удалось сохранить настройку. Повторите попытку.',
                              ),
                            ),
                          );
                        }
                      }
                    },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Snapmaker U1'),
              subtitle: const LText('Показывать при записи метки'),
              value: app.snapmakerU1Enabled,
              onChanged: app.savingSnapmakerU1
                  ? null
                  : (enabled) async {
                      try {
                        await app.setSnapmakerU1Enabled(enabled);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: LText(
                                'Не удалось сохранить настройку. Повторите попытку.',
                              ),
                            ),
                          );
                        }
                      }
                    },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const LText('Старые метки QIDI'),
              subtitle: const LText('Разрешить запись QIDI'),
              value: app.legacyQidiEnabled,
              onChanged: app.savingLegacyQidi
                  ? null
                  : (enabled) async {
                      try {
                        await app.setLegacyQidiEnabled(enabled);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: LText(
                                'Не удалось сохранить настройку. Повторите попытку.',
                              ),
                            ),
                          );
                        }
                      }
                    },
            ),
            const Divider(height: 32),
            LText('Приложение', style: heading),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.language),
              title: const LText('Язык / Language'),
              subtitle: Text(_languageName(app.language)),
              trailing: const Icon(Icons.expand_more),
              onTap: app.savingLanguage
                  ? null
                  : () => _chooseLanguage(context, app),
            ),
            if (app.languageSaveFailed)
              const VoNotice(
                'Не удалось сохранить настройку. Повторите попытку.',
              ),
            if (updates.supported)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.system_update),
                title: const LText('Обновления приложения'),
                subtitle: LText(switch (updates.phase) {
                  UpdatePhase.available => 'Доступно обновление',
                  UpdatePhase.downloading => 'Скачиваем обновление…',
                  UpdatePhase.waiting =>
                    'Ожидаем скачивания. Проверьте подключение к интернету.',
                  UpdatePhase.ready ||
                  UpdatePhase.permission => 'Обновление готово к установке.',
                  _ => 'VO Spool ${updates.installedVersion}',
                }),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => AppUpdatesPage.open(context),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.info_outline),
              title: const LText('О приложении'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const _AboutPage()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _languageName(AppLanguage language) => switch (language) {
    AppLanguage.ru => 'Русский',
    AppLanguage.en => 'English',
  };

  Future<void> _chooseLanguage(BuildContext context, AppState app) async {
    final choice = await showModalBottomSheet<AppLanguage>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final language in AppLanguage.values)
              ListTile(
                title: Text(_languageName(language)),
                selected: language == app.language,
                trailing: language == app.language
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, language),
              ),
          ],
        ),
      ),
    );
    if (choice != null && context.mounted) app.language = choice;
  }
}

class _AboutPage extends StatelessWidget {
  const _AboutPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const LText('О приложении')),
    body: SafeArea(
      top: false,
      child: VoList(
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const VoMark(size: 40),
            title: const Text('VO Spool'),
            subtitle: FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (_, snapshot) => Text(snapshot.data?.version ?? '—'),
            ),
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const LText('Исходный код на GitHub'),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => _openRepository(context),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const LText('Лицензии'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                showLicensePage(context: context, applicationName: 'VO Spool'),
          ),
        ],
      ),
    ),
  );

  Future<void> _openRepository(BuildContext context) async {
    final uri = Uri.parse('https://github.com/krolbot/Valve-Oil-Spool');
    final opened = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    ).catchError((_) => false);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: LText('Не удалось открыть ссылку')),
      );
    }
  }
}
