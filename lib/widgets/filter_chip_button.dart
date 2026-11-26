import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_strings.dart';
import '../core/theme/app_theme.dart';

class FilterOption<T> {
  const FilterOption(this.value, this.label);
  final T? value;
  final String label;
}

/// Filter with a list of options in a bottom sheet. Teal when [primary] or
/// when a value is selected.
class FilterChipButton<T> extends StatelessWidget {
  const FilterChipButton({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.primary = false,
  });

  final String label;
  final List<FilterOption<T>> options;
  final T? value;
  final ValueChanged<T?> onChanged;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final selectedLabel = options.where((o) => o.value == value && value != null).map((o) => o.label).firstOrNull;
    return FilterPill(
      label: selectedLabel ?? label,
      active: primary || value != null,
      onTap: () async {
        final picked = await showModalBottomSheet<FilterOption<T>>(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.7),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 16),
                    SheetTitle(label),
                    for (final o in [FilterOption<T>(null, context.tr('f_all')), ...options])
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                        title: Text(o.label),
                        trailing: o.value == value
                            ? Icon(Icons.check_circle_rounded, color: context.palette.primary)
                            : null,
                        onTap: () => Navigator.pop(ctx, o),
                      ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        );
        if (picked != null) onChanged(picked.value);
      },
    );
  }
}

/// Figma filter pill look: 30pt high, radius 24, 12/400 label + ▼ (7pt).
/// Teal (no stroke) when [active]; otherwise white with a #BABABA stroke.
class FilterPill extends StatelessWidget {
  const FilterPill({super.key, required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? context.palette.primary : context.palette.surface,
      shape: StadiumBorder(side: active ? BorderSide.none : BorderSide(color: context.palette.hint, width: 1)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Container(
          height: 30,
          constraints: const BoxConstraints(minWidth: 64),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: context.text.chip),
              const SizedBox(width: 6),
              CustomPaint(size: const Size(7, 7), painter: _TrianglePainter(context.palette.black)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Title row at the top of a bottom sheet.
class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 24, 8),
        child: Text(text, style: Theme.of(context).textTheme.titleLarge),
      );
}

/// Minimum rating 0–5 chosen with a slider (0 = all), in steps of 0.5.
class RatingFilterChip extends StatelessWidget {
  const RatingFilterChip({super.key, required this.value, required this.onChanged});
  final double value;
  final ValueChanged<double> onChanged;

  static String format(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1);

  @override
  Widget build(BuildContext context) {
    final label = value > 0 ? context.trf('rating_min_chip', {'n': format(value)}) : context.tr('f_rating');
    return FilterPill(
      label: label,
      active: value > 0,
      onTap: () async {
        final picked = await showModalBottomSheet<double>(
          context: context,
          builder: (ctx) => RatingSheet(initial: value),
        );
        if (picked != null) onChanged(picked);
      },
    );
  }
}

/// Bottom sheet with the minimum-rating slider. Pops the chosen value
/// ("Reset" pops 0).
class RatingSheet extends StatefulWidget {
  const RatingSheet({super.key, required this.initial});
  final double initial;

  @override
  State<RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<RatingSheet> {
  late double _v = widget.initial;

  @override
  Widget build(BuildContext context) {
    final text =
        _v > 0 ? context.trf('rating_min_value', {'n': RatingFilterChip.format(_v)}) : context.tr('rating_any');
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(0, 16, 0, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitle(context.tr('f_rating_min')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Icon(Icons.star_rounded, color: context.palette.primaryDark, size: 22),
                  const SizedBox(width: 6),
                  Expanded(child: Text(text, style: context.text.cardTitle)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Slider(
                value: _v,
                min: 0,
                max: 5,
                divisions: 10,
                label: RatingFilterChip.format(_v),
                activeColor: context.palette.primary,
                semanticFormatterCallback: RatingFilterChip.format,
                onChanged: (v) => setState(() => _v = v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Text('0', style: context.text.cardLocation),
                  const Spacer(),
                  Text('5', style: context.text.cardLocation),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, 0.0),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        foregroundColor: context.palette.black,
                        side: BorderSide(color: context.palette.border),
                      ),
                      child: Text(context.tr('f_reset')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, _v),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        backgroundColor: context.palette.primary,
                        foregroundColor: context.palette.black,
                        elevation: 0,
                      ),
                      child: Text(context.tr('f_apply')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A filter that is not ready yet (price): looks like the others; tapping it
/// shows "قريبًا".
class SoonFilterChip extends StatelessWidget {
  const SoonFilterChip({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => FilterPill(
        label: label,
        active: false,
        onTap: () => ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(context.tr('soon')), duration: const Duration(seconds: 2))),
      );
}

/// Figma "Polygon 2": 7pt black downward triangle.
class _TrianglePainter extends CustomPainter {
  _TrianglePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height * 0.15)
      ..lineTo(size.width, size.height * 0.15)
      ..lineTo(size.width / 2, size.height * 0.9)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TrianglePainter old) => old.color != color;
}
