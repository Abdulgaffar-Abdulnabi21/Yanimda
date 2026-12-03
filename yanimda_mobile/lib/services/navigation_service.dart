import 'package:flutter/foundation.dart';

class NavigationService {
  NavigationService._();

  static final NavigationService instance = NavigationService._();

  final ValueNotifier<int> selectedTab = ValueNotifier<int>(0);

  void selectTab(int index) {
    selectedTab.value = index;
  }

  void openFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) {
      return;
    }

    final type = payload.split('|').first;

    switch (type) {
      case 'medication':
        selectTab(1);
        break;

      case 'task':
        selectTab(2);
        break;

      case 'appointment':
        selectTab(3);
        break;
    }
  }

  void reset() {
    selectedTab.value = 0;
  }
}
