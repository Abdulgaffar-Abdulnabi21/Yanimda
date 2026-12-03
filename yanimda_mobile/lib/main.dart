import 'dart:async';

import 'package:flutter/material.dart';

import 'screens/app_shell.dart';
import 'screens/auth_entry_page.dart';
import 'services/navigation_service.dart';
import 'services/notification_service.dart';
import 'services/reminder_preferences.dart';
import 'services/reminder_sync_service.dart';
import 'services/session_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await NotificationService.instance.initialize();

  runApp(const YanimdaApp());
}

class YanimdaApp extends StatefulWidget {
  const YanimdaApp({super.key});

  @override
  State<YanimdaApp> createState() => _YanimdaAppState();
}

class _YanimdaAppState extends State<YanimdaApp> {
  final SessionService _sessionService = SessionService();

  bool _isCheckingSession = true;
  bool _isLoggedIn = false;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    final valid = await _sessionService.hasValidSession();

    if (!mounted) {
      return;
    }

    setState(() {
      _isLoggedIn = valid;
      _isCheckingSession = false;
    });

    if (valid) {
      unawaited(_prepareReminders());
    }
  }

  Future<void> _prepareReminders() async {
    final settings = await ReminderPreferences.load();

    if (!settings.enabled) {
      await NotificationService.instance.cancelAllPending();

      return;
    }

    await NotificationService.instance.requestNotificationPermission();

    await ReminderSyncService.instance.syncAll();
  }

  void _loginSuccess() {
    setState(() {
      _isLoggedIn = true;
    });

    unawaited(_prepareReminders());
  }

  void _logoutSuccess() {
    setState(() {
      _isLoggedIn = false;
    });

    NavigationService.instance.reset();

    unawaited(NotificationService.instance.cancelAllPending());
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Yanımda',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2F7D6D)),
        scaffoldBackgroundColor: const Color(0xFFF5F7F6),
      ),
      home: _isCheckingSession
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _isLoggedIn
          ? AppShell(onLogout: _logoutSuccess)
          : AuthEntryPage(onLoginSuccess: _loginSuccess),
    );
  }
}
