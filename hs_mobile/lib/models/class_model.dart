// Class data model and JSON serialization for ScanIn High School Mobile.
class ClassModel {
  final int id;
  final int lecturerId;
  final String? lecturerName;
  final String? teacherEmail;
  final String? teacherPhone;
  final String? description;
  final String subjectName;
  final String subjectCode;
  final String? classroom;
  final int? gradeLevel;
  final String? shift;
  final String room;
  final String dayOfWeek;
  final String time;
  final String? classDate;
  final String semester;
  final String academicYear;
  final int studentCount;
  final int completedSessions;
  final int totalSessions;
  final String? qrToken;
  final bool isQrActive;
  final DateTime? createdAt;

  const ClassModel({
    required this.id,
    required this.lecturerId,
    this.lecturerName,
    this.teacherEmail,
    this.teacherPhone,
    this.description,
    required this.subjectName,
    required this.subjectCode,
    this.classroom,
    this.gradeLevel,
    this.shift,
    required this.room,
    required this.dayOfWeek,
    required this.time,
    this.classDate,
    required this.semester,
    required this.academicYear,
    this.studentCount = 0,
    this.completedSessions = 0,
    this.totalSessions = 30,
    this.qrToken,
    this.isQrActive = false,
    this.createdAt,
  });

  (DateTime, DateTime)? _todayTimeBounds([DateTime? now]) {
    final raw = time.trim();
    if (raw.isEmpty) return null;
    final regex = RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM|am|pm)?');
    final matches = regex.allMatches(raw).toList();
    if (matches.isEmpty) return null;

    final ref = now ?? DateTime.now();
    DateTime parseMatch(RegExpMatch m) {
      int hour = int.parse(m.group(1)!);
      final int minute = int.parse(m.group(2)!);
      final ampm = (m.group(3) ?? '').toUpperCase();
      if (ampm == 'PM' && hour < 12) hour += 12;
      if (ampm == 'AM' && hour == 12) hour = 0;
      return DateTime(ref.year, ref.month, ref.day, hour, minute);
    }

