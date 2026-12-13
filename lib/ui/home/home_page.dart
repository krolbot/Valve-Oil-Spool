import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app_state.dart';
import '../../services/app_update_controller.dart';
import '../settings/app_updates_page.dart';
import '../../core/nfc/nfc_service.dart';
import '../../l10n/app_translations.dart';
import '../nfc/nfc_page.dart';
import '../records/records_page.dart';
import '../settings/settings_page.dart';
import '../spoolman/spoolman_page.dart';
import '../tag/tag_page.dart';
import '../widgets/l_text.dart';
import '../widgets/vo_design.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  DateTime? _lastBackAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final nfc = context.read<NfcService>();
      if (!nfc.isBusy) {
        nfc.refresh();
      }
    }
  }

  void _onPopInvoked(bool didPop, Object? result) {
    if (didPop) {
      return;
    }
    final now = DateTime.now();
    final last = _lastBackAt;
    if (last == null || now.difference(last) > const Duration(seconds: 2)) {
      _lastBackAt = now;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: LText('Нажмите «Назад» ещё раз для выхода')),
        );
      return;
    }
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final updates = context.watch<AppUpdateController?>();
    if (!appState.isLoaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (appState.loadFailed) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LText('Не удалось загрузить настройки приложения.'),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: appState.retryLoad,
                  child: const LText('Повторить'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final language = appState.language;
    final index = appState.homeTab;
    String t(String source) => AppTranslations.translate(language, source);

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: _onPopInvoked,
      child: Scaffold(
        appBar: AppBar(
          actions: [
            if (updates?.hasUpdate ?? false)
              IconButton(
                tooltip: t('Доступно обновление'),
                icon: const Icon(Icons.system_update),
                onPressed: () => AppUpdatesPage.open(context),
              ),
          ],
          title: const Row(
            children: [VoMark(), SizedBox(width: 8), Text('VO Spool')],
          ),
        ),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final pages = IndexedStack(
                index: index,
                children: const [
                  NfcPage(),
                  TagPage(),
                  RecordsPage(),
                  SpoolmanPage(),
                  SettingsPage(),
                ],
              );
              if (constraints.maxWidth < 720) return pages;
              return Row(
                children: [
                  NavigationRail(
                    selectedIndex: index,
                    labelType: NavigationRailLabelType.all,
                    onDestinationSelected: (value) => appState.homeTab = value,
                    destinations: const [
                      NavigationRailDestination(
                        icon: Icon(Icons.nfc_outlined),
                        label: LText('NFC'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.sell_outlined),
                        label: LText('Метка'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.inventory_2_outlined),
                        label: LText('Данные'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.print_outlined),
                        label: LText('Spoolman'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(Icons.settings_outlined),
                        label: LText('Настройки'),
                      ),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: pages),
                ],
              );
            },
          ),
        ),
        bottomNavigationBar: MediaQuery.sizeOf(context).width >= 720
            ? null
            : NavigationBar(
                selectedIndex: index,
                onDestinationSelected: (value) {
                  context.read<AppState>().homeTab = value;
                },
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.nfc_outlined),
                    selectedIcon: const Icon(Icons.nfc),
                    label: t('NFC'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.sell_outlined),
                    selectedIcon: const Icon(Icons.sell),
                    label: t('Метка'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.inventory_2_outlined),
                    selectedIcon: const Icon(Icons.inventory_2),
                    label: t('Данные'),
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.print_outlined),
                    selectedIcon: Icon(Icons.print),
                    label: 'Spoolman',
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.settings_outlined),
                    selectedIcon: const Icon(Icons.settings),
                    label: t('Настройки'),
                  ),
                ],
              ),
      ),
    );
  }
}
