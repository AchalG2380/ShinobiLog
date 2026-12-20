import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../core/app_colors.dart';
import '../../data/controllers/ai_controller.dart';

/// Chat-style AI bottom sheet.
/// [prefillPrompt] — optional pre-filled prompt (from page-specific AI buttons).
/// [pageContext] — name of the current page for the AI system prompt.
/// [skipTrackerContext] — set true when the tracker data is already embedded in [prefillPrompt].
/// [activeEntryContext] — optional snapshot of the item currently open on screen
///   (e.g. an open journal entry) so the AI sees live/unsaved details directly.
/// [autoSend] — optionally send [prefillPrompt] immediately when opening if configured.
class AiBottomSheet extends StatefulWidget {
  final String? prefillPrompt;
  final String pageContext;
  final bool skipTrackerContext;
  final String? activeEntryContext;
  final bool autoSend;

  const AiBottomSheet({
    super.key,
    this.prefillPrompt,
    required this.pageContext,
    this.skipTrackerContext = false,
    this.activeEntryContext,
    this.autoSend = false,
  });

  @override
  State<AiBottomSheet> createState() => _AiBottomSheetState();
}

class _AiBottomSheetState extends State<AiBottomSheet> {
  late TextEditingController _inputCtrl;
  late AiController _aiCtrl;
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _aiCtrl = Get.find<AiController>();
    _aiCtrl.setContext(widget.pageContext);
    _inputCtrl = TextEditingController(text: widget.prefillPrompt ?? '');

