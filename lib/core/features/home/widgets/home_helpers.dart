import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:bis_alazhar/core/utils/app_responsive.dart';
// ── Layout helpers ──

bool isCompactHomeWidth(BuildContext context) {
  return MediaQuery.sizeOf(context).width <= 360;
}

bool isWebHomeLayout(BuildContext context) {
  return kIsWeb && MediaQuery.sizeOf(context).width <= 600;
}

bool isShortWebHome(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return isWebHomeLayout(context) && size.height <= 760;
}

double homeCardHeight(BuildContext context) {
  if (isShortWebHome(context)) {
    return context.rs(202, min: 186, max: 210);
  }
  if (isWebHomeLayout(context)) {
    return context.rs(214, min: 194, max: 224);
  }
  if (isCompactHomeWidth(context)) {
    return context.rs(236, min: 206, max: 270);
  }
  return context.rs(252, min: 214, max: 286);
}

// ── Field pickers ──

String pickField(Map<String, dynamic> item, List<String> keys, String fallback) {
  for (final key in keys) {
    final v = item[key];
    if (v != null && v.toString().trim().isNotEmpty) return v.toString();
  }
  return fallback;
}

String formatBatchLabel(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return "محاضرة";
  if (text.contains("فرقة") || text.contains("الفرقة")) return text;
  return "GROUP $text";
}

dynamic pickValue(Map<String, dynamic> item, List<String> keys) {
  for (final key in keys) {
    final v = item[key];
    if (v != null && v.toString().trim().isNotEmpty) return v;
  }
  for (final parent in const [
    "time",
    "slot",
    "session",
    "lecture",
    "schedule",
  ]) {
    final nested = item[parent];
    if (nested is Map) {
      for (final key in keys) {
        final v = nested[key];
        if (v != null && v.toString().trim().isNotEmpty) return v;
      }
    }
  }
  return null;
}

dynamic pickByKeyFragments(Map<String, dynamic> item, List<String> fragments) {
  for (final entry in item.entries) {
    final key = entry.key.toLowerCase().replaceAll(RegExp(r"[\s_\-/]"), "");
    if (fragments.any((f) => key.contains(f))) {
      final v = entry.value;
      if (v != null && v is! Map && v.toString().trim().isNotEmpty) return v;
    }
  }
  for (final nested in item.values) {
    if (nested is Map) {
      final mapped = pickByKeyFragments(
        Map<String, dynamic>.from(nested),
        fragments,
      );
      if (mapped != null) return mapped;
    }
  }
  return null;
}

// ── Time helpers ──

String formatHHMM(int hour, int minute) {
  return "${hour.toString().padLeft(2, "0")}:${minute.toString().padLeft(2, "0")}";
}

String toDisplayHour(String hhmm) {
  if (hhmm == "--:--") return hhmm;
  final parts = hhmm.split(":");
  if (parts.length < 2) return hhmm;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null) return hhmm;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return "${h12.toString().padLeft(2, "0")}:${m.toString().padLeft(2, "0")}";
}

String normalizeDigits(String input) {
  const east = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  const persian = ["۰", "۱", "۲", "۳", "۴", "۵", "۶", "۷", "۸", "۹"];
  var out = input;
  for (var i = 0; i < 10; i++) {
    out = out.replaceAll(east[i], "$i");
    out = out.replaceAll(persian[i], "$i");
  }
  return out;
}

