import 'package:flutter/material.dart';
import '../../../../app/utils/app_responsive.dart';

class SchedulePageDots extends StatelessWidget {
  const SchedulePageDots({
    super.key,
    required this.activePage,
    required this.count,
  });

  final ValueNotifier<int> activePage;
  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 1) return const SizedBox.shrink();
    final colorScheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<int>(
      valueListenable: activePage,
      builder: (context, currentPage, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            count.clamp(0, 6),
            (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: EdgeInsets.symmetric(
                horizontal: context.rs(4, min: 2, max: 6),
              ),
              width: i == currentPage
                  ? context.rs(16, min: 12, max: 18)
                  : context.rs(6, min: 4, max: 7),
              height: context.rs(6, min: 4, max: 7),
              decoration: BoxDecoration(
                color: i == currentPage
                    ? colorScheme.primary
                    : colorScheme.onSurface.withAlpha(24),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        );
      },
    );
  }
}
