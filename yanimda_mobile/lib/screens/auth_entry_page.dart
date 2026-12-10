import 'package:flutter/material.dart';

import 'login_page.dart';

/// Giriş, kayıt ve erişilebilirlik bağlantıları tek bir kaydırılabilir
/// sayfada gösterilir. Böylece sayfanın altında ayrı bir arka plan oluşmaz.
class AuthEntryPage extends StatelessWidget {
  const AuthEntryPage({super.key, required this.onLoginSuccess});

  final VoidCallback onLoginSuccess;

  @override
  Widget build(BuildContext context) {
    return LoginPage(onLoginSuccess: onLoginSuccess);
  }
}
