import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/festival_provider.dart';
import '../theme/uphaar_theme.dart';
import 'santa_logo.dart' show SnowOverlay;

/// Tap anywhere on it and the festival's emoji fly out from your finger, with a joke underneath.
/// It is a toy, so it skips the animation when the phone asks for less motion (the joke still changes).
class TapBurst extends StatefulWidget {
  const TapBurst({
    super.key,
    required this.child,
    required this.particles,
    required this.captions,
    this.captionColor,
  });

  final Widget child;
  final List<String> particles;
  final List<String> captions;
  final Color? captionColor;

  @override
  State<TapBurst> createState() => _TapBurstState();
}

class _Particle {
  _Particle(this.origin, this.glyph, this.dx, this.dy, this.spin);
  final Offset origin;
  final String glyph;
  final double dx, dy, spin;
}

class _TapBurstState extends State<TapBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  final List<_Particle> _particles = [];
  int _taps = 0;
  String _caption = '';

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _pop(Offset at) {
    final captions = widget.captions;
    setState(() {
      _taps += 1;
      _caption = captions.isEmpty
          ? ''
          : captions[(_taps - 1) % captions.length];
    });
    if (MediaQuery.disableAnimationsOf(context) || widget.particles.isEmpty) {
      return;
    }
    _particles
      ..clear()
      ..addAll(
        List.generate(9, (i) {
          final angle = -math.pi / 2 + ((i / 8) - 0.5) * math.pi * 1.4;
          final dist = 80.0 + ((i * 37) % 70);
          return _Particle(
            at,
            widget.particles[(i + _taps) % widget.particles.length],
            math.cos(angle) * dist,
            math.sin(angle) * dist + 40,
            ((i * 61) % 200 - 100) / 100,
          );
        }),
      );
    _c.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          key: const ValueKey('tap-burst'),
          behavior: HitTestBehavior.translucent,
          onTapUp: (d) => _pop(d.localPosition),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              widget.child,
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (context, _) => CustomPaint(
                      painter: _BurstPainter(_particles, _c.value),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          _caption.isEmpty ? 'Tap the card for a surprise.' : _caption,
          key: const ValueKey('burst-caption'),
          style: TextStyle(
            fontSize: 12.5,
            color: widget.captionColor ?? p.muted,
          ),
        ),
        if (_taps >= 7)
          Text(
            '(Okay, you really like tapping.)',
            style: TextStyle(
              fontSize: 12,
              color: widget.captionColor ?? p.muted,
            ),
          ),
      ],
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.particles, this.t);
  final List<_Particle> particles;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0 || t == 1) return;
    final eased = Curves.easeOutCubic.transform(t);
    for (final q in particles) {
      final tp = TextPainter(
        text: TextSpan(text: q.glyph, style: const TextStyle(fontSize: 22)),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(
        q.origin.dx + q.dx * eased,
        q.origin.dy + q.dy * eased - 6,
      );
      canvas.rotate(q.spin * eased);
      canvas.saveLayer(
        Rect.fromLTWH(-20, -20, 60, 60),
        Paint()
          ..color = Colors.white.withValues(alpha: (1 - t).clamp(0.0, 1.0)),
      );
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) => old.t != t;
}

/// The four steps, lit as they are done: diyas at Diwali, hearts at Valentine's, whatever the festival uses.
class ProgressLights extends StatelessWidget {
  const ProgressLights({
    super.key,
    required this.steps,
    required this.done,
    required this.glyph,
    this.community,
  });

  final List<String> steps;
  final List<bool> done;
  final String glyph;