    if (widget.autoSend &&
        (widget.prefillPrompt?.trim().isNotEmpty ?? false) &&
        _aiCtrl.configured.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _send();
      });
    }
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();
    await _aiCtrl.sendMessage(
      text,
      skipTrackerContext: widget.skipTrackerContext,
      activeEntryContext: widget.activeEntryContext,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.80,
      decoration: const BoxDecoration(
        color: Color.fromRGBO(22, 18, 72, 1),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: Colors.white12)),
      ),
      child: Column(
        children: [
          // ── Header ────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 8, 0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF5D13A3), Color(0xFF9C5DE3)],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text('AI',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      )),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'AI Assistant',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_sweep_outlined,
                      color: Colors.white38, size: 22),
                  onPressed: _aiCtrl.clearChat,
                  tooltip: 'Clear chat',
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white38),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // ── Active context chips (tap to toggle AI access) ────────────
          const SizedBox(height: 10),
          SizedBox(
            height: 30,
            child: Obx(() => ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _ContextChip(
                      label: 'Habits',
                      enabled: _aiCtrl.aiCanReadHabits.value,
                      onTap: () => _aiCtrl.setPermission(
                          'habits', !_aiCtrl.aiCanReadHabits.value),
                    ),
                    _ContextChip(
                      label: 'Journal',
                      enabled: _aiCtrl.aiCanReadJournal.value,
                      onTap: () => _aiCtrl.setPermission(
                          'journal', !_aiCtrl.aiCanReadJournal.value),
                    ),
                    _ContextChip(
                      label: 'Money',
                      enabled: _aiCtrl.aiCanReadMoney.value,
                      onTap: () => _aiCtrl.setPermission(
                          'money', !_aiCtrl.aiCanReadMoney.value),
                    ),
                    _ContextChip(
                      label: 'Notes',
                      enabled: _aiCtrl.aiCanReadNotes.value,
                      onTap: () => _aiCtrl.setPermission(
                          'notes', !_aiCtrl.aiCanReadNotes.value),
                    ),
                    _ContextChip(
                      label: 'Trackers',
                      enabled: _aiCtrl.aiCanReadTrackers.value,
                      onTap: () => _aiCtrl.setPermission(
                          'trackers', !_aiCtrl.aiCanReadTrackers.value),
                    ),
                    _ContextChip(
                      label: 'Metrics',
                      enabled: _aiCtrl.aiCanReadMetrics.value,
                      onTap: () => _aiCtrl.setPermission(
                          'metrics', !_aiCtrl.aiCanReadMetrics.value),
                    ),
                    _ContextChip(
                      label: 'Reminders',
                      enabled: _aiCtrl.aiCanReadReminders.value,
                      onTap: () => _aiCtrl.setPermission(
                          'reminders', !_aiCtrl.aiCanReadReminders.value),
                    ),
                  ],
                )),
          ),
          const Divider(color: Colors.white12, height: 14),

          // ── Messages ──────────────────────────────────────────────────
          Expanded(
            child: Obx(() {
              if (!_aiCtrl.configured.value && _aiCtrl.messages.isEmpty) {
                return _ApiKeySetupState(
                  onSaved: () => setState(() {}),
                  aiCtrl: _aiCtrl,
                );
              }
              if (_aiCtrl.messages.isEmpty) {
                return _WelcomeState();
              }
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_scrollCtrl.hasClients) {
                  _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
                }
              });
              return ListView.builder(
                controller: _scrollCtrl,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                itemCount: _aiCtrl.messages.length +
                    (_aiCtrl.isThinking.value ? 1 : 0),
                itemBuilder: (_, i) {
                  if (i == _aiCtrl.messages.length) {
                    return const _TypingIndicator();
                  }
                  final msg = _aiCtrl.messages[i];
                  return _MessageBubble(
                    content: msg.content,
                    isUser: msg.role == 'user',
                    isError: msg.isError,
                    usedSources: msg.usedSources,
                  );
                },
              );
            }),
          ),

          // ── Input ─────────────────────────────────────────────────────
          Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              MediaQuery.of(context).viewInsets.bottom + 12,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    style: const TextStyle(color: Colors.white),
                    maxLines: 3,
                    minLines: 1,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: 'Ask anything...',
                      hintStyle: const TextStyle(color: Colors.white24),
                      filled: true,
                      fillColor: AppColors.card,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Obx(() => GestureDetector(
                      onTap: _aiCtrl.isThinking.value ? null : _send,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF5D13A3), Color(0xFF9C5DE3)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: _aiCtrl.isThinking.value
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2),
                              )
                            : const Icon(Icons.send_rounded,
                                color: Colors.white, size: 20),
                      ),
                    )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContextChip extends StatelessWidget {
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  const _ContextChip({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: enabled
              ? AppColors.primaryPurple.withValues(alpha: 0.28)
              : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: enabled ? AppColors.primaryPurple : Colors.white12,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              enabled ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 12,
              color: enabled ? Colors.greenAccent : Colors.white30,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: enabled ? Colors.white : Colors.white38,
                fontSize: 11,
                fontWeight: enabled ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final String content;
  final bool isUser;
  final bool isError;
  final List<String> usedSources;

  const _MessageBubble({
    required this.content,
    required this.isUser,
    this.isError = false,
    this.usedSources = const [],
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isError
        ? Colors.redAccent.withValues(alpha: 0.16)
        : const Color.fromRGBO(37, 32, 91, 1);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment:
            isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.80,
            ),
            decoration: BoxDecoration(
              gradient: isUser
                  ? const LinearGradient(
                      colors: [Color(0xFF5D13A3), Color(0xFF9C5DE3)],
                    )
                  : null,
              color: isUser ? null : bgColor,
              border: isError
                  ? Border.all(color: Colors.redAccent.withValues(alpha: 0.5))
                  : null,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(isUser ? 16 : 4),
                bottomRight: Radius.circular(isUser ? 4 : 16),
              ),
            ),
            child: isUser || isError
                ? Text(
                    content,
                    style: TextStyle(
                      color: isError ? Colors.red[200] : Colors.white,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  )
                : _MarkdownMessageText(text: content),
          ),
          if (!isUser && !isError)
            Padding(
              padding: const EdgeInsets.only(bottom: 10, left: 4),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: content));
                      Get.snackbar(
                        'Copied',
                        'AI reply copied to clipboard',
                        snackPosition: SnackPosition.BOTTOM,
                        backgroundColor: AppColors.card,
                        colorText: Colors.white,
                        duration: const Duration(seconds: 2),
                      );
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.copy_rounded, size: 12, color: Colors.white38),
                          SizedBox(width: 4),
                          Text('Copy', style: TextStyle(color: Colors.white38, fontSize: 11)),
                        ],
                      ),
                    ),
                  ),
                  if (usedSources.isNotEmpty)
                    Text(
                      'Used: ${usedSources.join(" · ")}',
                      style: const TextStyle(color: Colors.white30, fontSize: 10.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            )
          else
            const SizedBox(height: 6),
        ],
      ),
    );
  }
}

/// Lightweight inline Markdown renderer (headings, bullets, numbered lists,
/// bold, italic, and inline code) with zero external packages.
class _MarkdownMessageText extends StatelessWidget {
  final String text;
  const _MarkdownMessageText({required this.text});

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    final widgets = <Widget>[];

