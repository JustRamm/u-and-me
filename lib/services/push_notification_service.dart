import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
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
          debugPrint('Notification clicked: ${response.payload}');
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
      color: const Color(0xFF171B2B),
      subText: 'Workplace Update',
      styleInformation: BigTextStyleInformation(body),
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
      color: const Color(0xFFFF6B35),
      subText: 'Mochi ✨',
      styleInformation: BigTextStyleInformation(body),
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
