// Model for attendance audit log entries (who edited student attendance and when).

class AttendanceAuditLogModel {
  final int id;
  final String className;
  final String subjectCode;
  final String studentName;
  final String studentCode;
  final String changedByName;
  final String changedByRole;
  final String? oldStatus;
  final String newStatus;
  final String? note;
  final DateTime? createdAt;

  AttendanceAuditLogModel({
    required this.id,
    required this.className,
    required this.subjectCode,
    required this.studentName,
    required this.studentCode,
    required this.changedByName,
    required this.changedByRole,
    this.oldStatus,
    required this.newStatus,
    this.note,
    this.createdAt,
  });

  factory AttendanceAuditLogModel.fromJson(Map<String, dynamic> json) {
    return AttendanceAuditLogModel(
      id: json['id'] is int ? json['id'] : int.tryParse('${json['id']}') ?? 0,
      className: (json['class_name'] ?? '').toString(),
      subjectCode: (json['subject_code'] ?? '').toString(),
      studentName: (json['student_name'] ?? '').toString(),
      studentCode: (json['student_code'] ?? '').toString(),
      changedByName: (json['changed_by_name'] ?? '').toString(),
      changedByRole: (json['changed_by_role'] ?? '').toString(),
      oldStatus: json['old_status']?.toString(),
      newStatus: (json['new_status'] ?? '').toString(),
      note: json['note']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())?.toLocal()
          : null,
    );
  }
}
