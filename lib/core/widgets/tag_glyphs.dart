import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/theme/app_tokens.dart';

/// The outlined "square with a dot" mark used for a TAGGIT in lists.
class TagGlyph extends StatelessWidget {
  const TagGlyph({this.size = 28, this.color = TaggitColors.blue, super.key});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: color, width: size * 0.09),
          borderRadius: BorderRadius.circular(size * 0.24),
        ),
        child: Center(
          child: Container(
            width: size * 0.22,
            height: size * 0.22,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}

/// Light-blue tile holding a [TagGlyph] (device list, empty state).
class TagTile extends StatelessWidget {
  const TagTile({this.size = 56, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: TaggitColors.blueSoft,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      alignment: Alignment.center,
      child: TagGlyph(size: size * 0.34),
    );
  }
}

/// Illustration of the physical TAGGIT device: a black rounded square with
/// the dotted ring mark and a status LED.
class TaggitDeviceArt extends StatelessWidget {
  const TaggitDeviceArt({this.size = 88, this.glow = false, super.key});

  final double size;

  /// Red glow, used for the "transmitting" device in the hero.
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.26);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: radius,
        boxShadow: [
          if (glow)
            BoxShadow(
              color: TaggitColors.red.withValues(alpha: 0.55),
              blurRadius: size * 0.45,
              spreadRadius: size * 0.04,
            ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: size * 0.18,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 0.36,
            height: size * 0.36,
            decoration: const BoxDecoration(
              color: Color(0xFF262626),
              shape: BoxShape.circle,
            ),
          ),
          Container(
            width: size * 0.2,
            height: size * 0.2,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: size * 0.028),
            ),
          ),
          Container(
            width: size * 0.05,
            height: size * 0.05,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
          Positioned(
            right: size * 0.2,
            top: size * 0.3,
            child: Container(
              width: size * 0.035,
              height: size * 0.035,
              decoration: const BoxDecoration(
                color: Color(0xFF34D399),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
