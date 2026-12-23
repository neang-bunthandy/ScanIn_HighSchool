// Authentication, token storage, password, and avatar API service.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_config.dart';
import '../models/user_model.dart';

class AuthResult {
  final bool success;
  final String message;
  final UserModel? user;
  final String? token;

  const AuthResult({
    required this.success,
    required this.message,
    this.user,
    this.token,
  });
}

class AuthService {
  static const String _keyToken = 'scanin_token';
  static const String _keyUser = 'scanin_user';
  static UserModel? _cachedUser;
  static String? _cachedToken;

  static UserModel? get cachedUser => _cachedUser;

  static Future<AuthResult> login({
    required String email,
    required String password,
    String? role,
  }) async {
    try {
      final url = Uri.parse(ApiConfig.loginUrl);
      final payload = <String, dynamic>{
        'email': email.trim(),
        'password': password,
      };
      if (role != null) {
        payload['role'] = role;
      }
      final body = jsonEncode(payload);

      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: body,
          )
          .timeout(const Duration(seconds: 10));

      final Map<String, dynamic> data = jsonDecode(response.body);

      if (response.statusCode == 200 && (data['status'] == true || data['access_token'] != null)) {
        final token = data['access_token'] as String;
        final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);

        await _saveAuthData(token: token, user: user);

        return AuthResult(
          success: true,
          message: data['message'] as String? ?? 'ចូលប្រើប្រាស់បានជោគជ័យ',
          user: user,
          token: token,
        );
      } else {
        return AuthResult(
          success: false,
          message: data['message'] as String? ?? 'ការចូលប្រើប្រាស់មិនជោគជ័យ',
        );
      }
    } on SocketException catch (_) {
      return const AuthResult(
        success: false,
        message: 'មិនអាចភ្ជាប់ទៅកាន់ Server បានទេ។ សូមប្រាកដថា php artisan serve កំពុងដំណើរការ។',
      );
    } on TimeoutException catch (_) {
      return const AuthResult(
        success: false,
        message: 'ការតភ្ជាប់លើសម៉ោងកំណត់ (Timeout)។ សូមព្យាយាមម្តងទៀត។',
      );
    } catch (e) {
      return AuthResult(
        success: false,
        message: 'មានបញ្ហាមិនរំពឹងទុក៖ $e',
      );
    }
  }

  static Future<void> _saveAuthData({
    required String token,
    required UserModel user,
  }) async {
    _cachedToken = token;
    _cachedUser = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyToken, token);
    await prefs.setString(_keyUser, jsonEncode(user.toJson()));
  }

  static Future<String?> getToken() async {
    if (_cachedToken != null) return _cachedToken;
    final prefs = await SharedPreferences.getInstance();
    _cachedToken = prefs.getString(_keyToken);
    return _cachedToken;
  }

  static Future<UserModel?> getCurrentUser() async {
    if (_cachedUser != null) return _cachedUser;
    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString(_keyUser);
    if (userJson == null) return null;
    try {
      _cachedUser = UserModel.fromJson(jsonDecode(userJson) as Map<String, dynamic>);
      return _cachedUser;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  static Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final token = await getToken();
      final url = Uri.parse(ApiConfig.changePasswordUrl);
      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'current_password': currentPassword,
              'new_password': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 10));

      final Map<String, dynamic> data = jsonDecode(response.body);
      if (response.statusCode == 200 && data['status'] == true) {
        return {
          'success': true,
          'message': data['message'] as String? ?? 'បានប្តូរពាក្យសម្ងាត់ដោយជោគជ័យ!',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] as String? ?? 'ការប្តូរពាក្យសម្ងាត់មិនជោគជ័យ',
        };
      }
    } on SocketException catch (_) {
      return {
        'success': false,
        'message': 'មិនអាចភ្ជាប់ទៅកាន់ Server បានទេ។',
      };
    } on TimeoutException catch (_) {
      return {
        'success': false,
        'message': 'ការតភ្ជាប់លើសម៉ោងកំណត់ (Timeout)។',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'មានបញ្ហាមិនរំពឹងទុក៖ $e',
      };
    }
  }

  static Future<AuthResult> uploadAvatar({
    required List<int> bytes,
    required String filename,
  }) async {
    try {
      final token = await getToken();
      final request = http.MultipartRequest('POST', Uri.parse(ApiConfig.uploadAvatarUrl));
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      request.headers['Accept'] = 'application/json';

      request.files.add(
        http.MultipartFile.fromBytes('avatar', bytes, filename: filename),
      );

      final streamed = await request.send().timeout(const Duration(seconds: 25));
      final response = await http.Response.fromStream(streamed);
      final Map<String, dynamic> data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['status'] == true) {
        UserModel? updatedUser;
        if (data['user'] != null) {
          updatedUser = UserModel.fromJson(data['user'] as Map<String, dynamic>);
          _cachedUser = updatedUser;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_keyUser, jsonEncode(updatedUser.toJson()));
        }
        return AuthResult(
          success: true,
          message: data['message'] as String? ?? 'បានផ្លាស់ប្តូររូបថត Profile ដោយជោគជ័យ',
          user: updatedUser,
        );
      }
      return AuthResult(
        success: false,
        message: data['message'] as String? ?? 'ការបញ្ចូលរូបថតមិនជោគជ័យ',
      );
    } catch (e) {
      return AuthResult(
        success: false,
        message: 'មានបញ្ហាមិនរំពឹងទុក៖ $e',
      );
    }
  }

  static Future<void> logout() async {
    try {
      final token = await getToken();
      if (token != null) {
        await http.post(
          Uri.parse(ApiConfig.logoutUrl),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
        ).timeout(const Duration(seconds: 5));
      }
    } catch (_) {

    } finally {
      _cachedUser = null;
      _cachedToken = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyToken);
      await prefs.remove(_keyUser);
    }
  }
}
