import 'dart:io'; // Platform check panna thevai padum
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  // 👇 Singleton Pattern (Oru murai thaan create aagum)
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  // 👇 1. INITIALIZE FUNCTION (Setup)
  Future<void> initNotification() async {
    // Timezone Initializing
    tz.initializeTimeZones();

    // Android Settings
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    // iOS Settings
    const DarwinInitializationSettings initializationSettingsDarwin =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    // Combine Settings
    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsDarwin,
    );

    // 🔥 Initialize Plugin (Latest Version Syntax)
    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        // Notification click panna inga response varum
        print("🔔 Notification Clicked: ${response.payload}");
      },
    );

    // 🔥 Android 13+ Permission Request (Mukkiyam)
    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
          flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      await androidImplementation?.requestNotificationsPermission();
    }
  }

  // 👇 2. SHOW INSTANT NOTIFICATION
  Future<void> showNotification({
    required String title,
    required String body,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'stock_updates_channel', // Channel ID
      'Stock Updates', // Channel Name
      channelDescription: 'Notifications for stock changes',
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'ticker',
    );

    const NotificationDetails details =
        NotificationDetails(android: androidDetails);

    // 🔥 Fix: Positional Arguments for 'show'
    await flutterLocalNotificationsPlugin.show(
      DateTime.now().millisecond, // ID
      title, // Title
      body, // Body
      details, // Notification Details
    );
  }

  // 👇 3. SCHEDULE DAILY NOTIFICATION (Example: 7 AM)
  Future<void> scheduleDailyNotification() async {
    final now = tz.TZDateTime.now(tz.local);

    // Set time to 7:00 AM
    var scheduledDate =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, 7, 0);

    // Time mudinjiruntha, naalaiku set pannu
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'daily_reminder_channel',
      'Daily Reminders',
      channelDescription: 'Daily reminders to check expiry',
      importance: Importance.max,
      priority: Priority.high,
    );

    const NotificationDetails details =
        NotificationDetails(android: androidDetails);

    // 🔥 Fix: Positional Arguments for 'zonedSchedule'
    await flutterLocalNotificationsPlugin.zonedSchedule(
      0, // ID
      'Good Morning Chef! 👨‍🍳', // Title
      'Check your inventory for expiring items.', // Body
      scheduledDate, // Scheduled Time
      details, // Notification Details

      // Ithu rendum Named Parameters ah irukanum
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time, // Daily repeat aaga
    );

    print("✅ Daily Notification set for: $scheduledDate");
  }
}
