import 'dart:async';

import 'package:flutter/gestures.dart' show TapGestureRecognizer;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../data/agent_models.dart';
import '../../data/app_state.dart';
import '../../widgets/buttons.dart';

/// Name, icon and accent color of each agent (used by the timeline and the
/// progress view). Accents are mid-tone so they read on light and dark.
class AgentMeta {
  const AgentMeta(this.key, this.icon, this.color, {this.isCode = false});
  final String key;
  final IconData icon;
  final Color? color; // null = brand primary (orchestrator)
  final bool isCode;

  Color colorOf(BuildContext context) => color ?? context.palette.primary;
  String nameOf(BuildContext context) => context.tr('a_$key');

  static const _all = {
    'orchestrator': AgentMeta('orchestrator', Icons.hub_outlined, null),
    'discovery': AgentMeta('discovery', Icons.travel_explore_rounded, Color(0xFF6366F1)),
    'expert': AgentMeta('expert', Icons.menu_book_rounded, Color(0xFFEC4899)),
    'planner': AgentMeta('planner', Icons.calendar_month_rounded, Color(0xFFF59E0B)),
    'order_check': AgentMeta('order_check', Icons.alt_route_rounded, Color(0xFF10B981), isCode: true),
    'prep': AgentMeta('prep', Icons.wb_sunny_rounded, Color(0xFF0EA5E9)),
  };

  static AgentMeta of(String agent) =>
      _all[agent] ?? AgentMeta(agent, Icons.smart_toy_outlined, const Color(0xFF64748B));
}

/// Accent for a revision round (Trip Planner ⇄ Visit Preparation).
const revisionColor = Color(0xFFE11D48);

/// Round icon badge in the agent's color.
class AgentAvatar extends StatelessWidget {
  const AgentAvatar(this.meta, {super.key, this.size = 40, this.dimmed = false});
  final AgentMeta meta;
  final double size;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final c = dimmed ? context.palette.hint : meta.colorOf(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.withValues(alpha: context.palette.isDark ? 0.22 : 0.13),
        shape: BoxShape.circle,
        border: Border.all(color: c.withValues(alpha: 0.55)),
      ),
      child: Icon(meta.icon, size: size * 0.5, color: c),
    );
  }
}

/// Friendly error with an icon per kind and a retry button.
class AgentErrorView extends StatelessWidget {
  const AgentErrorView({super.key, required this.error, required this.onRetry, this.title, this.secondary});
  final AgentException error;
  final VoidCallback onRetry;
  final String? title;
  final Widget? secondary;

  static IconData iconFor(AgentErrorKind k) => switch (k) {
        AgentErrorKind.network => Icons.wifi_off_rounded,
        AgentErrorKind.busy => Icons.hourglass_top_rounded,
        AgentErrorKind.limit => Icons.speed_rounded,
        AgentErrorKind.timeout => Icons.timer_off_outlined,
        AgentErrorKind.auth => Icons.lock_clock_outlined,
        AgentErrorKind.server => Icons.error_outline_rounded,
      };

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(color: revisionColor.withValues(alpha: 0.10), shape: BoxShape.circle),
              child: Icon(iconFor(error.kind), size: 42, color: revisionColor),
            ),
            const SizedBox(height: 18),
            if (title != null) ...[
              Text(title!, textAlign: TextAlign.center, style: context.text.cardTitle),
              const SizedBox(height: 6),
            ],
            Text(context.tr(error.messageKey), textAlign: TextAlign.center, style: context.text.paragraph),
            const SizedBox(height: 22),
            SizedBox(
              width: 220,
              child: PrimaryButton(label: context.tr('retry'), icon: Icons.refresh_rounded, onPressed: onRetry),
            ),
            if (secondary != null) ...[const SizedBox(height: 10), secondary!],
          ],
        ),
      ),
    );
  }
}

/// The stages shown while the agents work. The function answers once at the
/// end, so the stages move on a timer that follows the usual timings.
class AgentProgress extends StatefulWidget {
  const AgentProgress({super.key});

  static const stages = [
    ('orchestrator', 'st_route', 0),
    ('discovery', 'st_discovery', 1200),
    ('expert', 'st_expert', 3500),
    ('planner', 'st_planner', 8000),
    ('prep', 'st_prep', 12000),
    ('orchestrator', 'st_compose', 17000),
  ];

  @override
  State<AgentProgress> createState() => _AgentProgressState();
}

class _AgentProgressState extends State<AgentProgress> {
  final _clock = Stopwatch()..start();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ms = _clock.elapsedMilliseconds;
    var active = 0;
    for (var i = 0; i < AgentProgress.stages.length; i++) {
      if (ms >= AgentProgress.stages[i].$3) active = i;
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(context.tr('plan_progress_title'), textAlign: TextAlign.center, style: context.text.sectionTitle),
              const SizedBox(height: 6),
              Text(context.tr('plan_progress_note'), textAlign: TextAlign.center, style: context.text.cardLocation),
              const SizedBox(height: 18),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  minHeight: 6,
                  // Fills to ~90 % over 25 s, then waits for the reply.
                  value: (ms / 25000).clamp(0.04, 0.9),
                  color: context.palette.primary,
                  backgroundColor: context.palette.border,
                ),
              ),
              const SizedBox(height: 22),
              for (var i = 0; i < AgentProgress.stages.length; i++)
                _StageRow(
                  meta: AgentMeta.of(AgentProgress.stages[i].$1),
                  label: context.tr(AgentProgress.stages[i].$2),
                  state: i < active ? 2 : (i == active ? 1 : 0),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StageRow extends StatelessWidget {
  const _StageRow({required this.meta, required this.label, required this.state});
  final AgentMeta meta;
  final String label;

  /// 0 = waiting, 1 = working, 2 = done.
  final int state;

  @override
  Widget build(BuildContext context) {
    final done = state == 2;
    final active = state == 1;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: state == 0 ? 0.45 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 14, 10),
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: Border.all(
            color: active ? meta.colorOf(context) : context.palette.cardBorder,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            AgentAvatar(meta, size: 36, dimmed: state == 0),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(meta.nameOf(context), style: context.text.cardLocation),
                  Text(label, style: context.text.cardTitle.copyWith(fontSize: 14.5)),
                ],
              ),
            ),
            if (done)
              Icon(Icons.check_circle_rounded, color: context.palette.primary, size: 22)
            else if (active)
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: meta.colorOf(context)),
              )
            else
              Icon(Icons.radio_button_unchecked_rounded, color: context.palette.hint, size: 20),
          ],
        ),
      ),
    );
  }
}

