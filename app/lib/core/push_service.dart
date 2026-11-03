import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'api_client.dart';

// The server sends pushes to this channel id, so keep them identical
const AndroidNotificationChannel _alertsChannel = AndroidNotificationChannel(
  'parkahead_alerts',
  'Parking alerts',
  description: 'Session, summons and weather alerts',
  importance: Importance.high,
);

class PushService {
  PushService._();
  static final PushService instance = PushService._();

  final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();
  final StreamController<void> _incoming = StreamController<void>.broadcast();

  /// Increases each time the user taps a notification (the home screen then shows the inbox)
  final ValueNotifier<int> openInboxRequests = ValueNotifier<int>(0);

  bool _ready = false;
  bool _listening = false;

  /// Fires when a push arrives while the app is open
  Stream<void> get incoming => _incoming.stream;

  Future<void> init() async {
    try {
      await Firebase.initializeApp(); // reads android/app/google-services.json
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (_) => openInboxRequests.value++,
      );
      await _local
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_alertsChannel);
      _ready = true;
    } catch (e) {
      // The app still works without push (the inbox refreshes by polling)
      debugPrint('Push notifications disabled: $e');
    }
  }

  /// Call after login: ask permission, then send this phone's token to the server
  Future<void> register() async {
    if (!_ready) return;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(); // Android 13+ shows a prompt
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      if (!_listening) {
        _listening = true;
        FirebaseMessaging.onMessage.listen(_onForeground);
        FirebaseMessaging.onMessageOpenedApp.listen((_) => openInboxRequests.value++);
        messaging.onTokenRefresh.listen(_sendToken);
        final initial = await messaging.getInitialMessage(); // app opened by tapping a push
        if (initial != null) openInboxRequests.value++;
      }

      final token = await messaging.getToken();
      if (token != null) await _sendToken(token);
    } catch (e) {
      debugPrint('Could not register for push: $e');
    }
  }

  /// Call on logout, before the login token is cleared
  Future<void> unregister() async {
    try {
      await ApiClient.instance.dio
          .delete('/users/me/fcm-token')
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // Offline: the server also unlinks this phone when the next user logs in on it
    }
  }

  Future<void> _sendToken(String token) async {
    try {
      await ApiClient.instance.dio.put('/users/me/fcm-token', data: {'token': token});
    } catch (e) {
      debugPrint('Could not send push token: $e');
    }
  }

  // Android does not show pushes while the app is open, so show them ourselves
  void _onForeground(RemoteMessage message) {
    final n = message.notification;
    if (n != null) {
      _local.show(
        id: message.hashCode,
        title: n.title,
        body: n.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _alertsChannel.id,
            _alertsChannel.name,
            channelDescription: _alertsChannel.description,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    }
    _incoming.add(null);
  }
}