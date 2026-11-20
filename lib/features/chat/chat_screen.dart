import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../data/agent_models.dart';
import '../../data/app_state.dart';
import '../../widgets/app_icon.dart';
import '../yemai/agent_ui.dart';

/// One row of the conversation.
class _Item {
  const _Item.user(this.text)
      : fromUser = true,
        result = null,
        error = null;
  const _Item.bot(this.text, {this.result})
      : fromUser = false,
        error = null;
  const _Item.error(this.error, this.text)
      : fromUser = false,
        result = null;

  final bool fromUser;

  /// For an error: the user message to send again.
  final String text;
  final AgentResult? result;
  final AgentException? error;
}

/// Figma "YEM AI" (chat.png), connected to the YEMAI agents.
/// History comes from `chat_messages`; the server saves new messages.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, this.initialPrompt, this.draft});

  /// Sent right away (e.g. "Ask YEMAI" on a place).
  final String? initialPrompt;

  /// Put in the composer without sending (e.g. a question about a plan).
  final String? draft;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Item> _items = [];
  bool _typing = false;
  bool _loadingHistory = true;
  bool _historyFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.draft != null) _input.text = widget.draft!;
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final state = AppScope.read(context);
    try {
      final history = await state.loadChatHistory();
      if (!mounted) return;
      setState(() {
        _items.insertAll(0, [for (final h in history) h.fromUser ? _Item.user(h.text) : _Item.bot(h.text)]);
      });
    } catch (e) {
      debugPrint('chat history failed: $e');
      if (mounted) setState(() => _historyFailed = true);
    }
    if (!mounted) return;
    setState(() => _loadingHistory = false);
    _scrollToEnd(jump: true);
    final q = widget.initialPrompt;
    if (q != null && q.trim().isNotEmpty) _send(q);
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String text, {bool isRetry = false}) async {
    final t = text.trim();
    if (t.isEmpty || _typing) return;
    final state = AppScope.read(context);
    if (!isRetry) _input.clear();
    setState(() {
      if (isRetry) {
        _items.removeWhere((i) => i.error != null);
      } else {
        _items.add(_Item.user(t));
      }
      _typing = true;
    });
    _scrollToEnd();
    try {
      final r = await state.askAgents({'message': t, 'history': _history()});
      if (!mounted) return;
      if (r.hasPlan) state.addTripFromResult(r, message: t);
      setState(() => _items.add(_Item.bot(r.answer, result: r)));
    } on AgentException catch (e) {
      if (mounted) setState(() => _items.add(_Item.error(e, t)));
    } catch (e) {
      if (mounted) setState(() => _items.add(_Item.error(AgentException(AgentErrorKind.server, '$e'), t)));
    } finally {
      if (mounted) setState(() => _typing = false);
    }
    _scrollToEnd();
  }

  /// The last [maxHistory] messages before the one being sent (errors skipped),
  /// so the Orchestrator understands follow-ups like "وماذا عن الفنادق؟".
  static const maxHistory = 10;
  List<Map<String, String>> _history() {
    final past = [for (final i in _items) if (i.error == null) i];
    if (past.isNotEmpty && past.last.fromUser) past.removeLast(); // the message being sent
    final last = past.length > maxHistory ? past.sublist(past.length - maxHistory) : past;
    return [
      for (final i in last)
        {'role': i.fromUser ? 'user' : 'assistant', 'text': i.text.length > 600 ? i.text.substring(0, 600) : i.text},
    ];
  }

  void _newChat() {
    AppScope.read(context).clearChat();
    setState(_items.clear);
  }

  void _scrollToEnd({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      jump
          ? _scroll.jumpTo(end)
          : _scroll.animateTo(end, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) {
    final lastBot = _items.lastIndexWhere((i) => !i.fromUser && i.error == null);
    final Widget body;
    if (_loadingHistory) {
      body = Center(child: CircularProgressIndicator(color: context.palette.primary));
    } else if (_items.isEmpty && !_typing) {
      body = _Welcome(onSuggestion: _send, historyFailed: _historyFailed);
    } else {
      body = ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
        itemCount: _items.length + (_typing ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == _items.length) return const _Thinking();
          final m = _items[i];
          if (m.error != null) {
            return _ErrorBubble(error: m.error!, onRetry: () => _send(m.text, isRetry: true));
          }
          if (m.fromUser) return _UserBubble(text: m.text);
          return _BotBubble(
            item: m,
            // Follow-ups only under the newest reply, and not while waiting.
            followUps: i == lastBot && !_typing && i == _items.length - 1 ? m.result?.followUps ?? const [] : const [],
            onFollowUp: _send,
          );
        },
      );
    }

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(68),
        child: Container(
          decoration: BoxDecoration(color: context.palette.surfaceAlt),
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              height: 68,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 13, 20, 0),
                child: Row(
                  children: [
                    InkResponse(
                      radius: 22,
                      onTap: () => context.canPop() ? context.pop() : context.go('/home'),
                      child: AppIcon(AppIcons.backArrow, color: context.palette.black, mirror: true),
                    ),
                    Expanded(
                      child: Text(context.tr('yemai'),
                          textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: context.text.pageTitle),
                    ),
                    Tooltip(
                      message: context.tr('new_chat'),
                      child: InkResponse(
                        radius: 22,
                        onTap: _typing ? null : _newChat,
                        child: AppIcon(AppIcons.chatNew, color: context.palette.black),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(child: body),
          _Composer(controller: _input, busy: _typing, onSend: () => _send(_input.text)),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.onSuggestion, this.historyFailed = false});
  final ValueChanged<String> onSuggestion;
  final bool historyFailed;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 80, 20, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 350),
          child: Column(
            children: [
              const AppIcon(AppIcons.robot, size: 200),
              const SizedBox(height: 12),
              Text(context.tr('chat_hello'), textAlign: TextAlign.center, style: context.text.chatHello),
              const SizedBox(height: 4),
              Text(context.tr('chat_intro'), textAlign: TextAlign.center, style: context.text.chatBody),
              if (historyFailed) ...[
                const SizedBox(height: 10),
                Text(context.tr('chat_history_failed'),
                    textAlign: TextAlign.center, style: context.text.cardLocation.copyWith(color: revisionColor)),
              ],
              const SizedBox(height: 24),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final k in ['chat_suggest1', 'chat_suggest2', 'chat_suggest3'])
                    _SuggestionChip(label: context.tr(k), onTap: () => onSuggestion(context.tr(k))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label, required this.onTap, this.icon});
  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: icon == null ? null : Icon(icon, size: 16, color: context.palette.primaryDark),
      label: Text(label, textDirection: textDirectionFor(label), style: context.text.chip),
      backgroundColor: context.palette.surface,
      side: BorderSide(color: context.palette.primary.withValues(alpha: 0.6)),
      shape: const StadiumBorder(),
      onPressed: onTap,
    );
  }
}

