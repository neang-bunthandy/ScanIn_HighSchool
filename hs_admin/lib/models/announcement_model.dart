// Announcement model for ScanIn High School push notifications, inbox, and parent Telegram.

class AnnouncementModel {
  final int id;
  final String title;
  final String body;
  final String targetRole;
  final String? targetClassroom;
  final int? targetGradeLevel;
  final int? targetClassId;
  final String? targetClassName;
  final bool sendToParentTelegram;
  final int sentCount;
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
    this.sendToParentTelegram = false,
    this.sentCount = 0,
    required this.senderName,
    required this.senderRole,
    this.isRead = false,
    this.createdAt,
  });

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
      sendToParentTelegram: json['send_to_parent_telegram'] == true,
      sentCount: json['sent_count'] is int
          ? json['sent_count']
          : int.tryParse('${json['sent_count'] ?? 0}') ?? 0,
      senderName: (json['sender_name'] ?? 'នាយកសាលា').toString(),
      senderRole: (json['sender_role'] ?? 'admin').toString(),
      isRead: json['is_read'] == true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())?.toLocal()
          : null,
    );
  }
}
