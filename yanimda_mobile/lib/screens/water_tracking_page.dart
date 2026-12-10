import 'package:flutter/material.dart';

import '../services/water_service.dart';
import '../services/water_reminder_service.dart';
import '../services/notification_service.dart';

class WaterTrackingPage extends StatefulWidget {
  const WaterTrackingPage({super.key});
  @override
  State<WaterTrackingPage> createState() => _WaterTrackingPageState();
}

class _WaterTrackingPageState extends State<WaterTrackingPage> {
  final _service = WaterService();
  final _goalController = TextEditingController();
  List<Map<String,dynamic>> _days = [];
  int? _goal;
  bool _loading = true, _saving = false, _reminderOn = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 12,minute: 0);
  String? _error;

  @override
  void initState() {super.initState(); _load();}
  @override
  void dispose() {_goalController.dispose();super.dispose();}

  Future<void> _load() async {
    setState(() {_loading=true; _error=null;});
    try {
      final goal = await _service.getDailyGoal();
      final history = await _service.getHistory();
      final reminder = await WaterReminderService.instance.load();
      if (!mounted) return;
      setState(() {
        _goal = goal;
        _goalController.text = goal?.toString() ?? '';
        _days = history;
        _reminderOn = reminder.enabled;
        _reminderTime = TimeOfDay(hour:reminder.hour,minute:reminder.minute);
        _loading=false;
      });
    } catch (_) {
      if (mounted) setState(() {_error='Su hedefi ve geçmişi alınamadı. İnternet bağlantınızı kontrol edin.';_loading=false;});
    }
  }

  Future<void> _saveGoal() async {
    final text = _goalController.text.trim();
    final value = text.isEmpty ? null : int.tryParse(text);
    if (text.isNotEmpty && (value == null || value < 200 || value > 6000)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Hedef 200–6000 ml aralığında olmalı. Tıbbi hedef için uzmana danışın.')));
      return;
    }
    setState(() => _saving=true);
    try {
      await _service.setDailyGoal(value);
      if (mounted) setState(() {_goal=value;});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Günlük hedef kaydedildi.')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Hedef kaydedilemedi.')));
    } finally {if (mounted) setState(() => _saving=false);}
  }

  Future<void> _saveReminder(bool enabled, TimeOfDay time) async {
    setState(() => _saving=true);
    try {
      if (enabled) await NotificationService.instance.requestNotificationPermission();
      await WaterReminderService.instance.configure(
        enabled: enabled, hour: time.hour, minute: time.minute);
      if (mounted) setState(() {_reminderOn=enabled;_reminderTime=time;});
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Hatırlatma planlanamadı. Bildirim izinlerini kontrol edin.')));
    } finally {if (mounted) setState(() => _saving=false);}
  }

  @override
  Widget build(BuildContext context) {
    final total = _days.isEmpty ? 0 : (_days.first['total_ml'] as int? ?? 0);
    return Scaffold(
      appBar: AppBar(title: const Text('Su hedefi ve geçmişi')),
      body: _loading ? const Center(child:CircularProgressIndicator()) :
        _error != null ? Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Text(_error!),
          TextButton(onPressed:_load,child:const Text('Tekrar dene'))])) :
        RefreshIndicator(onRefresh:_load,child:ListView(padding: const EdgeInsets.all(18),children:[
          Text('Bugün: $total ml',style:Theme.of(context).textTheme.headlineSmall),
          if (_goal != null && _goal! > 0) ...[
            const SizedBox(height:8),
            LinearProgressIndicator(value:(total/_goal!).clamp(0.0,1.0)),
            Text('Günlük hedef: $_goal ml'),
          ],
          const SizedBox(height:18),
          TextField(controller:_goalController,keyboardType:TextInputType.number,
            decoration:const InputDecoration(labelText:'Kişisel günlük hedef (ml)',
              helperText:'Boş bırakırsanız hedef kaldırılır. 200–6000 ml.',border:OutlineInputBorder())),
          const SizedBox(height:8),
          FilledButton(onPressed:_saving ? null : _saveGoal,child:const Text('Hedefi kaydet')),
          const SizedBox(height:8),
          const Text('Bu hedef tıbbi öneri değildir; sağlık durumunuza uygun miktarı sağlık uzmanıyla belirleyin.'),
          const Divider(height:32),
          SwitchListTile(title:const Text('Günlük su hatırlatması'),
            subtitle:const Text('Telefonunuzda seçtiğiniz saat için yerel bildirim'),
            value:_reminderOn,onChanged:_saving ? null : (v)=>_saveReminder(v,_reminderTime)),
          ListTile(title:const Text('Hatırlatma saati'),subtitle:Text(_reminderTime.format(context)),
            trailing:const Icon(Icons.schedule),onTap:_saving ? null : () async {
              final chosen=await showTimePicker(context:context,initialTime:_reminderTime);
              if (chosen != null) await _saveReminder(_reminderOn,chosen);
            }),
          const Divider(height:32),
          Text('Son 30 gün',style:Theme.of(context).textTheme.titleLarge),
          ..._days.map((d)=>ListTile(
            leading:const Icon(Icons.water_drop_outlined),
            title:Text('${d['date']}'),
            trailing:Text('${d['total_ml']} ml'),
          )),
        ])),
    );
  }
}
