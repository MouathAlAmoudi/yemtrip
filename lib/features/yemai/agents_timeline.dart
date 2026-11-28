import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../data/agent_models.dart';
import 'agent_ui.dart';

/// Collapsible "كيف اشتغل الوكلاء" section: a vertical timeline built from the
/// agent trace, with each revision round between the Trip Planner and Visit
/// Preparation highlighted (problems found → feedback → what changed).
class AgentsTimeline extends StatefulWidget {
  const AgentsTimeline({
    super.key,
    required this.result,
    this.initiallyExpanded = false,
    this.loading = false,
    this.onRetry,
  });
  final AgentResult result;
  final bool initiallyExpanded;

  /// The trace of a saved plan is still loading.
  final bool loading;

  /// Set when loading the trace failed: shows an error with a retry button.
  final VoidCallback? onRetry;

  @override
  State<AgentsTimeline> createState() => _AgentsTimelineState();
}

class _AgentsTimelineState extends State<AgentsTimeline> {
  late bool _open = widget.initiallyExpanded;

  /// Wall time from the first step's start to the last step's end.
  int _totalMs(List<TraceStep> steps) {
    final first = steps.first.startedAt;
    final last = steps.last.startedAt;
    if (first != null && last != null) {
      final ms = last.difference(first).inMilliseconds + steps.last.durationMs;
      if (ms > 0) return ms;
    }
    return widget.result.totalMs;
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final steps = r.trace;
    final rounds = r.revisions.length;
    final p = context.palette;

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppRadius.big),
        border: Border.all(color: _open ? p.primary.withValues(alpha: 0.6) : p.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header (tap to open / close)
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: steps.isEmpty ? null : () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(gradient: p.headerGradient, shape: BoxShape.circle),
                      child: const Icon(Icons.account_tree_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.tr('agents_how'), style: context.text.cardTitle),
                          const SizedBox(height: 6),
                          if (widget.loading)
                            Row(
                              children: [
                                SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: p.primary),
                                ),
                                const SizedBox(width: 8),
                                Flexible(child: Text(context.tr('agents_trace_loading'), style: context.text.cardLocation)),
                              ],
                            )
                          else if (steps.isEmpty && widget.onRetry != null)
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              children: [
                                Text(context.tr('agents_trace_failed'), style: context.text.cardLocation),
                                TextButton(onPressed: widget.onRetry, child: Text(context.tr('retry'))),
                              ],
                            )
                          else if (steps.isEmpty)
                            Text(context.tr('agents_no_trace'), style: context.text.cardLocation)
                          else
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _Pill(
                                    icon: Icons.linear_scale_rounded,
                                    label: context.trf('agents_steps', {'n': steps.length})),
                                _Pill(icon: Icons.timer_outlined, label: formatSeconds(context, _totalMs(steps))),
                                rounds > 0
                                    ? _Pill(
                                        icon: Icons.sync_problem_rounded,
                                        label: context.trf('agents_rounds', {'n': rounds}),
                                        color: revisionColor)
                                    : _Pill(icon: Icons.verified_outlined, label: context.tr('agents_no_rounds')),
                              ],
                            ),
                        ],
                      ),
                    ),
                    if (steps.isNotEmpty)
                      AnimatedRotation(
                        turns: _open ? 0.5 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(Icons.keyboard_arrow_down_rounded, color: p.textSecondary, size: 28),
                      ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 250),
            crossFadeState: _open && steps.isNotEmpty ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: steps.isEmpty
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Divider(height: 1, color: p.cardBorder),
                        const SizedBox(height: 14),
                        ..._timeline(context, r),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.flag_rounded, size: 18, color: p.primaryDark),
                            const SizedBox(width: 6),
                            Text('${context.tr('agents_total')}: ${formatSeconds(context, _totalMs(steps))}',
                                style: context.text.cardLocation.copyWith(fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  List<Widget> _timeline(BuildContext context, AgentResult r) {
    final steps = r.trace;
    final out = <Widget>[];
    for (var i = 0; i < steps.length; i++) {
      final s = steps[i];
      // A planner step of round n starts revision round n: show why first.
      if (s.agent == 'planner' && s.round > 0) {
        final rev = r.revisions.where((v) => v.round == s.round).firstOrNull;
        out.add(_RevisionBanner(round: s.round, revision: rev));
      }
      out.add(_StepTile(
        step: s,
        result: r,
        isFirst: i == 0,
        isLast: i == steps.length - 1,
        isLastPlanner: s.agent == 'planner' && !steps.skip(i + 1).any((x) => x.agent == 'planner'),
      ));
    }
    return out;
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, this.color});
  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.palette.primaryDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: context.palette.isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c)),
        ],
      ),
    );
  }
}