BorderRadiusDirectional _bubbleRadius(bool fromUser) => BorderRadiusDirectional.only(
      topStart: const Radius.circular(18),
      topEnd: const Radius.circular(18),
      bottomStart: Radius.circular(fromUser ? 4 : 18),
      bottomEnd: Radius.circular(fromUser ? 18 : 4),
    );

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: context.palette.primary, borderRadius: _bubbleRadius(true)),
        child: Text(text,
            textDirection: textDirectionFor(text),
            style: AppText.plex(14, FontWeight.w500, lh: 22, color: context.palette.onPrimary)),
      ),
    );
  }
}

class _BotBubble extends StatelessWidget {
  const _BotBubble({required this.item, required this.followUps, required this.onFollowUp});
  final _Item item;
  final List<String> followUps;
  final ValueChanged<String> onFollowUp;

  @override
  Widget build(BuildContext context) {
    final r = item.result;
    final state = AppScope.of(context);
    final tripId = r?.hasPlan == true
        ? (r!.savedTripId ?? state.trips.where((t) => identical(t.result, r)).firstOrNull?.id)
        : null;
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.86),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: _bubbleRadius(false),
              border: context.palette.cardOutline,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichAnswer(text: item.text, places: r?.places ?? const []),
                if (tripId != null) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: context.palette.primary,
                        foregroundColor: context.palette.onPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tile)),
                      ),
                      onPressed: () => context.push('/trip/$tripId'),
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: Text(context.tr('view_full_plan'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (followUps.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final q in followUps)
                    _SuggestionChip(label: q, icon: Icons.subdirectory_arrow_left_rounded, onTap: () => onFollowUp(q)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// "YEMAI يفكر..." with animated dots; a hint appears if it takes a while.
class _Thinking extends StatefulWidget {
  const _Thinking();

  @override
  State<_Thinking> createState() => _ThinkingState();
}

class _ThinkingState extends State<_Thinking> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();
  final _clock = Stopwatch()..start();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final long = _clock.elapsed.inSeconds >= 6;
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: _bubbleRadius(false),
          border: context.palette.cardOutline,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _anim,
                  builder: (context, _) => Row(
                    children: [
                      for (var i = 0; i < 3; i++)
                        Container(
                          width: 7,
                          height: 7,
                          margin: const EdgeInsetsDirectional.only(end: 4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: context.palette.primary.withValues(
                              alpha: 0.3 + 0.7 * (((_anim.value * 3 - i) % 3) < 1 ? 1 : 0),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Text(context.tr('chat_thinking'),
                    style: AppText.plex(14, FontWeight.w600, lh: 22, color: context.palette.textSecondary)),
              ],
            ),
            if (long)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(context.tr('plan_progress_note'),
                    style: AppText.plex(12, FontWeight.w400, lh: 18, color: context.palette.hint)),
              ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBubble extends StatelessWidget {
  const _ErrorBubble({required this.error, required this.onRetry});
  final AgentException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.86),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        decoration: BoxDecoration(
          color: revisionColor.withValues(alpha: context.palette.isDark ? 0.12 : 0.06),
          borderRadius: _bubbleRadius(false),
          border: Border.all(color: revisionColor.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AgentErrorView.iconFor(error.kind), color: revisionColor, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(context.tr(error.messageKey),
                      style: AppText.plex(13.5, FontWeight.w500, lh: 21, color: context.palette.textPrimary)),
                ),
              ],
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(context.tr('retry')),
                style: TextButton.styleFrom(foregroundColor: context.palette.primaryDark),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Figma composer: #FDFFFE, top radius 24, 134pt, hint 16/600, 24pt icons.
class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.onSend, required this.busy});
  final TextEditingController controller;
  final VoidCallback onSend;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.palette.surfaceAlt,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.chip)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                style: context.text.chatInput.copyWith(fontWeight: FontWeight.w400),
                cursorColor: context.palette.primary,
                decoration: InputDecoration(
                  hintText: context.tr('chat_hint'),
                  hintStyle: context.text.chatInput,
                  filled: false,
                  isDense: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                ),
              ),
              const SizedBox(height: 23),
              ValueListenableBuilder(
                valueListenable: controller,
                builder: (context, value, _) => SizedBox(
                  height: 40,
                  child: Row(
                    children: [
                      AppIcon(AppIcons.chatWave, color: context.palette.black),
                      const SizedBox(width: 17),
                      AppIcon(AppIcons.chatMic, color: context.palette.black),
                      const Spacer(),
                      if (value.text.trim().isNotEmpty)
                        IconButton.filled(
                          style: IconButton.styleFrom(
                              backgroundColor: context.palette.primary, foregroundColor: context.palette.onPrimary),
                          onPressed: busy ? null : onSend,
                          icon: const Icon(Icons.send_rounded),
                        )
                      else ...[
                        AppIcon(AppIcons.chatTune, color: context.palette.black),
                        const SizedBox(width: 24),
                        AppIcon(AppIcons.chatPlus, color: context.palette.black),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
