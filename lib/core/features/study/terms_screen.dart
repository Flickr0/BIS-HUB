import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bis_alazhar/app/widgets/aurora_background.dart';
import 'package:bis_alazhar/app/widgets/home_list_items.dart';
import 'package:bis_alazhar/core/utils/app_responsive.dart';
import 'subjects_screen.dart';

class TermsScreen extends StatelessWidget {
  final int year;
  const TermsScreen({super.key, required this.year});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          "الفرقة $year",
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
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.all(context.rs(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(height: context.rs(kToolbarHeight - 10)),
                  Text(
                    "اختار الترم ",
                    style: TextStyle(
                      fontSize: context.sp(22, min: 20, max: 24),
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  SizedBox(height: context.rs(30)),
                  _TermTile(
                    title: "الترم الأول",
                    subtitle: "مواد + ملفات",
                    icon: Icons.looks_one_outlined,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SubjectsScreen(year: year, term: 1),
                        ),
                      );
                    },
                  ),
                  SizedBox(height: context.rs(12)),
                  _TermTile(
                    title: "الترم الثاني",
                    subtitle: "مواد + ملفات",
                    icon: Icons.looks_two_outlined,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SubjectsScreen(year: year, term: 2),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TermTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _TermTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return HomeListMenuItem(
      title: title,
      subtitle: subtitle,
      icon: icon,
      iconColor: Theme.of(context).colorScheme.primary,
      onTap: onTap,
    );
  }
}
