// User data model and JSON serialization for ScanIn High School Mobile.
class UserModel {
  final int id;
  final String name;
  final String? latinName;
  final String email;
  final String role;
  final String? studentCode;
  final String? staffId;
  final String? classroom;
  final int? gradeLevel;
  final String? studyTrack;
  final String? shift;
  final String status;
  final String? phone;
  final String? parentPhone;
  final String? avatarUrl;
  final bool mustChangePassword;
  final DateTime? createdAt;

  const UserModel({
    required this.id,
    required this.name,
    this.latinName,
    required this.email,
    required this.role,
    this.studentCode,
    this.staffId,
    this.classroom,
    this.gradeLevel,
    this.studyTrack,
    this.shift,
    this.status = 'active',
    this.phone,
    this.parentPhone,
    this.avatarUrl,
    this.mustChangePassword = false,
    this.createdAt,
  });

  bool get isStudent => role == 'student';

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}') ?? 0,
      name: (json['name'] ?? '').toString(),
      latinName: json['latin_name'] as String?,
      email: (json['email'] ?? '').toString(),
      role: json['role'] as String? ?? 'student',
      studentCode: json['student_code'] as String?,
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
      avatarUrl: json['avatar_url'] as String?,
      mustChangePassword: json['must_change_password'] == true,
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
      'staff_id': staffId,
      'classroom': classroom,
      'grade_level': gradeLevel,
      'study_track': studyTrack,
      'shift': shift,
      'status': status,
      'phone': phone,
      'parent_phone': parentPhone,
      'avatar_url': avatarUrl,
      'must_change_password': mustChangePassword,
      'created_at': createdAt?.toIso8601String(),
    };
  }
}
