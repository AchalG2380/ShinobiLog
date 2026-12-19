import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'app_colors.dart';
import 'auth_service.dart';

/// Centralizes active user ID resolution and consistent backend error reporting.
class UserSession {
  static const String _localGuestKey = 'local_guest_device_id';
  static String? _cachedLocalGuestId;

  /// Loads (or generates once) a per-device ID used only when offline guest
  /// fallback is active and Firebase Anonymous Auth is unavailable.
  static Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var id = prefs.getString(_localGuestKey);
      if (id == null || id.isEmpty) {
        id = 'local_${const Uuid().v4()}';
        await prefs.setString(_localGuestKey, id);
      }
      _cachedLocalGuestId = id;
    } catch (e) {
      debugPrint('UserSession init error: $e');
      _cachedLocalGuestId ??= 'local_${const Uuid().v4()}';
    }
  }

  /// Active UID for Firestore paths. Never falls back to a shared public ID.
  static String get uid {
    final user = FirebaseAuth.instance.currentUser;
    if (!AuthService.isLocalGuest.value && user != null) {
      return user.uid;
    }
    return _cachedLocalGuestId ??= 'local_${const Uuid().v4()}';
  }

  /// Logs a backend error and optionally surfaces a user-friendly snackbar.
  static void reportError(
    String operation,
    Object error, {
    bool showSnackbar = true,
  }) {
    debugPrint('Backend error [$operation]: $error');
    if (showSnackbar && Get.context != null && !Get.isSnackbarOpen) {
      Get.snackbar(
        'Sync Issue',
        'Could not $operation. Changes may retry when online.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.card.withValues(alpha: 0.95),
        colorText: Colors.white,
        duration: const Duration(seconds: 3),
      );
    }
  }
}
