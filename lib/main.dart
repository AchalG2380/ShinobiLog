import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'core/ai_service.dart';
import 'core/auth_service.dart';
import 'core/notification_service.dart';
import 'core/controller_registry.dart';
import 'core/user_session.dart';
import 'firebase_options.dart';
import 'screens/auth/login_screen.dart';
import 'core/app_colors.dart';
import 'core/app_strings.dart';
import 'screens/main_shell.dart';
import 'screens/onBoarding/splash_screen.dart';
import 'screens/ui_preview_switcher.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Enable Firestore offline persistence
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  // Initialize per-device session ID (for offline guest fallback)
  await UserSession.initialize();

  // Load optional on-device Gemini API key
  await AiService.loadSavedKey();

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
      // TODO: Switch back to AppRouter() once Login & Journal shell are wired.
      home: const UiPreviewSwitcher(),
    );
  }
}

/// Routes to Splash → then Login or Home based on Firebase auth state.
/// Automatically re-registers controllers whenever the active UID changes so
/// no controller ever remains bound to a stale Firestore path.
class AppRouter extends StatefulWidget {
  const AppRouter({super.key});

  @override
  State<AppRouter> createState() => _AppRouterState();
}

class _AppRouterState extends State<AppRouter> {
  String? _activeUid;

  void _ensureControllersForUid(String uid) {
    if (_activeUid != uid) {
      if (_activeUid != null) {
        deleteAllControllers();
      }
      _activeUid = uid;
    }
    registerAllControllers();
  }

  void _clearControllers() {
    if (_activeUid != null) {
      deleteAllControllers();
      _activeUid = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // If local guest mode is active, bind controllers to the per-device guest ID
      if (AuthService.isLocalGuest.value) {
        _ensureControllersForUid(UserSession.uid);
        return MainShell(key: ValueKey(_activeUid));
      }

      return StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SplashScreen();
          }

          if (snapshot.hasData && snapshot.data != null) {
            _ensureControllersForUid(snapshot.data!.uid);
            return MainShell(key: ValueKey(_activeUid));
          }

          // Signed out — clean up all controllers
          _clearControllers();
          return const LoginScreen();
        },
      );
    });
  }
}
