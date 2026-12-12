import 'package:material_ui/material_ui.dart';

import '../theme/uphaar_theme.dart';

/// Vector brand mark rendered cleanly at any size for all 3 configurable Uphaar themes.
class UphaarLogo extends StatelessWidget {
  const UphaarLogo({super.key, this.size = 48, this.preset});

  final double size;
  final UphaarBrandPreset? preset;

  @override
  Widget build(BuildContext context) {
    final palette = UphaarPalette.of(context);
    final activePreset = preset ?? palette.preset;
    // A festival dresses the mark in its own colours, unless a specific base look was asked for.
    final festivalId = preset == null ? palette.festivalId : null;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _UphaarLogoPainter(
          activePreset,
          festivalId: festivalId,
          tile: palette.primary,
        ),
      ),
    );
  }
}

class UphaarBrandLockup extends StatelessWidget {
  const UphaarBrandLockup({
    super.key,
    this.logoSize = 40,
    this.titleSize = 22,
    this.subtitleSize = 13,
    this.titleColor,
    this.subtitleColor,
    this.preset,
  });

  final double logoSize;
  final double titleSize;
  final double subtitleSize;
  final Color? titleColor;
  final Color? subtitleColor;
  final UphaarBrandPreset? preset;

  @override
  Widget build(BuildContext context) {
    final p = preset != null
        ? UphaarPalette.forPresetBrightness(
            preset!,
            Theme.of(context).brightness,
          )
        : UphaarPalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        UphaarLogo(size: logoSize, preset: p.preset),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Uphaar',
              style: TextStyle(
                color: titleColor ?? p.ink,
                fontSize: titleSize,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
                height: 1.08,
              ),
            ),
            Text(
              'Gifting, sorted',
              style: TextStyle(
                color: subtitleColor ?? p.muted,
                fontSize: subtitleSize,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _UphaarLogoPainter extends CustomPainter {
  const _UphaarLogoPainter(this.preset, {this.festivalId, this.tile});

  final UphaarBrandPreset preset;
  final String? festivalId;
  final Color? tile;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 512.0;
    canvas.save();
    canvas.scale(s, s);

    if (festivalId == 'christmas') {
      _paintChristmas(canvas);
    } else if (festivalId != null) {
      // Every other festival: the gift, in the festival's own colour.
      _paintEditorial(canvas, tile: tile);
    } else {
      switch (preset) {
        case UphaarBrandPreset.editorial:
          _paintEditorial(canvas);
          break;
        case UphaarBrandPreset.minimal:
          _paintMinimal(canvas);
          break;
        case UphaarBrandPreset.festive:
          _paintFestive(canvas);
          break;
      }
    }

    canvas.restore();
  }

  /// Pine tile, a red gift with a gold ribbon, and a small Santa hat on the bow.
  void _paintChristmas(Canvas canvas) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 512, 512),
        const Radius.circular(116),
      ),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.44),
          radius: 0.95,
          colors: [Color(0xFF1B6B4A), Color(0xFF0B3D2A)],
        ).createShader(const Rect.fromLTWH(0, 0, 512, 512)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(24, 24, 464, 464),
        const Radius.circular(96),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0x33FFF8F0),
    );
    // Gift body.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(136, 232, 240, 190),
        const Radius.circular(22),
      ),
      Paint()..color = const Color(0xFFC8313A),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(118, 196, 276, 58),
        const Radius.circular(18),
      ),
      Paint()..color = const Color(0xFFE04650),
    );
    // Gold ribbon.
    canvas.drawRect(
      const Rect.fromLTWH(238, 196, 36, 226),
      Paint()..color = const Color(0xFFF2C75C),
    );
    // Bow.
    final bow = Paint()..color = const Color(0xFFF7D77E);
    canvas.drawOval(const Rect.fromLTWH(172, 140, 84, 62), bow);
    canvas.drawOval(const Rect.fromLTWH(256, 140, 84, 62), bow);
    canvas.drawCircle(
      const Offset(256, 190),
      20,
      Paint()..color = const Color(0xFFF2C75C),
    );
    // Santa hat tipped over the bow.
    final hat = Path()
      ..moveTo(236, 150)
      ..cubicTo(250, 70, 330, 52, 372, 96)
      ..cubicTo(340, 92, 300, 112, 292, 150)
      ..close();
    canvas.drawPath(hat, Paint()..color = const Color(0xFFD93A44));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(222, 140, 90, 26),
        const Radius.circular(13),
      ),
      Paint()..color = const Color(0xFFFFF8F0),
    );
    canvas.drawCircle(
      const Offset(376, 96),
      20,
      Paint()..color = const Color(0xFFFFF8F0),
    );
  }

  void _paintEditorial(Canvas canvas, {Color? tile}) {
    final base = tile ?? const Color(0xFF9A4632);
    final hsl = HSLColor.fromColor(base);
    final tileTop = hsl
        .withLightness((hsl.lightness + 0.09).clamp(0.0, 1.0))
        .toColor();
    final tileBottom = hsl
        .withLightness((hsl.lightness - 0.06).clamp(0.0, 1.0))
        .toColor();
    final bgRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 512, 512),
      const Radius.circular(116),
    );
    final bgPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.3, -0.44),
        radius: 0.9,
        colors: [tileTop, tileBottom],
      ).createShader(const Rect.fromLTWH(0, 0, 512, 512));
    canvas.drawRRect(bgRect, bgPaint);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(24, 24, 464, 464),
        const Radius.circular(96),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0x2EF7F3EC),
    );

    final bowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFFDF9), Color(0xFFF2CDB7)],
      ).createShader(const Rect.fromLTWH(160, 90, 200, 100));

    final leftBow = Path()
      ..moveTo(256, 172)
      ..cubicTo(222, 172, 178, 152, 178, 122)
      ..cubicTo(178, 98, 208, 90, 232, 114)
      ..cubicTo(244, 126, 252, 148, 256, 172)
      ..close();
    final rightBow = Path()
      ..moveTo(256, 172)
      ..cubicTo(290, 172, 334, 152, 334, 122)
      ..cubicTo(334, 98, 304, 90, 280, 114)
      ..cubicTo(268, 126, 260, 148, 256, 172)
      ..close();
    canvas.drawPath(leftBow, bowPaint);
    canvas.drawPath(rightBow, bowPaint);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(122, 176, 268, 46),
        const Radius.circular(16),
      ),
      Paint()..color = const Color(0xFFFFFBF6),
    );

    final bodyPath = Path()
      ..moveTo(144, 222)
      ..lineTo(368, 222)
      ..lineTo(368, 316)
      ..cubicTo(368, 378, 318, 418, 256, 418)
      ..cubicTo(194, 418, 144, 378, 144, 316)
      ..close();
    canvas.drawPath(bodyPath, Paint()..color = const Color(0xFFF7F3EC));

    canvas.drawRect(
      const Rect.fromLTWH(239, 176, 34, 242),
      Paint()..color = base,
    );
    canvas.drawRect(
      const Rect.fromLTWH(144, 274, 224, 28),
      Paint()..color = base.withValues(alpha: 0.22),
    );

    canvas.drawCircle(
      const Offset(256, 288),
      24,
      Paint()..color = const Color(0xFFF2CDB7),
    );
    canvas.drawCircle(
      const Offset(256, 288),
      24,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = base,
    );
    canvas.drawCircle(
      const Offset(256, 288),
      7,
      Paint()..color = const Color(0xFF24312C),
    );
  }

  void _paintMinimal(Canvas canvas) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 512, 512),
        const Radius.circular(116),
      ),
      Paint()..color = const Color(0xFFFAF9F6),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(28, 28, 456, 456),
        const Radius.circular(92),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0x1A1E2522),
    );
    canvas.drawCircle(
      const Offset(256, 264),
      168,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0x1F1E2522),
    );

    final uPath = Path()
      ..moveTo(168, 184)
      ..lineTo(168, 288)
      ..cubicTo(168, 342, 206, 382, 256, 382)
      ..cubicTo(306, 382, 344, 342, 344, 288)
      ..lineTo(344, 184);
    canvas.drawPath(
      uPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 26
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF1E2522),
    );

    final clayStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF8C3F2D);
    canvas.drawLine(const Offset(142, 184), const Offset(370, 184), clayStroke);

    final bowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF8C3F2D);
    final leftLoop = Path()
      ..moveTo(256, 184)
      ..cubicTo(228, 184, 198, 164, 198, 138)
      ..cubicTo(198, 116, 224, 110, 242, 132)
      ..cubicTo(250, 142, 254, 162, 256, 184)
      ..close();
    final rightLoop = Path()
      ..moveTo(256, 184)
      ..cubicTo(284, 184, 314, 164, 314, 138)
      ..cubicTo(314, 116, 288, 110, 270, 132)
      ..cubicTo(262, 142, 258, 162, 256, 184)
      ..close();
    canvas.drawPath(leftLoop, bowPaint);
    canvas.drawPath(rightLoop, bowPaint);
    canvas.drawCircle(
      const Offset(256, 184),
      13,
      Paint()..color = const Color(0xFF8C3F2D),
    );
  }

  void _paintFestive(Canvas canvas) {
    final bgRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 512, 512),
      const Radius.circular(116),
    );
    canvas.drawRRect(
      bgRect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.3),
          radius: 0.85,
          colors: [Color(0xFF333A68), Color(0xFF1E2242)],
        ).createShader(const Rect.fromLTWH(0, 0, 512, 512)),
    );
    canvas.drawCircle(
      const Offset(256, 256),
      190,
      Paint()..color = const Color(0x1AE58B2B),
    );

    final petal = Path()
      ..moveTo(256, 100)
      ..cubicTo(272, 130, 278, 154, 256, 178)
      ..cubicTo(234, 154, 240, 130, 256, 100)
      ..close();
    canvas.drawPath(petal, Paint()..color = const Color(0xFFF9C97B));

    final bowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFF9C97B);
    final leftBow = Path()
      ..moveTo(256, 178)
      ..cubicTo(218, 176, 176, 156, 172, 126)
      ..cubicTo(170, 104, 200, 100, 226, 126)
      ..cubicTo(242, 142, 250, 160, 256, 178)
      ..close();
    final rightBow = Path()
      ..moveTo(256, 178)
      ..cubicTo(294, 176, 336, 156, 340, 126)
      ..cubicTo(342, 104, 312, 100, 286, 126)
      ..cubicTo(270, 142, 262, 160, 256, 178)
      ..close();
    canvas.drawPath(leftBow, bowPaint);
    canvas.drawPath(rightBow, bowPaint);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(128, 182, 256, 44),
        const Radius.circular(16),
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF9C97B), Color(0xFFE58B2B), Color(0xFFC65D1E)],
        ).createShader(const Rect.fromLTWH(128, 182, 256, 44)),
    );

    final bodyPath = Path()
      ..moveTo(150, 226)
      ..lineTo(362, 226)
      ..lineTo(362, 314)
      ..cubicTo(362, 374, 314, 414, 256, 414)
      ..cubicTo(198, 414, 150, 374, 150, 314)
      ..close();
    canvas.drawPath(bodyPath, Paint()..color = const Color(0xFFFDF7EE));

    canvas.drawRect(
      const Rect.fromLTWH(239, 182, 34, 232),
      Paint()..color = const Color(0xFFC65D1E),
    );
    canvas.drawCircle(
      const Offset(256, 296),
      28,
      Paint()..color = const Color(0xFF24294A),
    );
    canvas.drawCircle(
      const Offset(256, 296),
      28,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = const Color(0xFFF9C97B),
    );

    _drawSparkle(canvas, const Offset(256, 296), 18, const Color(0xFFF9C97B));
    _drawSparkle(canvas, const Offset(114, 156), 14, const Color(0xD9F9C97B));
    _drawSparkle(canvas, const Offset(398, 156), 14, const Color(0xD9F9C97B));
  }

  void _drawSparkle(Canvas canvas, Offset c, double r, Color color) {
    final inner = r * 0.28;
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + inner, c.dy - inner)
      ..lineTo(c.dx + r, c.dy)
      ..lineTo(c.dx + inner, c.dy + inner)
      ..lineTo(c.dx, c.dy + r)
      ..lineTo(c.dx - inner, c.dy + inner)
      ..lineTo(c.dx - r, c.dy)
      ..lineTo(c.dx - inner, c.dy - inner)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _UphaarLogoPainter oldDelegate) =>
      oldDelegate.preset != preset;
}
