import 'package:flutter/material.dart';

import '../services/accessibility_settings.dart';

class AccessibilitySettingsPage extends StatelessWidget {
  const AccessibilitySettingsPage({super.key});

  Widget _fontChoice(
    AccessibilitySettings settings,
    double scale,
    String title,
    String description,
  ) {
    final selected = settings.fontScale == scale;
    return Semantics(
      selected: selected,
      child: ListTile(
        leading: Icon(
          selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        ),
        title: Text(title),
        subtitle: Text(description),
        onTap: () => settings.setFontScale(scale),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = AccessibilitySettings.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Görünüm ve Erişilebilirlik')),
      body: AnimatedBuilder(
        animation: settings,
        builder: (context, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Ekranı daha rahat okumak ve kullanmak için görünümü ayarlayın. '
              'Seçimleriniz bu telefonda saklanır.',
            ),
            const SizedBox(height: 16),
            Card(
              child: SwitchListTile.adaptive(
                secondary: const Icon(Icons.accessibility_new),
                title: const Text('Kolay kullanım modu'),
                subtitle: const Text(
                  'Daha büyük düğmeler ve daha geniş dokunma alanları.',
                ),
                value: settings.easyMode,
                onChanged: settings.setEasyMode,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Yazı boyutu',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Telefonun kendi büyük yazı ayarı da korunur. '
                      'Daha büyük olan tercih uygulanır.',
                    ),
                    const SizedBox(height: 12),
                    _fontChoice(settings, 1.0, 'Normal',
                        'Standart uygulama yazıları'),
                    _fontChoice(settings, 1.25, 'Büyük',
                        'En az %25 büyük yazılar'),
                    _fontChoice(settings, 1.5, 'Çok büyük',
                        'En az %50 büyük yazılar'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: SwitchListTile.adaptive(
                secondary: const Icon(Icons.contrast),
                title: const Text('Yüksek kontrast'),
                subtitle: const Text(
                  'Yazılar ve düğmeler için daha güçlü renk ayrımı.',
                ),
                value: settings.highContrast,
                onChanged: settings.setHighContrast,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Önizleme',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: settings.easyMode ? 64 : 52,
              ),
              child: FilledButton.icon(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Bu düğme yalnızca görünüm örneğidir.'),
                  ),
                ),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('İyiyim — örnek düğme'),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Ekran okuyucuyu (TalkBack) telefonunuzun erişilebilirlik '
              'ayarlarından açabilirsiniz. Bu ayarlar diğer sağlık ve '
              'yardım işlevlerinin davranışını değiştirmez.',
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}
