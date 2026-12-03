import 'package:flutter/material.dart';

import '../models/wellness_models.dart';
import '../screens/wellness_page.dart';
import '../services/wellness_service.dart';

class WellnessHomeAction extends StatefulWidget {
  const WellnessHomeAction({super.key});

  @override
  State<WellnessHomeAction> createState() => _WellnessHomeActionState();
}

class _WellnessHomeActionState extends State<WellnessHomeAction> {
  late Future<WellnessDay> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _future = WellnessService().getDay(DateTime.now());

  Future<void> _open() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const WellnessPage()));
    if (mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<WellnessDay>(
      future: _future,
      builder: (context, snapshot) {
        final day = snapshot.data;
        final summary = day == null
            ? 'Yaşam ve Sağlık'
            : '${day.meals.length} öğün • ${day.activityTotalMinutes} dk';
        return FloatingActionButton.extended(
          onPressed: _open,
          icon: const Icon(Icons.favorite_outline),
          label: Text(summary),
          tooltip: 'Yaşam ve sağlık kayıtlarını aç',
        );
      },
    );
  }
}
