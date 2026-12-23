// API service for fetching announcements, marking read status, and syncing FCM token.
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/api_config.dart';
import '../models/announcement_model.dart';
import 'auth_service.dart';

class AnnouncementsInboxResult {
  final int unreadCount;
  final List<AnnouncementModel> items;

  const AnnouncementsInboxResult({
    required this.unreadCount,
    required this.items,
  });
}

class AnnouncementService {
  static Future<Map<String, String>> _headers() async {
    final token = await AuthService.getToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static Future<void> registerFcmToken(String fcmToken) async {
    try {
      final token = await AuthService.getToken();
      if (token == null || fcmToken.trim().isEmpty) return;

      await http
          .post(
            Uri.parse(ApiConfig.fcmTokenUrl),
            headers: await _headers(),
            body: jsonEncode({'fcm_token': fcmToken.trim()}),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  static Future<AnnouncementsInboxResult> getAnnouncements() async {
    try {
      final response = await http
          .get(Uri.parse(ApiConfig.announcementsUrl), headers: await _headers())
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final Map<String, dynamic> body = jsonDecode(response.body);
        if (body['status'] == true) {
          final rawList = body['data'] is List ? body['data'] as List : [];
          final items = rawList
              .map((e) => AnnouncementModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          final unread = body['unread_count'] is int
              ? body['unread_count'] as int
              : items.where((a) => !a.isRead).length;
          return AnnouncementsInboxResult(unreadCount: unread, items: items);
        }
      }
      return const AnnouncementsInboxResult(unreadCount: 0, items: []);
    } catch (_) {
      return const AnnouncementsInboxResult(unreadCount: 0, items: []);
    }
  }

  static Future<bool> markRead(int id) async {
    try {
      final response = await http
          .post(Uri.parse(ApiConfig.announcementReadUrl(id)), headers: await _headers())
          .timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> markAllRead() async {
    try {
      final response = await http
          .post(Uri.parse(ApiConfig.announcementsReadAllUrl), headers: await _headers())
          .timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
