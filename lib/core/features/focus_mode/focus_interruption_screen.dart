import "package:bis_alazhar/app/theme.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/core/utils/responsive.dart";
import "package:flutter/material.dart";

class FocusInterruptionScreen extends StatelessWidget {
  const FocusInterruptionScreen({
    super.key,
    required this.remaining,
    required this.onReturn,
    required this.onEnd,
  });

  final Duration remaining;
  final VoidCallback onReturn;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final message = _messageForRemaining(remaining);
    final timeLabel = _formatDuration(remaining);
    final padding = EdgeInsets.symmetric(
      horizontal: Responsive.rs(context, 24, min: 18, max: 30),
      vertical: Responsive.rs(context, 18, min: 14, max: 22),
    );

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: padding,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "وضع التركيز نشط",
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: Responsive.font(context, 22, min: 18, max: 24),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: Responsive.rs(context, 10, min: 8, max: 12)),
                    Text(
                      "أنت حاليًا في جلسة تركيز.",
                      style: TextStyle(
                        color: colorScheme.onSurface.withAlpha(170),
                        fontSize: Responsive.font(context, 14, min: 12, max: 16),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: Responsive.rs(context, 18, min: 14, max: 22)),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: Responsive.rs(context, 18, min: 14, max: 22),
                        vertical: Responsive.rs(context, 14, min: 12, max: 18),
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(
                          Responsive.rs(context, 18, min: 14, max: 22),
                        ),
                        color: colorScheme.surface,
                        border: Border.all(color: colorScheme.onSurface.withAlpha(isDark ? 16 : 8)),
                      ),
                      child: Column(
                        children: [
                          Text(
                            "الوقت المتبقي",
                            style: TextStyle(
                              color: colorScheme.onSurface.withAlpha(160),
                              fontSize:
                                  Responsive.font(context, 12, min: 11, max: 14),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: Responsive.rs(context, 8, min: 6, max: 10)),
                          Text(
                            timeLabel,
                            style: TextStyle(
                              color: colorScheme.onSurface,
                              fontSize:
                                  Responsive.font(context, 32, min: 26, max: 36),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: Responsive.rs(context, 18, min: 14, max: 22)),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colorScheme.onSurface.withAlpha(160),
                        fontSize: Responsive.font(context, 13, min: 12, max: 15),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: Responsive.rs(context, 28, min: 22, max: 34)),
                    SizedBox(
                      width: double.infinity,
                      height: Responsive.rs(context, 54, min: 48, max: 60),
                      child: FilledButton(
                        onPressed: onReturn,
                        style: FilledButton.styleFrom(
                          backgroundColor: colorScheme.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              Responsive.rs(context, 16, min: 12, max: 18),
                            ),
                          ),
                        ),
                        child: const Text(
                          "العودة لوضع التركيز",
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    SizedBox(height: Responsive.rs(context, 12, min: 10, max: 14)),
                    TextButton(
                      onPressed: onEnd,
                      child: Text(
                        "إنهاء الجلسة",
                        style: TextStyle(
                          color: colorScheme.onSurface.withAlpha(190),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _messageForRemaining(Duration remaining) {
    if (remaining.inMinutes <= 2) {
      return "باقي دقائق قليلة جدًا، كمل للنهاية.";
    }
    if (remaining.inMinutes <= 5) {
      return "قربت تخلص، خليك ثابت.";
    }
    return "ابدأت الجلسة لسبب، خليك ملتزم.";
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, "0");
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, "0");
    return "$minutes:$seconds";
  }
}
