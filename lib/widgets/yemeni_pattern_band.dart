import 'package:material_ui/material_ui.dart';

/// Subtle decorative band (≈30pt tall) that repeats horizontally.
/// Original geometric pattern inspired by traditional Yemeni architecture:
///  • stepped roof parapets of Sana'a / Hadramawt tower houses → rows of small triangles on both edges
///  • qamariya-style window lattice → a chain of diamonds with a hollow centre
///  • carved wall friezes → fine zigzag lines between the diamonds
/// Light tints of the brand colors at low opacity; a separate palette is used in dark mode.
class YemeniPatternBand extends StatelessWidget {
  const YemeniPatternBand({super.key, this.height = 30});
  final double height;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(painter: YemeniPatternPainter(palette: dark ? PatternPalette.dark : PatternPalette.light)),
        ),
      ),
    );
  }
}

class PatternPalette {
  const PatternPalette({
    required this.background,
    required this.diamond,
    required this.diamondCore,
    required this.parapet,
    required this.zigzag,
  });

  final Color background;
  final Color diamond;
  final Color diamondCore;
  final Color parapet;
  final Color zigzag;

  // Brand: green #00A8A8, brown #564140, white #F7FBFC.
  static const light = PatternPalette(
    background: Color(0x0A00A8A8), // 4% green wash
    diamond: Color(0x3300A8A8), // 20% green
    diamondCore: Color(0xFFF7FBFC),
    parapet: Color(0x24564140), // 14% brown
    zigzag: Color(0x2E00A8A8), // 18% green
  );

  static const dark = PatternPalette(
    background: Color(0x0F00A8A8), // 6% green wash
    diamond: Color(0x4D00A8A8), // 30% green
    diamondCore: Color(0xFF121A1B), // matches the dark surface
    parapet: Color(0x1FF7FBFC), // 12% white
    zigzag: Color(0x3D00A8A8), // 24% green
  );
}

class YemeniPatternPainter extends CustomPainter {
  YemeniPatternPainter({required this.palette});
  final PatternPalette palette;

  /// Width of one repeating tile.
  static const tile = 24.0;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final mid = h / 2;
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.background);

    final parapet = Paint()..color = palette.parapet;
    final diamond = Paint()..color = palette.diamond;
    final core = Paint()..color = palette.diamondCore;
    final zig = Paint()
      ..color = palette.zigzag
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeJoin = StrokeJoin.miter;

    final tri = h * 0.17; // parapet height (~5pt)
    final dHalfW = tile * 0.30; // diamond half-width
    final dHalfH = h * 0.24; // diamond half-height
    final count = (size.width / tile).ceil() + 1;

    // Zigzag friezes above and below the diamond chain.
    for (final y in [h * 0.30, h * 0.70]) {
      final path = Path()..moveTo(0, y);
      for (var i = 0; i < count * 2; i++) {
        final x = (i + 1) * tile / 2;
        path.lineTo(x, i.isEven ? y - h * 0.05 : y);
      }
      canvas.drawPath(path, zig);
    }

    for (var i = 0; i < count; i++) {
      final x0 = i * tile;
      final cx = x0 + tile / 2;

      // Stepped parapets: triangles hanging from the top edge, rising from the bottom edge,
      // offset by half a tile so the two rows interlock.
      canvas.drawPath(
        Path()
          ..moveTo(x0 + 2, 0)
          ..lineTo(x0 + tile / 2, tri)
          ..lineTo(x0 + tile - 2, 0)
          ..close(),
        parapet,
      );
      canvas.drawPath(
        Path()
          ..moveTo(cx + 2, h)
          ..lineTo(cx + tile / 2, h - tri)
          ..lineTo(cx + tile - 2, h)
          ..close(),
        parapet,
      );

      // Lattice diamond with a hollow centre.
      canvas.drawPath(
        Path()
          ..moveTo(cx, mid - dHalfH)
          ..lineTo(cx + dHalfW, mid)
          ..lineTo(cx, mid + dHalfH)
          ..lineTo(cx - dHalfW, mid)
          ..close(),
        diamond,
      );
      canvas.drawPath(
        Path()
          ..moveTo(cx, mid - dHalfH * 0.42)
          ..lineTo(cx + dHalfW * 0.42, mid)
          ..lineTo(cx, mid + dHalfH * 0.42)
          ..lineTo(cx - dHalfW * 0.42, mid)
          ..close(),
        core,
      );

      // Small dot between diamonds (like the carved studs on Hadrami doors).
      canvas.drawCircle(Offset(x0, mid), 1.3, diamond);
    }
  }

  @override
  bool shouldRepaint(YemeniPatternPainter old) => old.palette != palette;
}
