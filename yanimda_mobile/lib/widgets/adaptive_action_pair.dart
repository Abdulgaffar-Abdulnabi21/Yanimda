import 'package:flutter/material.dart';

import '../services/accessibility_settings.dart';

/// Two actions become full-width stacked buttons on small screens or when the
/// user requests larger text. Does not change either action callback.
class AdaptiveActionPair extends StatelessWidget {
  const AdaptiveActionPair({
    super.key,
    required this.primary,
    required this.secondary,
  });

  final Widget primary;
  final Widget secondary;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final stacked = AccessibilitySettings.instance.easyMode ||
            constraints.maxWidth < 400 ||
            scaler.scale(14) > 17.5;
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [primary, const SizedBox(height: 10), secondary],
          );
        }
        return Row(
          children: [
            Expanded(child: primary),
            const SizedBox(width: 10),
            Expanded(child: secondary),
          ],
        );
      },
    );
  }
}
