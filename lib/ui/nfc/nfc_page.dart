import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../core/nfc/nfc_service.dart';
import '../../l10n/app_translations.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';

class NfcPage extends StatelessWidget {
  const NfcPage({super.key});

  @override
  Widget build(BuildContext context) {
    final nfc = context.watch<NfcService>();
    final language = context.watch<AppState>().language;
    final scheme = Theme.of(context).colorScheme;
    final status = nfc.status;
    final (icon, title, subtitle, color) = nfc.isBusy
        ? (
            Icons.nfc,
            'Выполняется NFC-операция',
            'Держите метку до завершения операции.',
            scheme.tertiary,
          )
        : switch (status) {
            NfcStatus.available => (
              Icons.nfc,
              'NFC доступен',
              'Можно читать и записывать метки.',
              scheme.primary,
            ),
            NfcStatus.disabled => (
              Icons.nfc,
              'NFC выключен',
              'Включите NFC в настройках Android и нажмите «Проверить».',
              scheme.error,
            ),
            NfcStatus.unsupported => (
              Icons.nfc,
              'NFC не поддерживается',
              'Этот телефон не умеет работать с NFC-метками.',
              scheme.error,
            ),
            NfcStatus.error => (
              Icons.nfc,
              'Не удалось проверить NFC',
              'Нажмите «Проверить», чтобы попробовать снова.',
              scheme.error,
            ),
            NfcStatus.checking => (
              Icons.nfc,
              'Проверка NFC…',
              'Определяю доступность NFC на телефоне.',
              scheme.onSurfaceVariant,
            ),
          };

    return VoList(
      children: [
        const VoHeading('Метки филамента'),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: color, size: 32),
                    const Spacer(),
                    IconButton(
                      onPressed: nfc.isChecking || nfc.isBusy
                          ? null
                          : nfc.refresh,
                      icon: nfc.isChecking
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh),
                      tooltip: AppTranslations.translate(
                        language,
                        'Проверить NFC',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: LText(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: 8),
                LText(subtitle, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: nfc.isBusy
                        ? null
                        : () => context.read<AppState>().homeTab = 1,
                    icon: const Icon(Icons.sell_outlined),
                    label: const LText('Открыть метку'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),
        LText(
          'Как пользоваться',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        const LText(
          'Выберите формат, нажмите «Прочитать метку» или «Записать метку» и приложите метку к NFC-антенне телефона.',
        ),
        const SizedBox(height: 28),
        LText(
          'Поддерживаемые метки',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        const _InfoLine(
          icon: Icons.memory,
          title: 'QIDI',
          text: 'MIFARE Classic 1K, блок 4, ключ A FFFFFFFFFFFF.',
        ),
        const SizedBox(height: 8),
        const _InfoLine(
          icon: Icons.nfc,
          title: 'OpenSpool / Snapmaker U1',
          text: 'NTAG215 или NTAG216. NTAG213 не поддерживается.',
        ),
        const SizedBox(height: 20),
        const VoNotice(
          'Сохранение меток, импорт и экспорт .bin, а также отправка на Snapmaker U1 работают без прикладывания метки.',
        ),
      ],
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LText(title, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 2),
              LText(text, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
