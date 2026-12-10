import 'package:flutter/material.dart';

import '../models/wellness_models.dart';
import '../screens/wellness_page.dart';
import '../services/wellness_service.dart';

class WellnessTodaySummary extends StatefulWidget {
  const WellnessTodaySummary({super.key});

  @override
  State<WellnessTodaySummary> createState() => _WellnessTodaySummaryState();
}

class _WellnessTodaySummaryState extends State<WellnessTodaySummary> {
  final WellnessService _service = WellnessService();
  late Future<WellnessDay> _future;

  @override
  void initState() {
    super.initState();
    _future = _service.getDay(DateTime.now());
    WellnessService.changeVersion.addListener(_reload);
  }

  @override
  void dispose() {
    WellnessService.changeVersion.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (mounted) {
      setState(() {
        _future = _service.getDay(DateTime.now());
      });
    }
  }

  Future<void> _open() async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => const WellnessPage()));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 20, bottom: 10),
          child: Row(
            children: [
              Icon(Icons.favorite_outline, size: 25),
              SizedBox(width: 10),
              Text(
                'Yaşam ve Sağlık',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        FutureBuilder<WellnessDay>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: LinearProgressIndicator(),
                ),
              );
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return Card(
                child: ListTile(
                  title: const Text('Sağlık özeti yüklenemedi.'),
                  trailing: IconButton(
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Tekrar dene',
                  ),
                ),
              );
            }
            final day = snapshot.data!;
            return Card(
              child: InkWell(
                onTap: _open,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${day.meals.length} öğün  ·  '
                        '${day.activityTotalMinutes} dk aktivite',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${day.journals.length} günlük kaydı  ·  '
                        '${day.vitals.length} sağlık ölçümü',
                        style: const TextStyle(fontSize: 16),
                      ),
                      const SizedBox(height: 12),
                      const Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Kayıtları görüntüle ve ekle',
                              style: TextStyle(fontSize: 16),
                            ),
                          ),
                          Icon(Icons.chevron_right),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
