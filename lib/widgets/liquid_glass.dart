import 'dart:ui';

import 'package:material_ui/material_ui.dart';

class LiquidGlass extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blur;
  final Color color;
  final Color? borderColor;

  /// Scrolling cards default to `blur = 0` to eliminate expensive per-frame
  /// `BackdropFilter` offscreen passes over the animated sky. Use `blur > 0`
  /// sparingly for persistent chrome like the floating navigation pill.
  const LiquidGlass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.blur = 0,
    this.color = const Color(0x16FFFFFF),
    this.borderColor,
  });

  static const LinearGradient _specularGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0x19FFFFFF),
      Color(0x06FFFFFF),
      Color(0x0DFFFFFF),
    ],
    stops: [0.0, 0.52, 1.0],
  );

  @override
  Widget build(BuildContext context) {
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? const Color(0x24FFFFFF),
          width: 0.9,
        ),
        gradient: _specularGradient,
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );

    if (blur <= 0) {
      return surface;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: blur,
          sigmaY: blur,
        ),
        child: surface,
      ),
    );
  }
}
