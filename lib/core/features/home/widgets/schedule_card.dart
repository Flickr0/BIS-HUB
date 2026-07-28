import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:bis_alazhar/app/theme_tokens.dart';
import 'package:bis_alazhar/core/utils/app_responsive.dart';
import 'home_helpers.dart';

class ScheduleInfoBox extends StatelessWidget {
  const ScheduleInfoBox({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.dense = false,
    this.forceLtrValue = false,
  });

  final String title;
  final String value;
  final IconData icon;
  final bool dense;
  final bool forceLtrValue;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final compact = isCompactHomeWidth(context) || isWebHomeLayout(context);
    final horizontalPad = dense
        ? context.rs(8, min: 6, max: 10)
        : context.rs(10, min: 8, max: 12);
    final verticalPad = dense
        ? context.rs(6, min: 4, max: 8)
        : context.rs(8, min: 6, max: 10);
    return Container(
      padding: EdgeInsets.fromLTRB(
        horizontalPad,
        verticalPad,
        horizontalPad,
        verticalPad,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.secondaryBg1 : colorScheme.surface.withAlpha(150),
        borderRadius: BorderRadius.circular(
          context.rs(dense ? 18 : 22, min: 14, max: 26),
        ),
        border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(10)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: context.rs(dense ? 12 : 14, min: 11, max: 16),
                color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(100),
              ),
              SizedBox(width: context.rs(4, min: 3, max: 5)),
              Text(
                title,
                style: TextStyle(
                  color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(142),
                  fontSize: kIsWeb
                      ? context.sp(dense ? 10 : 11, min: 9, max: 12)
                      : context.sp(dense ? 10 : 11, min: 9, max: 12),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          SizedBox(height: context.rs(kIsWeb ? 4 : 3, min: 2, max: 5)),
          Directionality(
            textDirection: forceLtrValue
                ? TextDirection.ltr
                : TextDirection.rtl,
            child: Text(
              value,
              maxLines: compact ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              textAlign: forceLtrValue ? TextAlign.left : TextAlign.right,
              style: TextStyle(
                color: (isDark ? AppColors.textPrimary : colorScheme.onSurface).withAlpha(200),
                fontSize: kIsWeb
                    ? context.sp(dense ? 13 : 14, min: 11, max: 15)
                    : context.sp(dense ? 12 : 13, min: 10, max: 14),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ScheduleCardV2 extends StatelessWidget {
  const ScheduleCardV2({
    super.key,
    required this.item,
    required this.onTap,
  });

  final Map<String, dynamic> item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final compact = isCompactHomeWidth(context) || isWebHomeLayout(context);
    final cardRadius = context.rs(32, min: 28, max: 40);
    final iconCircle = context.rs(
      compact ? 44 : 48,
      min: compact ? 34 : 40,
      max: compact ? 48 : 52,
    );
    final subjectSize = kIsWeb
        ? (compact
            ? context.sp(24, min: 18, max: 28)
            : context.sp(30, min: 22, max: 32))
        : (compact
            ? context.sp(21, min: 18, max: 26)
            : context.sp(26, min: 20, max: 30));
    final labelSize = kIsWeb
        ? (compact
            ? context.sp(12, min: 10, max: 13)
            : context.sp(13, min: 11, max: 14))
        : (compact
            ? context.sp(11, min: 10, max: 12)
            : context.sp(12, min: 10, max: 13));
    final contentGap = compact
        ? context.rs(6, min: 4, max: 8)
        : context.rs(8, min: 6, max: 10);

    final live = isLiveSession(item);
    final subject = pickField(item, const [
      "subject", "subject_name", "name",
    ], "محاضرة دراسية");
    final place = pickField(item, const [
      "place", "hall", "room", "location", "classroom",
      "lecture_place", "place_name",
    ], "");
    final batch = pickField(item, const [
      "year", "year_name", "study_year", "level", "level_name",
      "grade", "grade_name", "class_year", "batch", "section",
      "group", "ferqa", "firqa",
    ], "");
    final day = pickField(item, const [
      "day", "weekday", "date", "day_label",
    ], "اليوم");
    final startRaw =
        pickValue(item, const [
          "start_time", "start", "startTime",
          "begin_time", "beginTime",
          "from_time", "from", "fromTime",
          "time_from", "timeFrom",
          "lecture_start", "lecture_start_time", "start_at",
        ]) ??
        pickByKeyFragments(item, const ["start", "from", "begin"]);
    final endRaw =
        pickValue(item, const [
          "end_time", "end", "endTime",
          "finish_time", "finishTime",
          "to_time", "to", "toTime",
          "time_to", "timeTo",
          "lecture_end", "lecture_end_time", "end_at",
        ]) ??
        pickByKeyFragments(item, const ["end", "to", "finish"]);
    final start = formatTime(startRaw);
    final end = formatTime(endRaw);
    final statusLabel = live ? "مباشر الآن" : "محاضرة";
    final placeText = place.trim().isEmpty ? "غير محدد" : place.trim();
    final timeText = start != "--:--" && end != "--:--"
        ? "${toDisplayHour(start)} - ${toDisplayHour(end)}"
        : buildRangeText(start, end, item);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(cardRadius),
          color: isDark ? null : colorScheme.surface,
          gradient: isDark ? AppGradients.cardGradient : LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              colorScheme.surface,
              Color.lerp(colorScheme.surface, colorScheme.primary, 0.05)!,
            ],
          ),
          border: Border.all(color: isDark ? colorScheme.onSurface.withAlpha(20) : colorScheme.onSurface.withAlpha(25)),
          boxShadow: isDark ? AppShadows.cardShadow : [
            BoxShadow(
              color: Colors.black.withAlpha(25),
              blurRadius: 15,
              offset: Offset(0, context.rs(8)),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            context.rs(14, min: 10, max: 16),
            context.rs(12, min: 9, max: 14),
            context.rs(14, min: 10, max: 16),
            context.rs(12, min: 9, max: 14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: context.rs(10, min: 8, max: 12),
                      vertical: context.rs(6, min: 4, max: 7),
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.secondaryBg1 : colorScheme.surface.withAlpha(150),
                      borderRadius: BorderRadius.circular(
                        context.rs(12, min: 10, max: 14),
                      ),
                      border: Border.all(
                        color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(20),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Directionality(
                          textDirection:
                              RegExp(r"\d").hasMatch(normalizeDigits(formatDayLabel(day)))
                              ? TextDirection.ltr
                              : TextDirection.rtl,
                          child: Text(
                            formatDayLabel(day),
                            style: TextStyle(
                              color: colorScheme.primary,
                              fontSize: context.sp(12, min: 10, max: 13),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        SizedBox(width: context.rs(5, min: 3, max: 6)),
                        Icon(
                          Icons.calendar_today_outlined,
                          size: context.rs(14, min: 12, max: 15),
                          color: colorScheme.primary,
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: iconCircle,
                    height: iconCircle,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withAlpha(30),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.sunny,
                      size: context.rs(24, min: 20, max: 26),
                      color: AppColors.gold,
                    ),
                  ),
                ],
              ),
              SizedBox(height: contentGap),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  subject,
                  textAlign: TextAlign.right,
                  maxLines: compact ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isDark ? AppColors.textPrimary : colorScheme.onSurface,
                    fontSize: subjectSize,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                  ),
                ),
              ),
              SizedBox(height: contentGap),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  formatBatchLabel(batch),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(165),
                    fontSize: labelSize,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              SizedBox(height: contentGap),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.rs(10, min: 8, max: 12),
                    vertical: context.rs(4, min: 2, max: 5),
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.secondary.withAlpha(25),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      color: colorScheme.secondary,
                      fontSize: context.sp(11, min: 10, max: 12),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: ScheduleInfoBox(
                      title: "التوقيت",
                      value: timeText,
                      icon: Icons.access_time_rounded,
                      dense: compact,
                      forceLtrValue: RegExp(r"\d").hasMatch(normalizeDigits(timeText)),
                    ),
                  ),
                  SizedBox(
                    width: compact
                        ? context.rs(6, min: 4, max: 8)
                        : context.rs(10, min: 8, max: 12),
                  ),
                  Expanded(
                    child: ScheduleInfoBox(
                      title: "المكان",
                      value: placeText,
                      icon: Icons.location_on_outlined,
                      dense: compact,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
