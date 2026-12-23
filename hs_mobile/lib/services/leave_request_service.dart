// API service for submitting, listing, and reviewing student leave requests on Mobile.
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../core/api_config.dart';
import '../models/leave_request_model.dart';
import 'auth_service.dart';

class LeaveRequestService {
  static Future<Map<String, String>> _headers() async {
    final token = await AuthService.getToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static Future<List<LeaveRequestModel>> getLeaveRequests() async {
    try {
      final response = await http
          .get(Uri.parse(ApiConfig.leaveRequestsUrl), headers: await _headers())
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        if (body['status'] == true && body['data'] is List) {
          final List<LeaveRequestModel> items = [];
          for (final raw in body['data'] as List) {
            items.add(LeaveRequestModel.fromJson(Map<String, dynamic>.from(raw)));
          }
          return items;
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> submitLeaveRequest({
    required int classId,
    required String leaveDate,
    required String reason,
    File? attachment,
  }) async {
    try {
      final token = await AuthService.getToken();
      if (token == null) {
        return {'success': false, 'message': 'សូមចូលគណនីជាមុនសិន!'};
      }

      final request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiConfig.leaveRequestsUrl),
      );
      request.headers['Accept'] = 'application/json';
      request.headers['Authorization'] = 'Bearer $token';
      request.fields['class_id'] = classId.toString();
      request.fields['leave_date'] = leaveDate;
      request.fields['reason'] = reason.trim();

      if (attachment != null) {
        request.files.add(
          await http.MultipartFile.fromPath('attachment', attachment.path),
        );
      }

      final streamed = await request.send().timeout(const Duration(seconds: 20));
      final response = await http.Response.fromStream(streamed);
      final Map<String, dynamic> data = jsonDecode(response.body);

      return {
        'success': (response.statusCode == 200 || response.statusCode == 201) && data['status'] == true,
        'message': data['message'] ?? 'មិនអាចដាក់ពាក្យសុំច្បាប់បានទេ',
      };
    } catch (_) {
      return {
        'success': false,
        'message': 'មានបញ្ហាក្នុងការតភ្ជាប់ទៅ Server',
      };
    }
  }

  static Future<Map<String, dynamic>> reviewLeaveRequest({
    required int id,
    required String status,
    String? reviewNote,
  }) async {
    try {
      final Map<String, dynamic> payload = {'status': status};
      if (reviewNote != null && reviewNote.trim().isNotEmpty) {
        payload['review_note'] = reviewNote.trim();
      }

      final response = await http
          .post(
            Uri.parse(ApiConfig.reviewLeaveRequestUrl(id)),
            headers: await _headers(),
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 12));

      final Map<String, dynamic> data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['status'] == true,
        'message': data['message'] ?? 'មិនអាចធ្វើបច្ចុប្បន្នភាពបានទេ',
      };
    } catch (_) {
      return {
        'success': false,
        'message': 'មានបញ្ហាក្នុងការតភ្ជាប់ទៅ Server',
      };
    }
  }
}
