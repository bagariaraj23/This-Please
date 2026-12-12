import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/uphaar_theme.dart';

/// A small vector Santa: hat, pom-pom, face and beard. Draws on a transparent
/// background, so it sits on any disc or card.
class SantaLogo extends StatelessWidget {
  const SantaLogo({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: const CustomPaint(painter: _SantaPainter()),
    );
  }
}

class _SantaPainter extends CustomPainter {
  const _SantaPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 100.0;
    canvas.save();
    canvas.scale(s, s);

    const hatRed = Color(0xFFD93A44);
    const hatDark = Color(0xFFB02530);
    const white = Color(0xFFFFFAF3);
    const skin = Color(0xFFF6CDB0);

    // Face.
    canvas.drawOval(const Rect.fromLTWH(29, 36, 42, 40), Paint()..color = skin);

    // Beard: a full, scalloped shape around the lower face.
    final beard = Path()
      ..moveTo(26, 52)
      ..cubicTo(24, 72, 34, 92, 50, 94)
      ..cubicTo(66, 92, 76, 72, 74, 52)
      ..cubicTo(68, 62, 60, 60, 50, 62)
      ..cubicTo(40, 60, 32, 62, 26, 52)
      ..close();
    canvas.drawPath(beard, Paint()..color = white);
    canvas.drawPath(
      beard,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFC7BBAE),
    );

    // Moustache.
    final stache = Paint()..color = white;
    final stacheLine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = const Color(0xFFC7BBAE);
    for (final r in const [
      Rect.fromLTWH(33, 53, 18, 11),
      Rect.fromLTWH(49, 53, 18, 11),
    ]) {
      canvas.drawOval(r, stache);
      canvas.drawOval(r, stacheLine);
    }

    // Cheeks, nose and eyes.
    canvas.drawCircle(
      const Offset(36, 52),
      4.2,
      Paint()..color = const Color(0x33E0575E),
    );
    canvas.drawCircle(
      const Offset(64, 52),
      4.2,
      Paint()..color = const Color(0x33E0575E),
    );
    canvas.drawCircle(
      const Offset(50, 54),
      4.2,
      Paint()..color = const Color(0xFFE88A7A),
    );
    final eye = Paint()..color = const Color(0xFF2A2A2A);
    canvas.drawCircle(const Offset(41, 47), 2.2, eye);
    canvas.drawCircle(const Offset(59, 47), 2.2, eye);

    // Hat body, tipping to one side.
    final hat = Path()
      ..moveTo(27, 42)
      ..cubicTo(28, 20, 44, 8, 64, 12)
      ..cubicTo(74, 14, 80, 22, 80, 30)
      ..cubicTo(68, 22, 58, 30, 73, 42)
      ..close();
    canvas.drawPath(hat, Paint()..color = hatRed);
    canvas.drawPath(
      Path()
        ..moveTo(52, 14)
        ..cubicTo(40, 18, 32, 28, 30, 42)
        ..lineTo(38, 42)
        ..cubicTo(40, 30, 46, 20, 56, 15)
        ..close(),
      Paint()..color = hatDark,
    );

    // Fur band and pom-pom.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(23, 36, 54, 13),
        const Radius.circular(6.5),
      ),
      Paint()..color = white,
    );
    canvas.drawCircle(const Offset(80, 28), 7.5, Paint()..color = white);
    canvas.drawCircle(
      const Offset(80, 28),
      7.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFFC7BBAE),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Gently falling snow. Does nothing when the phone asks for reduced motion.
class SnowOverlay extends StatefulWidget {
  const SnowOverlay({super.key, this.flakes = 28, this.color});

  final int flakes;
  final Color? color;

  @override
  State<SnowOverlay> createState() => _SnowOverlayState();
}

class _SnowOverlayState extends State<SnowOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );
  late final List<_Flake> _flakes = _makeFlakes(widget.flakes);

  static List<_Flake> _makeFlakes(int count) {
    final random = math.Random(7);
    return List.generate(
      count,
      (_) => _Flake(
        x: random.nextDouble(),
        y: random.nextDouble(),
        radius: 1.2 + random.nextDouble() * 2.6,
        speed: 0.6 + random.nextDouble() * 0.9,
        sway: 6 + random.nextDouble() * 14,
        phase: random.nextDouble() * math.pi * 2,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color =
        widget.color ?? (dark ? Colors.white : const Color(0xFF8FA6BF));
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            size: Size.infinite,
            painter: _SnowPainter(_flakes, _controller.value, color),
          ),
        ),
      ),
    );
  }
}

class _Flake {
  const _Flake({
    required this.x,
    required this.y,
    required this.radius,
    required this.speed,
    required this.sway,
    required this.phase,
  });

  final double x;
  final double y;
  final double radius;
  final double speed;
  final double sway;
  final double phase;
}

class _SnowPainter extends CustomPainter {
  const _SnowPainter(this.flakes, this.t, this.color);

  final List<_Flake> flakes;
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    for (final f in flakes) {
      final fall = (f.y + t * f.speed * 3) % 1.0;
      final dx = math.sin(t * math.pi * 2 * 3 * f.speed + f.phase) * f.sway;
      final alpha = (0.35 + (f.radius / 4)).clamp(0.0, 0.85);
      canvas.drawCircle(
        Offset(f.x * size.width + dx, fall * size.height),
        f.radius,
        Paint()..color = color.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SnowPainter old) =>
      old.t != t || old.color != color;
}

/// The soft cream disc the Santa sits on in the bottom bar.
class SantaDisc extends StatelessWidget {
  const SantaDisc({
    super.key,
    this.size = 62,
    this.selected = false,
    this.child,
  });

  final double size;
  final bool selected;

  /// What sits on the disc. The Santa face when null.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: dark ? const Color(0xFFFFF4E6) : const Color(0xFFFFFBF6),
        border: Border.all(
          color: selected ? p.primary : p.border,
          width: selected ? 3 : 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: p.primary.withValues(alpha: selected ? 0.38 : 0.22),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child ?? SantaLogo(size: size * 0.78),
    );
  }
}
