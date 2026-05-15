import "package:flutter/material.dart";

class AuroraBackground extends StatelessWidget {
  final Widget? child;

  const AuroraBackground({
    super.key,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final color1 = Theme.of(context).scaffoldBackgroundColor;
    final color2 = isDark 
        ? Color.lerp(color1, colorScheme.primary, 0.05)!
        : Color.lerp(color1, colorScheme.primary, 0.02)!;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color1,
            color2,
            color1,
          ],
          stops: const [0.0, 0.5, 1.0],
        ),
      ),
      child: child,
    );
  }
}
