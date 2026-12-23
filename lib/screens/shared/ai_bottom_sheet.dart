import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../../core/app_colors.dart';
import '../../data/controllers/ai_controller.dart';

enum _TalkStatus { off, listening, thinking, speaking }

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

  // Speech-to-text state
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechAvailable = false;
  bool _speechInitialized = false;
  bool _isListening = false;
  String _textBeforeListening = '';

  // Text-to-speech state
  final FlutterTts _tts = FlutterTts();
  int? _speakingIndex;

  // Live Talk Mode state (hands-free continuous voice conversation)
  bool _talkMode = false;
  _TalkStatus _talkStatus = _TalkStatus.off;
  String _talkTranscript = '';
  String _currentlySpokenText = '';
  DateTime? _ttsStartedAt;
  bool _dispatchingUtterance = false;
  bool _awaitingTtsFinish = false;
  Timer? _talkRestartTimer;

  static final RegExp _endTalkPattern = RegExp(
    r'\b(end talk|stop talk|stop talking|turn off talk|exit talk|quit talk|close talk|bye|bye bye|goodbye|see you)\b',
    caseSensitive: false,
  );

  static final RegExp _simpleAckPattern = RegExp(
    r'^(ok|okay|k|kk|alright|got it|thanks|thank you|cool|fine|nice|great|sounds good|good|yup|yeah|yes ok|no thanks)\.?$',
    caseSensitive: false,
  );

  @override
  void initState() {
    super.initState();
    _aiCtrl = Get.find<AiController>();
    _aiCtrl.setContext(widget.pageContext);
    _inputCtrl = TextEditingController(text: widget.prefillPrompt ?? '');

    _tts.setCompletionHandler(_onTtsFinished);
    _tts.setCancelHandler(_onTtsStopped);
    _tts.setErrorHandler((_) => _onTtsStopped());

    if (widget.autoSend &&
        (widget.prefillPrompt?.trim().isNotEmpty ?? false) &&
        _aiCtrl.configured.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _send();
      });
    }
  }

  void _onTtsFinished() {
    if (!mounted) return;
    final wasTalkTts = _awaitingTtsFinish;
    _awaitingTtsFinish = false;
    _currentlySpokenText = '';
    setState(() {
      _speakingIndex = null;
      if (_talkMode && wasTalkTts) {
        _talkStatus = _TalkStatus.listening;
      }
    });
    if (_talkMode && wasTalkTts) {
      _scheduleTalkListen(delayMs: 250);
    }
  }

  void _onTtsStopped() {
    if (!mounted) return;
    _awaitingTtsFinish = false;
    _currentlySpokenText = '';
    setState(() {
      _speakingIndex = null;
    });
  }

  @override
  void dispose() {
    _talkMode = false;
    _talkRestartTimer?.cancel();
    if (_isListening) {
      _speech.stop();
    }
    _tts.stop();
    _aiCtrl.cancelInFlightRequest();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<bool> _ensureSpeechInitialized() async {
    if (_speechInitialized) return _speechAvailable;
    try {
      _speechAvailable = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'done' || status == 'notListening') {
            setState(() => _isListening = false);
            if (_talkMode) {
              final pending = _talkTranscript.trim();
              if (pending.isNotEmpty && !_dispatchingUtterance) {
                _talkTranscript = '';
                _inputCtrl.clear();
                _handleTalkUtterance(pending);
              } else if (_talkStatus == _TalkStatus.listening) {
                _scheduleTalkListen(delayMs: 250);
              }
            }
          }
        },
        onError: (error) {
          if (!mounted) return;
          setState(() => _isListening = false);
          if (_talkMode) {
            if (_talkStatus == _TalkStatus.listening) {
              _scheduleTalkListen(delayMs: 500);
            }
            return;
          }
          if (!Get.isSnackbarOpen) {
            Get.snackbar(
              'Voice Input',
              error.errorMsg.isNotEmpty
                  ? error.errorMsg
                  : 'Could not recognize speech.',
              snackPosition: SnackPosition.BOTTOM,
              backgroundColor: AppColors.card,
              colorText: Colors.white,
              duration: const Duration(seconds: 2),
            );
          }
        },
      );
      _speechInitialized = true;
    } catch (_) {
      _speechAvailable = false;
      _speechInitialized = true;
    }
    return _speechAvailable;
  }

  void _scheduleTalkListen({int delayMs = 250}) {
    _talkRestartTimer?.cancel();
    _talkRestartTimer = Timer(Duration(milliseconds: delayMs), () {
      if (_talkMode && mounted) _beginTalkListen();
    });
  }

  bool _isLikelyEcho(String candidate) {
    if (_currentlySpokenText.isEmpty) return false;
    final spokenWords = _currentlySpokenText
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 2)
        .toSet();
    final candWords = candidate
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 2)
        .toList();
    if (candWords.isEmpty) return true;
    final overlap = candWords.where(spokenWords.contains).length;
    return overlap / candWords.length >= 0.6;
  }

  Future<void> _toggleTalkMode() async {
    if (_talkMode) {
      await _stopTalkMode(speakReport: true);
    } else {
      await _startTalkMode();
    }
  }

  Future<void> _startTalkMode() async {
    if (!_aiCtrl.configured.value) {
      Get.snackbar(
        'AI Not Configured',
        'Add your Gemini API key first to use Talk Mode.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.card,
        colorText: Colors.white,
      );
      return;
    }

    await _tts.stop();
    final ready = await _ensureSpeechInitialized();
    if (!ready) {
      if (mounted && !Get.isSnackbarOpen) {
        Get.snackbar(
          'Microphone Unavailable',
          'Speech recognition is not available or microphone permission was denied.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.card,
          colorText: Colors.white,
        );
      }
      return;
    }

    _aiCtrl.startTalkSession();
    _talkTranscript = '';
    _inputCtrl.clear();
    if (mounted) {
      setState(() {
        _speakingIndex = null;
        _talkMode = true;
        _talkStatus = _TalkStatus.listening;
      });
    }
    await _beginTalkListen();
  }

  Future<void> _stopTalkMode({bool speakReport = true}) async {
    _talkRestartTimer?.cancel();
    _talkMode = false;
    _awaitingTtsFinish = false;
    _talkTranscript = '';
    _aiCtrl.cancelInFlightRequest();
    try {
      await _speech.stop();
    } catch (_) {}
    try {
      await _tts.stop();
    } catch (_) {}

    final actions = _aiCtrl.endTalkSession();
    final report = actions.isEmpty
        ? 'Talk ended. No changes were made during this conversation.'
        : 'Talk ended. Here is what I added or updated (${actions.length}):\n${actions.map((a) => '- $a').join('\n')}';

    _aiCtrl.addAssistantMessage(
      report,
      usedSources: actions.isEmpty ? const [] : const ['Talk Summary'],
    );
    _scrollToBottom();

    if (mounted) {
      setState(() {
        _isListening = false;
        _speakingIndex = null;
        _talkStatus = _TalkStatus.off;
      });
    }

    if (speakReport) {
      try {
        await _tts.speak(_stripMarkdownForSpeech(report));
      } catch (_) {}
    }
  }

  Future<void> _beginTalkListen() async {
    if (!_talkMode || !mounted || _isListening) return;
    try {
      if (mounted) setState(() => _isListening = true);
      await _speech.listen(
        onResult: (result) {
          if (!mounted || !_talkMode) return;
          final spoken = result.recognizedWords.trim();
          if (spoken.isEmpty) return;

          // Barge-in handling while AI is speaking or thinking
          if (_talkStatus == _TalkStatus.speaking) {
            final elapsedMs = _ttsStartedAt != null
                ? DateTime.now().difference(_ttsStartedAt!).inMilliseconds
                : 9999;
            if (elapsedMs < 450 || _isLikelyEcho(spoken)) return;
            // Real user interruption — stop AI immediately & listen
            _awaitingTtsFinish = false;
            _currentlySpokenText = '';
            _tts.stop();
            _aiCtrl.cancelInFlightRequest();
            setState(() {
              _speakingIndex = null;
              _talkStatus = _TalkStatus.listening;
            });
          } else if (_talkStatus == _TalkStatus.thinking) {
            _aiCtrl.cancelInFlightRequest();
            setState(() => _talkStatus = _TalkStatus.listening);
          }

          _talkTranscript = spoken;
          _inputCtrl.value = TextEditingValue(
            text: spoken,
            selection: TextSelection.collapsed(offset: spoken.length),
          );

          if (result.finalResult) {
            final finalPhrase = spoken;
            _talkTranscript = '';
            _inputCtrl.clear();
            _handleTalkUtterance(finalPhrase);
          }
        },
        listenOptions: stt.SpeechListenOptions(
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          cancelOnError: false,
          listenMode: stt.ListenMode.dictation,
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
      if (_talkMode && _talkStatus == _TalkStatus.listening) {
        _scheduleTalkListen(delayMs: 600);
      }
    }
  }

  Future<void> _interruptTalkSpeech() async {
    if (!_talkMode) return;
    _awaitingTtsFinish = false;
    _currentlySpokenText = '';
    _aiCtrl.cancelInFlightRequest();
    try {
      await _tts.stop();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _speakingIndex = null;
        _talkStatus = _TalkStatus.listening;
      });
    }
    _scheduleTalkListen(delayMs: 120);
  }

  Future<void> _handleTalkUtterance(String rawText) async {
    final text = rawText.trim();
    if (!_talkMode || text.isEmpty || _dispatchingUtterance) return;
    _dispatchingUtterance = true;

    try {
      // Check voice command to end Talk Mode
      if (_endTalkPattern.hasMatch(text)) {
        _aiCtrl.addUserMessage(text);
        await _stopTalkMode(speakReport: true);
        return;
      }

      // Fast conversational response for simple acknowledgements ("ok", "thanks", etc.)
      if (_simpleAckPattern.hasMatch(text)) {
        _aiCtrl.addUserMessage(text);
        const reply = 'Got it! Want to know or do anything else, or should I end our talk?';
        _aiCtrl.addAssistantMessage(reply);
        _scrollToBottom();
        await _speakInTalkMode(reply);
        return;
      }

      // Send live voice prompt with auto-executed actions (no confirm card in Talk Mode)
      if (mounted) setState(() => _talkStatus = _TalkStatus.thinking);
      final replyMsg = await _aiCtrl.sendMessage(
        text,
        skipTrackerContext: widget.skipTrackerContext,
        activeEntryContext: widget.activeEntryContext,
        talkMode: true,
        forceAutoExecute: true,
      );

      // Dropped because user interrupted with a newer voice prompt
      if (!_talkMode || replyMsg == null) return;
      _scrollToBottom();
      await _speakInTalkMode(replyMsg.content);
    } finally {
      _dispatchingUtterance = false;
    }
  }

  Future<void> _speakInTalkMode(String text) async {
    if (!_talkMode || !mounted) return;
    final clean = _stripMarkdownForSpeech(text);
    if (clean.isEmpty) {
      if (mounted) setState(() => _talkStatus = _TalkStatus.listening);
      _scheduleTalkListen(delayMs: 200);
      return;
    }

    // Stop mic on mobile during TTS to avoid Android/iOS audio-focus beep loops.
    // On Web, keep mic hot after a short grace period for hands-free barge-in.
    if (!kIsWeb && _isListening) {
      try {
        await _speech.stop();
      } catch (_) {}
      if (mounted) setState(() => _isListening = false);
    }

    _currentlySpokenText = clean;
    _ttsStartedAt = DateTime.now();
    _awaitingTtsFinish = true;
    if (mounted) setState(() => _talkStatus = _TalkStatus.speaking);

    if (kIsWeb && !_isListening) {
      _scheduleTalkListen(delayMs: 450);
    }

    try {
      await _tts.speak(clean);
    } catch (_) {
      _onTtsFinished();
    }
  }

  void _scrollToBottom() {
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

  String _stripMarkdownForSpeech(String text) {
    return text
        .replaceAll(RegExp(r'^#{1,6}\s*', multiLine: true), '')
        .replaceAll(RegExp(r'\*\*([^*]+)\*\*'), r'$1')
        .replaceAll(RegExp(r'\*([^*]+)\*'), r'$1')
        .replaceAll(RegExp(r'`([^`]+)`'), r'$1')
        .replaceAll(RegExp(r'^\s*[-*•]\s+', multiLine: true), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<void> _toggleSpeak(int index, String text) async {
    if (_speakingIndex == index) {
      await _tts.stop();
      if (mounted) setState(() => _speakingIndex = null);
      return;
    }

    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
    }

    final clean = _stripMarkdownForSpeech(text);
    if (clean.isEmpty) return;

    try {
      await _tts.stop();
      if (mounted) setState(() => _speakingIndex = index);
      await _tts.speak(clean);
    } catch (e) {
      if (mounted) setState(() => _speakingIndex = null);
      if (!Get.isSnackbarOpen) {
        Get.snackbar(
          'Audio Unavailable',
          'Text-to-speech could not play on this device.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.card,
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
      }
    }
  }

  Future<void> _toggleListening() async {
    if (_talkMode) {
      await _stopTalkMode(speakReport: true);
      return;
    }
    if (_speakingIndex != null) {
      await _tts.stop();
      if (mounted) setState(() => _speakingIndex = null);
    }
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }

    final ready = await _ensureSpeechInitialized();
    if (!ready) {
      if (mounted && !Get.isSnackbarOpen) {
        Get.snackbar(
          'Microphone Unavailable',
          'Speech recognition is not available or microphone permission was denied.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.card,
          colorText: Colors.white,
          duration: const Duration(seconds: 3),
        );
      }
      return;
    }

    _textBeforeListening = _inputCtrl.text.trim();
    if (mounted) setState(() => _isListening = true);

    await _speech.listen(
      onResult: (result) {
        if (!mounted) return;
        final spoken = result.recognizedWords.trim();
        final combined = _textBeforeListening.isEmpty
            ? spoken
            : (spoken.isEmpty ? _textBeforeListening : '$_textBeforeListening $spoken');
        _inputCtrl.value = TextEditingValue(
          text: combined,
          selection: TextSelection.collapsed(offset: combined.length),
        );
        if (result.finalResult && mounted) {
          setState(() => _isListening = false);
        }
      },
      listenOptions: stt.SpeechListenOptions(
        listenFor: const Duration(seconds: 60),
        pauseFor: const Duration(seconds: 4),
        partialResults: true,
        cancelOnError: true,
        listenMode: stt.ListenMode.dictation,
      ),
    );
  }

  Future<void> _send() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
    }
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
                    _ActionsChip(
                      enabled: _aiCtrl.aiCanPerformActions.value,
                      onTap: () => _showPermissionsSheet(context),
                    ),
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
                    isSpeaking: _speakingIndex == i,
                    onToggleSpeak: () => _toggleSpeak(i, msg.content),
                  );
                },
              );
            }),
          ),

          // ── Live Talk Mode status banner ──────────────────────────────
          if (_talkMode)
            Obx(() => _TalkModeBanner(
                  status: _talkStatus,
                  actionsCount: _aiCtrl.talkSessionActions.length,
                  onInterrupt: _interruptTalkSpeech,
                  onEnd: () => _stopTalkMode(speakReport: true),
                )),

          // ── Pending write-action confirmations ────────────────────────
          Obx(() {
            if (_aiCtrl.pendingActions.isEmpty) {
              return const SizedBox.shrink();
            }
            return _PendingActionsCard(aiCtrl: _aiCtrl);
          }),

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
                      hintText: _isListening ? 'Listening... speak now' : 'Ask anything...',
                      hintStyle: TextStyle(
                        color: _isListening ? Colors.redAccent : Colors.white24,
                      ),
                      filled: true,
                      fillColor: AppColors.card,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: _isListening
                            ? const BorderSide(color: Colors.redAccent, width: 1.2)
                            : BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: _isListening
                            ? const BorderSide(color: Colors.redAccent, width: 1.2)
                            : BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: _isListening ? 'Stop listening' : 'Speak prompt',
                  child: GestureDetector(
                    onTap: _toggleListening,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _isListening
                            ? Colors.redAccent.withValues(alpha: 0.25)
                            : AppColors.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _isListening ? Colors.redAccent : Colors.white12,
                          width: _isListening ? 1.5 : 1.0,
                        ),
                      ),
                      child: Icon(
                        _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                        color: _isListening ? Colors.redAccent : Colors.white70,
                        size: 22,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: _talkMode ? 'End talk mode' : 'Start live talk mode',
                  child: GestureDetector(
                    onTap: _toggleTalkMode,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: _talkMode
                            ? const LinearGradient(
                                colors: [Colors.redAccent, Color(0xFFD63384)],
                              )
                            : null,
                        color: _talkMode ? null : AppColors.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _talkMode
                              ? Colors.redAccent
                              : AppColors.primaryPurple.withValues(alpha: 0.6),
                          width: _talkMode ? 1.5 : 1.0,
                        ),
                      ),
                      child: Icon(
                        _talkMode
                            ? Icons.call_end_rounded
                            : Icons.graphic_eq_rounded,
                        color: _talkMode ? Colors.white : AppColors.primaryPurple,
                        size: 22,
                      ),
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

  void _showPermissionsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color.fromRGBO(22, 18, 72, 1),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Obx(() => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'AI Actions Permission',
                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Material(
                  color: AppColors.card,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: _aiCtrl.aiCanPerformActions.value
                          ? Colors.amberAccent.withValues(alpha: 0.7)
                          : Colors.white12,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile(
                    value: _aiCtrl.aiCanPerformActions.value,
                    onChanged: (v) => _aiCtrl.setPermission('actions', v),
                    activeThumbColor: Colors.amberAccent,
                    title: const Text(
                      'Allow AI to do stuff in the app',
                      style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Create tasks, notes, reminders, journal & money entries, log habits/metrics & mark items done. Delete is never allowed.',
                      style: TextStyle(color: Colors.white54, fontSize: 11.5),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Material(
                  color: AppColors.card,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: AppColors.primaryPurple.withValues(alpha: 0.5)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile(
                    value: _aiCtrl.aiConfirmActions.value,
                    onChanged: (v) => _aiCtrl.setPermission('confirm_actions', v),
                    activeThumbColor: Colors.greenAccent,
                    title: const Text(
                      'Ask before applying changes',
                      style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Show Confirm / Dismiss preview before saving',
                      style: TextStyle(color: Colors.white54, fontSize: 11.5),
                    ),
                  ),
                ),
              ],
            )),
      ),
    );
  }
}

