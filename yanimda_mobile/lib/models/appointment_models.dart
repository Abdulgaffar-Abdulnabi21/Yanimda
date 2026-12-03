class Appointment {
  final String id;
  final String userId;
  final String title;
  final String? hospitalName;
  final String? department;
  final String? doctorName;
  final DateTime appointmentAt;
  final String? address;
  final String? notes;
  final int? reminderMinutesBefore;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  Appointment({
    required this.id,
    required this.userId,
    required this.title,
    required this.hospitalName,
    required this.department,
    required this.doctorName,
    required this.appointmentAt,
    required this.address,
    required this.notes,
    required this.reminderMinutesBefore,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Appointment.fromJson(Map<String, dynamic> json) {
    return Appointment(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      title: json['title'] as String,
      hospitalName: json['hospital_name'] as String?,
      department: json['department'] as String?,
      doctorName: json['doctor_name'] as String?,
      appointmentAt: DateTime.parse(json['appointment_at'] as String),
      address: json['address'] as String?,
      notes: json['notes'] as String?,
      reminderMinutesBefore: json['reminder_minutes_before'] as int?,
      status: json['status'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}
