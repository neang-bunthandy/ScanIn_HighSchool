// Campus GPS geofencing & Telegram digest settings API service for ScanIn High School.
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/api_config.dart';
import 'auth_service.dart';

class CampusSettingModel {
  final String campusName;
  final double? campusLat;
  final double? campusLng;
  final int allowedRadiusMeters;
  final bool enforceGps;
  final String telegramMorningTime;
  final String telegramAfternoonTime;
  final bool telegramEnabled;

  const CampusSettingModel({
    required this.campusName,
    this.campusLat,
    this.campusLng,
    this.allowedRadiusMeters = 65,
    this.enforceGps = false,
    this.telegramMorningTime = '11:15',
    this.telegramAfternoonTime = '17:15',
    this.telegramEnabled = true,
  });

  factory CampusSettingModel.fromJson(Map<String, dynamic> json) {
    return CampusSettingModel(
      campusName: json['campus_name'] as String? ?? 'វិទ្យាល័យ',
      campusLat: json['campus_lat'] is num
          ? (json['campus_lat'] as num).toDouble()
          : double.tryParse(json['campus_lat']?.toString() ?? ''),
      campusLng: json['campus_lng'] is num
          ? (json['campus_lng'] as num).toDouble()
          : double.tryParse(json['campus_lng']?.toString() ?? ''),
      allowedRadiusMeters: json['allowed_radius_meters'] is int
          ? json['allowed_radius_meters'] as int
          : int.tryParse(json['allowed_radius_meters']?.toString() ?? '65') ?? 65,
      enforceGps: json['enforce_gps'] == true || json['enforce_gps'] == 1,
      telegramMorningTime: (json['telegram_morning_time'] ?? '11:15').toString(),
      telegramAfternoonTime: (json['telegram_afternoon_time'] ?? '17:15').toString(),
      telegramEnabled: json['telegram_enabled'] == null
          ? true
          : (json['telegram_enabled'] == true || json['telegram_enabled'] == 1),
    );
  }
}

class CampusSettingService {
  static Future<CampusSettingModel?> getSettings() async {
    try {
      final token = await AuthService.getToken();
      if (token == null) return null;

      final response = await http.get(
        Uri.parse(ApiConfig.campusSettingsUrl),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['data'] is Map<String, dynamic>) {
          return CampusSettingModel.fromJson(data['data'] as Map<String, dynamic>);
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>> updateSettings({
    required String campusName,
    required double? campusLat,
    required double? campusLng,
    required int allowedRadiusMeters,
    required bool enforceGps,
    String? telegramMorningTime,
    String? telegramAfternoonTime,
    bool? telegramEnabled,
  }) async {
    try {
      final token = await AuthService.getToken();
      final body = <String, dynamic>{
        'campus_name': campusName.trim(),
        'campus_lat': campusLat,
        'campus_lng': campusLng,
        'allowed_radius_meters': allowedRadiusMeters,
        'enforce_gps': enforceGps,
      };
      if (telegramMorningTime != null) {
        body['telegram_morning_time'] = telegramMorningTime;
      }
      if (telegramAfternoonTime != null) {
        body['telegram_afternoon_time'] = telegramAfternoonTime;
      }
      if (telegramEnabled != null) {
        body['telegram_enabled'] = telegramEnabled;
      }

      final response = await http.put(
        Uri.parse(ApiConfig.campusSettingsUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 && data['status'] == true,
        'message': data['message'] ?? 'បានរក្សាទុកការកំណត់!',
      };
    } catch (e) {
      return {'success': false, 'message': 'បញ្ហាការតភ្ជាប់៖ $e'};
    }
  }
}
