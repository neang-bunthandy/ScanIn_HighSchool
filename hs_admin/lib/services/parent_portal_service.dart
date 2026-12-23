// Parent Web Portal API service (Telegram OTP auth, children attendance, and leave request).
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_config.dart';

class ParentPortalService {
  static const String _tokenKey = 'parent_portal_token';
  static const String _phoneKey = 'parent_portal_phone';

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  static Future<String?> getPhone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_phoneKey);
  }

  static Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_phoneKey);
  }

  static Future<Map<String, dynamic>> requestOtp(String phone) async {
    try {
      final response = await http.post(
        Uri.parse(ApiConfig.parentRequestOtpUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'phone': phone.trim()}),
      ).timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['status'] == true,
        'linked': data['linked'] == true,
        'telegram_link': data['telegram_link']?.toString(),
        'message': (data['message'] ?? '').toString(),
      };
    } catch (e) {
      return {
        'success': false,
        'linked': false,
        'message': 'បញ្ហាការតភ្ជាប់៖ $e',
      };
    }
  }

  static Future<Map<String, dynamic>> verifyOtp({
    required String phone,
    required String otpCode,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(ApiConfig.parentVerifyOtpUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'phone': phone.trim(),
          'otp_code': otpCode.trim(),
        }),
      ).timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body);
      final ok = response.statusCode == 200 && data['status'] == true;
      if (ok && data['access_token'] != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_tokenKey, data['access_token'].toString());
        await prefs.setString(_phoneKey, phone.trim());
      }
      return {
        'success': ok,
        'message': (data['message'] ?? '').toString(),
        'children': data['children'] ?? [],
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'បញ្ហាការតភ្ជាប់៖ $e',
      };
    }
  }

  static Future<Map<String, dynamic>?> getChildren({String? month}) async {
    try {
      final token = await getToken();
      if (token == null || token.isEmpty) return null;

      final uri = Uri.parse(ApiConfig.parentChildrenUrl).replace(
        queryParameters: month != null && month.isNotEmpty ? {'month': month} : null,
      );

      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == true) {
          return data as Map<String, dynamic>;
        }
      } else if (response.statusCode == 401) {
        await logout();
      }
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>> submitLeave({
    required int studentId,
    required int classId,
    required String leaveDate,
    required String reason,
  }) async {
    try {
      final token = await getToken();
      if (token == null || token.isEmpty) {
        return {'success': false, 'message': 'សូមចូលគណនីឡើងវិញ'};
      }

      final response = await http.post(
        Uri.parse(ApiConfig.parentLeaveRequestsUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'student_id': studentId,
          'class_id': classId,
          'leave_date': leaveDate.trim(),
          'reason': reason.trim(),
        }),
      ).timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body);
      return {
        'success': (response.statusCode == 200 || response.statusCode == 201) &&
            data['status'] == true,
        'message': (data['message'] ?? '').toString(),
      };
    } catch (e) {
      return {'success': false, 'message': 'បញ្ហាការតភ្ជាប់៖ $e'};
    }
  }
}
