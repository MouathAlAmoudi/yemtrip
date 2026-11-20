import 'package:material_ui/material_ui.dart';

import '../core/l10n/app_strings.dart';
import '../core/theme/app_theme.dart';

class FilterOption<T> {
  const FilterOption(this.value, this.label);
  final T? value;
  final String label;
}

/// Figma filter pill: 30pt high, radius 24, 12/400 label + ▼ (7pt).
/// Teal (no stroke) when [primary] or when a value is selected; otherwise
/// white with a #BABABA stroke.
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
    final active = primary || value != null;
    final selectedLabel = options.where((o) => o.value == value && value != null).map((o) => o.label).firstOrNull;
    return Material(
      color: active ? context.palette.primary : context.palette.surface,
      shape: StadiumBorder(side: active ? BorderSide.none : BorderSide(color: context.palette.hint, width: 1)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () async {
          final picked = await showModalBottomSheet<FilterOption<T>>(
            context: context,
            builder: (ctx) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 24, 8),
                    child: Text(label, style: Theme.of(context).textTheme.titleLarge),
                  ),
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
          );
          if (picked != null) onChanged(picked.value);
        },
        child: Container(
          height: 30,
          constraints: const BoxConstraints(minWidth: 64),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(selectedLabel ?? label, style: context.text.chip),
              const SizedBox(width: 6),
              CustomPaint(size: const Size(7, 7), painter: _TrianglePainter(context.palette.black)),
            ],
          ),
        ),
      ),
    );
  }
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
