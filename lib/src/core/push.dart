import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'api_client.dart';

/// Push notifications through Firebase Cloud Messaging.
///
/// - The backend sends a notification for every in-app alert (FCM HTTP v1).
/// - In the background / when closed, Android shows it on its own.
/// - In the foreground we show it ourselves (local notification) and bump the
///   unread badge.
/// - Tapping it opens the related request, task or invoice via [onOpen].
class Push {
  Push._();

  static const channelId = 'mero_sahara_alerts'; // matches the backend payload
  static final _local = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static String? _token;
  static StreamSubscription<String>? _refreshSub;

  /// Set by the app: open the screen for a notification's related object.
  static void Function(String? type, String? id)? onOpen;

  /// Set by the app: a push arrived while in the foreground.
  static VoidCallback? onForegroundMessage;

  static Future<void> init() async {
    if (_ready) return;
    try {
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('Firebase init failed (push disabled): $e');
      return;
    }
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (r) => _openPayload(r.payload),
    );
    await _local
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(const AndroidNotificationChannel(
          channelId,
          'Mero Sahara alerts',
          description: 'Jobs, prices, reminders and arrivals',
          importance: Importance.high,
        ));

    FirebaseMessaging.onMessage.listen((m) {
      final n = m.notification;
      if (n != null) {
        _local.show(
          id: m.hashCode,
          title: n.title,
          body: n.body,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(channelId, 'Mero Sahara alerts',
                importance: Importance.high, priority: Priority.high),
          ),
          payload: jsonEncode(m.data),
        );
      }
      onForegroundMessage?.call();
    });
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data));
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    _ready = true;
    if (initial != null) {
      // Opened from a notification while the app was closed: wait for login.
      Future.delayed(const Duration(seconds: 3), () => _open(initial.data));
    }
  }

  static void _openPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      _open(Map<String, dynamic>.from(jsonDecode(payload) as Map));
    } catch (_) {}
  }

  static void _open(Map<String, dynamic> data) {
    final type = data['related_object_type']?.toString();
    final id = data['related_object_id']?.toString();
    if (type == null || type.isEmpty || id == null || id.isEmpty) return;
    onOpen?.call(type, id);
  }

  /// After login: ask permission, send this device's token to the backend.
  static Future<void> register(ApiClient api) async {
    if (!_ready) return;
    try {
      final fm = FirebaseMessaging.instance;
      final perm = await fm.requestPermission();
      if (perm.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await fm.getToken();
      if (token == null) return;
      _token = token;
      await api.postMap('/notifications/devices/', body: {'token': token, 'platform': 'android'});
      await _refreshSub?.cancel();
      _refreshSub = fm.onTokenRefresh.listen((t) async {
        _token = t;
        try {
          await api.postMap('/notifications/devices/', body: {'token': t, 'platform': 'android'});
        } on ApiError {
          // retried on next login
        }
      });
    } catch (e) {
      debugPrint('Push register failed: $e');
    }
  }

  /// Before logout: this device should stop receiving this user's alerts.
  static Future<void> unregister(ApiClient api) async {
    await _refreshSub?.cancel();
    _refreshSub = null;
    final t = _token;
    if (t == null) return;
    try {
      await api.delete('/notifications/devices/', body: {'token': t});
    } on ApiError {
      // token expires server-side when FCM reports it invalid
    }
    _token = null;
  }
}
