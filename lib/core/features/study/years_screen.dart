import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bis_alazhar/app/widgets/aurora_background.dart';
import 'package:bis_alazhar/app/widgets/home_list_items.dart';
import 'package:bis_alazhar/core/utils/app_responsive.dart';
import 'terms_screen.dart';

class YearsScreen extends StatelessWidget {
  const YearsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          "الملفات الدراسية",
          style: TextStyle(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.bold,
            fontSize: context.sp(20, min: 18, max: 22),
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: colorScheme.onSurface,
      ),
      body: AuroraBackground(
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(context.rs(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(height: context.rs(kToolbarHeight - 10)),
                Text(
                  "اختار الفرقة ",
                  style: TextStyle(
                    fontSize: context.sp(22, min: 20, max: 24),
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
                SizedBox(height: context.rs(30)),
                const Expanded(
                  child: _YearsGrid(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _YearsGrid extends StatelessWidget {
  const _YearsGrid();

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: context.rs(16),
      crossAxisSpacing: context.rs(16),
      childAspectRatio: 1.0,
      children: List.generate(4, (i) {
        final year = i + 1;
        return _YearCard(
          year: year,
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TermsScreen(year: year),
              ),
            );
          },
        );
      }),
    );
  }
}

class _YearCard extends StatelessWidget {
  final int year;
  final VoidCallback onTap;
  const _YearCard({required this.year, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final title = "الفرقة $year";
    final icon = Icons.school_outlined;
    final colorScheme = Theme.of(context).colorScheme;

    return HomeSquareMenuItem(
      title: title,
      icon: icon,
      iconColor: colorScheme.primary,
      onTap: onTap,
    );
  }
}