class _TalkModeBanner extends StatelessWidget {
  final _TalkStatus status;
  final int actionsCount;
  final VoidCallback onInterrupt;
  final VoidCallback onEnd;

  const _TalkModeBanner({
    required this.status,
    required this.actionsCount,
    required this.onInterrupt,
    required this.onEnd,
  });

  @override
  Widget build(BuildContext context) {
    final Color accent;
    final IconData icon;
    final String label;
    final String sublabel;

    switch (status) {
      case _TalkStatus.listening:
        accent = Colors.greenAccent;
        icon = Icons.mic_rounded;
        label = 'Talk Mode · Listening';
        sublabel = 'Speak naturally — say "end talk" anytime';
        break;
      case _TalkStatus.thinking:
        accent = Colors.amberAccent;
        icon = Icons.psychology_rounded;
        label = 'Talk Mode · Thinking';
        sublabel = 'Tap here to interrupt';
        break;
      case _TalkStatus.speaking:
        accent = AppColors.primaryPurple;
        icon = Icons.graphic_eq_rounded;
        label = 'Talk Mode · Speaking';
        sublabel = kIsWeb
            ? 'Speak or tap here to interrupt'
            : 'Tap here to interrupt';
        break;
      case _TalkStatus.off:
        return const SizedBox.shrink();
    }

    return GestureDetector(
      onTap: (status == _TalkStatus.speaking || status == _TalkStatus.thinking)
          ? onInterrupt
          : null,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: 0.55)),
        ),
        child: Row(
          children: [
            Icon(icon, color: accent, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color: accent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (actionsCount > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.amberAccent.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '$actionsCount done',
                            style: const TextStyle(
                              color: Colors.amberAccent,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    sublabel,
                    style: const TextStyle(color: Colors.white54, fontSize: 10.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: onEnd,
              style: TextButton.styleFrom(
                foregroundColor: Colors.redAccent,
                backgroundColor: Colors.redAccent.withValues(alpha: 0.15),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: Size.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.call_end_rounded, size: 14),
              label: const Text('End', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionsChip extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;

  const _ActionsChip({required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: enabled
              ? Colors.amberAccent.withValues(alpha: 0.2)
              : Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: enabled ? Colors.amberAccent : Colors.white24,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.bolt_rounded,
              size: 13,
              color: enabled ? Colors.amberAccent : Colors.white54,
            ),
            const SizedBox(width: 3),
            Text(
              enabled ? 'Actions ON' : 'Actions',
              style: TextStyle(
                color: enabled ? Colors.amberAccent : Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingActionsCard extends StatelessWidget {
  final AiController aiCtrl;
  const _PendingActionsCard({required this.aiCtrl});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      padding: const EdgeInsets.all(12),
      constraints: const BoxConstraints(maxHeight: 200),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amberAccent.withValues(alpha: 0.6)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded, color: Colors.amberAccent, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Confirm AI Action${aiCtrl.pendingActions.length == 1 ? '' : 's (${aiCtrl.pendingActions.length})'}',
                  style: const TextStyle(
                    color: Colors.amberAccent,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (aiCtrl.pendingActions.length > 1) ...[
                TextButton(
                  onPressed: aiCtrl.isApplyingActions.value ? null : aiCtrl.dismissAllActions,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white54,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    minimumSize: Size.zero,
                  ),
                  child: const Text('Dismiss All', style: TextStyle(fontSize: 11)),
                ),
                TextButton(
                  onPressed: aiCtrl.isApplyingActions.value ? null : aiCtrl.confirmAllActions,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.greenAccent,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    minimumSize: Size.zero,
                  ),
                  child: const Text('Apply All', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ],
            ],
          ),
          const Divider(color: Colors.white12, height: 10),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: aiCtrl.pendingActions.length,
              separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 8),
              itemBuilder: (_, i) {
                final action = aiCtrl.pendingActions[i];
                return Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            action.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (action.detail.isNotEmpty)
                            Text(
                              action.detail,
                              style: const TextStyle(color: Colors.white54, fontSize: 11),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white38, size: 18),
                      tooltip: 'Dismiss',
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(6),
                      onPressed: aiCtrl.isApplyingActions.value
                          ? null
                          : () => aiCtrl.dismissAction(action.id),
                    ),
                    IconButton(
                      icon: const Icon(Icons.check_circle_rounded, color: Colors.greenAccent, size: 22),
                      tooltip: 'Apply',
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(6),
                      onPressed: aiCtrl.isApplyingActions.value
                          ? null
                          : () => aiCtrl.confirmAction(action.id),
                    ),
                  ],
                );
              },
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
  final bool isSpeaking;
  final VoidCallback? onToggleSpeak;

  const _MessageBubble({
    required this.content,
    required this.isUser,
    this.isError = false,
    this.usedSources = const [],
    this.isSpeaking = false,
    this.onToggleSpeak,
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
                    onTap: onToggleSpeak,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isSpeaking
                                ? Icons.stop_circle_outlined
                                : Icons.volume_up_rounded,
                            size: 13,
                            color: isSpeaking ? AppColors.primaryPurple : Colors.white38,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isSpeaking ? 'Stop' : 'Listen',
                            style: TextStyle(
                              color: isSpeaking ? AppColors.primaryPurple : Colors.white38,
                              fontSize: 11,
                              fontWeight: isSpeaking ? FontWeight.w600 : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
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
