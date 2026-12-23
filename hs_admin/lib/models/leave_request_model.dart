// Model for student/parent leave requests and teacher/admin review status.

class LeaveRequestModel {
  final int id;
  final int userId;
  final String studentName;
  final String? studentLatinName;
  final String? studentCode;
  final String? classroom;
  final int? gradeLevel;
  final int classId;
  final String className;
  final String subjectCode;
  final String leaveDate;
  final String reason;
  final String? attachmentUrl;
  final bool submittedByParent;
  final String status;
  final String? reviewerName;
  final String? reviewNote;
  final DateTime? createdAt;

  LeaveRequestModel({
    required this.id,
    required this.userId,
    required this.studentName,
    this.studentLatinName,
    this.studentCode,
    this.classroom,
    this.gradeLevel,
    required this.classId,
    required this.className,
    required this.subjectCode,
    required this.leaveDate,
    required this.reason,
    this.attachmentUrl,
    this.submittedByParent = false,
    required this.status,
    this.reviewerName,
    this.reviewNote,
    this.createdAt,
  });

  factory LeaveRequestModel.fromJson(Map<String, dynamic> json) {
    return LeaveRequestModel(
      id: json['id'] is int ? json['id'] : int.tryParse('${json['id']}') ?? 0,
      userId: json['user_id'] is int ? json['user_id'] : int.tryParse('${json['user_id']}') ?? 0,
      studentName: (json['student_name'] ?? '').toString(),
      studentLatinName: json['student_latin_name']?.toString(),
      studentCode: json['student_code']?.toString(),
      classroom: json['classroom']?.toString(),
      gradeLevel: json['grade_level'] == null ? null : int.tryParse('${json['grade_level']}'),
      classId: json['class_id'] is int ? json['class_id'] : int.tryParse('${json['class_id']}') ?? 0,
      className: (json['class_name'] ?? '').toString(),
      subjectCode: (json['subject_code'] ?? '').toString(),
      leaveDate: (json['leave_date'] ?? '').toString(),
      reason: (json['reason'] ?? '').toString(),
      attachmentUrl: json['attachment_url']?.toString(),
      submittedByParent: json['submitted_by_parent'] == true,
      status: (json['status'] ?? 'pending').toString(),
      reviewerName: json['reviewer_name']?.toString(),
      reviewNote: json['review_note']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())?.toLocal()
          : null,
    );
  }
}
