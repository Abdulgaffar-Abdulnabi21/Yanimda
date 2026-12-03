import 'package:flutter/material.dart';

import 'login_page.dart';
import 'registration_page.dart';

/// Mevcut giriş sayfasını değiştirmeden kayıt bağlantısı ekler.
class AuthEntryPage extends StatelessWidget {
  const AuthEntryPage({super.key, required this.onLoginSuccess});

  final VoidCallback onLoginSuccess;

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Column(
      children: [
        Expanded(child: LoginPage(onLoginSuccess: onLoginSuccess)),
        if (!keyboardOpen)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => RegistrationPage(
                          onRegistrationSuccess: onLoginSuccess,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                  label: const Text(
                    'İlk kez mi kullanıyorsunuz? Hesap oluştur',
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
