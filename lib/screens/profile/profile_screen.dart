import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/auth_service.dart';
import '../widgets/app_widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static const Color _bgColor = Color.fromRGBO(10, 9, 67, 1);
  static const Color _cardColor = Color.fromRGBO(37, 32, 91, 1);
  static const Color _accentColor = Color.fromRGBO(93, 19, 153, 1);
  static const Color _borderColor = Color.fromRGBO(156, 93, 227, 0.4);

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final isGuest = AuthService.isLocalGuest.value || user == null || user.isAnonymous;

    final String displayName = isGuest ? "Guest User" : (user.displayName ?? "User");
    final String email = isGuest ? "Local storage only" : (user.email ?? "");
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
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 16),
                            SizedBox(width: 6),
                            Text(
                              "Unsaved guest session",
                              style: TextStyle(color: Colors.orange, fontSize: 12, fontWeight: FontWeight.bold),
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
                "Account Options",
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
                  title: "Link Google Account",
                  subtitle: "Sync habits across devices",
                  iconColor: Colors.greenAccent,
                  onTap: () => AuthService.signInWithGoogle(),
                ),
              ],

              _buildTile(
                icon: Icons.info_outline,
                title: "About ShinobiLog",
                subtitle: "Version 1.0.0",
                iconColor: Colors.blueAccent,
                onTap: () {
                  Get.dialog(
                    AlertDialog(
                      backgroundColor: _cardColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      title: const Text("ShinobiLog", style: TextStyle(color: Colors.white)),
                      content: const Text(
                        "Become unstoppable by building daily consistency. Track checkboxes, counters, and view progress charts offline or sync to the cloud.",
                        style: TextStyle(color: Colors.white70, height: 1.4),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Get.back(),
                          child: const Text("OK", style: TextStyle(color: Colors.purpleAccent)),
                        ),
                      ],
                    ),
                  );
                },
              ),

              _buildTile(
                icon: Icons.logout_rounded,
                title: isGuest ? "Exit Guest Mode" : "Sign Out",
                subtitle: isGuest ? "Clear temporary logs" : "Disconnect account",
                iconColor: Colors.redAccent,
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
