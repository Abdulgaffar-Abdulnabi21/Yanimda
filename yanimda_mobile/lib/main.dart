import 'dart:async';

import 'package:flutter/material.dart';

import 'screens/app_shell.dart';
import 'screens/auth_entry_page.dart';
import 'services/navigation_service.dart';
import 'services/notification_service.dart';
import 'services/reminder_preferences.dart';
import 'services/reminder_sync_service.dart';
import 'services/session_service.dart';
import 'services/accessibility_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Optional notification/storage failures must not prevent the UI opening.
  try {
    await NotificationService.instance.initialize();
  } catch (error) {
    debugPrint('Bildirim başlatma hatası: $error');
  }
  try {
    await AccessibilitySettings.instance.load();
  } catch (error) {
    debugPrint('Erişilebilirlik ayarları yüklenemedi: $error');
  }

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
    var valid = false;
    try {
      valid = await _sessionService.hasValidSession();
    } catch (error) {
      debugPrint('Oturum doğrulaması başarısız: $error');
    }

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
    try {
      final settings = await ReminderPreferences.load();
      if (settings.enabled) {
        await NotificationService.instance.initialize();
        await NotificationService.instance.requestNotificationPermission();
      }
      await ReminderSyncService.instance.syncAll();
    } catch (error) {
      // This future is intentionally unawaited by login/session handlers.
      // Errors must not surface as unhandled asynchronous exceptions.
      debugPrint('Hatırlatmalar hazırlanamadı: $error');
    }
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

  ThemeData _appTheme(AccessibilitySettings preferences) {
    final contrast = preferences.highContrast;
    final scheme = contrast
        ? const ColorScheme.light(
            primary: Color(0xFF004B3C),
            onPrimary: Colors.white,
            secondary: Color(0xFF004B3C),
            onSecondary: Colors.white,
            surface: Colors.white,
            onSurface: Colors.black,
            error: Color(0xFF9B0000),
            onError: Colors.white,
          )
        : ColorScheme.fromSeed(seedColor: const Color(0xFF2F7D6D));
    final minimumHeight = preferences.easyMode ? 64.0 : 48.0;
    final padding = EdgeInsets.symmetric(
      horizontal: preferences.easyMode ? 24 : 16,
      vertical: preferences.easyMode ? 16 : 12,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor:
          contrast ? Colors.white : const Color(0xFFF5F7F6),
      cardTheme: CardThemeData(
        color: contrast ? Colors.white : null,
        elevation: contrast ? 0 : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: contrast
              ? const BorderSide(color: Colors.black54, width: 1.5)
              : BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: Size(64, minimumHeight),
          padding: padding,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Size(64, minimumHeight),
          padding: padding,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: Size(48, minimumHeight),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: Size(64, minimumHeight),
          padding: padding,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: Size(
            preferences.easyMode ? 56 : 48,
            preferences.easyMode ? 56 : 48,
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        minVerticalPadding: preferences.easyMode ? 16 : 8,
        contentPadding: EdgeInsets.symmetric(
          horizontal: preferences.easyMode ? 20 : 16,
          vertical: preferences.easyMode ? 5 : 0,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        contentPadding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: preferences.easyMode ? 22 : 16,
        ),
      ),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final preferences = AccessibilitySettings.instance;
    return AnimatedBuilder(
      animation: preferences,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Yanımda',
        theme: _appTheme(preferences),
        // Preserve the system's font scaling, including nonlinear Android
        // scaling. The user's in-app choice is an additional minimum.
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              textScaler: media.textScaler.clamp(
                minScaleFactor: preferences.fontScale,
              ),
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: _isCheckingSession
            ? const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              )
            : _isLoggedIn
                ? AppShell(onLogout: _logoutSuccess)
                : AuthEntryPage(onLoginSuccess: _loginSuccess),
      ),
    );
  }
}
