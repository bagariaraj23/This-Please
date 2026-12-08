import 'package:material_ui/material_ui.dart';

import '../theme/uphaar_theme.dart';
import '../widgets/uphaar_logo.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = UphaarPalette.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isMinimal = p.preset == UphaarBrandPreset.minimal;
    final isFestive = p.preset == UphaarBrandPreset.festive;

    return Scaffold(
      backgroundColor: p.splashBg,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.18),
                  radius: 0.78,
                  colors: [p.splashGlow, Colors.transparent],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: reduceMotion ? 1.0 : 0.92, end: 1.0),
                      duration: Duration(milliseconds: reduceMotion ? 0 : 420),
                      curve: Curves.easeOutCubic,
                      builder: (context, scale, child) =>
                          Transform.scale(scale: scale, child: child),
                      child: Container(
                        padding: EdgeInsets.all(isMinimal ? 18 : 14),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isFestive
                              ? Colors.white.withValues(alpha: 0.06)
                              : p.card.withValues(alpha: 0.85),
                          border: Border.all(
                            color: isFestive
                                ? p.deepAccent.withValues(alpha: 0.32)
                                : p.border,
                            width: isMinimal ? 1 : 1.5,
                          ),
                          boxShadow: [
                            if (!isMinimal)
                              BoxShadow(
                                color: p.splashGlow,
                                blurRadius: 32,
                                spreadRadius: 4,
                              ),
                          ],
                        ),
                        child: UphaarLogo(size: 84, preset: p.preset),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Uphaar',
                      style: TextStyle(
                        color: p.splashText,
                        fontSize: 36,
                        fontWeight: FontWeight.w700,
                        letterSpacing: isMinimal ? 0.6 : -0.8,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Gifting, sorted',
                      style: TextStyle(
                        color: p.splashMuted,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        letterSpacing: isMinimal ? 0.8 : 0.1,
                      ),
                    ),
                    const SizedBox(height: 30),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: SizedBox(
                        width: 48,
                        child: LinearProgressIndicator(
                          minHeight: 3.5,
                          color: isFestive ? p.deepAccent : p.primary,
                          backgroundColor: (isFestive ? p.deepAccent : p.primary)
                              .withValues(alpha: 0.22),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Text(
                  'ONE LINK · NO DOUBLE-BUYING',
                  style: TextStyle(
                    color: p.splashMuted.withValues(alpha: 0.72),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.8,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
