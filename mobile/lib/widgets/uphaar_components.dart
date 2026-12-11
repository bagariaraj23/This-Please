import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../format.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../theme/uphaar_theme.dart';
import 'uphaar_logo.dart';

class UphaarSectionLabel extends StatelessWidget {
  const UphaarSectionLabel({
    super.key,
    required this.kicker,
    this.title,
    this.subtitle,
    this.trailing,
  });

  final String kicker;
  final String? title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                kicker.toUpperCase(),
                style: TextStyle(
                  color: p.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
        if (title != null) ...[
          const SizedBox(height: 6),
          Text(title!, style: Theme.of(context).textTheme.headlineMedium),
        ],
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    );
  }
}

class UphaarSurfaceCard extends StatelessWidget {
  const UphaarSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
    this.borderColor,
    this.radius = 22,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor ?? p.border),
    );
    return Material(
      color: color ?? p.card,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap,
              child: Padding(padding: padding, child: child),
            ),
    );
  }
}

/// Loads `/api/...` media via `ApiService` (so Bearer auth works for private avatars/items),
/// and falls back to `Image.network` for public shop CDN URLs.
class UphaarMediaImage extends StatefulWidget {
  const UphaarMediaImage({
    super.key,
    required this.src,
    required this.width,
    required this.height,
    required this.fallback,
    this.fit = BoxFit.cover,
  });

  final String src;
  final double width;
  final double height;
  final Widget fallback;
  final BoxFit fit;

  @override
  State<UphaarMediaImage> createState() => _UphaarMediaImageState();
}

class _UphaarMediaImageState extends State<UphaarMediaImage> {
  Uint8List? _bytes;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant UphaarMediaImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.src != widget.src) {
      _bytes = null;
      _failed = false;
      _resolve();
    }
  }

  Future<void> _resolve() async {
    final src = widget.src.trim();
    if (src.isEmpty || !src.startsWith('/')) return;
    ApiService? api;
    try {
      api = context.read<ApiService>();
    } catch (_) {
      api = null;
    }
    if (api == null) return;
    final data = await api.fetchProtectedBytes(src);
    if (!mounted) return;
    setState(() {
      _bytes = data;
      _failed = data == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final src = widget.src.trim();
    if (src.isEmpty || _failed) return widget.fallback;

    if (src.startsWith('/')) {
      if (_bytes != null) {
        return Image.memory(
          _bytes!,
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          gaplessPlayback: true,
        );
      }
      // Also try Image.network as a backup when ApiService isn't mounted (e.g. unit tests)
      ApiService? api;
      try {
        api = context.read<ApiService>();
      } catch (_) {
        api = null;
      }
      if (api != null) return widget.fallback;
      final resolved = apiMediaUrl(AppConfig.apiBaseUrl, src);
      if (resolved.isEmpty) return widget.fallback;
      return Image.network(
        resolved,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        errorBuilder: (_, _, _) => widget.fallback,
      );
    }

    return Image.network(
      src,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      errorBuilder: (_, _, _) => widget.fallback,
    );
  }
}

class UphaarPortrait extends StatelessWidget {
  const UphaarPortrait({
    super.key,
    required this.name,
    this.src = '',
    this.size = 76,
  });

  final String name;
  final String src;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final letter = (name.trim().isEmpty ? '?' : name.trim()[0]).toUpperCase();
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.primarySoft,
        shape: BoxShape.circle,
        border: Border.all(color: p.border),
      ),
      child: Text(
        letter,
        style: TextStyle(
          color: p.primary,
          fontSize: size * 0.38,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    if (src.isEmpty) return fallback;
    return ClipOval(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: p.surfaceTint, shape: BoxShape.circle),
        child: UphaarMediaImage(
          src: src,
          width: size,
          height: size,
          fallback: fallback,
        ),
      ),
    );
  }
}

class UphaarProductImage extends StatelessWidget {
  const UphaarProductImage({
    super.key,
    required this.src,
    this.size = 68,
    this.radius = 14,
  });

  final String src;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.surfaceTint,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: p.border),
      ),
      child: Icon(
        Icons.card_giftcard_outlined,
        color: p.muted,
        size: size * 0.4,
      ),
    );
    if (src.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: p.surfaceTint,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: p.border),
        ),
        child: UphaarMediaImage(
          src: src,
          width: size,
          height: size,
          fallback: fallback,
        ),
      ),
    );
  }
}

class UphaarPrivacyBanner extends StatelessWidget {
  const UphaarPrivacyBanner({
    super.key,
    required this.anonymous,
    required this.title,
    required this.body,
    this.extra,
  });

