import 'package:flutter/material.dart';

/// Adaptive Penguin canvas background with a subtle tiled doodle watermark.
/// Uses a transparent-background monochrome pattern asset tinted cleanly for
/// both Light (#F5F6F8 / white cards) and Dark (#0E0F12) palettes.
class TechCanvasBackground extends StatelessWidget {
  final Widget child;
  final bool showPattern;

  const TechCanvasBackground({
    super.key,
    required this.child,
    this.showPattern = true,
  });

  static const String patternAssetPath = 'assets/images/doodle_pattern.png';
  static const Color lightStrokeColor = Color.fromRGBO(17, 18, 22, 0.055);
  static const Color darkStrokeColor = Color.fromRGBO(255, 255, 255, 0.045);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final strokeColor = isDark ? darkStrokeColor : lightStrokeColor;

    return ColoredBox(
      color: theme.scaffoldBackgroundColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (showPattern)
            Positioned.fill(
              child: IgnorePointer(
                child: Image.asset(
                  patternAssetPath,
                  repeat: ImageRepeat.repeat,
                  scale: 2.0,
                  color: strokeColor,
                  colorBlendMode: BlendMode.srcIn,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}
