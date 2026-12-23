// Announcement model for ScanIn High School push notifications and In-App Inbox.

class AnnouncementModel {
  final int id;
  final String title;
  final String body;
  final String targetRole;
  final String? targetClassroom;
  final int? targetGradeLevel;
  final int? targetClassId;
  final String? targetClassName;
  final String senderName;
  final String senderRole;
  final bool isRead;
  final DateTime? createdAt;

  AnnouncementModel({
    required this.id,
    required this.title,
    required this.body,
    required this.targetRole,
    this.targetClassroom,
    this.targetGradeLevel,
    this.targetClassId,
    this.targetClassName,
    required this.senderName,
    required this.senderRole,
    required this.isRead,
    this.createdAt,
  });

  AnnouncementModel copyWith({bool? isRead}) {
    return AnnouncementModel(
      id: id,
      title: title,
      body: body,
      targetRole: targetRole,
      targetClassroom: targetClassroom,
      targetGradeLevel: targetGradeLevel,
      targetClassId: targetClassId,
      targetClassName: targetClassName,
      senderName: senderName,
      senderRole: senderRole,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }

  factory AnnouncementModel.fromJson(Map<String, dynamic> json) {
    return AnnouncementModel(
      id: json['id'] is int ? json['id'] : int.tryParse('${json['id']}') ?? 0,
      title: (json['title'] ?? '').toString(),
      body: (json['body'] ?? '').toString(),
      targetRole: (json['target_role'] ?? 'all').toString(),
      targetClassroom: json['target_classroom']?.toString(),
      targetGradeLevel: json['target_grade_level'] == null
          ? null
          : int.tryParse('${json['target_grade_level']}'),
      targetClassId: json['target_class_id'] == null
          ? null
          : int.tryParse('${json['target_class_id']}'),
      targetClassName: json['target_class_name']?.toString(),
      senderName: (json['sender_name'] ?? 'នាយកសាលា').toString(),
      senderRole: (json['sender_role'] ?? 'admin').toString(),
      isRead: json['is_read'] == true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())?.toLocal()
          : null,
    );
  }
}
