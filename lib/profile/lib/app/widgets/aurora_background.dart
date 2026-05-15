import "package:flutter/material.dart";

class AuroraBackground extends StatelessWidget {
  final Widget? child;

  const AuroraBackground({
    super.key,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF020617), // Deep navy
            Color(0xFF0F172A), // Dark blue
            Color(0xFF020617), // Deep navy
          ],
          stops: [0.0, 0.5, 1.0],
        ),
      ),
      child: child,
    );
  }
}
