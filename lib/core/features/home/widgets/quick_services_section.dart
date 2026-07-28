import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:bis_alazhar/core/utils/app_responsive.dart';
import 'package:bis_alazhar/core/constants/app_strings.dart';
import 'package:bis_alazhar/app/theme_tokens.dart';
import 'home_helpers.dart';

class QuickServicesSection extends StatelessWidget {
  const QuickServicesSection({
    super.key,
    required this.onStudyMaterialsTap,
    required this.onCommunityTap,
    required this.onGpaTap,
  });

  final VoidCallback onStudyMaterialsTap;
  final VoidCallback onCommunityTap;
  final VoidCallback onGpaTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final sectionSpacing = kIsWeb
        ? context.rs(10, min: 6, max: 12)
        : context.rs(14, min: 8, max: 18);
    final itemSpacing = kIsWeb
        ? context.rs(6, min: 4, max: 8)
        : context.rs(8, min: 6, max: 10);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Header ──
        _buildHeader(context, colorScheme),
        SizedBox(height: itemSpacing + context.rs(4)),
        // ── Cards ──
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppResponsive.horizontalPagePadding(context),
          ),
          child: Column(
            children: [
              _ServiceCard(
                icon: Icons.auto_stories_outlined,
                title: AppStrings.studyMaterials,
                subtitle: AppStrings.browseFilesHint,
                iconColor: colorScheme.tertiary,
                onTap: onStudyMaterialsTap,
              ),
              SizedBox(height: itemSpacing),
              _ServiceCard(
                icon: Icons.forum_outlined,
                title: AppStrings.studentCommunity,
                subtitle: AppStrings.studentCommunityHint,
                iconColor: colorScheme.secondary,
                onTap: onCommunityTap,
              ),
              SizedBox(height: itemSpacing),
              _ServiceCard(
                icon: Icons.calculate_outlined,
                title: AppStrings.gpaCalculator,
                subtitle: AppStrings.gpaCalculatorHint,
                iconColor: colorScheme.primary,
                onTap: onGpaTap,
              ),
              SizedBox(height: itemSpacing),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, ColorScheme colorScheme) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        context.rs(8),
        0,
        context.rs(8),
        context.rs(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.quickServices,
            style: TextStyle(
              color: colorScheme.onSurface,
              fontSize: context.sp(18, min: 15, max: 20),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: context.rs(6, min: 4, max: 8)),
          Text(
            "كل اللي تحتاجه في مكان واحد.",
            style: TextStyle(
              color: colorScheme.onSurface.withAlpha(120),
              fontSize: context.sp(13, min: 11, max: 14),
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: context.rs(10, min: 8, max: 12)),
          // Accent line
          Container(
            height: 3,
            width: context.rs(36, min: 28, max: 40),
            decoration: BoxDecoration(
              color: colorScheme.primary,
              borderRadius: const BorderRadius.all(Radius.circular(99)),
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceCard extends StatefulWidget {
  const _ServiceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.iconColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  State<_ServiceCard> createState() => _ServiceCardState();
}

class _ServiceCardState extends State<_ServiceCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _scaleAnim;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.98).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _onTapDown(_) => _animController.forward();
  void _onTapUp(_) => _animController.reverse();
  void _onTapCancel() => _animController.reverse();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final compact = isCompactHomeWidth(context) || isWebHomeLayout(context);
    final itemHeight = context.rs(84, min: 72, max: 92);

    final cardChild = Container(
      height: itemHeight,
      padding: EdgeInsets.symmetric(
        horizontal: context.rs(14, min: 10, max: 16),
        vertical: context.rs(10, min: 8, max: 12),
      ),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        color: isDark ? null : colorScheme.surface,
        gradient: isDark ? AppGradients.cardGradient : null,
        border: Border.all(
          color: _hovered
              ? widget.iconColor.withAlpha(80)
              : (isDark
                  ? colorScheme.onSurface.withAlpha(16)
                  : colorScheme.onSurface.withAlpha(12)),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 50 : 10),
            blurRadius: 12,
            spreadRadius: 0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Icon — standalone, no container
          SizedBox(
            width: context.rs(42, min: 36, max: 46),
            child: Icon(
              widget.icon,
              color: widget.iconColor,
              size: context.rs(32, min: 28, max: 34),
            ),
          ),
          SizedBox(width: context.rs(10, min: 8, max: 12)),
          // Text
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isDark ? AppColors.textPrimary : colorScheme.onSurface,
                    fontSize: context.sp(14, min: 12, max: 16),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: context.rs(2, min: 1, max: 4)),
                Text(
                  widget.subtitle,
                  maxLines: compact ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(148),
                    fontSize: context.sp(12, min: 10, max: 14),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: context.rs(8, min: 6, max: 10)),
          // Chevron
          Icon(
            Icons.chevron_left_rounded,
            color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(100),
            size: context.rs(24, min: 20, max: 28),
          ),
        ],
      ),
    );

    final scaledCard = AnimatedBuilder(
      animation: _scaleAnim,
      builder: (context, _) => Transform.scale(
        scale: _scaleAnim.value,
        child: cardChild,
      ),
    );

    final gestureCard = GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      onTap: widget.onTap,
      child: scaledCard,
    );

    // Web hover
    if (kIsWeb) {
      return MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: gestureCard,
      );
    }

    return gestureCard;
  }
}
