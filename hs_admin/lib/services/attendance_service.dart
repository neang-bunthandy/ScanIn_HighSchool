// QR scan, Face ID check-in, bulk manual check-in, monthly report, and export API service.
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../core/api_config.dart';
import '../models/attendance_model.dart';
import 'auth_service.dart';

class AttendanceService {
  static Future<List<AttendanceModel>> getClassAttendances(int classId) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) return [];

      final response = await http.get(
        Uri.parse(ApiConfig.classAttendancesUrl(classId)),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List list = (data['data'] ?? data['attendances'] ?? data) as List;
        final List<AttendanceModel> attendances = [];
        for (var item in list) {
          attendances.add(AttendanceModel.fromJson(item as Map<String, dynamic>));
        }
        return attendances;
      }
    } catch (_) {}
    return [];
  }

  static Future<bool> updateAttendanceStatus(
    int id,
    String status, {
    String? note,
  }) async {
    try {
      final token = await AuthService.getToken();
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }

      final body = <String, dynamic>{
        'status': status,
      };
      if (note != null) body['note'] = note;

      final response = await http
          .put(
            Uri.parse(ApiConfig.updateAttendanceUrl(id)),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 6));

      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> recordManualAttendance({
    required int classId,
    required int studentId,
    required String status,
    String? date,
    String? note,
  }) async {
    try {
      final token = await AuthService.getToken();
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }

      final body = <String, dynamic>{
        'class_id': classId,
        'student_id': studentId,
        'status': status,
      };
      if (date != null) body['date'] = date;
      if (note != null) body['note'] = note;

      final response = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/attendances/manual'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 6));

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['status'] == true,
        'message': data['message'] ?? 'បានកែប្រែវត្តមានជោគជ័យ',
        'data': data['data'],
      };
    } catch (e) {
      return {'success': false, 'message': 'បញ្ហាការតភ្ជាប់៖ $e'};
    }
  }

  static Future<Map<String, dynamic>> recordManualBulkAttendance({
    required int classId,
    required List<int> studentIds,
    required String status,
    String? date,
    String? note,
  }) async {
    try {
      final token = await AuthService.getToken();
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }

      final body = <String, dynamic>{
        'class_id': classId,
        'student_ids': studentIds,
        'status': status,
      };
      if (date != null && date.isNotEmpty) body['date'] = date;
      if (note != null && note.isNotEmpty) body['note'] = note;

      final response = await http
          .post(
            Uri.parse(ApiConfig.manualBulkAttendanceUrl),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['status'] == true,
        'message': data['message'] ?? 'បានកត់ត្រាវត្តមានជោគជ័យ',
        'updated_count': data['updated_count'] ?? 0,
      };
    } catch (e) {
      return {'success': false, 'message': 'បញ្ហាការតភ្ជាប់៖ $e'};
    }
  }

  static Future<Map<String, dynamic>?> getMonthlyReport({
    required String classroom,
    required int gradeLevel,
    required String month,
  }) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) return null;

      final uri = Uri.parse(ApiConfig.monthlyReportUrl).replace(queryParameters: {
        'classroom': classroom,
        'grade_level': '$gradeLevel',
        'month': month,
      });

      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == true && data['data'] is Map<String, dynamic>) {
          return data['data'] as Map<String, dynamic>;
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<Uint8List?> fetchExportCsvBytes({required int classId}) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) return null;

      final response = await http.get(
        Uri.parse(ApiConfig.classExportCsvUrl(classId)),
        headers: {
          'Accept': 'text/csv',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        return response.bodyBytes;
      }
    } catch (_) {}
    return null;
  }
}
