import 'package:flutter/material.dart';

import 'care_center_page.dart';
import 'accessibility_settings_page.dart';
import 'account_security_page.dart';
import 'email_code_page.dart';
import '../services/account_service.dart';

import '../models/profile_models.dart';
import '../services/profile_service.dart';
import '../services/session_service.dart';

class ProfilePage extends StatefulWidget {
  final VoidCallback onLogout;

  const ProfilePage({super.key, required this.onLogout});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final ProfileService _profileService = ProfileService();
  final SessionService _sessionService = SessionService();

  final TextEditingController _phoneController = TextEditingController();

  UserAccount? _account;
  DateTime? _birthDate;

  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final account = await _profileService.getAccount();
      final profile = await _profileService.getProfile();

      if (!mounted) return;

      setState(() {
        _account = account;
        _birthDate = profile?.birthDate;
        _phoneController.text = profile?.phone ?? '';
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = 'Profil bilgileri alınamadı.';
        _isLoading = false;
      });
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) {
      return 'Seçilmedi';
    }

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day.$month.${date.year}';
  }

  Future<void> _pickBirthDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(1955),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );

    if (selected == null) return;

    setState(() {
      _birthDate = selected;
    });
  }

  Future<void> _save() async {
    setState(() {
      _isSaving = true;
    });

    try {
      await _profileService.saveProfile(
        birthDate: _birthDate,
        phone: _phoneController.text.trim().isEmpty
            ? null
            : _phoneController.text.trim(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profil güncellendi.')));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profil güncellenemedi.')));
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Çıkış yapmak istiyor musunuz?'),
        content: const Text(
          'Bu cihazdaki oturumunuz kapatılacak. '
          'Diğer cihazlarda açık oturumlar varsa, '
          'onlardan ayrıca çıkış yapmanız gerekebilir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Çıkış Yap'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await _sessionService.logout();
    if (!mounted) return;
    widget.onLogout();
  }

  Widget _accessibilityCard(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.accessibility_new),
        title: const Text('Görünüm ve Erişilebilirlik'),
        subtitle: const Text('Yazılar, kontrast ve kolay kullanım'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const AccessibilitySettingsPage(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_error != null || _account == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profil')),
        body: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 32),
            const Icon(Icons.error_outline, size: 56),
            const SizedBox(height: 16),
            Text(
              _error ?? 'Profil bilgileri alınamadı.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Tekrar Dene'),
            ),
            const SizedBox(height: 24),
            // Accessibility must remain reachable without an API connection.
            _accessibilityCard(context),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            const CircleAvatar(radius: 42, child: Icon(Icons.person, size: 46)),

            const SizedBox(height: 20),

            Text(
              _account!.fullName,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 4),

            Text(
              _account!.email,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),

            const SizedBox(height: 20),
            _accessibilityCard(context),
            const SizedBox(height: 12),
            Card(
              elevation: 1,
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CareCenterPage(),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 18,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(
                          Icons.people_alt_outlined,
                          size: 30,
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Yakınlar ve Güvenlik',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'Davetler, durum bildirimleri ve yardım talepleri',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.3,
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: Theme.of(context).colorScheme.primary,
                        size: 28,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (!_account!.emailVerified) Card(child: ListTile(
              leading: const Icon(Icons.mark_email_read_outlined),
              title: const Text('E-postamı doğrula'),
              subtitle: const Text('Şifre kurtarma için e-posta sahipliğini doğrulayın'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                try {
                  await AccountService().sendVerification(_account!.email);
                  if (!context.mounted) return;
                  await Navigator.push(context,MaterialPageRoute<void>(
                    builder: (_) => EmailCodePage(email:_account!.email,reset:false)));
                  if (mounted) setState(_load);
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('E-posta kodu gönderilemedi. E-posta servisini kontrol edin.')));
                  }
                }
              },
            )),
            const SizedBox(height: 12),
            Card(child: ListTile(
              leading: const Icon(Icons.security_outlined),
              title: const Text('Hesap ve Güvenlik'),
              subtitle: const Text('Şifre değiştir, hesabı sil'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context,MaterialPageRoute<void>(
                builder: (_) => AccountSecurityPage(onLoggedOut: widget.onLogout))),
            )),
            const SizedBox(height: 26),

            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Ad Soyad',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person_outline),
              ),
              child: Text(_account!.fullName),
            ),

            const SizedBox(height: 14),

            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'E-posta',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.email_outlined),
              ),
              child: Text(_account!.email),
            ),

            const SizedBox(height: 14),

            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Telefon',
                hintText: 'Örn. 05xx xxx xx xx',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),

            const SizedBox(height: 14),

            Card(
              child: ListTile(
                leading: const Icon(Icons.cake_outlined),
                title: const Text('Doğum tarihi'),
                subtitle: Text(_formatDate(_birthDate)),
                trailing: IconButton(
                  tooltip: 'Tarih seç',
                  onPressed: _pickBirthDate,
                  icon: const Icon(Icons.calendar_month),
                ),
              ),
            ),

            const SizedBox(height: 24),

            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: FilledButton.icon(
                onPressed: _isSaving ? null : _save,
                icon: _isSaving
                    ? const SizedBox.shrink()
                    : const Icon(Icons.save_outlined),
                label: _isSaving
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Profili Kaydet'),
              ),
            ),

            const SizedBox(height: 14),

            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout),
                label: const Text('Çıkış Yap'),
              ),
            ),

            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }
}
