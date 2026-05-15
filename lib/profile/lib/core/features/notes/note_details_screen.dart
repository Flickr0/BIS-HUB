import "package:flutter/material.dart";
import "package:flutter/services.dart";
import 'package:bis_alazhar/app/widgets/aurora_background.dart';
import 'package:bis_alazhar/app/widgets/home_list_items.dart';
import "order_note_screen.dart";

class NoteDetailsScreen extends StatelessWidget {
  final Map<String, dynamic> note;
  const NoteDetailsScreen({super.key, required this.note});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final subject = note["subject_name"]?.toString() ?? "";
    final doctor = note["doctor_name"]?.toString() ?? "";
    final price = note["price"]?.toString() ?? "0";
    final status = note["status"]?.toString() ?? "available";
    final soldOut = status == "sold_out";
    final noteId = (note["id"] as num?)?.toInt() ?? 0;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          subject,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: kToolbarHeight + 20),
                          _InfoCard(
                            icon: Icons.person_outline,
                            title: "الدكتور",
                            value: doctor,
                          ),
                          const SizedBox(height: 12),
                          _InfoCard(
                            icon: Icons.monetization_on_outlined,
                            title: "السعر",
                            value: "$price جنيه",
                          ),
                          const SizedBox(height: 12),
                          _InfoCard(
                            icon: soldOut
                                ? Icons.block
                                : Icons.check_circle_outline,
                            title: "الحالة",
                            value: soldOut
                                ? "غير متاحة (نفدت الكمية)"
                                : "متاحة للحجز",
                            color: soldOut
                                ? Colors.red.shade300
                                : Colors.green.shade300,
                          ),
                          const Spacer(),
                          SizedBox(
                            width: double.infinity,
                            height: 52,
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
                                backgroundColor: cs.primary,
                                disabledBackgroundColor: Colors.grey.shade800,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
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
    final finalColor = color ?? Colors.white;
    return HomeSurfaceCard(
      borderRadius: 20,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF122342),
              ),
              child: Center(
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: finalColor.withAlpha(90),
                  ),
                  child: Icon(icon, color: finalColor.withAlpha(230), size: 26),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: Colors.white.withAlpha(176),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: finalColor,
                      fontSize: 16,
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
