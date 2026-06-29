import "dart:convert";

class HomeScheduleSnapshotModel {
  const HomeScheduleSnapshotModel({
    required this.currentActiveClass,
    required this.nextUpcomingClass,
    required this.remainingTodayClasses,
  });

  final Map<String, dynamic>? currentActiveClass;
  final Map<String, dynamic>? nextUpcomingClass;
  final List<Map<String, dynamic>> remainingTodayClasses;

  bool get hasAnyData =>
      currentActiveClass != null ||
      nextUpcomingClass != null ||
      remainingTodayClasses.isNotEmpty;

  List<Map<String, dynamic>> get cards {
    final result = <Map<String, dynamic>>[];
    final seen = <String>{};

    void addIfUnique(Map<String, dynamic>? item) {
      if (item == null) return;
      final key = _itemKey(item);
      if (seen.contains(key)) return;
      seen.add(key);
      result.add(Map<String, dynamic>.from(item));
    }

    addIfUnique(currentActiveClass);
    addIfUnique(nextUpcomingClass);
    for (final item in remainingTodayClasses) {
      addIfUnique(item);
    }
    return result;
  }

  HomeScheduleSnapshotModel copyWith({
    Map<String, dynamic>? currentActiveClass,
    Map<String, dynamic>? nextUpcomingClass,
    List<Map<String, dynamic>>? remainingTodayClasses,
  }) {
    return HomeScheduleSnapshotModel(
      currentActiveClass: currentActiveClass ?? this.currentActiveClass,
      nextUpcomingClass: nextUpcomingClass ?? this.nextUpcomingClass,
      remainingTodayClasses:
          remainingTodayClasses ?? this.remainingTodayClasses,
    );
  }

  bool isEquivalent(HomeScheduleSnapshotModel other) {
    return _normalizedJson(toMap()) == _normalizedJson(other.toMap());
  }

  Map<String, dynamic> toMap() {
    return {
      "current_active_class": currentActiveClass,
      "next_upcoming_class": nextUpcomingClass,
      "remaining_today_classes": remainingTodayClasses,
    };
  }

  factory HomeScheduleSnapshotModel.fromMap(Map<dynamic, dynamic> map) {
    final currentRaw = map["current_active_class"];
    final nextRaw = map["next_upcoming_class"];
    final remainingRaw = map["remaining_today_classes"] as List? ?? const [];

    return HomeScheduleSnapshotModel(
      currentActiveClass: currentRaw is Map
          ? Map<String, dynamic>.from(currentRaw)
          : null,
      nextUpcomingClass: nextRaw is Map
          ? Map<String, dynamic>.from(nextRaw)
          : null,
      remainingTodayClasses: remainingRaw
          .whereType<Map<String, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
    );
  }
}

String _itemKey(Map<String, dynamic> item) {
  final id =
      item["id"] ??
      item["schedule_id"] ??
      item["class_id"] ??
      item["lecture_id"] ??
      item["uuid"];
  if (id != null && id.toString().trim().isNotEmpty) {
    return "id:${id.toString().trim()}";
  }

  final day = (item["day"] ?? item["weekday"] ?? item["date"] ?? "")
      .toString()
      .trim();
  final subject =
      (item["subject"] ?? item["subject_name"] ?? item["name"] ?? "")
          .toString()
          .trim();
  final start = (item["start_time"] ?? item["start"] ?? item["from_time"] ?? "")
      .toString()
      .trim();
  final end = (item["end_time"] ?? item["end"] ?? item["to_time"] ?? "")
      .toString()
      .trim();
  final place =
      (item["place"] ?? item["hall"] ?? item["room"] ?? item["location"] ?? "")
          .toString()
          .trim();
  final group = (item["group"] ?? item["batch"] ?? "").toString().trim();

  return "k:$day|$subject|$start|$end|$place|$group";
}

String _normalizedJson(Map<String, dynamic> map) {
  dynamic normalize(dynamic value) {
    if (value is Map) {
      final entries = value.entries.toList()
        ..sort((a, b) => a.key.toString().compareTo(b.key.toString()));
      return Map<String, dynamic>.fromEntries(
        entries.map((e) => MapEntry(e.key.toString(), normalize(e.value))),
      );
    }
    if (value is List) {
      return value.map(normalize).toList();
    }
    return value;
  }

  return jsonEncode(normalize(map));
}