    for (var i = 0; i < lines.length; i++) {
      final raw = lines[i];
      final trimmed = raw.trimRight();
      if (trimmed.isEmpty) {
        widgets.add(const SizedBox(height: 6));
        continue;
      }

      if (trimmed.startsWith('### ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 2),
          child: Text(
            trimmed.substring(4),
            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
          ),
        ));
      } else if (trimmed.startsWith('## ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 2),
          child: Text(
            trimmed.substring(3),
            style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ));
      } else if (trimmed.startsWith('# ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Text(
            trimmed.substring(2),
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ));
      } else if (RegExp(r'^[-*•]\s+').hasMatch(trimmed.trimLeft())) {
        final content = trimmed.trimLeft().replaceFirst(RegExp(r'^[-*•]\s+'), '');
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('•  ', style: TextStyle(color: Colors.purpleAccent, fontSize: 14, height: 1.45)),
              Expanded(child: RichText(text: _parseInline(content))),
            ],
          ),
        ));
      } else if (RegExp(r'^\d+\.\s+').hasMatch(trimmed.trimLeft())) {
        final match = RegExp(r'^(\d+\.)\s+(.*)$').firstMatch(trimmed.trimLeft());
        if (match != null) {
          widgets.add(Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${match.group(1)} ',
                  style: const TextStyle(
                    color: Colors.purpleAccent,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                ),
                Expanded(child: RichText(text: _parseInline(match.group(2)!))),
              ],
            ),
          ));
        }
      } else {
        widgets.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 1.5),
          child: RichText(text: _parseInline(trimmed)),
        ));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  TextSpan _parseInline(String input) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'(\*\*[^*]+\*\*|\*[^*]+\*|`[^`]+`)');
    var lastEnd = 0;

    for (final match in pattern.allMatches(input)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: input.substring(lastEnd, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(TextSpan(
          text: token.substring(2, token.length - 2),
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ));
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(TextSpan(
          text: token.substring(1, token.length - 1),
          style: const TextStyle(
            fontFamily: 'monospace',
            backgroundColor: Colors.black26,
            color: Colors.amberAccent,
            fontSize: 12.5,
          ),
        ));
      } else if (token.startsWith('*') && token.endsWith('*')) {
        spans.add(TextSpan(
          text: token.substring(1, token.length - 1),
          style: const TextStyle(fontStyle: FontStyle.italic),
        ));
      }
      lastEnd = match.end;
    }

    if (lastEnd < input.length) {
      spans.add(TextSpan(text: input.substring(lastEnd)));
    }

    return TextSpan(
      style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.45),
      children: spans,
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            SizedBox(width: 4),
            _Dot(delay: 0),
            SizedBox(width: 4),
            _Dot(delay: 200),
            SizedBox(width: 4),
            _Dot(delay: 400),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatefulWidget {
  final int delay;
  const _Dot({required this.delay});

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _ctrl.repeat(reverse: true);
    });
    _anim = Tween<double>(begin: 0.3, end: 1.0).animate(_ctrl);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _anim,
      child: Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          color: Colors.purpleAccent,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _ApiKeySetupState extends StatefulWidget {
  final AiController aiCtrl;
  final VoidCallback onSaved;
  const _ApiKeySetupState({required this.aiCtrl, required this.onSaved});

  @override
  State<_ApiKeySetupState> createState() => _ApiKeySetupStateState();
}

class _ApiKeySetupStateState extends State<_ApiKeySetupState> {
  final _keyCtrl = TextEditingController();
  bool _obscure = true;
  bool _saving = false;

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final key = _keyCtrl.text.trim();
    if (key.isEmpty) return;
    setState(() => _saving = true);
    await widget.aiCtrl.saveApiKey(key);
    if (mounted) {
      setState(() => _saving = false);
      widget.onSaved();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.vpn_key_rounded, color: Colors.purpleAccent, size: 48),
            const SizedBox(height: 14),
            const Text(
              'Connect Gemini AI',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'This build has no embedded AI key.\nPaste your Gemini API key to store it locally on this device.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white54, fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _keyCtrl,
              obscureText: _obscure,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'AIzaSy...',
                hintStyle: const TextStyle(color: Colors.white24),
                filled: true,
                fillColor: AppColors.card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    color: Colors.white38,
                    size: 18,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryPurple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Text('Save Key & Start', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF5D13A3), Color(0xFF9C5DE3)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text('AI',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 32)),
          ),
          const SizedBox(height: 16),
          const Text('Ask me anything',
              style: TextStyle(
                  color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text(
            'I can help with your habits, notes,\njournal, or any question you have.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white54, fontSize: 13, height: 1.5),
          ),
        ],
      ),
    );
  }
}
