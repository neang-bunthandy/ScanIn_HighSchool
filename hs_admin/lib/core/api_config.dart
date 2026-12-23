// API endpoint URLs, host detection, and image URL resolver for ScanIn High School.
import 'package:flutter/foundation.dart';
import 'dart:io' show Platform;

class ApiConfig {
  static const String localhost = '127.0.0.1';
  static const String androidEmulatorHost = '10.0.2.2';
  static const int defaultPort = 8000;
  static const String envApiUrl = String.fromEnvironment('API_URL', defaultValue: '');

  static String? customIp;

  static String? get customHost => customIp;
  static set customHost(String? value) => customIp = value;

  static int port = defaultPort;

  static String get host {
    if (customIp != null && customIp!.isNotEmpty) {
      return customIp!;
    }

    if (kIsWeb) {
      return localhost;
    }

    try {
      if (Platform.isAndroid) {
        return androidEmulatorHost;
      } else if (Platform.isIOS) {
        return localhost;
      } else if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
        return localhost;
      }
    } catch (_) {}

    return localhost;
  }

  static String get baseOrigin {
    if (envApiUrl.isNotEmpty && (customIp == null || customIp!.isEmpty)) {
      final clean = envApiUrl.endsWith('/')
          ? envApiUrl.substring(0, envApiUrl.length - 1)
          : envApiUrl;
      return clean.endsWith('/api') ? clean.substring(0, clean.length - 4) : clean;
    }
    return 'http://$host:$port';
  }

  static String get baseUrl => '$baseOrigin/api';

  static String get loginUrl => '$baseUrl/login';
  static String get meUrl => '$baseUrl/me';
  static String get logoutUrl => '$baseUrl/logout';
  static String get changePasswordUrl => '$baseUrl/user/change-password';
  static String get uploadAvatarUrl => '$baseUrl/profile/avatar';

  static String? resolveImageUrl(String? path) {
    if (path == null || path.trim().isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    if (cleanPath.startsWith('/storage/avatars/')) {
      final filename = cleanPath.substring('/storage/avatars/'.length);
      return '$baseUrl/avatars/$filename';
    }
    if (cleanPath.startsWith('/storage/leave_attachments/')) {
      final filename = cleanPath.substring('/storage/leave_attachments/'.length);
      return '$baseUrl/leave-attachments/$filename';
    }
    return '$baseOrigin$cleanPath';
  }

  static String get classroomsUrl => '$baseUrl/classrooms';
  static String get classesUrl => '$baseUrl/classes';
  static String get lecturersUrl => '$baseUrl/lecturers';
  static String get subAdminsUrl => '$baseUrl/sub-admins';
  static String subAdminDetailUrl(int id) => '$baseUrl/sub-admins/$id';
  static String get studentsUrl => '$baseUrl/students';
  static String get studentsImportUrl => '$baseUrl/students/import';
  static String get promoteStudentsUrl => '$baseUrl/students/promote';
  static String get bulkStudentStatusUrl => '$baseUrl/students/bulk-status';
  static String get studentStatsUrl => '$baseUrl/reports/student-stats';
  static String get monthlyReportUrl => '$baseUrl/reports/monthly';

  static String classExportCsvUrl(int classId) => '$baseUrl/classes/$classId/export-csv';
  static String lecturerDetailUrl(int id) => '$baseUrl/lecturers/$id';
  static String studentDetailUrl(int id) => '$baseUrl/students/$id';
  static String classDetailUrl(int id) => '$baseUrl/classes/$id';
  static String classStudentsUrl(int id) => '$baseUrl/classes/$id/students';
  static String classToggleQrUrl(int id) => '$baseUrl/classes/$id/toggle-qr';
  static String get studentClassesUrl => '$baseUrl/student/classes';

  static String classAttendancesUrl(int classId) => '$baseUrl/classes/$classId/attendances';
  static String get manualBulkAttendanceUrl => '$baseUrl/attendances/manual-bulk';
  static String updateAttendanceUrl(int id) => '$baseUrl/attendances/$id';

  static String get campusSettingsUrl => '$baseUrl/campus-settings';
  static String resetStudentDeviceUrl(int id) => '$baseUrl/students/$id/reset-device';

  static String get announcementsUrl => '$baseUrl/announcements';
  static String announcementDetailUrl(int id) => '$baseUrl/announcements/$id';

  static String get leaveRequestsUrl => '$baseUrl/leave-requests';
  static String reviewLeaveRequestUrl(int id) => '$baseUrl/leave-requests/$id/review';

  static String get attendanceAuditLogsUrl => '$baseUrl/attendance-audit-logs';

  // Parent Web Portal (Telegram OTP)
  static String get parentRequestOtpUrl => '$baseUrl/parent/request-otp';
  static String get parentVerifyOtpUrl => '$baseUrl/parent/verify-otp';
  static String get parentChildrenUrl => '$baseUrl/parent/children';
  static String get parentLeaveRequestsUrl => '$baseUrl/parent/leave-requests';
}