String formatTime(dynamic value) {
  if (value == null) return "--:--";

  if (value is num) {
    final n = value.toInt();
    if (n > 1000000000) {
      final ms = n > 100000000000 ? n : n * 1000;
      final dt = DateTime.fromMillisecondsSinceEpoch(ms);
      return formatHHMM(dt.hour, dt.minute);
    }
    if (n >= 0 && n <= 2359) {
      final h = n ~/ 100;
      final m = n % 100;
      if (h <= 23 && m <= 59) return formatHHMM(h, m);
    }
  }

  final text = normalizeDigits(value.toString().trim());
  if (text.isEmpty) return "--:--";

  final parsedDate = DateTime.tryParse(text);
  if (parsedDate != null) return formatHHMM(parsedDate.hour, parsedDate.minute);

  final upper = text.toUpperCase();
  final ampm = RegExp(
    r"^(\d{1,2})(?:([:\.])(\d{2})?)?\s*(AM|PM)$",
  ).firstMatch(upper);
  if (ampm != null) {
    var h = int.tryParse(ampm.group(1)!);
    final sep = ampm.group(2);
    final mmText = ampm.group(3);
    final marker = ampm.group(4);
    if (sep == ":" && mmText == null) return "--:--";
    final mm = int.tryParse(mmText ?? "00");
    if (h == null || mm == null || h < 1 || h > 12 || mm > 59) return "--:--";
    if (h == 12) h = 0;
    if (marker == "PM") h += 12;
    return formatHHMM(h, mm);
  }

  final m = RegExp(
    r"^(\d{1,2})(?:[:\.](\d{2})(?:[:\\.]\d{2})?)?$",
  ).firstMatch(text);
  if (m == null) return "--:--";
  final h = int.tryParse(m.group(1)!);
  final mm = int.tryParse(m.group(2) ?? "00");
  if (h == null || mm == null || h > 23 || mm > 59) return "--:--";
  return formatHHMM(h, mm);
}

DateTime? todayTime(dynamic value) {
  final hhmm = formatTime(value);
  if (hhmm == "--:--") return null;
  final parts = hhmm.split(":");
  final h = int.tryParse(parts[0]);
  final mm = int.tryParse(parts[1]);
  if (h == null || mm == null) return null;
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, h, mm);
}

bool isLiveSession(Map<String, dynamic> item) {
  final day = item["day"]?.toString();
  if (day != null && day.trim().isNotEmpty && !isToday(day)) return false;
  final start = todayTime(
    pickValue(item, const [
      "start_time", "start", "startTime",
      "begin_time", "beginTime",
      "from_time", "from", "fromTime",
      "time_from", "timeFrom",
    ]) ??
        pickByKeyFragments(item, const ["start", "from", "begin"]),
  );
  final end = todayTime(
    pickValue(item, const [
      "end_time", "end", "endTime",
      "finish_time", "finishTime",
      "to_time", "to", "toTime",
      "time_to", "timeTo",
    ]) ??
        pickByKeyFragments(item, const ["end", "to", "finish"]),
  );
  if (start == null || end == null) return false;
  final now = DateTime.now();
  return (now.isAtSameMomentAs(start) || now.isAfter(start)) &&
      now.isBefore(end);
}

bool isToday(String day) {
  final d = dayNumber(day);
  if (d == null) return false;
  return d == DateTime.now().weekday;
}

int? dayNumber(String? raw) {
  if (raw == null) return null;
  final key = normalizeDigits(raw.toLowerCase()).replaceAll(RegExp(r"[\s_\-/]"), "");
  const map = <String, int>{
    "monday": DateTime.monday,
    "mon": DateTime.monday,
    "الاثنين": DateTime.monday,
    "الإثنين": DateTime.monday,
    "tuesday": DateTime.tuesday,
    "tue": DateTime.tuesday,
    "الثلاثاء": DateTime.tuesday,
    "wednesday": DateTime.wednesday,
    "wed": DateTime.wednesday,
    "الاربعاء": DateTime.wednesday,
    "الأربعاء": DateTime.wednesday,
    "thursday": DateTime.thursday,
    "thu": DateTime.thursday,
    "الخميس": DateTime.thursday,
    "friday": DateTime.friday,
    "fri": DateTime.friday,
    "الجمعة": DateTime.friday,
    "saturday": DateTime.saturday,
    "sat": DateTime.saturday,
    "السبت": DateTime.saturday,
    "sunday": DateTime.sunday,
    "sun": DateTime.sunday,
    "الاحد": DateTime.sunday,
    "الأحد": DateTime.sunday,
  };
  return map[key];
}

int timeMinutes(dynamic value) {
  final hhmm = formatTime(value);
  if (hhmm == "--:--") return 9999;
  final parts = hhmm.split(":");
  final h = int.tryParse(parts[0]);
  final mm = int.tryParse(parts[1]);
  if (h == null || mm == null) return 9999;
  return (h * 60) + mm;
}

