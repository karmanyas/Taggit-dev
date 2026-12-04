import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/theme/app_tokens.dart';

/// TAGGIT wordmark with the "TRACK. CONNECT. PROTECT." tagline.
///
/// Uses the official image when [BrandAssets.logo] is set; otherwise draws a
/// close code-based stand-in (black wordmark, red notch on the first T).
class TaggitLogo extends StatelessWidget {
  const TaggitLogo({
    this.height = 40,
    this.showTagline = true,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    super.key,
  });

  /// Height of the wordmark itself (tagline excluded).
  final double height;
  final bool showTagline;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    const asset = BrandAssets.logo;
    return Semantics(
      label: 'TAGGIT. Track. Connect. Protect.',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAxisAlignment,
        children: [
          SizedBox(
            height: height,
            child: asset != null
                ? Image.asset(asset, height: height, fit: BoxFit.contain)
                : _Wordmark(height: height),
          ),
          if (showTagline) ...[
            SizedBox(height: height * 0.32),
            TaggitTagline(fontSize: height * 0.25),
          ],
        ],
      ),
    );
  }
}

class TaggitTagline extends StatelessWidget {
  const TaggitTagline({this.fontSize = 10, super.key});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      letterSpacing: fontSize * 0.32,
      color: TaggitColors.ink,
      height: 1,
    );
    return Text.rich(
      TextSpan(
        style: base,
        children: const [
          TextSpan(text: 'TRACK. '),
          TextSpan(
            text: 'CONNECT. ',
            style: TextStyle(color: TaggitColors.red),
          ),
          TextSpan(text: 'PROTECT.'),
        ],
      ),
      maxLines: 1,
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: height * 1.18,
      fontWeight: FontWeight.w900,
      color: TaggitColors.ink,
      letterSpacing: -height * 0.04,
      height: 1,
    );
    return FittedBox(
      fit: BoxFit.contain,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // First "T" with the left arm of its crossbar in brand red:
          // a red copy of the glyph clipped to its top-left corner.
          Stack(
            children: [
              Text('T', style: style),
              ClipRect(
                clipper: const _TopLeftClipper(width: 0.47, height: 0.37),
                child: Text(
                  'T',
                  style: style.copyWith(color: TaggitColors.red),
                ),
              ),
            ],
          ),
          Text('AGGIT', style: style),
        ],
      ),
    );
  }
}

class _TopLeftClipper extends CustomClipper<Rect> {
  const _TopLeftClipper({required this.width, required this.height});

  /// Fractions of the child's size to keep.
  final double width;
  final double height;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * width, size.height * height);

  @override
  bool shouldReclip(_TopLeftClipper old) =>
      old.width != width || old.height != height;
}
