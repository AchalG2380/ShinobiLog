import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/ai_service.dart';
import '../../core/app_colors.dart';
import '../../core/auth_service.dart';
import '../../data/controllers/ai_controller.dart';
import '../../data/controllers/news_controller.dart';
import '../../data/controllers/quote_controller.dart';
import '../widgets/app_widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final isGuest = AuthService.isLocalGuest.value || user == null || user.isAnonymous;

    final aiCtrl = Get.find<AiController>();
    final newsCtrl = Get.find<NewsController>();
    final quoteCtrl = Get.find<QuoteController>();

    final List<Map<String, dynamic>> catalogues = [
      {'key': 'inspirational', 'label': 'Inspiring Quotes', 'icon': Icons.star_outline},
      {'key': 'ceo', 'label': 'Business & CEO', 'icon': Icons.business_center_outlined},
      {'key': 'wisdom', 'label': 'Deep Wisdom', 'icon': Icons.lightbulb_outline},
      {'key': 'success', 'label': 'Success Motivation', 'icon': Icons.emoji_events_outlined},
      {'key': 'anime', 'label': 'Anime Quotes', 'icon': Icons.bolt_outlined},
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              const CustomScreenHeader(title: 'Settings'),
              const SizedBox(height: 20),

              // ── ACCOUNT SECTION ─────────────────────────────────────
              _buildSectionTitle('Account & Sync'),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: AppColors.accent.withValues(alpha: 0.3),
                          backgroundImage: (!isGuest && user.photoURL != null)
                              ? NetworkImage(user.photoURL!)
                              : null,
                          child: (isGuest || user.photoURL == null)
                              ? const Icon(Icons.person, size: 30, color: Colors.white70)
                              : null,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isGuest ? 'Guest User' : (user.displayName ?? 'User'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isGuest ? 'Local storage only' : (user.email ?? ''),
                                style: const TextStyle(
                                  color: Colors.white38,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Divider(color: Colors.white.withValues(alpha: 0.08), height: 1),
                    const SizedBox(height: 14),
                    isGuest
                        ? SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => AuthService.signInWithGoogle(),
                              icon: const Icon(Icons.login_rounded, size: 18),
                              label: const Text('Link Google Account'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.accent,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          )
                        : SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => AuthService.signOut(),
                              icon: const Icon(Icons.logout_rounded, size: 18),
                              label: const Text('Sign Out'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.redAccent,
                                side: const BorderSide(color: Colors.redAccent),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── AI CONTEXT PERMISSIONS SECTION ───────────────────────
              _buildSectionTitle('AI Assistant Access'),
              const SizedBox(height: 8),
              Material(
                color: AppColors.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Colors.white12),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                  children: [
                    Obx(() => _buildSwitchTile(
                          icon: Icons.checklist_rtl_rounded,
                          title: 'Allow AI to read habits',
                          subtitle: 'Provides habit streaks & stats as AI context',
                          value: aiCtrl.aiCanReadHabits.value,
                          onChanged: (v) => aiCtrl.setPermission('habits', v),
                        )),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14),
                      child: Divider(color: Colors.white12, height: 1),
                    ),
                    Obx(() => _buildSwitchTile(
                          icon: Icons.book_outlined,
                          title: 'Allow AI to read journal',
                          subtitle: 'Provides recent diary logs as AI context',
                          value: aiCtrl.aiCanReadJournal.value,
                          onChanged: (v) => aiCtrl.setPermission('journal', v),
                        )),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14),
                      child: Divider(color: Colors.white12, height: 1),
                    ),
                    Obx(() => _buildSwitchTile(
                          icon: Icons.folder_copy_outlined,
                          title: 'Allow AI to read notes',
                          subtitle: 'Provides recent notes text as AI context',
                          value: aiCtrl.aiCanReadNotes.value,
                          onChanged: (v) => aiCtrl.setPermission('notes', v),
                        )),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14),
                      child: Divider(color: Colors.white12, height: 1),
                    ),
                    Obx(() => _buildSwitchTile(
                          icon: Icons.table_chart_outlined,
                          title: 'Allow AI to read trackers',
                          subtitle: 'Provides custom tracker logs as AI context',
                          value: aiCtrl.aiCanReadTrackers.value,
                          onChanged: (v) => aiCtrl.setPermission('trackers', v),
                        )),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14),
                      child: Divider(color: Colors.white12, height: 1),
                    ),
                    Obx(() => _buildSwitchTile(
                          icon: Icons.account_balance_wallet_outlined,
                          title: 'Allow AI to read money',
                          subtitle: 'Provides monthly totals & recent transactions',
                          value: aiCtrl.aiCanReadMoney.value,
                          onChanged: (v) => aiCtrl.setPermission('money', v),
                        )),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14),
                      child: Divider(color: Colors.white12, height: 1),
                    ),
                    Obx(() => _buildSwitchTile(
                          icon: Icons.monitor_weight_outlined,
                          title: 'Allow AI to read body metrics',
                          subtitle: 'Provides weight/height logs & 90-day trend',
                          value: aiCtrl.aiCanReadMetrics.value,
                          onChanged: (v) => aiCtrl.setPermission('metrics', v),
                        )),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14),
                      child: Divider(color: Colors.white12, height: 1),
                    ),
                    Obx(() => _buildSwitchTile(
                          icon: Icons.notifications_active_outlined,
                          title: 'Allow AI to read reminders',
                          subtitle: 'Provides upcoming reminders as AI context',
                          value: aiCtrl.aiCanReadReminders.value,
                          onChanged: (v) => aiCtrl.setPermission('reminders', v),
                        )),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14),
                      child: Divider(color: Colors.white12, height: 1),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(14, 14, 14, 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'AI ACTIONS (WRITE ACCESS)',
                          style: TextStyle(
                            color: Colors.amberAccent,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                    ),
                    Obx(() => _buildSwitchTile(
                          icon: Icons.bolt_rounded,
                          title: 'Allow AI to do stuff in the app',
                          subtitle: 'Create, log, update & complete tasks, notes, journal, money, reminders, metrics & revisions (never deletes)',
                          value: aiCtrl.aiCanPerformActions.value,
                          onChanged: (v) => aiCtrl.setPermission('actions', v),
                        )),
                    Obx(() => _buildSwitchTile(
                          icon: Icons.verified_user_outlined,
                          title: 'Ask before applying changes',
                          subtitle: 'Shows Confirm / Dismiss preview for AI actions',
                          value: aiCtrl.aiConfirmActions.value,
                          onChanged: (v) => aiCtrl.setPermission('confirm_actions', v),
                        )),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14),
                      child: Divider(color: Colors.white12, height: 1),
                    ),
                    Obx(() {
                      final active = aiCtrl.configured.value;
                      final sourceText = AiService.hasProxy
                          ? 'Managed via server proxy'
                          : AiService.hasBuildKey
                              ? 'Configured at build time'
                              : AiService.hasSavedKey
                                  ? 'Saved on this device'
                                  : 'Tap to add your Gemini API key';
                      return ListTile(
                        leading: Icon(
                          Icons.vpn_key_outlined,
                          color: active ? Colors.greenAccent : Colors.orangeAccent,
                        ),
                        title: const Text(
                          'Gemini API Key',
                          style: TextStyle(color: Colors.white, fontSize: 14),
                        ),
                        subtitle: Text(
                          sourceText,
                          style: const TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                        trailing: (AiService.hasProxy || AiService.hasBuildKey)
                            ? const Icon(Icons.verified_outlined, color: Colors.greenAccent, size: 18)
                            : const Icon(Icons.chevron_right, color: Colors.white38),
                        onTap: (AiService.hasProxy || AiService.hasBuildKey)
                            ? null
                            : () => _showApiKeyDialog(context, aiCtrl),
                      );
                    }),
                  ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // ── NEWS FEED PREFERENCES SECTION ───────────────────────
              _buildSectionTitle('News Topics'),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Select categories to load on your home board news brief:',
                      style: TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                    const SizedBox(height: 14),
                    Obx(() {
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: NewsController.availableTopics.map((topic) {
                          final isSelected = newsCtrl.selectedTopics.contains(topic);
                          return FilterChip(
                            label: Text(topic),
                            selected: isSelected,
                            onSelected: (selected) {
                              final List<String> current = List.from(newsCtrl.selectedTopics);
                              if (selected) {
                                if (!current.contains(topic)) current.add(topic);
                              } else {
                                if (current.length > 1) {
                                  current.remove(topic);
                                } else {
                                  Get.snackbar(
                                    'Topic Required',
                                    'You must select at least one news topic.',
                                    backgroundColor: AppColors.card,
                                    colorText: Colors.white,
                                    snackPosition: SnackPosition.BOTTOM,
                                  );
                                  return;
                                }
                              }
                              newsCtrl.saveTopics(current);
                            },
                            selectedColor: AppColors.accent.withValues(alpha: 0.3),
                            checkmarkColor: AppColors.primaryPurple,
                            backgroundColor: Colors.white.withValues(alpha: 0.05),
                            labelStyle: TextStyle(
                              color: isSelected ? Colors.white : Colors.white60,
                              fontSize: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(
                                color: isSelected ? AppColors.primaryPurple : Colors.white12,
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    }),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(color: Colors.white12, height: 1),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'News Region',
                          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                        Obx(() => DropdownButton<String>(
                              value: newsCtrl.selectedRegion.value,
                              dropdownColor: AppColors.card,
                              underline: const SizedBox.shrink(),
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              items: NewsController.availableRegions.entries
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e.key,
                                      child: Text(e.value['label']!),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (code) {
                                if (code != null) newsCtrl.saveRegion(code);
                              },
                            )),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── MOTIVATION CATALOGUE ────────────────────────────────
              _buildSectionTitle('Motivation Feed'),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Quote Theme',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Obx(() {
                      final selected = quoteCtrl.selectedCatalogue.value;
                      return DropdownButton<String>(
                        value: selected,
                        dropdownColor: const Color.fromRGBO(30, 26, 78, 1),
                        underline: const SizedBox(),
                        icon: const Icon(Icons.arrow_drop_down, color: Colors.purpleAccent),
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        items: catalogues.map((c) {
                          return DropdownMenuItem<String>(
                            value: c['key'] as String,
                            child: Row(
                              children: [
                                Icon(c['icon'] as IconData, size: 16, color: Colors.white54),
                                const SizedBox(width: 8),
                                Text(c['label'] as String),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (v) {
                          if (v != null) quoteCtrl.setCatalogue(v);
                        },
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 120),
            ],
          ),
        ),
      ),
    );
  }

  void _showApiKeyDialog(BuildContext context, AiController aiCtrl) {
    final keyCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Gemini API Key', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Stored locally on this device only. Leave empty and save to clear.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: keyCtrl,
              obscureText: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'AIzaSy...',
                hintStyle: const TextStyle(color: Colors.white24),
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (AiService.hasSavedKey)
            TextButton(
              onPressed: () async {
                await aiCtrl.clearApiKey();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Clear', style: TextStyle(color: Colors.redAccent)),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () async {
              await aiCtrl.saveApiKey(keyCtrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save', style: TextStyle(color: AppColors.primaryPurple)),
          ),
        ],
      ),
    ).whenComplete(keyCtrl.dispose);
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: Colors.white70,
        fontSize: 14,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SwitchListTile(
        secondary: Icon(icon, color: Colors.purpleAccent, size: 22),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(
            color: Colors.white38,
            fontSize: 11,
          ),
        ),
        value: value,
        onChanged: onChanged,
        activeTrackColor: AppColors.primaryPurple,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      ),
    );
  }
}
