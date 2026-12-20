import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/app_colors.dart';
import '../../data/controllers/journal_controller.dart';
import '../../data/models/journal_model.dart';
import '../shared/ai_bottom_sheet.dart';

class JournalEntryScreen extends StatefulWidget {
  final DateTime date;
  final JournalController controller;
  const JournalEntryScreen({super.key, required this.date, required this.controller});

  @override
  State<JournalEntryScreen> createState() => _JournalEntryScreenState();
}

class _JournalEntryScreenState extends State<JournalEntryScreen> {
  late TextEditingController _titleCtrl;
  late TextEditingController _bodyCtrl;
  String? _selectedMood;
  bool _showMoney = false;
  bool _isSaving = false;

  static const _moods = ['😊', '😔', '😤', '😴', '🥳', '😰', '🙏', '💪', '❤️', '🤔'];

  @override
  void initState() {
    super.initState();
    final existing = widget.controller.getEntryForDate(widget.date);
    _titleCtrl = TextEditingController(text: existing?.title ?? '');
    _bodyCtrl = TextEditingController(text: existing?.body ?? '');
    _selectedMood = existing?.mood;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    await widget.controller.saveEntry(
      date: widget.date,
      title: _titleCtrl.text.trim(),
      body: _bodyCtrl.text,
      mood: _selectedMood,
    );
    setState(() => _isSaving = false);
    Get.back();
  }

  String _formatDate(DateTime dt) {
    const months = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    const weekdays = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return '${weekdays[dt.weekday]}, ${dt.day} ${months[dt.month]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: Get.back,
        ),
        title: Text(
          _formatDate(widget.date),
          style: const TextStyle(color: Colors.white60, fontSize: 14),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome, color: Colors.purpleAccent),
            onPressed: () {
              final dateKey = JournalEntry.docIdFor(widget.date);
              final dayTxs = widget.controller.transactionsForDate(widget.date);
              final buf = StringBuffer()
                ..writeln('Open Journal Entry ($dateKey)')
                ..writeln('Mood: ${_selectedMood ?? "None"}')
                ..writeln('Title: ${_titleCtrl.text.trim().isEmpty ? "(untitled)" : _titleCtrl.text.trim()}')
                ..writeln('Content: ${_bodyCtrl.text.trim().isEmpty ? "(empty)" : _bodyCtrl.text.trim()}');
              if (dayTxs.isNotEmpty) {
                buf.writeln('Transactions on $dateKey:');
                for (final tx in dayTxs) {
                  buf.writeln('- ${tx.type} ₹${tx.amount.toStringAsFixed(0)} (${tx.category}${tx.note.isNotEmpty ? ": ${tx.note}" : ""})');
                }
              }
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => AiBottomSheet(
                  pageContext: 'Journal',
                  activeEntryContext: buf.toString(),
                  prefillPrompt:
                      "Help me write or expand today's journal entry. My day so far: ",
                ),
              );
            },
            tooltip: 'AI Writing Assistant',
          ),
          _isSaving
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        color: Colors.greenAccent, strokeWidth: 2),
                  ),
                )
              : IconButton(
                  icon: const Icon(Icons.check_rounded, color: Colors.greenAccent),
                  onPressed: _save,
                ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Mood picker ──────────────────────────────────────────────
            const Text(
              'How are you feeling?',
              style: TextStyle(color: Colors.white54, fontSize: 13),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 44,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _moods.length,
                itemBuilder: (_, i) {
                  final m = _moods[i];
                  final selected = _selectedMood == m;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedMood = selected ? null : m),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      margin: const EdgeInsets.only(right: 8),
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.primaryPurple.withValues(alpha: 0.3)
                            : AppColors.card,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected ? AppColors.primaryPurple : Colors.white12,
                        ),
                      ),
                      child: Center(child: Text(m, style: const TextStyle(fontSize: 22))),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            // ── Title ────────────────────────────────────────────────────
            TextField(
              controller: _titleCtrl,
              style: const TextStyle(
                  color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                hintText: "What's on your mind?",
                hintStyle: TextStyle(color: Colors.white24),
                border: InputBorder.none,
              ),
            ),
            const Divider(color: Colors.white12),

            // ── Body ─────────────────────────────────────────────────────
            TextField(
              controller: _bodyCtrl,
              style: const TextStyle(
                  color: Colors.white70, fontSize: 15, height: 1.6),
              maxLines: null,
              keyboardType: TextInputType.multiline,
              decoration: const InputDecoration(
                hintText: 'Write about your day...',
                hintStyle: TextStyle(color: Colors.white24),
                border: InputBorder.none,
              ),
            ),
            const SizedBox(height: 24),

            // ── Money Section ────────────────────────────────────────────
            GestureDetector(
              onTap: () => setState(() => _showMoney = !_showMoney),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.account_balance_wallet_outlined,
                        color: Colors.greenAccent, size: 20),
                    const SizedBox(width: 10),
                    const Text('Money Tracker',
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w600)),
                    const Spacer(),
                    Icon(
                      _showMoney
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      color: Colors.white38,
                    ),
                  ],
                ),
              ),
            ),
            if (_showMoney) ...[
              const SizedBox(height: 12),
              _MoneySection(
                  controller: widget.controller, date: widget.date),
            ],
            const SizedBox(height: 120),
          ],
        ),
      ),
    );
  }
}