/// Renders an agents answer: "• " bullets, short "label:" prefixes in bold,
/// heading lines, and catalog place names as tappable links to the details.
class RichAnswer extends StatefulWidget {
  const RichAnswer({super.key, required this.text, this.places = const [], this.color});
  final String text;

  /// Places from the reply (id + name); catalog names are matched as well.
  final List<AgentPlace> places;
  final Color? color;

  @override
  State<RichAnswer> createState() => _RichAnswerState();
}

class _RichAnswerState extends State<RichAnswer> {
  final List<TapGestureRecognizer> _taps = [];

  @override
  void dispose() {
    for (final t in _taps) {
      t.dispose();
    }
    super.dispose();
  }

  /// name → place id, longest names first.
  List<MapEntry<String, String>> _links(AppState state) {
    final m = <String, String>{};
    for (final p in widget.places) {
      if (p.id != null && state.placeById(p.id!) != null && p.name.length > 2) m[p.name] = p.id!;
    }
    for (final p in state.placesNamedIn(widget.text)) {
      m.putIfAbsent(p.name.ar, () => p.id);
      m.putIfAbsent(p.name.en, () => p.id);
    }
    m.removeWhere((k, _) => k.length < 3);
    return m.entries.toList()..sort((a, b) => b.key.length.compareTo(a.key.length));
  }

  List<InlineSpan> _linkify(String text, TextStyle base, TextStyle link, List<MapEntry<String, String>> links) {
    final spans = <InlineSpan>[];
    var i = 0;
    while (i < text.length) {
      int? at;
      MapEntry<String, String>? hit;
      for (final e in links) {
        final j = text.indexOf(e.key, i);
        if (j >= 0 && (at == null || j < at || (j == at && e.key.length > hit!.key.length))) {
          at = j;
          hit = e;
        }
      }
      if (at == null || hit == null) {
        spans.add(TextSpan(text: text.substring(i), style: base));
        break;
      }
      if (at > i) spans.add(TextSpan(text: text.substring(i, at), style: base));
      final id = hit.value;
      final tap = TapGestureRecognizer()..onTap = () => context.push('/place/$id');
      _taps.add(tap);
      spans.add(TextSpan(text: hit.key, style: link, recognizer: tap));
      i = at + hit.key.length;
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
    final state = AppScope.of(context);
    final links = _links(state);
    final color = widget.color ?? context.palette.black;
    final base = AppText.plex(14, FontWeight.w400, lh: 23, color: color);
    final bold = base.copyWith(fontWeight: FontWeight.w700);
    final link = base.copyWith(
      color: context.palette.primaryDark,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
      decorationColor: context.palette.primaryDark.withValues(alpha: 0.5),
    );

    final children = <Widget>[];
    for (final raw in widget.text.replaceAll('**', '').split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) {
        if (children.isNotEmpty) children.add(const SizedBox(height: 8));
        continue;
      }
      final bullet = RegExp(r'^([•\-\*·])\s+').firstMatch(line);
      var body = bullet == null ? line : line.substring(bullet.end);
      final isHeading = bullet == null && body.length < 70 && body.endsWith(':') ||
          bullet == null && RegExp(r'^(اليوم|Day)\s').hasMatch(body) && body.length < 70;

      // "الصباح: …" → bold label.
      final spans = <InlineSpan>[];
      final colon = body.indexOf(':');
      if (!isHeading && colon > 0 && colon <= 18) {
        spans.add(TextSpan(text: body.substring(0, colon + 1), style: bold));
        body = body.substring(colon + 1);
      }
      spans.addAll(_linkify(body, isHeading ? bold.copyWith(fontSize: 15) : base, link, links));
      final text = Text.rich(TextSpan(children: spans));

      children.add(bullet == null
          ? Padding(padding: EdgeInsets.only(top: isHeading && children.isNotEmpty ? 4 : 0), child: text)
          : Padding(
              padding: const EdgeInsetsDirectional.only(start: 2, top: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(color: context.palette.primary, shape: BoxShape.circle),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(child: text),
                ],
              ),
            ));
    }
    // The reply's own language decides the side (an Arabic reply in the English UI stays RTL).
    return Directionality(
      textDirection: textDirectionFor(widget.text),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }
}

/// "1.5 ث" / "12 ث".
String formatSeconds(BuildContext context, int ms) {
  final s = ms / 1000;
  final v = s < 10 ? s.toStringAsFixed(1) : s.round().toString();
  return '$v ${context.tr('sec')}';
}
