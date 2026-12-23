// Real-time Firebase Cloud Messaging (FCM) push notifications and foreground local alerts.
import 'dart:io' show Platform;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../screens/announcements_screen.dart';
import 'announcement_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (kIsWeb) return;
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

class NotificationService {
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static bool _firebaseReady = false;
  static bool _pendingOpenAnnouncements = false;
  static const String _prefEnabledKey = 'scanin_push_notifications_enabled';

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'scanin_announcements',
    'School Announcements',
    description: 'Real-time announcements from Master Admin and Sub-Admin',
    importance: Importance.high,
  );

  static Future<void> init() async {
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (_) => openAnnouncementsScreen(),
    );

    if (!kIsWeb && Platform.isAndroid) {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(_channel);
    }

    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      try {
        await Firebase.initializeApp();
        _firebaseReady = true;
        FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
        await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );

        FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
          final enabled = await isEnabled();
          if (!enabled) return;

          final title = message.notification?.title ??
              message.data['title']?.toString() ??
              'សេចក្ដីជូនដំណឹងថ្មី';
          final body = message.notification?.body ??
              message.data['body']?.toString() ??
              '';

          await _showLocalBanner(
            id: message.hashCode.abs(),
            title: title,
            body: body,
          );
        });

        FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
          await AnnouncementService.registerFcmToken(newToken);
        });

        FirebaseMessaging.onMessageOpenedApp.listen((_) {
          openAnnouncementsScreen();
        });

        final initialMessage =
            await FirebaseMessaging.instance.getInitialMessage();
        if (initialMessage != null) {
          _pendingOpenAnnouncements = true;
        }
      } catch (e) {
        _firebaseReady = false;
        debugPrint('FCM init error: $e');
      }
    }

    _initialized = true;
  }

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefEnabledKey) ?? true;
  }

  static Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefEnabledKey, enabled);
    if (enabled) {
      await requestPermission();
      await syncFcmToken();
    }
  }

  static Future<bool> requestPermission() async {
    await init();
    bool granted = true;

    if (_firebaseReady) {
      try {
        final settings = await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        granted = settings.authorizationStatus == AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional;
      } catch (_) {}
    }

    if (!kIsWeb && Platform.isAndroid) {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final localGranted = await androidPlugin?.requestNotificationsPermission();
      if (localGranted != null) {
        granted = granted && localGranted;
      }
    }
    return granted;
  }

  static Future<void> syncFcmToken() async {
    await init();
    if (!_firebaseReady) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      debugPrint('FCM token: $token');
      if (token != null && token.isNotEmpty) {
        await AnnouncementService.registerFcmToken(token);
      }
    } catch (e) {
      debugPrint('FCM getToken error: $e');
    }
  }

  static void openAnnouncementsScreen() {
    final nav = navigatorKey.currentState;
    if (nav == null) {
      _pendingOpenAnnouncements = true;
      return;
    }
    _pendingOpenAnnouncements = false;
    nav.push(
      MaterialPageRoute(builder: (_) => const AnnouncementsScreen()),
    );
  }

  static void consumePendingNavigation() {
    if (!_pendingOpenAnnouncements) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pendingOpenAnnouncements && navigatorKey.currentState != null) {
        openAnnouncementsScreen();
      }
    });
  }

  static Future<void> _showLocalBanner({
    required int id,
    required String title,
    required String body,
  }) async {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channel.id,
        _channel.name,
        channelDescription: _channel.description,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
    await _plugin.show(id, title, body, details);
  }
}
