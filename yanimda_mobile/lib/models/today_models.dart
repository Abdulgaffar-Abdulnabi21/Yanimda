class TodayMedication {
  final String medicationId;
  final String medicationName;
  final String? dosage;
  final String? instructions;
  final String scheduleId;
  final String timeOfDay;
  final DateTime scheduledFor;
  final String? logId;
  final String status;
  final DateTime? actionAt;
  final String? note;

  TodayMedication({
    required this.medicationId,
    required this.medicationName,
    required this.dosage,
    required this.instructions,
    required this.scheduleId,
    required this.timeOfDay,
    required this.scheduledFor,
    required this.logId,
    required this.status,
    required this.actionAt,
    required this.note,
  });

  factory TodayMedication.fromJson(Map<String, dynamic> json) {
    return TodayMedication(
      medicationId: json['medication_id'] as String,
      medicationName: json['medication_name'] as String,
      dosage: json['dosage'] as String?,
      instructions: json['instructions'] as String?,
      scheduleId: json['schedule_id'] as String,
      timeOfDay: json['time_of_day'] as String,
      scheduledFor: DateTime.parse(json['scheduled_for'] as String),
      logId: json['log_id'] as String?,
      status: json['status'] as String,
      actionAt: json['action_at'] != null
          ? DateTime.parse(json['action_at'] as String)
          : null,
      note: json['note'] as String?,
    );
  }
}

class TodayAppointment {
  final String id;
  final String title;
  final String? hospitalName;
  final String? department;
  final String? doctorName;
  final DateTime appointmentAt;
  final String? address;
  final String? notes;
  final int? reminderMinutesBefore;
  final String status;

  TodayAppointment({
    required this.id,
    required this.title,
    required this.hospitalName,
    required this.department,
    required this.doctorName,
    required this.appointmentAt,
    required this.address,
    required this.notes,
    required this.reminderMinutesBefore,
    required this.status,
  });

  factory TodayAppointment.fromJson(Map<String, dynamic> json) {
    return TodayAppointment(
      id: json['id'] as String,
      title: json['title'] as String,
      hospitalName: json['hospital_name'] as String?,
      department: json['department'] as String?,
      doctorName: json['doctor_name'] as String?,
      appointmentAt: DateTime.parse(json['appointment_at'] as String),
      address: json['address'] as String?,
      notes: json['notes'] as String?,
      reminderMinutesBefore: json['reminder_minutes_before'] as int?,
      status: json['status'] as String,
    );
  }
}

class TodayOverview {
  final DateTime date;
  final List<TodayMedication> medications;
  final List<TodayAppointment> appointments;

  TodayOverview({
    required this.date,
    required this.medications,
    required this.appointments,
  });

  factory TodayOverview.fromJson(Map<String, dynamic> json) {
    return TodayOverview(
      date: DateTime.parse(json['date'] as String),
      medications: (json['medications'] as List)
          .map(
            (item) => TodayMedication.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
      appointments: (json['appointments'] as List)
          .map(
            (item) => TodayAppointment.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
    );
  }
}
