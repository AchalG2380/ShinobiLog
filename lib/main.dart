import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'core/auth_service.dart';
import 'core/notification_service.dart';
import 'core/controller_registry.dart';
import 'firebase_options.dart';
import 'screens/auth/login_screen.dart';
import 'core/app_colors.dart';
import 'core/app_strings.dart';
import 'screens/main_shell.dart';
import 'screens/onBoarding/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Enable Firestore offline persistence
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  // Initialize push notification service
  await NotificationService.initialize();
  await NotificationService.requestPermissions();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.seedColor,
        ),
        fontFamily: 'Inter',
      ),
      home: const AppRouter(),
    );
  }
}

/// Routes to Splash → then Login or Home based on Firebase auth state
class AppRouter extends StatelessWidget {
  const AppRouter({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // If local guest mode is active, navigate to MainShell
      if (AuthService.isLocalGuest.value) {
        registerAllControllers();
        return const MainShell();
      }

      return StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SplashScreen();
          }

          if (snapshot.hasData && snapshot.data != null) {
            registerAllControllers();
            return const MainShell();
          }

          // Signed out — clean up all controllers
          deleteAllControllers();
          return const LoginScreen();
        },
      );
    });
  }
}
