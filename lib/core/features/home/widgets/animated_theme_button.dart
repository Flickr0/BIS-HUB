import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:bis_alazhar/app/theme_controller.dart';
import 'package:bis_alazhar/app/theme_tokens.dart';
import 'package:bis_alazhar/core/utils/app_responsive.dart';

/// Wraps the theme button with a one-time subtle animation on first launch.
/// After 800ms: scale pulse + color cycle through all 6 palettes.
/// Never replays (stored in ThemeController.hintSeen).
class AnimatedThemeButton extends StatefulWidget {
  const AnimatedThemeButton({
    super.key,
    required this.size,
    required this.onTap,
  });

  final double size;
  final VoidCallback onTap;

  @override
  State<AnimatedThemeButton> createState() => _AnimatedThemeButtonState();
}

class _AnimatedThemeButtonState extends State<AnimatedThemeButton>
    with SingleTickerProviderStateMixin {
  Timer? _colorTimer;
  int _colorIndex = 0;
  bool _animating = false;

  /// The palette primary colors in sequence (matching the user's spec).
  static const List<Color> _cycleColors = [
    Color(0xFF2F6BFF), // Ocean
    Color(0xFF00B894), // Emerald
    Color(0xFF7C3AED), // Royal Purple
    Color(0xFFF97316), // Sunset
    Color(0xFFE84393), // Sakura
    Color(0xFF6B7280), // Obsidian
  ];

  @override
  void initState() {
    super.initState();
    _checkAndStart();
  }

  void _checkAndStart() {
    final controller = context.read<ThemeController>();
    if (!controller.hintSeen) {
      // Delayed start: 800ms after widget mounts
      Future.delayed(const Duration(milliseconds: 800), () {
        if (!mounted) return;
        // Double-check still not seen (in case user tapped before delay)
        final ctrl = context.read<ThemeController>();
        if (ctrl.hintSeen) return;
        setState(() => _animating = true);
        _startColorCycle();
      });
    }
  }

  void _startColorCycle() {
    _colorTimer = Timer.periodic(
      const Duration(milliseconds: 280),
      (_) {
        if (!mounted) {
          _colorTimer?.cancel();
          return;
        }
        setState(() {
          _colorIndex = (_colorIndex + 1) % _cycleColors.length;
          // After one full cycle (~1.7s), stop
          if (_colorIndex == 0) {
            _stopAnimation();
          }
        });
      },
    );
  }

  void _stopAnimation() {
    _colorTimer?.cancel();
    _colorTimer = null;
    if (mounted) {
      setState(() => _animating = false);
      // Mark as seen so it never plays again
      context.read<ThemeController>().markHintAsSeen();
    }
  }

  void _handleTap() {
    // Stop animation immediately
    _colorTimer?.cancel();
    _colorTimer = null;
    if (_animating) {
      setState(() => _animating = false);
      context.read<ThemeController>().markHintAsSeen();
    }
    widget.onTap();
  }

  @override
  void dispose() {
    _colorTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeController = context.watch<ThemeController>();
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = themeController.isDarkMode;

    // Determine the current accent color
    final accentColor = _animating
        ? _cycleColors[_colorIndex]
        : (isDark
            ? colorScheme.onSurface.withAlpha(200)
            : colorScheme.primary);

    // Button background
    final bgColor = _animating
        ? accentColor.withAlpha(25)
        : (isDark
            ? AppColors.componentNavy
            : colorScheme.surface);

    // Border color
    final borderColor = _animating
        ? accentColor.withAlpha(80)
        : colorScheme.onSurface.withAlpha(26);

    // Shadow color
    final shadowColor = _animating
        ? accentColor.withAlpha(40)
        : Colors.black.withAlpha(isDark ? 40 : 15);

    final Widget buttonBody = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: bgColor,
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: _animating ? 14 : 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(
        Icons.palette_outlined,
        size: context.rs(20, min: 17, max: 22),
        color: accentColor,
      ),
    );

    final Widget wrappedButton = Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: _handleTap,
        child: buttonBody,
      ),
    );

    // If animating, wrap with scale
    if (_animating) {
      return TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 1.0, end: 1.12),
        duration: const Duration(milliseconds: 500),
        builder: (context, scale, child) {
          return Transform.scale(
            scale: 1.0 + (scale - 1.0) * (1.0 - (_colorIndex / _cycleColors.length).abs()),
            child: child,
          );
        },
        child: wrappedButton,
      );
    }

    return wrappedButton;
  }
}
