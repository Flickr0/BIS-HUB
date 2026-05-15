import "package:flutter/material.dart";
import "package:bis_alazhar/app/utils/app_responsive.dart";

class HomeSurfaceCard extends StatelessWidget {
  const HomeSurfaceCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    this.borderRadius = 24,
    this.opacity = 1,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final effectivePadding = padding is EdgeInsets
        ? AppResponsive.scaleInsets(context, padding as EdgeInsets)
        : padding;
    final effectiveRadius = context.rs(borderRadius, min: 14, max: 36);

    final card = Container(
      padding: effectivePadding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(effectiveRadius),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            const Color(0xFF152750).withAlpha((255 * opacity).round()),
            const Color(0xFF122342).withAlpha((255 * opacity).round()),
          ],
        ),
        border: Border.all(color: Colors.white.withAlpha(22)),
      ),
      child: child,
    );

    if (onTap == null) return card;
    return InkWell(
      borderRadius: BorderRadius.circular(effectiveRadius),
      onTap: onTap,
      child: card,
    );
  }
}

class HomeListMenuItem extends StatelessWidget {
  const HomeListMenuItem({
    super.key,
    required this.title,
    this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.onTap,
    this.trailing,
    this.borderRadius = 24,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;
  final Widget? trailing;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final iconCircle = context.rs(64, min: 52, max: 72);
    final arrowCircle = context.rs(54, min: 46, max: 60);
    final leadingIconSize = context.rs(32, min: 24, max: 34);
    final titleSize = context.rs(16, min: 13, max: 17);
    final subtitleSize = context.rs(13, min: 11, max: 14);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: HomeSurfaceCard(
        onTap: onTap,
        borderRadius: borderRadius,
        padding: EdgeInsets.symmetric(
          horizontal: context.rs(14, min: 10, max: 16),
          vertical: context.rs(14, min: 10, max: 16),
        ),
        child: Row(
          children: [
            Container(
              width: iconCircle,
              height: iconCircle,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: iconColor,
              ),
              child: Icon(icon, color: Colors.white, size: leadingIconSize),
            ),
            SizedBox(width: context.rs(12, min: 8, max: 14)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: titleSize,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                    SizedBox(height: context.rs(2, min: 1, max: 3)),
                    Text(
                      subtitle!,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: Colors.white.withAlpha(168),
                        fontSize: subtitleSize,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: context.rs(12, min: 8, max: 14)),
            trailing ??
                Container(
                  width: arrowCircle,
                  height: arrowCircle,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withAlpha(15),
                  ),
                  child: Icon(
                    Icons.chevron_left_rounded,
                    color: Color(0xFFA6BCD9),
                    size: context.rs(32, min: 24, max: 34),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class HomeSquareMenuItem extends StatelessWidget {
  const HomeSquareMenuItem({
    super.key,
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.onTap,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final iconCircle = context.rs(62, min: 50, max: 70);
    final iconSize = context.rs(32, min: 24, max: 34);
    final titleSize = context.rs(16, min: 13, max: 17);
    final subtitleSize = context.rs(12, min: 10, max: 13);

    return HomeSurfaceCard(
      onTap: onTap,
      borderRadius: 24,
      padding: EdgeInsets.all(context.rs(14, min: 10, max: 16)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: iconCircle,
            height: iconCircle,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: iconColor.withAlpha(64),
            ),
            child: Icon(icon, size: iconSize, color: iconColor),
          ),
          SizedBox(height: context.rs(12, min: 8, max: 14)),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: titleSize,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
            SizedBox(height: context.rs(4, min: 2, max: 6)),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withAlpha(166),
                fontSize: subtitleSize,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
