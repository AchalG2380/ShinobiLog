import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/app_colors.dart';
import '../../data/controllers/quote_controller.dart';
import '../../data/models/quote_model.dart';

class MotivationScreen extends StatelessWidget {
  const MotivationScreen({super.key});

  static const List<Map<String, dynamic>> _catalogues = [
    {'key': 'inspirational', 'label': '✨ Inspiring', 'icon': Icons.star_outline},
    {'key': 'ceo', 'label': '💼 CEO', 'icon': Icons.business_center_outlined},
    {'key': 'wisdom', 'label': '🧠 Wisdom', 'icon': Icons.lightbulb_outline},
    {'key': 'success', 'label': '🏆 Success', 'icon': Icons.emoji_events_outlined},
    {'key': 'anime', 'label': '⚡ Anime', 'icon': Icons.bolt_outlined},
  ];

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<QuoteController>();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Obx(() {
          return RefreshIndicator(
            onRefresh: controller.fetchNewQuote,
            color: AppColors.primaryPurple,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),
                  _Header(controller: controller, catalogues: _catalogues),
                  const SizedBox(height: 20),

                  // ── Pinned quotes ──────────────────────────────────────
                  if (controller.pinnedQuotes.isNotEmpty) ...[
                    _SectionLabel(label: '📌 Pinned Quotes'),
                    const SizedBox(height: 10),
                    ...controller.pinnedQuotes.map(
                      (q) => _QuoteCard(
                        quote: q,
                        isPinned: true,
                        onPin: () => controller.unpinQuote(q.id),
                        showPinLabel: true,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // ── Today's quote ──────────────────────────────────────
                  _SectionLabel(label: '💡 Today\'s Quote'),
                  const SizedBox(height: 10),
                  if (controller.isLoading.value)
                    const _QuoteShimmer()
                  else if (controller.currentQuote.value != null)
                    _QuoteCard(
                      quote: controller.currentQuote.value!,
                      isPinned: controller.isCurrentPinned(),
                      onPin: controller.pinCurrentQuote,
                      actions: Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: controller.fetchNewQuote,
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('New Quote'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.card,
                              foregroundColor: Colors.white70,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton.icon(
                            onPressed: controller.isCurrentPinned()
                                ? null
                                : controller.pinCurrentQuote,
                            icon: Icon(
                              controller.isCurrentPinned()
                                  ? Icons.push_pin
                                  : Icons.push_pin_outlined,
                              size: 16,
                            ),
                            label: Text(
                              controller.isCurrentPinned() ? 'Pinned' : 'Pin',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.accent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // ── Recent quotes ──────────────────────────────────────
                  if (controller.recentQuotes.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _SectionLabel(label: '🕐 Recent'),
                    const SizedBox(height: 10),
                    ...controller.recentQuotes.map(
                      (q) => _QuoteCard(
                        quote: q,
                        isPinned: controller.pinnedQuotes.any((p) => p.id == q.id),
                        onPin: () {
                          if (controller.pinnedQuotes.any((p) => p.id == q.id)) {
                            controller.unpinQuote(q.id);
                          } else {
                            controller.pinQuote(q);
                          }
                        },
                        compact: true,
                      ),
                    ),
                  ],

                  const SizedBox(height: 120),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ── Sub-widgets ──────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  final QuoteController controller;
  final List<Map<String, dynamic>> catalogues;
  const _Header({required this.controller, required this.catalogues});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            if (Navigator.canPop(context)) ...[
              IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Get.back(),
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.only(right: 12),
              ),
            ],
            const Text(
              'Motivation',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        PopupMenuButton<String>(
          color: const Color.fromRGBO(37, 32, 91, 1),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          onSelected: controller.setCatalogue,
          itemBuilder: (_) => catalogues
              .map((c) => PopupMenuItem<String>(
                    value: c['key'] as String,
                    child: Row(
                      children: [
                        Icon(c['icon'] as IconData,
                            color: Colors.white70, size: 18),
                        const SizedBox(width: 8),
                        Text(c['label'] as String,
                            style: const TextStyle(color: Colors.white70)),
                        if (controller.selectedCatalogue.value == c['key']) ...[
                          const Spacer(),
                          const Icon(Icons.check, color: Colors.purpleAccent, size: 16),
                        ],
                      ],
                    ),
                  ))
              .toList(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              children: [
                const Icon(Icons.tune_rounded, color: Colors.white54, size: 18),
                const SizedBox(width: 6),
                Obx(() => Text(
                      catalogues
                          .firstWhere((c) =>
                              c['key'] == controller.selectedCatalogue.value,
                              orElse: () => catalogues.first)['label'] as String,
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    )),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) => Text(
        label,
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      );
}

class _QuoteCard extends StatelessWidget {
  final QuoteModel quote;
  final bool isPinned;
  final VoidCallback onPin;
  final Widget? actions;
  final bool compact;
  final bool showPinLabel;

  const _QuoteCard({
    required this.quote,
    required this.isPinned,
    required this.onPin,
    this.actions,
    this.compact = false,
    this.showPinLabel = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: compact
              ? [
                  const Color.fromRGBO(37, 32, 91, 1),
                  const Color.fromRGBO(30, 26, 78, 1),
                ]
              : [
                  const Color.fromRGBO(58, 18, 144, 1),
                  const Color.fromRGBO(93, 19, 153, 0.8),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPinned ? AppColors.primaryPurple : Colors.white12,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showPinLabel)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.push_pin, color: Colors.purpleAccent, size: 14),
                        const SizedBox(width: 4),
                        const Text(
                          'Pinned',
                          style: TextStyle(color: Colors.purpleAccent, fontSize: 11),
                        ),
                        const Spacer(),
                        GestureDetector(
                          onTap: onPin,
                          child: const Icon(Icons.close, color: Colors.white38, size: 18),
                        ),
                      ],
                    ),
                  ),
                Text(
                  '"${quote.content}"',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: compact ? 13 : 16,
                    fontStyle: FontStyle.italic,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '— ${quote.author}',
                  style: const TextStyle(color: Colors.white60, fontSize: 13),
                ),
                if (actions != null) ...[
                  const SizedBox(height: 14),
                  actions!,
                ],
              ],
            ),
          ),
          if (compact) ...[
            const SizedBox(width: 12),
            GestureDetector(
              onTap: onPin,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                  color: isPinned ? Colors.purpleAccent : Colors.white30,
                  size: 18,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuoteShimmer extends StatelessWidget {
  const _QuoteShimmer();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 140,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Center(
        child: CircularProgressIndicator(color: Colors.purpleAccent),
      ),
    );
  }
}