/// One agent step: node + line on the start side, card on the end side.
class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.step,
    required this.result,
    required this.isFirst,
    required this.isLast,
    required this.isLastPlanner,
  });
  final TraceStep step;
  final AgentResult result;
  final bool isFirst;
  final bool isLast;
  final bool isLastPlanner;

  bool get _isCompose =>
      step.agent == 'orchestrator' && (step.details['task'] == 'compose' || step.input.contains('"compose"'));

  bool get _problem {
    if (step.error != null) return true;
    if (step.agent == 'prep') return step.details['needs_revision'] == true;
    if (step.agent == 'order_check') return (step.details['problems'] as List?)?.isNotEmpty ?? false;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final meta = AgentMeta.of(step.agent);
    final p = context.palette;
    final c = meta.colorOf(context);
    final lineColor = p.border;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Rail
          SizedBox(
            width: 44,
            child: Column(
              children: [
                Container(width: 2, height: 8, color: isFirst ? Colors.transparent : lineColor),
                AgentAvatar(meta, size: 40),
                Expanded(child: Container(width: 2, color: isLast ? Colors.transparent : lineColor)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Card
          Expanded(
            child: Container(
              margin: const EdgeInsets.only(bottom: 12, top: 4),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              decoration: BoxDecoration(
                color: _problem ? revisionColor.withValues(alpha: p.isDark ? 0.10 : 0.05) : p.background,
                borderRadius: BorderRadius.circular(AppRadius.button),
                border: Border.all(color: _problem ? revisionColor.withValues(alpha: 0.5) : p.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(meta.nameOf(context),
                            style: context.text.cardTitle.copyWith(fontSize: 14.5, color: p.black)),
                      ),
                      if (meta.isCode) ...[const SizedBox(width: 6), _Tag(context.tr('badge_code'), c)],
                      if (step.round > 0) ...[
                        const SizedBox(width: 6),
                        _Tag(context.trf('badge_round', {'n': step.round}), revisionColor),
                      ],
                      const Spacer(),
                      Icon(Icons.schedule_rounded, size: 13, color: p.textSecondary),
                      const SizedBox(width: 3),
                      Text(formatSeconds(context, step.durationMs),
                          textDirection: TextDirection.ltr,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(_summary(context), style: TextStyle(fontSize: 13, height: 1.55, color: p.textPrimary)),
                  ..._extras(context, c),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _summary(BuildContext context) {
    final d = step.details;
    if (step.error != null) return '⚠ ${step.error}';
    switch (step.agent) {
      case 'orchestrator':
        if (_isCompose) return context.tr('d_compose');
        if (d['task'] == 'smalltalk') return context.tr('d_smalltalk');
        if (d['task'] == 'time_limit') return context.tr('d_time_limit');
        if (d['by'] == 'form') return context.tr('d_route_form');
        final intent = (d['intent'] as String?) ?? result.intent;
        return context.trf('d_route', {'intent': context.tr('intent_$intent')});
      case 'discovery':
        final n = (d['places'] as List?)?.length ?? result.places.length;
        return context.trf('d_discovery', {'n': n});
      case 'expert':
        return context.tr(d['answered'] == true && result.intent != 'trip' ? 'd_expert_answer' : 'd_expert');
      case 'planner':
        if (step.round > 0) return context.tr('d_planner_rev');
        final n = (d['days'] as List?)?.length ?? result.plan?.days.length ?? 0;
        return context.trf('d_planner', {'n': n});
      case 'order_check':
        final n = _orderProblems().length;
        return n == 0 ? context.tr('d_order_ok') : context.trf('d_order_bad', {'n': n});
      case 'prep':
        if (result.plan == null) return context.tr('d_prep_visit');
        final needs = d['needs_revision'] == true ||
            (d.isEmpty && result.revisions.any((v) => v.round == step.round + 1 && v.problems.any((x) => x.source == 'prep')));
        return context.tr(needs ? 'd_prep_bad' : 'd_prep_ok');
    }
    return step.output;
  }

  List<String> _orderProblems() {
    final list = step.details['problems'];
    if (list is List) return [for (final x in list) if (x is Map) '${x['issue']}'];
    // Older trips: problems recorded in the revision that followed.
    return [
      for (final v in result.revisions.where((v) => v.round == step.round + 1))
        for (final x in v.problems.where((x) => x.source == 'order_check')) x.issue,
    ];
  }

  List<Widget> _extras(BuildContext context, Color c) {
    final d = step.details;
    final p = context.palette;
    final out = <Widget>[];
    void gap() => out.add(const SizedBox(height: 8));

    switch (step.agent) {
      case 'discovery':
        final names = d['places'] is List
            ? [for (final x in d['places'] as List) '$x']
            : [for (final x in result.places) x.name];
        if (names.isNotEmpty) {
          gap();
          out.add(Wrap(spacing: 6, runSpacing: 6, children: [for (final n in names) _Chip(n, c)]));
        }
      case 'expert':
        final names = d['places'] is List ? [for (final x in d['places'] as List) '$x'] : const <String>[];
        if (names.isNotEmpty && result.intent != 'trip') {
          gap();
          out.add(Wrap(spacing: 6, runSpacing: 6, children: [for (final n in names) _Chip(n, c)]));
        }
      case 'planner':
        final days = d['days'] is List
            ? [
                for (final x in d['days'] as List)
                  if (x is Map) (x['day'], '${x['title']}', [for (final n in (x['places'] as List? ?? const [])) '$n'])
              ]
            : (step.round == 0 || isLastPlanner)
                ? [for (final x in result.plan?.days ?? const <PlanDay>[]) (x.day, x.title, <String>[])]
                : const <(Object?, String, List<String>)>[];
        if (days.isNotEmpty) {
          gap();
          for (final x in days) {
            out.add(Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Tag(context.trf('day_short', {'n': x.$1 ?? ''}), c),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      x.$3.isEmpty ? x.$2 : '${x.$2} — ${x.$3.join('، ')}',
                      style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textSecondary),
                    ),
                  ),
                ],
              ),
            ));
          }
        }
        // What changed (revision rounds).
        final changes = (d['changes'] as String?) ?? (isLastPlanner ? result.plan?.changes : null);
        if (step.round > 0 && changes != null && changes.trim().isNotEmpty) {
          gap();
          out.add(_Callout(
            icon: Icons.auto_fix_high_rounded,
            title: context.tr('revision_changed'),
            body: changes,
            color: context.palette.primaryDark,
          ));
        }
      case 'order_check':
        final probs = _orderProblems();
        if (probs.isNotEmpty) {
          gap();
          for (final x in probs) {
            out.add(_ProblemLine(x));
          }
        }
      case 'prep':
        final weather = d['weather'] is List
            ? [for (final x in d['weather'] as List) if (x is Map) x.cast<String, dynamic>()]
            : [
                for (final w in result.prep?.weather ?? const <DayWeather>[])
                  {'day': w.day, 'temp_max': w.tempMax, 'rainy': w.rainy, 'very_hot': w.veryHot}
              ];
        if (weather.isNotEmpty) {
          gap();
          out.add(Wrap(spacing: 6, runSpacing: 6, children: [
            for (final w in weather)
              _Chip(
                '${context.trf('day_short', {'n': w['day'] ?? ''})} · '
                '${w['temp_max'] is num ? '${(w['temp_max'] as num).round()}°' : '—'}'
                '${w['rainy'] == true ? ' · ${context.tr('w_rainy')}' : ''}'
                '${w['very_hot'] == true ? ' · ${context.tr('w_hot')}' : ''}',
                c,
                icon: w['rainy'] == true ? Icons.water_drop_outlined : Icons.thermostat_rounded,
              ),
          ]));
        }
        final probs = d['problems'] is List
            ? [for (final x in d['problems'] as List) if (x is Map) '${x['issue']}']
            : const <String>[];
        if (probs.isNotEmpty) {
          gap();
          for (final x in probs) {
            out.add(_ProblemLine(x));
          }
        }
    }
    return out;
  }
}

/// Highlighted block before a revised plan: what was wrong and who said so.
class _RevisionBanner extends StatelessWidget {
  const _RevisionBanner({required this.round, required this.revision});
  final int round;
  final Revision? revision;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final problems = revision?.problems ?? const <RevisionProblem>[];
    return Container(
      margin: const EdgeInsetsDirectional.only(start: 8, bottom: 12, top: 2),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: revisionColor.withValues(alpha: p.isDark ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(AppRadius.button),
        border: Border.all(color: revisionColor.withValues(alpha: 0.7), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.sync_rounded, color: revisionColor, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(context.trf('revision_round', {'n': round}),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: revisionColor)),
              ),
              // Planner ⇄ Prep icons
              AgentAvatar(AgentMeta.of('prep'), size: 26),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(Icons.swap_horiz_rounded, size: 18, color: revisionColor),
              ),
              AgentAvatar(AgentMeta.of('planner'), size: 26),
            ],
          ),
          if (problems.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(context.tr('revision_found'),
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.textPrimary)),
            const SizedBox(height: 6),
            for (final x in problems)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Tag(AgentMeta.of(x.source).nameOf(context), AgentMeta.of(x.source).colorOf(context)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${x.day != null ? '${context.trf('day_short', {'n': x.day!})}: ' : ''}${x.issue}',
                        style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.subdirectory_arrow_left_rounded, size: 16, color: p.textSecondary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(context.tr('revision_sent'),
                    style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: p.textSecondary)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, this.color);
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.palette.isDark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label, this.color, {this.icon});
  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
          Flexible(
            child: Text(label,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: context.palette.textPrimary)),
          ),
        ],
      ),
    );
  }
}

class _ProblemLine extends StatelessWidget {
  const _ProblemLine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.report_gmailerrorred_rounded, size: 16, color: revisionColor),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 12.5, height: 1.5, color: context.palette.textPrimary)),
          ),
        ],
      ),
    );
  }
}

class _Callout extends StatelessWidget {
  const _Callout({required this.icon, required this.title, required this.body, required this.color});
  final IconData icon;
  final String title;
  final String body;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.palette.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color)),
                const SizedBox(height: 2),
                Text(body, style: TextStyle(fontSize: 12.5, height: 1.5, color: context.palette.textPrimary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
