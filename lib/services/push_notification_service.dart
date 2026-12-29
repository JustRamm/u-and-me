import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../router/app_router.dart';
import 'supabase_service.dart';

class PushNotificationService {
  static final PushNotificationService instance = PushNotificationService._();
  PushNotificationService._();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    try {
      await _localNotifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload ?? '';
          debugPrint('Notification clicked: $payload');
          if (payload.startsWith('chat_')) {
            final name = payload.substring(5).trim();
            if (name.isNotEmpty) {
              appRouter.push('/chat/${Uri.encodeComponent(name)}');
            }
          } else if (payload == 'mochi_quest') {
            appRouter.go('/mochi');
          } else if (payload.isNotEmpty) {
            appRouter.push('/notifications');
          }
        },
      );

      final androidImpl = _localNotifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl != null) {
        await androidImpl.requestNotificationsPermission();
      }

      _initialized = true;
    } catch (e) {
      debugPrint('Local Notification Init Note: $e');
    }
  }

  /// Registers an FCM/APNs device push token in Supabase (`device_push_tokens`)
  /// so Edge Functions can deliver background/killed-app push notifications.
  Future<void> registerDevicePushToken(
    String token, {
    String platform = 'android',
  }) async {
    if (token.trim().isEmpty) return;
    await SupabaseService.instance.init();
    final user = SupabaseService.instance.currentUser;
    if (user == null) return;
    try {
      await SupabaseService.instance.client
          .from('device_push_tokens')
          .upsert({
            'user_id': user.id,
            'token': token.trim(),
            'platform': platform,
            'updated_at': DateTime.now().toIso8601String(),
          }, onConflict: 'user_id,token');
    } catch (e) {
      debugPrint('Error registering device push token: $e');
    }
  }

  /// Formal Workplace Notification Style (messages, leaves, approvals, broadcasts)
  Future<void> showNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    await initialize();

    final androidDetails = AndroidNotificationDetails(
      'happy_desk_channel',
      'U & ME Workplace Updates',
      channelDescription: 'Formal alerts for direct messages, leave requests, and approvals',
      importance: Importance.max,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      color: const Color(0xFF171B2B),
      subText: 'U & ME • Workplace',
      visibility: NotificationVisibility.public,
      styleInformation: BigTextStyleInformation(
        body,
        contentTitle: title,
        summaryText: 'Workplace Update',
      ),
      playSound: true,
      enableVibration: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    try {
      await _localNotifications.show(
        id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Error showing local notification: $e');
    }
  }

  /// Informal / Playful Mochi Companion Notification Style (daily quests & check-ins)
  Future<void> showMochiNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    await initialize();

    final androidDetails = AndroidNotificationDetails(
      'mochi_companion_channel',
      'Mochi Check-ins & Quests',
      channelDescription: 'Playful reminders and check-ins from Mochi',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      color: const Color(0xFFFF6B35),
      subText: 'Mochi ✨',
      visibility: NotificationVisibility.public,
      styleInformation: BigTextStyleInformation(
        body,
        contentTitle: title,
        summaryText: 'Mochi Companion',
      ),
      playSound: true,
      enableVibration: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    try {
      await _localNotifications.show(
        id: (DateTime.now().millisecondsSinceEpoch ~/ 1000) + 1,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload ?? 'mochi_quest',
      );
    } catch (e) {
      debugPrint('Error showing Mochi notification: $e');
    }
  }

  /// Show high-priority incoming voice or video call notification on phone system notification bar
  Future<void> showCallNotification({
    required String callerName,
    required bool isVideo,
    required String callId,
  }) async {
    await initialize();

    final androidDetails = AndroidNotificationDetails(
      'happy_desk_calls',
      'Incoming Calls',
      channelDescription: 'High priority alert channel for incoming voice and video calls',
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.call,
      fullScreenIntent: true,
      visibility: NotificationVisibility.public,
      icon: '@mipmap/ic_launcher',
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      playSound: true,
      enableVibration: true,
      timeoutAfter: 60000,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      interruptionLevel: InterruptionLevel.timeSensitive,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    try {
      final int notifId = callId.hashCode.abs();
      await _localNotifications.show(
        id: notifId,
        title: isVideo ? 'Incoming Video Call' : 'Incoming Voice Call',
        body: '$callerName is calling you on Happy Desk',
        notificationDetails: details,
        payload: 'call:$callId',
      );
    } catch (e) {
      debugPrint('Error showing call notification: $e');
    }
  }

  /// Cancel active call notification from system tray when call is answered or rejected
  Future<void> cancelCallNotification(String callId) async {
    try {
      final int notifId = callId.hashCode.abs();
      await _localNotifications.cancel(id: notifId);
    } catch (e) {
      debugPrint('Error canceling call notification: $e');
    }
  }

  /// Sync device FCM token to Supabase profiles table
  Future<void> syncDeviceToken(String fcmToken) async {
    if (fcmToken.isEmpty) return;
    await SupabaseService.instance.updateFcmToken(fcmToken);
  }
}
