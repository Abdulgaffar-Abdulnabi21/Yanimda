import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/wellness_home_action.dart';

import '../services/navigation_service.dart';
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          NavigationService.instance.selectTab(index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Bugün',
          ),
          NavigationDestination(
            icon: Icon(Icons.medication_outlined),
            selectedIcon: Icon(Icons.medication),
            label: 'İlaçlar',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_outlined),
            selectedIcon: Icon(Icons.checklist),
            label: 'Görevler',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Randevular',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_outlined),
            selectedIcon: Icon(Icons.notifications),
            label: 'Ayarlar',
          ),
        ],
      ),
    );
  }
}