  /// Everyone's progress together (Diwali's wall of diyas).
  final ({int lit, int total})? community;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final lit = done.where((d) => d).length;
    return Container(
      key: const ValueKey('progress-lights'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'YOUR PROGRESS',
                style: TextStyle(
                  color: p.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              Text(
                '$lit of ${steps.length} lit',
                key: const ValueKey('lit-count'),
                style: TextStyle(color: p.muted, fontSize: 12.5),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 18,
            runSpacing: 12,
            children: [
              for (var i = 0; i < steps.length; i++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 350),
                      opacity: done[i] ? 1 : 0.3,
                      child: AnimatedScale(
                        duration: const Duration(milliseconds: 350),
                        scale: done[i] ? 1.12 : 1,
                        child: ColorFiltered(
                          colorFilter: done[i]
                              ? const ColorFilter.mode(
                                  Colors.transparent,
                                  BlendMode.dst,
                                )
                              : const ColorFilter.matrix(<double>[
                                  0.2126, 0.7152, 0.0722, 0, 0, //
                                  0.2126, 0.7152, 0.0722, 0, 0,
                                  0.2126, 0.7152, 0.0722, 0, 0,
                                  0, 0, 0, 1, 0,
                                ]),
                          child: Text(
                            glyph,
                            style: const TextStyle(fontSize: 24),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      steps[i],
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: done[i] ? FontWeight.w600 : FontWeight.w400,
                        color: done[i] ? p.ink : p.muted,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (community != null && community!.total > 0) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                key: const ValueKey('community-bar'),
                value: community!.lit / community!.total,
                minHeight: 8,
                color: p.primary,
                backgroundColor: p.surfaceTint,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '$glyph ${community!.lit} of ${community!.total} lit across the group',
              key: const ValueKey('community-text'),
              style: TextStyle(color: p.muted, fontSize: 12.5),
            ),
          ],
        ],
      ),
    );
  }
}

/// Counts down to the next 1 January, midnight on this phone's clock.
class NewYearCountdown extends StatefulWidget {
  const NewYearCountdown({super.key, this.now});

  /// For tests: the clock.
  final DateTime Function()? now;

  @override
  State<NewYearCountdown> createState() => _NewYearCountdownState();
}

class _NewYearCountdownState extends State<NewYearCountdown> {
  Timer? _timer;
  late Duration _left;

  DateTime get _now => (widget.now ?? DateTime.now)();

  static Duration until(DateTime now) =>
      DateTime(now.year + 1, 1, 1).difference(now);

  @override
  void initState() {
    super.initState();
    _left = until(_now);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _left = until(_now));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static String format(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours % 24;
    return '${d.inDays}d ${two(h)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)} to midnight';
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      '🎆 ${format(_left)}',
      key: const ValueKey('countdown'),
      style: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// Decoration for the festival in season: snow at Christmas, the festival's own emoji for the rest.
/// Draws nothing when the app is not dressed for a festival, or the phone asks for less motion.
class FestivalFx extends StatelessWidget {
  const FestivalFx({super.key, this.count = 18});

  final int count;

  @override
  Widget build(BuildContext context) {
    // The palette decides: it is the festival's palette only when the app is dressed for one.
    final palette = UphaarPalette.of(context);
    if (palette.festivalId == null) return const SizedBox.shrink();
    if (palette.effects.contains('snow')) return SnowOverlay(flakes: count);
    final glyphs =
        context
            .watch<FestivalProvider?>()
            ?.registry
            .byId(palette.festivalId)
            ?.particles ??
        const <String>[];
    if (glyphs.isEmpty) return const SizedBox.shrink();
    return ParticleOverlay(glyphs: glyphs, count: (count * 0.6).round());
  }
}

/// Emoji drifting down the screen, slowly. Does nothing when the phone asks for reduced motion.
class ParticleOverlay extends StatefulWidget {
  const ParticleOverlay({super.key, required this.glyphs, this.count = 12});

  final List<String> glyphs;
  final int count;

  @override
  State<ParticleOverlay> createState() => _ParticleOverlayState();
}

class _ParticleOverlayState extends State<ParticleOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 26),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context) || widget.glyphs.isEmpty) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            size: Size.infinite,
            painter: _DriftPainter(widget.glyphs, widget.count, _c.value),
          ),
        ),
      ),
    );
  }
}

class _DriftPainter extends CustomPainter {
  _DriftPainter(this.glyphs, this.count, this.t);

  final List<String> glyphs;
  final int count;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < count; i++) {
      final speed = 0.6 + ((i * 7) % 10) / 14;
      final fall = (((i * 37) % 100) / 100 + t * speed * 3) % 1.0;
      final sway =
          math.sin(t * math.pi * 2 * 3 * speed + i) * (8 + (i * 5) % 14);
      final tp = TextPainter(
        text: TextSpan(
          text: glyphs[i % glyphs.length],
          style: TextStyle(
            fontSize: 14.0 + (i * 7) % 14,
            color: Colors.white.withValues(alpha: 0.75),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(
          ((i * 53) % 100) / 100 * size.width + sway,
          fall * (size.height + 40) - 20,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DriftPainter old) => old.t != t;
}
