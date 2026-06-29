import "package:flutter/material.dart";

class AuroraBackground extends StatelessWidget {
  final Widget? child;

  const AuroraBackground({
    super.key,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = Theme.of(context).scaffoldBackgroundColor;

    return Container(
      color: bgColor,
      child: child,
    );
  }
}