  final bool anonymous;
  final String title;
  final String body;
  final String? extra;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final bg = anonymous ? p.deep : p.sage;
    final fg = anonymous ? p.onDeep : p.onSage;
    final accent = anonymous ? p.deepAccent : p.onSage;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            anonymous
                ? Icons.visibility_off_outlined
                : Icons.verified_user_outlined,
            size: 20,
            color: accent,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toUpperCase(),
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(body, style: TextStyle(color: fg, height: 1.45)),
                if (extra != null && extra!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    extra!,
                    style: TextStyle(
                      color: fg.withValues(alpha: 0.88),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class UphaarPotRing extends StatelessWidget {
  const UphaarPotRing({
    super.key,
    required this.totalPaise,
    required this.chipInCount,
    this.targetPaise,
  });

  final int totalPaise;
  final int chipInCount;
  final int? targetPaise;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final hasTarget = targetPaise != null && targetPaise! > 0;
    final goal = hasTarget ? targetPaise! : math.max(totalPaise, 100);
    final ratio = totalPaise <= 0 ? 0.0 : (totalPaise / goal).clamp(0.0, 1.0);
    final met = hasTarget && totalPaise >= targetPaise!;

    return UphaarSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: ratio),
            duration: Duration(
              milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 700,
            ),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return SizedBox(
                width: 92,
                height: 92,
                child: CustomPaint(
                  painter: _PotRingPainter(
                    progress: value,
                    trackColor: p.surfaceTint,
                    fillColor: p.primary,
                  ),
                  child: Center(
                    child: Text(
                      hasTarget ? '${(ratio * 100).round()}%' : '$chipInCount',
                      style: TextStyle(
                        color: p.ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SHARED POT',
                  style: TextStyle(
                    color: p.muted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  inr(totalPaise),
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  '$chipInCount chip-in${chipInCount == 1 ? '' : 's'}'
                  '${hasTarget ? ' · aiming for ${inr(targetPaise!)}' : ''}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Text(
                  met
                      ? 'The aim is met. Names stay off this ring.'
                      : 'Names and amounts stay off this ring.',
                  style: TextStyle(
                    color: p.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PotRingPainter extends CustomPainter {
  const _PotRingPainter({
    required this.progress,
    required this.trackColor,
    required this.fillColor,
  });

  final double progress;
  final Color trackColor;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - 10) / 2;
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..color = trackColor;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;
    final fillPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..color = fillColor;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _PotRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.fillColor != fillColor;
}

class UphaarStatusStamp extends StatelessWidget {
  const UphaarStatusStamp({
    super.key,
    required this.label,
    this.highlight = false,
  });

  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final bg = highlight ? p.primarySoft : p.sage;
    final fg = highlight ? p.primary : p.onSage;
    return TweenAnimationBuilder<double>(
      tween: Tween(
        begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0.88,
        end: 1,
      ),
      duration: Duration(
        milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 380,
      ),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) => Transform.scale(
        scale: scale,
        alignment: Alignment.centerLeft,
        child: child,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_outline_rounded, size: 14, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive 3-theme & logo switcher so users can toggle between
/// Warm Editorial, Minimal Monogram, and Festive Marigold live.
class UphaarThemeSwitcher extends StatelessWidget {
  const UphaarThemeSwitcher({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider?>();
    final active = themeProvider?.preset ?? UphaarPalette.of(context).preset;

    if (compact) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: UphaarBrandPreset.values.map((preset) {
          final palette = UphaarPalette.forPresetBrightness(
            preset,
            Theme.of(context).brightness,
          );
          final selected = preset == active;
          return ChoiceChip(
            selected: selected,
            avatar: UphaarLogo(size: 18, preset: preset),
            label: Text(palette.name),
            onSelected: (_) => _selectPreset(context, themeProvider, preset),
          );
        }).toList(),
      );
    }

    return Column(
      children: UphaarBrandPreset.values.map((preset) {
        final palette = UphaarPalette.forPresetBrightness(
          preset,
          Theme.of(context).brightness,
        );
        final selected = preset == active;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: UphaarSurfaceCard(
            padding: const EdgeInsets.all(14),
            color: selected
                ? palette.primarySoft.withValues(alpha: 0.45)
                : null,
            borderColor: selected ? palette.primary : null,
            radius: 18,
            onTap: () => _selectPreset(context, themeProvider, preset),
            child: Row(
              children: [
                UphaarLogo(size: 42, preset: preset),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        palette.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        palette.tagline,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _SwatchDot(color: palette.primary),
                    const SizedBox(width: 4),
                    _SwatchDot(color: palette.deep),
                    const SizedBox(width: 4),
                    _SwatchDot(color: palette.splashBg),
                  ],
                ),
                const SizedBox(width: 10),
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: selected ? palette.primary : palette.muted,
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Future<void> _selectPreset(
    BuildContext context,
    ThemeProvider? themeProvider,
    UphaarBrandPreset preset,
  ) async {
    if (themeProvider == null) return;
    try {
      await themeProvider.setPreset(preset);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Theme changed for now, but could not be saved.'),
        ),
      );
    }
  }
}

class _SwatchDot extends StatelessWidget {
  const _SwatchDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.grey.withValues(alpha: 0.4)),
      ),
    );
  }
}
