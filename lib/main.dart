import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'core/auth_service.dart';
import 'data/controllers/task_controller.dart';
import 'firebase_options.dart';
import 'screens/auth/login_screen.dart';
import 'core/app_colors.dart';
import 'core/app_strings.dart';
import 'screens/home/home_screen.dart';
import 'screens/onBoarding/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Enable Firestore offline persistence (works like Hive, queues writes)
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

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
      // If local guest mode is active, directly navigate to HomeScreen
      if (AuthService.isLocalGuest.value) {
        if (!Get.isRegistered<TaskController>()) {
          Get.put(TaskController());
        }
        return const HomeScreen();
      }

      return StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          // Still connecting to Firebase
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SplashScreen();
          }

          // User is signed in (Google or Anonymous) → register TaskController exactly once
          if (snapshot.hasData && snapshot.data != null) {
            if (!Get.isRegistered<TaskController>()) {
              Get.put(TaskController());
            }
            return const HomeScreen();
          }

          // User signed out → remove controller so it re-initialises on next login
          if (Get.isRegistered<TaskController>()) {
            Get.delete<TaskController>(force: true);
          }

          // Not signed in → Login
          return const LoginScreen();
        },
      );
    });
  }
}
