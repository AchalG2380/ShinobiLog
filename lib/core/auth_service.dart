import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'app_colors.dart';
import '../screens/main_shell.dart';
import '../screens/auth/login_screen.dart';

class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId: kIsWeb
        ? '1019280342237-ecd9cm1ucjib8p0re5ncnqpu19ssekgi.apps.googleusercontent.com'
        : null,
  );

  /// Reactive flag for local guest mode when auth fails or offline
  static final RxBool isLocalGuest = false.obs;

  /// Stream of auth state changes — used in main.dart StreamBuilder
  static Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Current signed-in user (nullable)
  static User? get currentUser => _auth.currentUser;

  /// Continue as Guest (tries Firebase Anonymous Auth first, falls back to local)
  static Future<void> continueAsGuest() async {
    try {
      await _auth.signInAnonymously();
    } catch (e) {
      // Fallback to local guest mode if Anonymous Auth is disabled or offline
      isLocalGuest.value = true;
    }
  }

  /// Sign in with Google account (or link if currently an anonymous guest)
  static Future<void> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return; // User cancelled

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final user = _auth.currentUser;
      if (user != null && user.isAnonymous) {
        await user.linkWithCredential(credential);
      } else {
        await _auth.signInWithCredential(credential);
      }

      isLocalGuest.value = false;
      Get.offAll(() => const MainShell());
    } catch (e) {
      Get.snackbar(
        'Sign-In Failed',
        e.toString(),
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.card.withValues(alpha: 0.9),
        colorText: Colors.white,
      );
    }
  }

  /// Sign out from Firebase + Google
  static Future<void> signOut() async {
    isLocalGuest.value = false;
    await _googleSignIn.signOut();
    await _auth.signOut();
    Get.offAll(() => const LoginScreen());
  }
}
