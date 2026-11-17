import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'hr_api.dart';

/// Phone notifications through Firebase Cloud Messaging.
///
/// After sign-in the phone's push token is sent to the API, which pushes
/// leave decisions, payslips, letters, announcements and HR alerts to it.
/// Android shows them in the notification shade even when the app is closed;
/// while the app is open they are shown with a local notification.
class PushService {
  PushService(this._api);

  final HrApi _api;
  final _local = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  String? _token;
  StreamSubscription<String>? _refresh;
  StreamSubscription<RemoteMessage>? _foreground;

  /// Receives silent "something changed" messages (live updates on
  /// serverless hosting). They never show in the notification shade.
  void Function(String type, String? userId)? onLive;

  /// Same id the server uses, so pushes and local notifications share it.
  static const channel = AndroidNotificationChannel(
    'i4matrix_updates',
    'i4Matrix updates',
    description: 'Leave, payslips, letters and company news',
    importance: Importance.high,
  );

  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init() async {
    if (!supported) return;
    try {
      await Firebase.initializeApp();
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@drawable/ic_stat_notify'),
        ),
      );
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(channel);
      _foreground = FirebaseMessaging.onMessage.listen(_onMessage);
      _ready = true;
    } catch (e) {
      debugPrint('Push notifications unavailable: $e');
    }
  }

  /// Ask permission (Android 13+) and register this phone for the signed-in
  /// user.
  Future<void> register() async {
    if (!_ready) return;
    try {
      await FirebaseMessaging.instance.requestPermission();
      _token = await FirebaseMessaging.instance.getToken();
      if (_token != null) await _api.registerDevice(_token!);
      _refresh ??= FirebaseMessaging.instance.onTokenRefresh.listen((t) {
        _token = t;
        _api.registerDevice(t).catchError((_) {});
      });
    } catch (e) {
      debugPrint('Push registration failed: $e');
    }
  }

  /// Stop pushes to this phone (sign-out).
  Future<void> unregister() async {
    if (!_ready || _token == null) return;
    final token = _token!;
    _token = null;
    try {
      await _api.removeDevice(token);
    } catch (_) {}
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
  }

  void _onMessage(RemoteMessage message) {
    final data = message.data;
    if (data['live'] == '1') {
      final type = data['type'];
      if (type is String && type.isNotEmpty) {
        onLive?.call(type, data['userId'] as String?);
      }
      return;
    }
    _showWhileOpen(message);
  }

  void _showWhileOpen(RemoteMessage message) {
    final n = message.notification;
    if (n == null) return;
    _local.show(
      id: message.messageId.hashCode,
      title: n.title,
      body: n.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_stat_notify',
          color: const Color(0xFF1E88C7),
        ),
      ),
    );
  }

  void dispose() {
    _refresh?.cancel();
    _foreground?.cancel();
  }
}
