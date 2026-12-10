import 'package:flutter/material.dart';

import '../models/task_models.dart';
import '../services/task_service.dart';
import 'task_form_page.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  final TaskService _service = TaskService();

  late Future<TaskListResult> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = _service.getTasksWithSource();
  }

  Future<void> _openForm({TaskItem? task}) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => TaskFormPage(task: task)),
    );

    if (changed == true) {
      setState(_load);
    }
  }

  Future<void> _deactivate(TaskItem task) async {
    await _service.deactivateTask(task.id);

    if (!mounted) return;

    setState(_load);
  }

  String _timeText(TaskItem task) {
    if (task.timeOfDay == null) {
      return 'Saat yok';
    }

    return task.timeOfDay!.substring(0, 5);
  }

  Future<void> _refresh() async {
    setState(_load);
    try {
      await _future;
    } catch (_) {
      // FutureBuilder hata mesajını gösterir.
    }
  }

  String _formatCacheDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day.$month.${local.year} $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<TaskListResult>(
      future: _future,
      builder: (context, snapshot) {
        final result = snapshot.data;
        final isOffline = result?.isOffline ?? false;
        final tasks = result?.tasks ?? <TaskItem>[];

        Widget body;
        if (snapshot.connectionState == ConnectionState.waiting) {
          body = const Center(child: CircularProgressIndicator());
        } else if (snapshot.hasError) {
          body = Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Görevler yüklenemedi. Bağlantıyı kontrol edin. '
                    'Bu hesap için kayıtlı bir çevrimdışı liste olmayabilir.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _refresh,
                    child: const Text('Tekrar dene'),
                  ),
                ],
              ),
            ),
          );
        } else {
          body = RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (isOffline) ...[
                  Card(
                    color: Theme.of(context).colorScheme.tertiaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.wifi_off),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Çevrimdışı — yalnızca görüntüleme',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Son kaydedilen liste: '
                            '${_formatCacheDate(result!.cachedAt!)}. '
                            'Görevler daha sonra değişmiş olabilir.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (tasks.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Listede görev bulunmuyor.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                for (final task in tasks)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Icon(
                          task.isActive ? Icons.checklist : Icons.checklist_rtl,
                        ),
                      ),
                      title: Text(
                        task.title,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: task.isActive
                                ? null
                                : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      subtitle: Text(
                        '${_timeText(task)} • ${task.isActive ? "Aktif" : "Pasif"}',
                      ),
                      trailing: isOffline
                          ? const Tooltip(
                              message: 'Çevrimdışı düzenleme kapalı',
                              child: Icon(Icons.lock_outline),
                            )
                          : PopupMenuButton<String>(
                tooltip: 'Görev seçenekleri',
                              onSelected: (value) {
                                if (value == 'edit') {
                                  _openForm(task: task);
                                }
                                if (value == 'deactivate') {
                                  _deactivate(task);
                                }
                              },
                              itemBuilder: (_) => [
                                const PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Düzenle'),
                                ),
                                if (task.isActive)
                                  const PopupMenuItem(
                                    value: 'deactivate',
                                    child: Text('Pasife Al'),
                                  ),
                              ],
                            ),
                    ),
                  ),
                const SizedBox(height: 80),
              ],
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(title: const Text('Görevler')),
          floatingActionButton: snapshot.hasData && !isOffline
              ? FloatingActionButton.extended(
                  onPressed: () => _openForm(),
                  icon: const Icon(Icons.add),
                  label: const Text('Görev Ekle'),
                )
              : null,
          body: body,
        );
      },
    );
  }
}