// ── Money Section Widget ──────────────────────────────────────────────────────

class _MoneySection extends StatefulWidget {
  final JournalController controller;
  final DateTime date;
  const _MoneySection({required this.controller, required this.date});

  @override
  State<_MoneySection> createState() => _MoneySectionState();
}

class _MoneySectionState extends State<_MoneySection> {
  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final txs = widget.controller.transactionsForDate(widget.date);
      double income = 0, expense = 0, investment = 0;
      for (final t in txs) {
        if (t.type == 'income') income += t.amount;
        if (t.type == 'expense') expense += t.amount;
        if (t.type == 'investment') investment += t.amount;
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // AI Spending Analysis button
          GestureDetector(
            onTap: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => const AiBottomSheet(
                  pageContext: 'Money Tracker',
                  prefillPrompt:
                      "Analyze my spending this month and tell me where I'm overspending.",
                ),
              );
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Colors.teal, Color.fromRGBO(34, 139, 34, 1)],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white12),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome, color: Colors.white, size: 12),
                  SizedBox(width: 6),
                  Text(
                    'Analyze Spending with AI',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Summary row
          Row(
            children: [
              _MoneySummaryChip(label: 'In', amount: income, color: Colors.greenAccent),
              const SizedBox(width: 8),
              _MoneySummaryChip(label: 'Out', amount: expense, color: Colors.redAccent),
              const SizedBox(width: 8),
              _MoneySummaryChip(label: 'Inv', amount: investment, color: Colors.blueAccent),
            ],
          ),
          const SizedBox(height: 12),
          // Transactions
          ...txs.map((t) => _TransactionTile(
                tx: t,
                onDelete: () {
                  widget.controller.deleteTransaction(t.id);
                },
              )),
          const SizedBox(height: 8),
          // Add button
          GestureDetector(
            onTap: () => _showAddTx(context),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add, color: Colors.white54, size: 18),
                  SizedBox(width: 6),
                  Text('Add Transaction', style: TextStyle(color: Colors.white54)),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }

  void _showAddTx(BuildContext context) {
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final categoryCtrl = TextEditingController();
    String type = 'expense';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(builder: (ctx2, setModal) {
        return Container(
          padding: EdgeInsets.fromLTRB(
              16, 20, 16, MediaQuery.of(ctx2).viewInsets.bottom + 20),
          decoration: const BoxDecoration(
            color: Color.fromRGBO(30, 26, 78, 1),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Add Transaction',
                  style: TextStyle(
                      color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              // Type selector
              Row(
                children: ['income', 'expense', 'investment'].map((t) {
                  final colors = {
                    'income': Colors.greenAccent,
                    'expense': Colors.redAccent,
                    'investment': Colors.blueAccent,
                  };
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setModal(() => type = t),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: type == t
                              ? colors[t]!.withValues(alpha: 0.2)
                              : AppColors.card,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: type == t ? colors[t]! : Colors.white12,
                          ),
                        ),
                        child: Text(
                          t[0].toUpperCase() + t.substring(1),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: type == t ? colors[t]! : Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Amount (₹)',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: AppColors.card,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: categoryCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Category (e.g., Food, Transport)',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: AppColors.card,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: noteCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Note (optional)',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: AppColors.card,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    final amount = double.tryParse(amtCtrl.text);
                    if (amount == null || amount <= 0) return;
                    widget.controller.addTransaction(
                      amount: amount,
                      type: type,
                      category: categoryCtrl.text.trim(),
                      note: noteCtrl.text.trim(),
                      date: widget.date,
                    );
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Add'),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _MoneySummaryChip extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;
  const _MoneySummaryChip(
      {required this.label, required this.amount, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Text(label,
                style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text('₹${amount.toStringAsFixed(0)}',
                style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  final MoneyTransaction tx;
  final VoidCallback onDelete;
  const _TransactionTile({required this.tx, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final colors = {
      'income': Colors.greenAccent,
      'expense': Colors.redAccent,
      'investment': Colors.blueAccent,
    };
    final sign = tx.type == 'income' ? '+' : '−';
    final color = colors[tx.type] ?? Colors.white;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.category.isEmpty ? tx.type : tx.category,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
                if (tx.note.isNotEmpty)
                  Text(tx.note,
                      style:
                          const TextStyle(color: Colors.white38, fontSize: 11)),
              ],
            ),
          ),
          Text(
            '$sign ₹${tx.amount.toStringAsFixed(0)}',
            style: TextStyle(
                color: color, fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onDelete,
            child:
                const Icon(Icons.close, color: Colors.white24, size: 18),
          ),
        ],
      ),
    );
  }
}
