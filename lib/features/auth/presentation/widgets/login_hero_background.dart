import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/theme/app_tokens.dart';
import 'package:taggit/core/widgets/tag_glyphs.dart';

/// Full-bleed backdrop of the login screen.
///
/// Shows the official product photo when [BrandAssets.loginHero] is set;
/// otherwise an illustration with the same composition (a transmitting
/// TAGGIT with signal rings, surrounded by tagged belongings).
class LoginHeroBackground extends StatelessWidget {
  const LoginHeroBackground({super.key});

  @override
  Widget build(BuildContext context) {
    const asset = BrandAssets.loginHero;
    if (asset != null) {
      return Image.asset(asset, fit: BoxFit.cover, alignment: Alignment.center);
    }
    return const _HeroIllustration();
  }
}

class _HeroIllustration extends StatelessWidget {
  const _HeroIllustration();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final h = c.maxHeight;
        final tag = (w * 0.23).clamp(72.0, 132.0);
        final center = Offset(w * 0.47, h * 0.5);

        Widget place(Offset at, Widget child, double size, double angle) =>
            Positioned(
              left: at.dx - size / 2,
              top: at.dy - size / 2,
              child: Transform.rotate(angle: angle, child: child),
            );

        return Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFF7F7F7),
                      Color(0xFFEDEDED),
                      Color(0xFFF3F3F3),
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _SignalRingsPainter(
                  center: center,
                  maxRadius: math.min(w * 0.5, h * 0.3),
                ),
              ),
            ),
            place(
              Offset(w * 0.12, h * 0.36),
              TaggitDeviceArt(size: tag * 0.8),
              tag * 0.8,
              0.22,
            ),
            place(
              Offset(w * 0.16, h * 0.66),
              TaggitDeviceArt(size: tag * 0.8),
              tag * 0.8,
              -0.18,
            ),
            place(
              Offset(w * 0.84, h * 0.69),
              TaggitDeviceArt(size: tag * 0.8),
              tag * 0.8,
              0.3,
            ),
            place(center, TaggitDeviceArt(size: tag, glow: true), tag, -0.1),
          ],
        );
      },
    );
  }
}

class _SignalRingsPainter extends CustomPainter {
  const _SignalRingsPainter({required this.center, required this.maxRadius});

  final Offset center;
  final double maxRadius;

  @override
  void paint(Canvas canvas, Size size) {
    const rings = 5;
    for (var i = 1; i <= rings; i++) {
      final t = i / rings;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = TaggitColors.red.withValues(alpha: 0.42 * (1 - t) + 0.06);
      canvas.drawCircle(center, maxRadius * (0.38 + 0.62 * t), paint);
    }
  }

  @override
  bool shouldRepaint(_SignalRingsPainter old) =>
      old.center != center || old.maxRadius != maxRadius;
}
