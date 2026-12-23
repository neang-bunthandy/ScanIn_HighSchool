// API service for listing and reviewing student leave requests on Web Admin.
import 'dart:convert';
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

  static Future<List<LeaveRequestModel>> getLeaveRequests({String? status}) async {
    try {
      String url = ApiConfig.leaveRequestsUrl;
      if (status != null && status.isNotEmpty) {
        url = '$url?status=$status';
      }

      final response = await http
          .get(Uri.parse(url), headers: await _headers())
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

  static Future<Map<String, dynamic>> reviewLeaveRequest({
    required int id,
    required String status,
    String? reviewNote,
  }) async {
    try {
      final Map<String, dynamic> payload = {
        'status': status,
      };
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
        'message': data['message'] ?? 'មិនអាចធ្វើបច្ចុប្បន្នភាពសំណើសុំច្បាប់បានទេ',
      };
    } catch (_) {
      return {
        'success': false,
        'message': 'មានបញ្ហាក្នុងការតភ្ជាប់ទៅ Server',
      };
    }
  }
}
