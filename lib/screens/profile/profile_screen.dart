import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/app_colors.dart';
import '../../core/app_strings.dart';
import '../../core/auth_service.dart';
import '../widgets/app_widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static const Color _bgColor = AppColors.background;
  static const Color _cardColor = AppColors.card;
  static const Color _accentColor = AppColors.accent;
  static const Color _borderColor = AppColors.border;

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final isGuest = AuthService.isLocalGuest.value || user == null || user.isAnonymous;

    final String displayName = isGuest ? AppStrings.guestUserName : (user.displayName ?? "User");
    final String email = isGuest ? AppStrings.guestUserEmail : (user.email ?? "");
    final String? photoUrl = isGuest ? null : user.photoURL;

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomScreenHeader(title: "Profile"),
              const SizedBox(height: 20),

              // ── User Info Card ─────────────────────────────────
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: _cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _borderColor),
                ),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 46,
                      backgroundColor: _accentColor.withValues(alpha: 0.3),
                      backgroundImage: photoUrl != null ? NetworkImage(photoUrl) : null,
                      child: photoUrl == null
                          ? const Icon(Icons.person, size: 48, color: Colors.white70)
                          : null,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      displayName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 14,
                      ),
                    ),
                    if (isGuest) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.orange.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 16),
                            SizedBox(width: 6),
                            Text(
                              AppStrings.guestSessionWarning,
                              style: TextStyle(color: AppColors.warning, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ]
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── Settings List ──────────────────────────────────
              const Text(
                AppStrings.accountOptions,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),

              if (isGuest) ...[
                _buildTile(
                  icon: Icons.login_rounded,
                  title: AppStrings.linkGoogleAccount,
                  subtitle: AppStrings.linkGoogleSubtitle,
                  iconColor: AppColors.success,
                  onTap: () => AuthService.signInWithGoogle(),
                ),
              ],

              _buildTile(
                icon: Icons.info_outline,
                title: AppStrings.aboutTitle,
                subtitle: AppStrings.aboutSubtitle,
                iconColor: Colors.blueAccent,
                onTap: () {
                  Get.dialog(
                    AlertDialog(
                      backgroundColor: _cardColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      title: const Text(AppStrings.appName, style: TextStyle(color: Colors.white)),
                      content: const Text(
                        AppStrings.aboutContent,
                        style: TextStyle(color: Colors.white70, height: 1.4),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Get.back(),
                          child: const Text(AppStrings.ok, style: TextStyle(color: Colors.purpleAccent)),
                        ),
                      ],
                    ),
                  );
                },
              ),

              _buildTile(
                icon: Icons.logout_rounded,
                title: isGuest ? AppStrings.exitGuestMode : AppStrings.signOut,
                subtitle: isGuest ? AppStrings.clearTemporaryLogs : AppStrings.disconnectAccount,
                iconColor: AppColors.error,
                onTap: () => AuthService.signOut(),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const BottomBar(),
    );
  }

  Widget _buildTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor.withValues(alpha: 0.5)),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: iconColor),
        ),
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text(subtitle, style: const TextStyle(color: Colors.white38, fontSize: 12)),
        trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white24, size: 14),
      ),
    );
  }
}
