import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'package:bis_alazhar/app/theme_tokens.dart';
import 'package:bis_alazhar/core/utils/app_responsive.dart';
import 'package:bis_alazhar/core/constants/app_strings.dart';

class PremiumBottomNavBar extends StatefulWidget {
  const PremiumBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onTabSelected,
    required this.onAiPressed,
    required this.width,
    required this.height,
  });

  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onAiPressed;
  final double width;
  final double height;

  @override
  State<PremiumBottomNavBar> createState() => _PremiumBottomNavBarState();
}

class _PremiumBottomNavBarState extends State<PremiumBottomNavBar>
    with TickerProviderStateMixin {
  late final AnimationController _selectionController;
  late int _fromVisualIndex;
  late int _toVisualIndex;

  static const Map<int, int> _tabToVisualIndex = {0: 2, 1: 0, 2: 1, 3: 4};

  @override
  void initState() {
    super.initState();
    _fromVisualIndex = _visualIndexForTab(widget.selectedIndex);
    _toVisualIndex = _fromVisualIndex;
    _selectionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
      value: 1,
    );
  }

  @override
  void didUpdateWidget(covariant PremiumBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex == widget.selectedIndex) return;
    _fromVisualIndex = _toVisualIndex;
    _toVisualIndex = _visualIndexForTab(widget.selectedIndex);
    _selectionController.forward(from: 0);
  }

  @override
  void dispose() {
    _selectionController.dispose();
    super.dispose();
  }

  int _visualIndexForTab(int tabIndex) {
    return _tabToVisualIndex[tabIndex] ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final accent = colorScheme.secondary;
    final primary = colorScheme.primary;
    final navBarColor = isDark ? AppColors.navBarBg : AppColors.lightNavBarBg;
    final radius = widget.height / 2;
    final innerPadding = EdgeInsets.symmetric(
      horizontal: context.rs(6, min: 5, max: 8),
      vertical: context.rs(6, min: 5, max: 7),
    );

    return RepaintBoundary(
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            color: isDark ? navBarColor : null,
            boxShadow: isDark ? AppShadows.protectedGlow : [
              BoxShadow(
                color: primary.withAlpha(15),
                blurRadius: context.rs(30, min: 22, max: 40),
                offset: Offset(0, context.rs(16, min: 10, max: 22)),
              ),
              BoxShadow(
                color: Colors.black.withAlpha(25),
                blurRadius: context.rs(22, min: 16, max: 30),
                offset: Offset(0, context.rs(12, min: 8, max: 18)),
              ),
            ],
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              color: isDark ? null : navBarColor,
              gradient: isDark ? AppGradients.cardGradient : null,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(isDark ? 80 : 30),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                ),
              ],
              border: Border.all(
                color: colorScheme.onSurface.withAlpha(20),
                width: 0.8,
              ),
            ),
            child: AnimatedBuilder(
              animation: _selectionController,
              builder: (context, _) {
                final selectionT = Curves.easeInOutCubicEmphasized.transform(
                  _selectionController.value,
                );
                return CustomPaint(
                  painter: NavChromePainter(
                    selectionProgress: selectionT,
                    fromVisualIndex: _fromVisualIndex,
                    toVisualIndex: _toVisualIndex,
                    surfaceColor: Colors.transparent,
                    primary: primary,
                    accent: accent,
                    outline: colorScheme.outlineVariant,
                  ),
                  child: Padding(
                    padding: innerPadding,
                    child: Row(
                      children: [
                        PremiumNavItem(
                          icon: Icons.notifications_rounded,
                          label: AppStrings.notificationsLabel,
                          active: widget.selectedIndex == 1,
                          flex: widget.selectedIndex == 1 ? 2 : 1,
                          onTap: () => widget.onTabSelected(1),
                        ),
                        PremiumNavItem(
                          icon: Icons.calendar_month_rounded,
                          label: AppStrings.scheduleLabel,
                          active: widget.selectedIndex == 2,
                          flex: widget.selectedIndex == 2 ? 2 : 1,
                          onTap: () => widget.onTabSelected(2),
                        ),
                        PremiumNavItem(
                          icon: Icons.home_rounded,
                          label: AppStrings.homeLabel,
                          active: widget.selectedIndex == 0,
                          flex: widget.selectedIndex == 0 ? 2 : 1,
                          onTap: () => widget.onTabSelected(0),
                        ),
                        PremiumAiNavItem(onTap: widget.onAiPressed),
                        PremiumNavItem(
                          icon: Icons.person_rounded,
                          label: AppStrings.profileLabel,
                          active: widget.selectedIndex == 3,
                          flex: widget.selectedIndex == 3 ? 2 : 1,
                          onTap: () => widget.onTabSelected(3),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class NavChromePainter extends CustomPainter {
  const NavChromePainter({
    required this.selectionProgress,
    required this.fromVisualIndex,
    required this.toVisualIndex,
    required this.surfaceColor,
    required this.primary,
    required this.accent,
    required this.outline,
  });

  final double selectionProgress;
  final int fromVisualIndex;
  final int toVisualIndex;
  final Color surfaceColor;
  final Color primary;
  final Color accent;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final isDark = primary == AppColors.primaryBlue;
    final radius = Radius.circular(size.height / 2);
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(0.5), radius);

    final fromLayout = NavSlotLayout.forActive(size.width, fromVisualIndex);
    final toLayout = NavSlotLayout.forActive(size.width, toVisualIndex);
    final fromX = fromLayout.centers[fromVisualIndex];
    final toX = toLayout.centers[toVisualIndex];
    final travel = (toX - fromX).abs();
    final centerX = lerpDouble(fromX, toX, selectionProgress)!;
    final fromSlotWidth = fromLayout.widths[fromVisualIndex];
    final toSlotWidth = toLayout.widths[toVisualIndex];
    final activeSlotWidth = lerpDouble(
      fromSlotWidth,
      toSlotWidth,
      selectionProgress,
    )!;
    final pulse = math.sin(selectionProgress * math.pi);
    final capsuleWidth = (activeSlotWidth * 0.86 + (travel * 0.10 * pulse))
        .clamp(activeSlotWidth * 0.72, activeSlotWidth * 1.02);
    final capsuleHeight = size.height * 0.72;
    final capsuleRect = Rect.fromCenter(
      center: Offset(centerX, size.height / 2),
      width: capsuleWidth,
      height: capsuleHeight,
    );
    final capsule = RRect.fromRectAndRadius(
      capsuleRect,
      Radius.circular(capsuleHeight / 2),
    );

    if (pulse > 0 && fromVisualIndex != toVisualIndex) {
      final trailX = lerpDouble(fromX, toX, selectionProgress * 0.72)!;
      final trailRadius = (size.height * 0.18) * pulse;
      final trailPaint = Paint()
        ..color = Color.lerp(primary, accent, 0.55)!.withAlpha((58 * pulse).round())
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawCircle(
        Offset(trailX, size.height / 2),
        trailRadius,
        trailPaint,
      );
    }

    final capsulePaint = Paint()
      ..shader = (isDark ? AppGradients.navSelected : LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: isDark ? [
          Color.lerp(primary, Colors.black, 0.12)!.withAlpha(224),
          Color.lerp(
            Color.lerp(primary, accent, 0.46),
            Colors.black,
            0.15,
          )!.withAlpha(232),
          Color.lerp(accent, Colors.black, 0.15)!.withAlpha(218),
        ] : [
          primary.withAlpha(225),
          Color.lerp(primary, accent, 0.30)!.withAlpha(215),
          accent.withAlpha(200),
        ],
      )).createShader(capsuleRect)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.2);

    if (isDark) {
      final glowPaint = Paint()
        ..color = primary.withAlpha(40)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
      canvas.drawRRect(capsule, glowPaint);
    }

    canvas.drawRRect(capsule, capsulePaint);

    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [primary.withAlpha(72), primary.withAlpha(0)],
      ).createShader(capsuleRect);
    canvas.drawRRect(capsule.deflate(1.2), sheenPaint);

    final outlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..color = outline.withAlpha(52);
    canvas.drawRRect(rrect.deflate(0.7), outlinePaint);
  }

  @override
  bool shouldRepaint(covariant NavChromePainter oldDelegate) {
    return oldDelegate.selectionProgress != selectionProgress ||
        oldDelegate.fromVisualIndex != fromVisualIndex ||
        oldDelegate.toVisualIndex != toVisualIndex ||
        oldDelegate.surfaceColor != surfaceColor ||
        oldDelegate.primary != primary ||
        oldDelegate.accent != accent ||
        oldDelegate.outline != outline;
  }
}

class NavSlotLayout {
  const NavSlotLayout({required this.centers, required this.widths});

  final List<double> centers;
  final List<double> widths;

  static NavSlotLayout forActive(double width, int activeVisualIndex) {
    const aiVisualIndex = 3;
    final flexes = List<double>.generate(5, (index) {
      if (index == aiVisualIndex) return 1;
      return index == activeVisualIndex ? 2 : 1;
    });
    final totalFlex = flexes.fold<double>(0, (sum, flex) => sum + flex);
    var cursor = 0.0;
    final centers = <double>[];
    final widths = <double>[];
    for (final flex in flexes) {
      final slotWidth = width * (flex / totalFlex);
      widths.add(slotWidth);
      centers.add(cursor + (slotWidth / 2));
      cursor += slotWidth;
    }
    return NavSlotLayout(centers: centers, widths: widths);
  }
}

class PremiumNavItem extends StatelessWidget {
  const PremiumNavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.flex,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final int flex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final accent = colorScheme.secondary;
    final inactive = isDark ? AppColors.textDisabled : colorScheme.onSurface.withAlpha(145);

    return Expanded(
      flex: flex,
      child: Material(
        color: Colors.transparent,
        child: InkResponse(
          onTap: onTap,
          containedInkWell: true,
          radius: context.rs(34, min: 28, max: 38),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 360),
            curve: Curves.easeOutCubic,
            scale: active ? 1.04 : 0.9,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              opacity: active ? 1 : 0.64,
              child: Center(
                child: Container(
                  width: active
                      ? double.infinity
                      : context.rs(42, min: 36, max: 46),
                  child: AnimatedPadding(
                    duration: const Duration(milliseconds: 360),
                    curve: Curves.easeInOutCubicEmphasized,
                    padding: EdgeInsets.symmetric(
                      horizontal: active ? context.rs(8, min: 6, max: 10) : 0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        Icon(
                          icon,
                          size: context.rs(22, min: 19, max: 24),
                          color: active ? Colors.white : inactive,
                        ),
                        Flexible(
                          child: AnimatedSize(
                            duration: const Duration(milliseconds: 380),
                            curve: Curves.easeInOutCubicEmphasized,
                            alignment: Alignment.centerRight,
                            child: active
                                ? Padding(
                                    padding: EdgeInsets.only(
                                      right: context.rs(6, min: 4, max: 7),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        label,
                                        maxLines: 1,
                                        overflow: TextOverflow.visible,
                                        softWrap: false,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: context.sp(
                                            12,
                                            min: 10,
                                            max: 13,
                                          ),
                                          fontWeight: FontWeight.w800,
                                          shadows: isDark ? [] : [
                                            Shadow(
                                              color: accent.withAlpha(105),
                                              blurRadius: 14,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PremiumAiNavItem extends StatelessWidget {
  const PremiumAiNavItem({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final size = context.rs(48, min: 42, max: 54);

    return Expanded(
      child: Center(
        child: SizedBox.square(
          dimension: size,
          child: GestureDetector(
            onTap: onTap,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: isDark ? AppGradients.fabGradient : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    colorScheme.secondary.withAlpha(238),
                    Color.lerp(
                      colorScheme.primary,
                      colorScheme.secondary,
                      0.34,
                    )!,
                    colorScheme.primary.withAlpha(238),
                  ],
                ),
                boxShadow: isDark ? AppShadows.fabGlow : null,
                border: Border.all(
                  color: colorScheme.onSurface.withAlpha(104),
                  width: 0.8,
                ),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                color: Colors.white,
                size: context.rs(23, min: 20, max: 26),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
