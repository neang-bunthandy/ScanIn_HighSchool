// Named route constants and route generator for ScanIn High School.
import 'package:flutter/material.dart';
import '../screens/admin_login_screen.dart';
import '../screens/admin_dashboard_screen.dart';
import '../screens/admin_lecturers_screen.dart';
import '../screens/admin_students_screen.dart';
import '../screens/admin_classes_screen.dart';
import '../screens/admin_attendances_screen.dart';
import '../screens/admin_student_stats_screen.dart';
import '../screens/admin_sub_admins_screen.dart';
import '../screens/admin_announcements_screen.dart';
import '../screens/admin_leave_requests_screen.dart';
import '../screens/admin_audit_logs_screen.dart';
import '../screens/parent/parent_login_screen.dart';
import '../screens/parent/parent_dashboard_screen.dart';

class AppRoutes {
  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String lecturers = '/lecturers';
  static const String students = '/students';
  static const String subAdmins = '/sub-admins';
  static const String classes = '/classes';
  static const String attendances = '/attendances';
  static const String studentStats = '/reports/student-stats';
  static const String announcements = '/announcements';
  static const String leaveRequests = '/leave-requests';
  static const String auditLogs = '/reports/audit-logs';
  static const String parentLogin = '/parent';
  static const String parentDashboard = '/parent/dashboard';

  static Map<String, WidgetBuilder> get routes => {
        login: (context) => const AdminLoginScreen(),
        dashboard: (context) => const AdminDashboardScreen(),
        lecturers: (context) => const AdminLecturersScreen(),
        students: (context) => const AdminStudentsScreen(),
        subAdmins: (context) => const AdminSubAdminsScreen(),
        classes: (context) => const AdminClassesScreen(),
        attendances: (context) {
          final args = ModalRoute.of(context)?.settings.arguments as int?;
          return AdminAttendancesScreen(initialClassId: args);
        },
        studentStats: (context) => const AdminStudentStatsScreen(),
        announcements: (context) => const AdminAnnouncementsScreen(),
        leaveRequests: (context) => const AdminLeaveRequestsScreen(),
        auditLogs: (context) => const AdminAuditLogsScreen(),
        parentLogin: (context) => const ParentLoginScreen(),
        parentDashboard: (context) => const ParentDashboardScreen(),
      };
}
