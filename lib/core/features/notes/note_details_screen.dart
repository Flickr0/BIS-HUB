import "package:flutter/material.dart";
import "package:flutter/services.dart";
import 'package:bis_alazhar/app/widgets/aurora_background.dart';
import 'package:bis_alazhar/app/widgets/home_list_items.dart';
import "package:bis_alazhar/core/utils/app_responsive.dart";
import "order_note_screen.dart";

class NoteDetailsScreen extends StatelessWidget {
  final Map<String, dynamic> note;
  const NoteDetailsScreen({super.key, required this.note});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final subject = note["subject_name"]?.toString() ?? "";
    final doctor = note["doctor_name"]?.toString() ?? "";
    final price = note["price"]?.toString() ?? "0";
    final status = note["status"]?.toString() ?? "available";
    final soldOut = status == "sold_out";
    final noteId = (note["id"] as num?)?.toInt() ?? 0;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(subject)),
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: AppResponsive.pageInsets(
                    context,
                    top: 16,
                    bottom: 16,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            height: context.rs(
                              kToolbarHeight + 20,
                              min: kToolbarHeight + 12,
                              max: kToolbarHeight + 20,
                            ),
                          ),
                          _InfoCard(
                            icon: Icons.person_outline,
                            title: "الدكتور",
                            value: doctor,
                          ),
                          SizedBox(height: context.rs(12, min: 8, max: 12)),
                          _InfoCard(
                            icon: Icons.monetization_on_outlined,
                            title: "السعر",
                            value: "$price جنيه",
                          ),
                          SizedBox(height: context.rs(12, min: 8, max: 12)),
                          _InfoCard(
                            icon: soldOut
                                ? Icons.block
                                : Icons.check_circle_outline,
                            title: "الحالة",
                            value: soldOut
                                ? "غير متاحة (نفدت الكمية)"
                                : "متاحة للحجز",
                            color: soldOut
                                ? colorScheme.error
                                : colorScheme.primary,
                          ),
                          const Spacer(),
                          SizedBox(
                            width: double.infinity,
                            height: context.rs(52, min: 48, max: 52),
                            child: FilledButton.icon(
                              icon: const Icon(Icons.shopping_cart_checkout),
                              onPressed: soldOut
                                  ? null
                                  : () {
                                      HapticFeedback.lightImpact();
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => OrderNoteScreen(
                                            noteId: noteId,
                                            noteTitle: subject,
                                          ),
                                        ),
                                      );
                                    },
                              label: const Text(
                                "احجز المذكرة الآن",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: colorScheme.primary,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: colorScheme.onSurface
                                    .withAlpha(20),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: context.rs(16, min: 10, max: 16)),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color? color;

  const _InfoCard({
    required this.icon,
    required this.title,
    required this.value,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final finalColor = color ?? colorScheme.onSurface;
    final iconOuterSize = context.rs(58, min: 48, max: 58);
    final iconInnerSize = context.rs(50, min: 42, max: 50);
    return HomeSurfaceCard(
      borderRadius: 20,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(
          children: [
            Container(
              width: iconOuterSize,
              height: iconOuterSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colorScheme.surface,
              ),
              child: Center(
                child: Container(
                  width: iconInnerSize,
                  height: iconInnerSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: finalColor.withAlpha(20),
                  ),
                  child: Icon(
                    icon,
                    color: finalColor,
                    size: context.rs(26, min: 22, max: 26),
                  ),
                ),
              ),
            ),
            SizedBox(width: context.rs(12, min: 8, max: 12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: colorScheme.onSurface.withAlpha(176),
                      fontSize: context.sp(13, min: 11, max: 13),
                    ),
                  ),
                  SizedBox(height: context.rs(3, min: 2, max: 3)),
                  Text(
                    value,
                    textAlign: TextAlign.right,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: finalColor,
                      fontSize: context.sp(16, min: 13, max: 16),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
