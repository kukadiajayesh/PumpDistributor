import 'dart:async';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../firebase_options.dart';

/// Top-level background message handler required by FirebaseMessaging.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) return;
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  debugPrint('NotificationService: Handling background message: ${message.messageId}');
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  FirebaseMessaging get _fcm => FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'high_importance_channel',
    'High Importance Notifications',
    description: 'This channel is used for important notifications.',
    importance: Importance.max,
  );

  bool _initialized = false;
  void Function(String? payload)? _onNotificationClick;

  /// Initializes push notification handlers, requests permissions, and sets up
  /// local notification channels for foreground presentation.
  Future<void> initialize({
    void Function(String? payload)? onNotificationClick,
  }) async {
    if (_initialized) {
      if (onNotificationClick != null) _onNotificationClick = onNotificationClick;
      return;
    }
    _onNotificationClick = onNotificationClick;

    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      _initialized = true;
      return;
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }

      // Register background handler
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

      // Request permissions (iOS and Android 13+)
      final settings = await _fcm.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      debugPrint('NotificationService: Permission status: ${settings.authorizationStatus}');

      // Enable foreground notification presentation on iOS/macOS
      await _fcm.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // Initialize local notifications for Android foreground heads-up banners
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const initSettings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      );

      await _localNotifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (response) {
          _handleClick(response.payload);
        },
      );

      // Create Android Notification Channel
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_channel);

      // Foreground message listener
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        debugPrint('NotificationService: Received foreground message: ${message.notification?.title}');
        final notification = message.notification;
        final android = message.notification?.android;

        if (notification != null && !kIsWeb) {
          _localNotifications.show(
            notification.hashCode,
            notification.title,
            notification.body,
            NotificationDetails(
              android: AndroidNotificationDetails(
                _channel.id,
                _channel.name,
                channelDescription: _channel.description,
                importance: Importance.max,
                priority: Priority.high,
                icon: android?.smallIcon ?? '@mipmap/ic_launcher',
              ),
              iOS: const DarwinNotificationDetails(
                presentAlert: true,
                presentBadge: true,
                presentSound: true,
              ),
              macOS: const DarwinNotificationDetails(
                presentAlert: true,
                presentBadge: true,
                presentSound: true,
              ),
            ),
            payload: message.data['route'] ?? message.data['screen'],
          );
        }
      });

      // App opened from background notification tap
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        debugPrint('NotificationService: App opened from notification: ${message.data}');
        final payload = message.data['route'] ?? message.data['screen'];
        _handleClick(payload);
      });

      // App launched directly from terminated state notification
      final initialMessage = await _fcm.getInitialMessage();
      if (initialMessage != null) {
        debugPrint('NotificationService: App launched from initial message: ${initialMessage.data}');
        final payload =
            initialMessage.data['route'] ?? initialMessage.data['screen'];
        _handleClick(payload);
      }

      _initialized = true;
    } catch (e, st) {
      debugPrint('NotificationService: Failed to initialize notifications: $e\n$st');
    }
  }

  void _handleClick(String? payload) {
    if (_onNotificationClick != null) {
      _onNotificationClick!(payload);
    }
  }

  /// Retrieves the current device FCM token.
  Future<String?> getToken() async {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return 'test-token';
    }
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      return await _fcm.getToken();
    } catch (e) {
      debugPrint('NotificationService: Error getting FCM token: $e');
      return null;
    }
  }

  /// Stream of FCM token refreshes. FCM rotates a token on app restore,
  /// reinstall and long inactivity, and the old one stops delivering the
  /// moment it does.
  ///
  /// Guarded the same way [getToken] is: under `flutter test` there is no
  /// platform channel behind `FirebaseMessaging.instance`, and reaching for
  /// one throws rather than returning an inert stream.
  Stream<String> get onTokenRefresh {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return const Stream<String>.empty();
    }
    try {
      return _fcm.onTokenRefresh;
    } catch (e) {
      debugPrint('NotificationService: token refresh unavailable: $e');
      return const Stream<String>.empty();
    }
  }
}