// ── Day formatting ──

String formatDayLabel(String raw) {
  final text = normalizeDigits(raw.trim());
  if (text.isEmpty) return "اليوم";
  final key = text.toLowerCase().replaceAll(RegExp(r"[\s_\-/]"), "");
  const map = <String, String>{
    "monday": "الاثنين",
    "mon": "الاثنين",
    "الاثنين": "الاثنين",
    "الإثنين": "الاثنين",
    "tuesday": "الثلاثاء",
    "tue": "الثلاثاء",
    "الثلاثاء": "الثلاثاء",
    "wednesday": "الأربعاء",
    "wed": "الأربعاء",
    "الاربعاء": "الأربعاء",
    "الأربعاء": "الأربعاء",
    "thursday": "الخميس",
    "thu": "الخميس",
    "الخميس": "الخميس",
    "friday": "الجمعة",
    "fri": "الجمعة",
    "الجمعة": "الجمعة",
    "saturday": "السبت",
    "sat": "السبت",
    "السبت": "السبت",
    "sunday": "الأحد",
    "sun": "الأحد",
    "الاحد": "الأحد",
    "الأحد": "الأحد",
  };
  final mapped = map[key];
  if (mapped != null) return mapped;
  final parsed = DateTime.tryParse(text);
  if (parsed == null) return raw.trim();
  return "${parsed.year}/${parsed.month.toString().padLeft(2, "0")}/${parsed.day.toString().padLeft(2, "0")}";
}

List<String>? extractRangeFromSingleField(Map<String, dynamic> item) {
  const keys = [
    "time", "time_range", "range", "slot",
    "lecture_time", "session_time", "lectureTime", "sessionTime",
  ];
  for (final key in keys) {
    final raw = item[key]?.toString().trim();
    if (raw == null || raw.isEmpty) continue;
    final text = normalizeDigits(raw);
    final matches = RegExp(r"\d{1,2}(?:[:\\.]\d{2})?").allMatches(text);
    if (matches.length >= 2) {
      final s = formatTime(matches.elementAt(0).group(0));
      final e = formatTime(matches.elementAt(1).group(0));
      if (s != "--:--" && e != "--:--") return [s, e];
    }
  }
  return null;
}

String buildRangeText(dynamic start, dynamic end, Map<String, dynamic> item) {
  final rawStart =
      pickValue(item, const [
        "start_time", "start", "startTime",
        "begin_time", "beginTime",
        "from_time", "from", "fromTime",
        "time_from", "timeFrom",
        "lecture_start", "lecture_start_time", "start_at",
      ])?.toString().trim() ??
      pickByKeyFragments(item, const ["start", "from", "begin"])?.toString().trim();
  final rawEnd =
      pickValue(item, const [
        "end_time", "end", "endTime",
        "finish_time", "finishTime",
        "to_time", "to", "toTime",
        "time_to", "timeTo",
        "lecture_end", "lecture_end_time", "end_at",
      ])?.toString().trim() ??
      pickByKeyFragments(item, const ["end", "to", "finish"])?.toString().trim();
  if (start != "--:--" && end != "--:--") {
    return "من ${toDisplayHour(start)} إلى ${toDisplayHour(end)}";
  }
  if (rawStart != null && rawStart.isNotEmpty && rawEnd != null && rawEnd.isNotEmpty) {
    return "من $rawStart إلى $rawEnd";
  }
  if (rawStart != null && rawStart.isNotEmpty) return "تبدأ $rawStart";
  if (rawEnd != null && rawEnd.isNotEmpty) return "تنتهي $rawEnd";
  final fromSingleField = extractRangeFromSingleField(item);
  if (fromSingleField != null)
    return "من ${fromSingleField[0]} إلى ${fromSingleField[1]}";
  if (start != "--:--") return "تبدأ ${toDisplayHour(start)}";
  if (end != "--:--") return "تنتهي ${toDisplayHour(end)}";
  return "ميعاد المحاضرة غير متاح";
}
