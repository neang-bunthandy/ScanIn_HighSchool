// User data model and JSON serialization for ScanIn High School.
class UserModel {
  final int id;
  final String name;
  final String? latinName;
  final String email;
  final String role;
  final String? studentCode;
  final String? gender;
  final String? dateOfBirth;
  final String? staffId;
  final String? classroom;
  final int? gradeLevel;
  final String? studyTrack;
  final String? shift;
  final String status;
  final String? phone;
  final String? parentPhone;
  final bool hasTelegramLinked;
  final String? avatarUrl;
  final DateTime? createdAt;

  const UserModel({
    required this.id,
    required this.name,
    this.latinName,
    required this.email,
    required this.role,
    this.studentCode,
    this.gender,
    this.dateOfBirth,
    this.staffId,
    this.classroom,
    this.gradeLevel,
    this.studyTrack,
    this.shift,
    this.status = 'active',
    this.phone,
    this.parentPhone,
    this.hasTelegramLinked = false,
    this.avatarUrl,
    this.createdAt,
  });

  bool get isLecturer => role == 'lecturer' || role == 'teacher' || role == 'staff';
  bool get isMasterAdmin => role == 'admin';
  bool get isSubAdmin => role == 'sub_admin';
  bool get isAdmin => role == 'admin' || role == 'sub_admin';

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final chatId = json['parent_telegram_chat_id']?.toString().trim() ?? '';
    return UserModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}') ?? 0,
      name: (json['name'] ?? '').toString(),
      latinName: json['latin_name'] as String?,
      email: (json['email'] ?? '').toString(),
      role: json['role'] as String? ?? 'student',
      studentCode: json['student_code'] as String?,
      gender: json['gender'] as String?,
      dateOfBirth: json['date_of_birth']?.toString(),
      staffId: json['staff_id'] as String?,
      classroom: json['classroom'] as String?,
      gradeLevel: json['grade_level'] is int
          ? json['grade_level'] as int
          : int.tryParse(json['grade_level']?.toString() ?? ''),
      studyTrack: json['study_track'] as String?,
      shift: json['shift']?.toString(),
      status: json['status'] as String? ?? 'active',
      phone: json['phone'] as String?,
      parentPhone: json['parent_phone'] as String?,
      hasTelegramLinked: chatId.isNotEmpty || json['has_telegram_linked'] == true,
      avatarUrl: json['avatar_url'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'latin_name': latinName,
      'email': email,
      'role': role,
      'student_code': studentCode,
      'gender': gender,
      'date_of_birth': dateOfBirth,
      'staff_id': staffId,
      'classroom': classroom,
      'grade_level': gradeLevel,
      'study_track': studyTrack,
      'shift': shift,
      'status': status,
      'phone': phone,
      'parent_phone': parentPhone,
      'has_telegram_linked': hasTelegramLinked,
      'avatar_url': avatarUrl,
      'created_at': createdAt?.toIso8601String(),
    };
  }
}
