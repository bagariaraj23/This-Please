import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/uphaar_theme.dart';

/// A small coloured pill, used for event status and countdowns.
class SantaChip extends StatelessWidget {
  const SantaChip({
    super.key,
    required this.label,
    this.icon,
    this.background,
    this.foreground,
  });

  final String label;
  final IconData? icon;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final fg = foreground ?? p.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: background ?? p.primarySoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// One burst of confetti. Plays once and then paints nothing.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key, this.pieces = 70, this.onDone});

  final int pieces;
  final VoidCallback? onDone;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  late final List<_Piece> _pieces = () {
    final r = math.Random(11);
    const colors = [
      Color(0xFFD93A44),
      Color(0xFFF2C75C),
      Color(0xFF1B8A5A),
      Color(0xFFFFFFFF),
      Color(0xFF5BA8E8),
    ];
    return List.generate(
      widget.pieces,
      (_) => _Piece(
        angle: -math.pi / 2 + (r.nextDouble() - 0.5) * math.pi * 1.5,
        speed: 220 + r.nextDouble() * 420,
        spin: (r.nextDouble() - 0.5) * 14,
        size: 5 + r.nextDouble() * 6,
        color: colors[r.nextInt(colors.length)],
      ),
    );
  }();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      widget.onDone?.call();
      return;
    }
    if (!_c.isAnimating && _c.value == 0) {
      _c.forward().whenComplete(() => widget.onDone?.call());
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(_pieces, _c.value),
        ),
      ),
    );
  }
}

class _Piece {
  const _Piece({
    required this.angle,
    required this.speed,
    required this.spin,
    required this.size,
    required this.color,
  });

  final double angle;
  final double speed;
  final double spin;
  final double size;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter(this.pieces, this.t);

  final List<_Piece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * 0.45);
    final seconds = t * 2.4;
    for (final piece in pieces) {
      final dx = math.cos(piece.angle) * piece.speed * seconds;
      final dy =
          math.sin(piece.angle) * piece.speed * seconds +
          0.5 * 900 * seconds * seconds;
      final fade = (1 - ((t - 0.6) / 0.4)).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(origin.dx + dx, origin.dy + dy);
      canvas.rotate(piece.spin * seconds);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: piece.size,
          height: piece.size * 0.55,
        ),
        Paint()..color = piece.color.withValues(alpha: fade),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}

/// A wrapped gift. Tap it and it shakes, the lid pops, and [onOpened] runs.
class GiftBoxReveal extends StatefulWidget {
  const GiftBoxReveal({
    super.key,
    required this.onOpened,
    this.title = 'Your giftee is waiting',
    this.hint = 'Tap the gift to open it',
  });

  final VoidCallback onOpened;
  final String title;
  final String hint;

  @override
  State<GiftBoxReveal> createState() => _GiftBoxRevealState();
}

class _GiftBoxRevealState extends State<GiftBoxReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  bool _opening = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_opening) return;
    setState(() => _opening = true);
    if (MediaQuery.disableAnimationsOf(context)) {
      widget.onOpened();
      return;
    }
    await _c.forward();
    if (mounted) widget.onOpened();
  }

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    return Column(
      children: [
        Text(
          widget.title,
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(widget.hint, style: TextStyle(color: p.muted)),
        const SizedBox(height: 18),
        GestureDetector(
          key: const ValueKey('gift-box'),
          onTap: _open,
          child: SizedBox(
            height: 210,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) {
                    final t = _c.value;
                    final shake = t < 0.45
                        ? math.sin(t / 0.45 * math.pi * 7) *
                              0.09 *
                              (1 - t / 0.45 * 0.3)
                        : 0.0;
                    final pop = t < 0.45
                        ? 0.0
                        : Curves.easeOutBack.transform(
                            ((t - 0.45) / 0.35).clamp(0.0, 1.0),
                          );
                    final fade = t < 0.8
                        ? 1.0
                        : (1 - (t - 0.8) / 0.2).clamp(0.0, 1.0);
                    return Opacity(
                      opacity: fade,
                      child: Transform.rotate(
                        angle: shake,
                        child: CustomPaint(
                          size: const Size(190, 200),
                          painter: _GiftPainter(lift: pop),
                        ),
                      ),
                    );
                  },
                ),
                if (_opening && !MediaQuery.disableAnimationsOf(context))
                  Positioned.fill(
                    child: OverflowBox(
                      maxWidth: 600,
                      maxHeight: 600,
                      child: const SizedBox(
                        width: 400,
                        height: 400,
                        child: ConfettiBurst(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GiftPainter extends CustomPainter {
  const _GiftPainter({required this.lift});

  final double lift;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final bodyTop = size.height * 0.42;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.1, bodyTop, w * 0.8, size.height * 0.52),
      const Radius.circular(14),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0xFFC8313A));
    canvas.drawRect(
      Rect.fromLTWH(w * 0.44, bodyTop, w * 0.12, size.height * 0.52),
      Paint()..color = const Color(0xFFF2C75C),
    );

    canvas.save();
    canvas.translate(0, -lift * 46);
    canvas.rotate(-lift * 0.25);
    final lid = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        w * 0.04,
        bodyTop - size.height * 0.16,
        w * 0.92,
        size.height * 0.2,
      ),
      const Radius.circular(12),
    );
    canvas.drawRRect(lid, Paint()..color = const Color(0xFFE04650));
    canvas.drawRect(
      Rect.fromLTWH(
        w * 0.44,
        bodyTop - size.height * 0.16,
        w * 0.12,
        size.height * 0.2,
      ),
      Paint()..color = const Color(0xFFF2C75C),
    );
    final bow = Paint()..color = const Color(0xFFF7D77E);
    final by = bodyTop - size.height * 0.2;
    canvas.drawOval(Rect.fromLTWH(w * 0.28, by - 22, w * 0.22, 34), bow);
    canvas.drawOval(Rect.fromLTWH(w * 0.5, by - 22, w * 0.22, 34), bow);
    canvas.drawCircle(
      Offset(w * 0.5, by - 4),
      11,
      Paint()..color = const Color(0xFFF2C75C),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GiftPainter old) => old.lift != lift;
}
