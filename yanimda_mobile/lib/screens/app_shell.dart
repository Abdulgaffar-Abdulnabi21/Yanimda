import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/wellness_home_action.dart';

import '../services/navigation_service.dart';
import '../services/accessibility_settings.dart';
import '../services/reminder_sync_service.dart';
import 'appointments_page.dart';
import 'home_page.dart';
import 'medications_page.dart';
import 'notification_settings_page.dart';
import 'profile_page.dart';
import 'tasks_page.dart';

class AppShell extends StatefulWidget {
  final VoidCallback onLogout;

  const AppShell({super.key, required this.onLogout});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _currentIndex = NavigationService.instance.selectedTab.value;

    NavigationService.instance.selectedTab.addListener(_handleNavigationChange);

    unawaited(ReminderSyncService.instance.syncAll());
  }

  void _handleNavigationChange() {
    if (!mounted) {
      return;
    }

    final index = NavigationService.instance.selectedTab.value;

    if (index == _currentIndex) {
      return;
    }

    setState(() {
      _currentIndex = index;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ReminderSyncService.instance.syncAll());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    NavigationService.instance.selectedTab.removeListener(
      _handleNavigationChange,
    );

    super.dispose();
  }

  Widget _currentPage() {
    switch (_currentIndex) {
      case 1:
        return const MedicationsPage();

      case 2:
        return const TasksPage();

      case 3:
        return const AppointmentsPage();

      case 4:
        return ProfilePage(onLogout: widget.onLogout);

      case 5:
        return const NotificationSettingsPage();

      default:
        return const HomePage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _currentPage(),
      floatingActionButton: _currentIndex == 0
          ? const WellnessHomeAction()
          : null,
      bottomNavigationBar: LayoutBuilder(
        builder: (context, constraints) {
          // Dar ekranlarda veya büyük sistem yazısında etiketler çakışmasın.
          final accessibility = AccessibilitySettings.instance;
          final colors = Theme.of(context).colorScheme;
          final compact = accessibility.easyMode ||
              constraints.maxWidth < 440 ||
              MediaQuery.textScalerOf(context).scale(12) > 14.4;

          return NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: colors.surface,
              indicatorColor: colors.primaryContainer,
              labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>(
                (states) => TextStyle(
                  fontSize: accessibility.easyMode ? 13 : 12,
                  height: 1.15,
                  fontWeight: states.contains(WidgetState.selected)
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: states.contains(WidgetState.selected)
                      ? colors.onSurface
                      : colors.onSurfaceVariant,
                ),
              ),
            ),
            child: NavigationBar(
              height: accessibility.easyMode ||
                      MediaQuery.textScalerOf(context).scale(14) > 19
                  ? 100
                  : 80,
              labelBehavior: compact
                  ? NavigationDestinationLabelBehavior.onlyShowSelected
                  : NavigationDestinationLabelBehavior.alwaysShow,
              selectedIndex: _currentIndex,
              onDestinationSelected: (index) {
                NavigationService.instance.selectTab(index);
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined, size: 24),
                  selectedIcon: Icon(Icons.home, size: 24),
                  label: 'Bugün',
                ),
                NavigationDestination(
                  icon: Icon(Icons.medication_outlined, size: 24),
                  selectedIcon: Icon(Icons.medication, size: 24),
                  label: 'İlaçlar',
                ),
                NavigationDestination(
                  icon: Icon(Icons.checklist_outlined, size: 24),
                  selectedIcon: Icon(Icons.checklist, size: 24),
                  label: 'Görevler',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined, size: 24),
                  selectedIcon: Icon(Icons.calendar_month, size: 24),
                  label: 'Randevu',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline, size: 24),
                  selectedIcon: Icon(Icons.person, size: 24),
                  label: 'Profil',
                ),
                NavigationDestination(
                  icon: Icon(Icons.notifications_outlined, size: 24),
                  selectedIcon: Icon(Icons.notifications, size: 24),
                  label: 'Ayarlar',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
