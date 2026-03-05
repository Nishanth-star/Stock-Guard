import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

// 👇 Project Imports
import 'notification_service.dart';
import 'theme_manager.dart';
import 'home_page.dart';
import 'login_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Firebase Start (Safety Check)
  try {
    await Firebase.initializeApp();
    print("✅ Firebase Connected");
  } catch (e) {
    print("❌ Firebase Error: $e");
  }

  // 2. Notification Start (Safety Check)
  try {
    // Note: Namma service file la name 'initNotification' nu vechu irukom
    await NotificationService().initNotification();
    print("✅ Notification Initialized");

    // 👇 Daily 7 AM Reminder Set Panrom
    await NotificationService().scheduleDailyNotification();
    print("✅ Notification Scheduled");
  } catch (e) {
    print("❌ Notification Error: $e");
  }

  // 3. App Run (Ithu kandippa nadakkum)
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: themeNotifier,
      builder: (context, isDark, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Stock Chef',

          // ☀️ LIGHT THEME
          theme: ThemeData(
            brightness: Brightness.light,
            scaffoldBackgroundColor: const Color(0xFFEFF3F6),
            colorScheme:
                ColorScheme.fromSwatch(primarySwatch: Colors.teal).copyWith(
              brightness: Brightness.light,
              surface: const Color(0xFFEFF3F6),
            ),
            appBarTheme: const AppBarTheme(
              backgroundColor: Color(0xFFEFF3F6),
              foregroundColor: Colors.black,
            ),
            useMaterial3: true,
          ),

          // 🌑 DARK THEME
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            scaffoldBackgroundColor: const Color(0xFF121212),
            colorScheme:
                ColorScheme.fromSwatch(primarySwatch: Colors.teal).copyWith(
              brightness: Brightness.dark,
              surface: const Color(0xFF121212),
            ),
            appBarTheme: const AppBarTheme(
              backgroundColor: Color(0xFF121212),
              foregroundColor: Colors.white,
            ),
            useMaterial3: true,
          ),

          // Control Switch
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,

          // Check Login Status
          home: StreamBuilder<User?>(
            stream: FirebaseAuth.instance.authStateChanges(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                    body: Center(child: CircularProgressIndicator()));
              }

              if (snapshot.hasData) {
                return const HomePage();
              }
              return const LoginPage();
            },
          ),
        );
      },
    );
  }
}
