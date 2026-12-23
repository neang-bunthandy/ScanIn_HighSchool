// API service for fetching attendance edit audit logs on Web Admin.
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/api_config.dart';
import '../models/attendance_audit_log_model.dart';
import 'auth_service.dart';

class AuditLogService {
  static Future<List<AttendanceAuditLogModel>> getAuditLogs() async {
    try {
      final token = await AuthService.getToken();
      final response = await http.get(
        Uri.parse(ApiConfig.attendanceAuditLogsUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        if (body['status'] == true && body['data'] is List) {
          final List<AttendanceAuditLogModel> items = [];
          for (final raw in body['data'] as List) {
            items.add(AttendanceAuditLogModel.fromJson(Map<String, dynamic>.from(raw)));
          }
          return items;
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }
}