    final start = parseMatch(matches.first);
    var end = matches.length > 1 ? parseMatch(matches[1]) : start.add(const Duration(minutes: 60));
    if (!end.isAfter(start)) {
      end = end.add(const Duration(days: 1));
    }
    return (start, end);
  }

  DateTime? get _parsedClassDay {
    final raw = classDate?.trim() ?? '';
    if (raw.isEmpty) return null;
    final datePart = raw.split('T').first.split(' ').first;
    final parsed = DateTime.tryParse(datePart);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  bool get isPastDate {
    final sessionDay = _parsedClassDay;
    if (sessionDay == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return sessionDay.isBefore(today);
  }

  bool get isFutureDate {
    final sessionDay = _parsedClassDay;
    if (sessionDay == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return sessionDay.isAfter(today);
  }

  bool get isEndedToday {
    if (isPastDate || isFutureDate) return false;
    final now = DateTime.now();
    final bounds = _todayTimeBounds(now);
    if (bounds == null) return false;
    return now.isAfter(bounds.$2);
  }

  bool get isTooEarlyToday {
    if (isPastDate || isFutureDate) return false;
    final now = DateTime.now();
    final bounds = _todayTimeBounds(now);
    if (bounds == null) return false;
    return now.isBefore(bounds.$1.subtract(const Duration(minutes: 15)));
  }

  bool get isPastSession => isPastDate || isEndedToday;

  bool get canOpenOrScanNow => !isPastSession && !isFutureDate && !isTooEarlyToday;

  static String shiftLabel(String? shift) {
    final clean = (shift ?? '').trim().toLowerCase();
    if (clean == 'morning') return 'វេនព្រឹក';
    if (clean == 'afternoon') return 'វេនរសៀល';
    if (clean == 'full_day') return 'ពេញថ្ងៃ';
    return '';
  }

  factory ClassModel.fromJson(Map<String, dynamic> json) {
    return ClassModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}') ?? 0,
      lecturerId: json['lecturer_id'] is int
          ? json['lecturer_id'] as int
          : int.tryParse('${json['lecturer_id'] ?? 1}') ?? 1,
      lecturerName: json['lecturer_name'] as String? ??
          (json['lecturer'] is Map ? json['lecturer']['name'] as String? : null),
      teacherEmail: json['teacher_email'] as String?,
      teacherPhone: json['teacher_phone'] as String?,
      description: json['description'] as String?,
      subjectName: (json['subject_name'] ?? '').toString(),
      subjectCode: (json['subject_code'] ?? '').toString(),
      classroom: json['classroom'] as String?,
      gradeLevel: json['grade_level'] is int
          ? json['grade_level'] as int
          : int.tryParse(json['grade_level']?.toString() ?? ''),
      shift: json['shift']?.toString(),
      room: json['room'] as String? ?? '',
      dayOfWeek: json['day_of_week'] as String? ?? '',
      time: json['time'] as String? ?? '',
      classDate: json['class_date'] as String?,
      semester: json['semester'] as String? ?? 'ឆមាសទី ១',
      academicYear: json['academic_year'] as String? ?? '2026-2027',
      studentCount: json['student_count'] is int
          ? json['student_count'] as int
          : int.tryParse('${json['student_count'] ?? 0}') ?? 0,
      completedSessions: json['completed_sessions'] is int
          ? json['completed_sessions'] as int
          : int.tryParse('${json['completed_sessions'] ?? 0}') ?? 0,
      totalSessions: json['total_sessions'] is int
          ? json['total_sessions'] as int
          : int.tryParse('${json['total_sessions'] ?? 30}') ?? 30,
      qrToken: json['qr_token'] as String?,
      isQrActive: json['is_qr_active'] == true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'lecturer_id': lecturerId,
      'lecturer_name': lecturerName,
      'teacher_email': teacherEmail,
      'teacher_phone': teacherPhone,
      'description': description,
      'subject_name': subjectName,
      'subject_code': subjectCode,
      'classroom': classroom,
      'grade_level': gradeLevel,
      'shift': shift,
      'room': room,
      'day_of_week': dayOfWeek,
      'time': time,
      'class_date': classDate,
      'semester': semester,
      'academic_year': academicYear,
      'student_count': studentCount,
      'completed_sessions': completedSessions,
      'total_sessions': totalSessions,
      'qr_token': qrToken,
      'is_qr_active': isQrActive,
      'created_at': createdAt?.toIso8601String(),
    };
  }

  ClassModel copyWith({
    int? id,
    int? lecturerId,
    String? lecturerName,
    String? teacherEmail,
    String? teacherPhone,
    String? description,
    String? subjectName,
    String? subjectCode,
    String? classroom,
    int? gradeLevel,
    String? shift,
    String? room,
    String? dayOfWeek,
    String? time,
    String? classDate,
    String? semester,
    String? academicYear,
    int? studentCount,
    int? completedSessions,
    int? totalSessions,
    String? qrToken,
    bool? isQrActive,
    DateTime? createdAt,
  }) {
    return ClassModel(
      id: id ?? this.id,
      lecturerId: lecturerId ?? this.lecturerId,
      lecturerName: lecturerName ?? this.lecturerName,
      teacherEmail: teacherEmail ?? this.teacherEmail,
      teacherPhone: teacherPhone ?? this.teacherPhone,
      description: description ?? this.description,
      subjectName: subjectName ?? this.subjectName,
      subjectCode: subjectCode ?? this.subjectCode,
      classroom: classroom ?? this.classroom,
      gradeLevel: gradeLevel ?? this.gradeLevel,
      shift: shift ?? this.shift,
      room: room ?? this.room,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      time: time ?? this.time,
      classDate: classDate ?? this.classDate,
      semester: semester ?? this.semester,
      academicYear: academicYear ?? this.academicYear,
      studentCount: studentCount ?? this.studentCount,
      completedSessions: completedSessions ?? this.completedSessions,
      totalSessions: totalSessions ?? this.totalSessions,
      qrToken: qrToken ?? this.qrToken,
      isQrActive: isQrActive ?? this.isQrActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
