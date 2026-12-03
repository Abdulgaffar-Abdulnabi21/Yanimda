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

  late Future<List<TaskItem>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = _service.getTasks();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Görevler')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Görev Ekle'),
      ),
      body: FutureBuilder<List<TaskItem>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return const Center(child: Text('Görevler alınamadı.'));
          }

          final tasks = snapshot.data ?? [];

          if (tasks.isEmpty) {
            return const Center(child: Text('Henüz görev eklenmemiş.'));
          }

          return RefreshIndicator(
            onRefresh: () async {
              setState(_load);
              await _future;
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: tasks.length,
              itemBuilder: (context, index) {
                final task = tasks[index];

                return Card(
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
                        color: task.isActive ? null : Colors.grey,
                      ),
                    ),
                    subtitle: Text(
                      '${_timeText(task)}'
                      ' • '
                      '${task.isActive ? "Aktif" : "Pasif"}',
                    ),
                    trailing: PopupMenuButton<String>(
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
                );
              },
            ),
          );
        },
      ),
    );
  }
}
