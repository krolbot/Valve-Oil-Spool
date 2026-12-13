import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../services/app_update_controller.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';

class AppUpdatesPage extends StatelessWidget {
  const AppUpdatesPage({super.key});

  static void open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const AppUpdatesPage()));

  @override
  Widget build(BuildContext context) {
    final updates = context.watch<AppUpdateController>();
    final release = updates.release;
    final transferring =
        updates.phase == UpdatePhase.downloading ||
        updates.phase == UpdatePhase.waiting;
    final message = switch (updates.phase) {
      UpdatePhase.idle => 'Проверьте наличие новой версии.',
      UpdatePhase.checking => 'Проверяем обновления…',
      UpdatePhase.current => 'Установлена актуальная версия.',
      UpdatePhase.available => 'Доступна новая версия.',
      UpdatePhase.downloading => 'Скачиваем обновление…',
      UpdatePhase.waiting =>
        'Ожидаем скачивания. Проверьте подключение к интернету.',
      UpdatePhase.ready => 'Обновление готово к установке.',
      UpdatePhase.permission =>
        'Разрешите VO Spool устанавливать обновления в настройках Android.',
      UpdatePhase.error => switch (updates.error) {
        'invalid_apk' => 'APK не прошёл проверку. Скачайте обновление заново.',
        'invalid_release' =>
          'Данные обновления некорректны. Повторите проверку позже.',
        'rate_limit' =>
          'GitHub временно ограничил запросы. Повторите проверку позже.',
        'storage' =>
          'Не удалось сохранить обновление. Проверьте свободное место.',
        'installer' =>
          'Не удалось открыть установщик Android. Повторите попытку.',
        'download_failed' =>
          'Не удалось скачать обновление. Проверьте сеть и свободное место.',
        'network' =>
          'Не удалось проверить обновления. Проверьте подключение к интернету.',
        _ => 'Обновление сейчас недоступно. Повторите попытку.',
      },
    };
    return Scaffold(
      appBar: AppBar(title: const LText('Обновления приложения')),
      body: SafeArea(
        child: VoList(
          children: [
            LText('Установленная версия: ${updates.installedVersion}'),
            const SizedBox(height: 16),
            LText(message, style: Theme.of(context).textTheme.titleMedium),
            if (release != null) ...[
              const SizedBox(height: 8),
              Text('VO Spool ${release.version}'),
              LText('${(release.size / (1024 * 1024)).toStringAsFixed(1)} МБ'),
            ],
            if (updates.busy || updates.phase == UpdatePhase.checking) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
            ],
            if (transferring) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value:
                    updates.phase == UpdatePhase.waiting &&
                        updates.downloadedBytes == 0
                    ? null
                    : updates.progress,
              ),
              const SizedBox(height: 8),
              Text('${((updates.progress ?? 0) * 100).floor()}%'),
              const SizedBox(height: 8),
              const LText('Можно закрыть этот экран — скачивание продолжится.'),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (updates.phase == UpdatePhase.available)
                  FilledButton.icon(
                    onPressed: updates.busy ? null : updates.download,
                    icon: const Icon(Icons.download),
                    label: const LText('Скачать обновление'),
                  ),
                if (updates.phase == UpdatePhase.ready)
                  FilledButton.icon(
                    onPressed: updates.busy ? null : updates.install,
                    icon: const Icon(Icons.system_update),
                    label: const LText('Установить обновление'),
                  ),
                if (updates.phase == UpdatePhase.permission)
                  FilledButton(
                    onPressed: updates.busy ? null : updates.allowInstallation,
                    child: const LText('Разрешить установку'),
                  ),
                if (updates.phase == UpdatePhase.error)
                  FilledButton(
                    onPressed: updates.busy ? null : updates.retry,
                    child: const LText('Повторить'),
                  ),
                if (updates.canCheck && updates.phase != UpdatePhase.error)
                  OutlinedButton(
                    onPressed: updates.check,
                    child: const LText('Проверить обновления'),
                  ),
                if (updates.hasDownload ||
                    updates.phase == UpdatePhase.checking)
                  TextButton(
                    onPressed: updates.busy ? null : updates.cancel,
                    child: const LText('Отмена'),
                  ),
              ],
            ),
            if (release != null && release.notes.isNotEmpty) ...[
              const SizedBox(height: 24),
              LText(
                'Что нового',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              SelectableText(release.notes),
            ],
            const SizedBox(height: 24),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const LText('Проверять обновления автоматически'),
              value: updates.automatic,
              onChanged: updates.busy ? null : updates.setAutomatic,
            ),
            if (updates.preferenceError != null)
              const LText('Не удалось сохранить настройку. Повторите попытку.'),
          ],
        ),
      ),
    );
  }
}
