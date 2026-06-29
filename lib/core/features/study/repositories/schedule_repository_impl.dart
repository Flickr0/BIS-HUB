import "dart:async";
import "dart:convert";

import "../data_sources/schedule_local_data_source.dart";
import "../data_sources/schedule_remote_data_source.dart";
import "../models/home_schedule_snapshot_cache_entry.dart";
import "../models/home_schedule_snapshot_model.dart";
import "../models/schedule_cache_entry.dart";
import "../models/schedule_item_model.dart";
import "schedule_repository.dart";

class ScheduleRepositoryImpl implements ScheduleRepository {
  ScheduleRepositoryImpl({
    ScheduleLocalDataSource? localDataSource,
    ScheduleRemoteDataSource? remoteDataSource,
  }) : _local = localDataSource ?? ScheduleLocalDataSource(),
       _remote = remoteDataSource ?? ScheduleRemoteDataSource();

  static const Duration cacheTtl = Duration(hours: 6);

  final ScheduleLocalDataSource _local;
  final ScheduleRemoteDataSource _remote;

  @override
  Future<ScheduleCacheEntry?> getCachedSchedule({
    required String scope,
    required int studyYear,
    required String day,
    required String group,
  }) {
    return _local.getDaySchedule(scope: scope, studyYear: studyYear, day: day, group: group);
  }

  @override
  Future<ScheduleSyncResult> syncSchedule({
    required String token,
    required String scope,
    required int studyYear,
    required String day,
    required String group,
  }) async {
    final cached = await getCachedSchedule(
      scope: scope,
      studyYear: studyYear,
      day: day,
      group: group,
    );
    final expired = cached == null || cached.isExpired(cacheTtl);

    final remoteItems = await _remote.fetchDaySchedule(
      token: token,
      day: day,
      group: group,
      studyYear: studyYear,
    );

    final diff = _buildDiff(
      cachedItems: cached?.items ?? const [],
      remoteItems: remoteItems,
    );

    if (diff.hasChanges || expired) {
      await _local.saveDaySchedule(
        scope: scope,
        studyYear: studyYear,
        day: day,
        group: group,
        entry: ScheduleCacheEntry(
          updatedAt: DateTime.now(),
          items: diff.mergedItems,
        ),
      );
    }

    return ScheduleSyncResult(
      items: diff.mergedItems,
      changed: diff.hasChanges,
      fromNetwork: true,
    );
  }

  @override
  Future<void> clearScheduleCache() async {
    await _local.clearScheduleCache();
  }

  @override
  Future<ScheduleCacheEntry?> getCachedFullSchedule({
    required String scope,
    required int studyYear,
    required String group,
  }) {
    return _local.getFullSchedule(scope: scope, studyYear: studyYear, group: group);
  }

  @override
  Future<ScheduleSyncResult> syncFullSchedule({
    required String token,
    required String scope,
    required int studyYear,
    required String group,
  }) async {
    final synced = await _syncFullAndSnapshot(
      token: token,
      scope: scope,
      studyYear: studyYear,
      group: group,
    );
    return ScheduleSyncResult(
      items: synced.fullItems,
      changed: synced.fullChanged,
      fromNetwork: true,
    );
  }

  @override
  Future<HomeScheduleSnapshotModel?> getCachedHomeSnapshot({
    required String scope,
    required int studyYear,
    required String group,
  }) async {
    final cached = await _local.getHomeSnapshot(scope: scope, studyYear: studyYear, group: group);
    return cached?.snapshot;
  }

  @override
  Future<HomeSnapshotReadResult> readHomeSnapshot({
    required String scope,
    required int studyYear,
    required String group,
  }) async {
    final cachedFull = await _local.getFullSchedule(scope: scope, studyYear: studyYear, group: group);
    if (cachedFull != null) {
      var rebuiltFromFull = _buildHomeSnapshot(
        cachedFull.items.map((e) => e.toJson()).toList(),
      );
      if (!rebuiltFromFull.hasAnyData) {
        final todayDayCache = await _local.getDaySchedule(
          scope: scope,
          studyYear: studyYear,
          day: _weekdayKey(DateTime.now().weekday),
          group: group,
        );
        if (todayDayCache != null) {
          final rebuiltFromDay = _buildHomeSnapshot(
            todayDayCache.items.map((e) => e.toJson()).toList(),
          );
          if (rebuiltFromDay.hasAnyData) {
            rebuiltFromFull = rebuiltFromDay;
          }
        }
      }
      final cachedSnapshot = await _local.getHomeSnapshot(
        scope: scope,
        studyYear: studyYear,
        group: group,
      );
      if (cachedSnapshot == null ||
          !cachedSnapshot.snapshot.isEquivalent(rebuiltFromFull)) {
        await _local.saveHomeSnapshot(
          scope: scope,
          studyYear: studyYear,
          group: group,
          entry: HomeScheduleSnapshotCacheEntry(
            updatedAt: DateTime.now(),
            snapshot: rebuiltFromFull,
          ),
        );
      }
      return HomeSnapshotReadResult(
        snapshot: rebuiltFromFull,
        hasCache: true,
        expired: cachedFull.isExpired(cacheTtl),
      );
    }

    final todayDayCache = await _local.getDaySchedule(
      scope: scope,
      studyYear: studyYear,
      day: _weekdayKey(DateTime.now().weekday),
      group: group,
    );
    if (todayDayCache != null) {
      final rebuiltFromDay = _buildHomeSnapshot(
        todayDayCache.items.map((e) => e.toJson()).toList(),
      );
      final cachedSnapshot = await _local.getHomeSnapshot(
        scope: scope,
        studyYear: studyYear,
        group: group,
      );
      if (cachedSnapshot == null ||
          !cachedSnapshot.snapshot.isEquivalent(rebuiltFromDay)) {
        await _local.saveHomeSnapshot(
          scope: scope,
          studyYear: studyYear,
          group: group,
          entry: HomeScheduleSnapshotCacheEntry(
            updatedAt: DateTime.now(),
            snapshot: rebuiltFromDay,
          ),
        );
      }
      return HomeSnapshotReadResult(
        snapshot: rebuiltFromDay,
        hasCache: true,
        expired: todayDayCache.isExpired(cacheTtl),
      );
    }

    final cachedSnapshot = await _local.getHomeSnapshot(
      scope: scope,
      studyYear: studyYear,
      group: group,
    );
    if (cachedSnapshot != null) {
      return HomeSnapshotReadResult(
        snapshot: cachedSnapshot.snapshot,
        hasCache: true,
        expired: cachedSnapshot.isExpired(cacheTtl),
      );
    }

    return const HomeSnapshotReadResult(
      snapshot: null,
      hasCache: false,
      expired: true,
    );
  }

  @override
  Stream<HomeScheduleSnapshotModel?> watchHomeSnapshot({
    required String scope,
    required int studyYear,
    required String group,
  }) {
    return _local
        .watchHomeSnapshot(scope: scope, studyYear: studyYear, group: group)
        .map((entry) => entry?.snapshot)
        .distinct((a, b) {
          if (a == null && b == null) return true;
          if (a == null || b == null) return false;
          return a.isEquivalent(b);
        });
  }

  @override
  Future<HomeScheduleSyncResult> syncHomeSnapshot({
    required String token,
    required String scope,
    required int studyYear,
    required String group,
  }) async {
    final synced = await _syncFullAndSnapshot(
      token: token,
      scope: scope,
      studyYear: studyYear,
      group: group,
    );

    return HomeScheduleSyncResult(
      snapshot: synced.snapshot,
      changed: synced.fullChanged || synced.snapshotChanged,
      fromNetwork: true,
      addedCount: synced.addedCount,
      removedCount: synced.removedCount,
      updatedCount: synced.updatedCount,
    );
  }

  @override
  Future<HomeScheduleSyncResult> syncHomeSnapshotIfNeeded({
    required String token,
    required String scope,
    required int studyYear,
    required String group,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cachedSnapshot = await _local.getHomeSnapshot(
        scope: scope,
        studyYear: studyYear,
        group: group,
      );
      if (cachedSnapshot != null && !cachedSnapshot.isExpired(cacheTtl)) {
        if (!cachedSnapshot.snapshot.hasAnyData) {
          return syncHomeSnapshot(token: token, scope: scope, studyYear: studyYear, group: group);
        }

        final cachedFull = await _local.getFullSchedule(
          scope: scope,
          studyYear: studyYear,
          group: group,
        );
        if (cachedFull != null && !cachedFull.isExpired(cacheTtl)) {
          var rebuiltSnapshot = _buildHomeSnapshot(
            cachedFull.items.map((e) => e.toJson()).toList(),
          );
          if (!rebuiltSnapshot.hasAnyData) {
            final todayDayCache = await _local.getDaySchedule(
              scope: scope,
              studyYear: studyYear,
              day: _weekdayKey(DateTime.now().weekday),
              group: group,
            );
            if (todayDayCache != null && !todayDayCache.isExpired(cacheTtl)) {
              final fromDay = _buildHomeSnapshot(
                todayDayCache.items.map((e) => e.toJson()).toList(),
              );
              if (fromDay.hasAnyData) {
                rebuiltSnapshot = fromDay;
              }
            }
          }
          if (!cachedSnapshot.snapshot.isEquivalent(rebuiltSnapshot)) {
            await _local.saveHomeSnapshot(
              scope: scope,
              studyYear: studyYear,
              group: group,
              entry: HomeScheduleSnapshotCacheEntry(
                updatedAt: DateTime.now(),
                snapshot: rebuiltSnapshot,
              ),
            );
            return HomeScheduleSyncResult(
              snapshot: rebuiltSnapshot,
              changed: true,
              fromNetwork: false,
              addedCount: 0,
              removedCount: 0,
              updatedCount: 0,
            );
          }
          return HomeScheduleSyncResult(
            snapshot: cachedSnapshot.snapshot,
            changed: false,
            fromNetwork: false,
            addedCount: 0,
            removedCount: 0,
            updatedCount: 0,
            skipped: true,
          );
        }

        final todayDayCache = await _local.getDaySchedule(
          scope: scope,
          studyYear: studyYear,
          day: _weekdayKey(DateTime.now().weekday),
          group: group,
        );
        if (todayDayCache != null && !todayDayCache.isExpired(cacheTtl)) {
          final rebuiltSnapshot = _buildHomeSnapshot(
            todayDayCache.items.map((e) => e.toJson()).toList(),
          );
          if (!cachedSnapshot.snapshot.isEquivalent(rebuiltSnapshot)) {
            await _local.saveHomeSnapshot(
              scope: scope,
              studyYear: studyYear,
              group: group,
              entry: HomeScheduleSnapshotCacheEntry(
                updatedAt: DateTime.now(),
                snapshot: rebuiltSnapshot,
              ),
            );
            return HomeScheduleSyncResult(
              snapshot: rebuiltSnapshot,
              changed: true,
              fromNetwork: false,
              addedCount: 0,
              removedCount: 0,
              updatedCount: 0,
            );
          }
          return HomeScheduleSyncResult(
            snapshot: cachedSnapshot.snapshot,
            changed: false,
            fromNetwork: false,
            addedCount: 0,
            removedCount: 0,
            updatedCount: 0,
            skipped: true,
          );
        }

        if (cachedFull == null || cachedFull.isExpired(cacheTtl)) {
          return syncHomeSnapshot(token: token, scope: scope, studyYear: studyYear, group: group);
        }
      }
    }
    return syncHomeSnapshot(token: token, scope: scope, studyYear: studyYear, group: group);
  }

  Future<_FullAndSnapshotSyncResult> _syncFullAndSnapshot({
    required String token,
    required String scope,
    required int studyYear,
    required String group,
  }) async {
    final cachedFull = await _local.getFullSchedule(scope: scope, studyYear: studyYear, group: group);
    final cachedSnapshot = await _local.getHomeSnapshot(
      scope: scope,
      studyYear: studyYear,
      group: group,
    );
    final fullExpired = cachedFull == null || cachedFull.isExpired(cacheTtl);
    final snapshotExpired =
        cachedSnapshot == null || cachedSnapshot.isExpired(cacheTtl);

    final remoteItems = await _remote.fetchFullSchedule(
      token: token,
      group: group,
      studyYear: studyYear,
    );
    final diff = _buildDiff(
      cachedItems: cachedFull?.items ?? const [],
      remoteItems: remoteItems,
    );

    if (diff.hasChanges || fullExpired) {
      await _local.saveFullSchedule(
        scope: scope,
        studyYear: studyYear,
        group: group,
        entry: ScheduleCacheEntry(
          updatedAt: DateTime.now(),
          items: diff.mergedItems,
        ),
      );
    }

    final nextSnapshot = _buildHomeSnapshot(
      diff.mergedItems.map((e) => e.toJson()).toList(),
    );
    final snapshotChanged =
        cachedSnapshot == null ||
        !cachedSnapshot.snapshot.isEquivalent(nextSnapshot) ||
        snapshotExpired;

    if (snapshotChanged) {
      await _local.saveHomeSnapshot(
        scope: scope,
        studyYear: studyYear,
        group: group,
        entry: HomeScheduleSnapshotCacheEntry(
          updatedAt: DateTime.now(),
          snapshot: nextSnapshot,
        ),
      );
    }

    return _FullAndSnapshotSyncResult(
      fullItems: diff.mergedItems,
      fullChanged: diff.hasChanges,
      snapshot: nextSnapshot,
      snapshotChanged: snapshotChanged,
      addedCount: diff.addedCount,
      removedCount: diff.removedCount,
      updatedCount: diff.updatedCount,
    );
  }

  _ScheduleDiffResult _buildDiff({
    required List<ScheduleItemModel> cachedItems,
    required List<ScheduleItemModel> remoteItems,
  }) {
    final cachedByKey = <String, Map<String, dynamic>>{};
    for (final item in cachedItems) {
      final raw = item.toJson();
      final key = _itemKey(raw);
      cachedByKey[key] = raw;
    }

    var added = 0;
    var updated = 0;
    final merged = <ScheduleItemModel>[];
    final seenRemote = <String>{};

    for (final item in remoteItems) {
      final raw = item.toJson();
      final baseKey = _itemKey(raw);
      var key = baseKey;
      if (seenRemote.contains(key)) {
        key = "$baseKey#${seenRemote.length}";
      }
      seenRemote.add(key);

      final cachedRaw = cachedByKey.remove(baseKey);
      if (cachedRaw == null) {
        added++;
      } else if (_normalizedJson(cachedRaw) != _normalizedJson(raw)) {
        updated++;
      }

      merged.add(ScheduleItemModel.fromJson(raw));
    }

    final removed = cachedByKey.length;
    return _ScheduleDiffResult(
      mergedItems: merged,
      addedCount: added,
      removedCount: removed,
      updatedCount: updated,
    );
  }

  HomeScheduleSnapshotModel _buildHomeSnapshot(
    List<Map<String, dynamic>> fullSchedule,
  ) {
    final todayItems =
        fullSchedule
            .where((item) => _isToday(_extractDayRaw(item)))
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
          ..sort(_sortByStartTime);

    final now = DateTime.now();
    Map<String, dynamic>? active;
    for (final item in todayItems) {
      if (_isClassActive(item, now)) {
        active = item;
        break;
      }
    }

    final remaining = <Map<String, dynamic>>[];
    Map<String, dynamic>? nextUpcoming;
    for (final item in todayItems) {
      final end = _endDateTime(item, now);
      if (end != null && end.isAfter(now)) {
        remaining.add(item);
      }

      final start = _startDateTime(item, now);
      if (nextUpcoming == null && start != null && start.isAfter(now)) {
        nextUpcoming = item;
      }
    }

    final activeKey = active == null ? null : _itemKey(active);
    final filteredRemaining = remaining
        .where((item) => activeKey == null || _itemKey(item) != activeKey)
        .toList();

    return HomeScheduleSnapshotModel(
      currentActiveClass: active,
      nextUpcomingClass: nextUpcoming,
      remainingTodayClasses: filteredRemaining,
    );
  }
}

class _ScheduleDiffResult {
  const _ScheduleDiffResult({
    required this.mergedItems,
    required this.addedCount,
    required this.removedCount,
    required this.updatedCount,
  });

  final List<ScheduleItemModel> mergedItems;
  final int addedCount;
  final int removedCount;
  final int updatedCount;

  bool get hasChanges => addedCount > 0 || removedCount > 0 || updatedCount > 0;
}

class _FullAndSnapshotSyncResult {
  const _FullAndSnapshotSyncResult({
    required this.fullItems,
    required this.fullChanged,
    required this.snapshot,
    required this.snapshotChanged,
    required this.addedCount,
    required this.removedCount,
    required this.updatedCount,
  });

  final List<ScheduleItemModel> fullItems;
  final bool fullChanged;
  final HomeScheduleSnapshotModel snapshot;
  final bool snapshotChanged;
  final int addedCount;
  final int removedCount;
  final int updatedCount;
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

  final day = _extractDayRaw(item).toLowerCase();
  final subject =
      (item["subject"] ?? item["subject_name"] ?? item["name"] ?? "")
          .toString()
          .trim()
          .toLowerCase();
  final start = _extractStartText(item);
  final end = _extractEndText(item);
  final place =
      (item["place"] ?? item["hall"] ?? item["room"] ?? item["location"] ?? "")
          .toString()
          .trim()
          .toLowerCase();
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

int _sortByStartTime(dynamic a, dynamic b) {
  return _timeMinutes(
    _extractStartText(a),
  ).compareTo(_timeMinutes(_extractStartText(b)));
}

bool _isToday(dynamic rawDay) {
  if (rawDay == null) return false;
  final raw = rawDay.toString().trim();
  if (raw.isEmpty) return false;
  final normalized = raw.toLowerCase().replaceAll(RegExp(r"[\s_\-/]"), "");

  final today = DateTime.now().weekday;
  final dayMap = <String, int>{
    "mon": DateTime.monday,
    "monday": DateTime.monday,
    "tue": DateTime.tuesday,
    "tuesday": DateTime.tuesday,
    "wed": DateTime.wednesday,
    "wednesday": DateTime.wednesday,
    "thu": DateTime.thursday,
    "thursday": DateTime.thursday,
    "fri": DateTime.friday,
    "friday": DateTime.friday,
    "sat": DateTime.saturday,
    "saturday": DateTime.saturday,
    "sun": DateTime.sunday,
    "sunday": DateTime.sunday,
    "الاثنين": DateTime.monday,
    "الإثنين": DateTime.monday,
    "الثلاثاء": DateTime.tuesday,
    "الأربعاء": DateTime.wednesday,
    "الخميس": DateTime.thursday,
    "الجمعة": DateTime.friday,
    "السبت": DateTime.saturday,
    "الأحد": DateTime.sunday,
    "الاحد": DateTime.sunday,
  };

  final mapped = dayMap[normalized];
  if (mapped != null) return mapped == today;

  final weekdayNumber = int.tryParse(normalized);
  if (weekdayNumber != null && weekdayNumber >= 1 && weekdayNumber <= 7) {
    return weekdayNumber == today;
  }

  final parsed = DateTime.tryParse(raw);
  if (parsed == null) return false;
  final now = DateTime.now();
  return parsed.year == now.year &&
      parsed.month == now.month &&
      parsed.day == now.day;
}

String _extractDayRaw(Map<String, dynamic> item) {
  for (final key in const [
    "_cache_day_key",
    "day",
    "weekday",
    "date",
    "day_name",
    "dayName",
    "day_label",
    "dayLabel",
    "day_text",
    "dayText",
  ]) {
    final v = item[key];
    if (v != null && v.toString().trim().isNotEmpty) {
      return v.toString().trim();
    }
  }

  for (final nestedKey in const [
    "time",
    "slot",
    "session",
    "lecture",
    "schedule",
  ]) {
    final nested = item[nestedKey];
    if (nested is Map) {
      final extracted = _extractDayRaw(Map<String, dynamic>.from(nested));
      if (extracted.isNotEmpty) return extracted;
    }
  }
  return "";
}

bool _isClassActive(Map<String, dynamic> item, DateTime now) {
  final start = _startDateTime(item, now);
  final end = _endDateTime(item, now);
  if (start == null || end == null) return false;
  return (now.isAtSameMomentAs(start) || now.isAfter(start)) &&
      now.isBefore(end);
}

DateTime? _startDateTime(Map<String, dynamic> item, DateTime now) {
  return _toTodayDateTime(_extractStartText(item), now);
}

DateTime? _endDateTime(Map<String, dynamic> item, DateTime now) {
  return _toTodayDateTime(_extractEndText(item), now);
}

String _extractStartText(Map<String, dynamic> item) {
  final direct = _extractTimeText(item, const [
    "start_time",
    "start",
    "startTime",
    "begin_time",
    "beginTime",
    "from_time",
    "from",
    "fromTime",
    "time_from",
    "timeFrom",
  ]);
  if (direct.isNotEmpty) return direct;
  final range = _extractRangeFromSingleField(item);
  return range == null ? "" : range[0];
}

String _extractEndText(Map<String, dynamic> item) {
  final direct = _extractTimeText(item, const [
    "end_time",
    "end",
    "endTime",
    "finish_time",
    "finishTime",
    "to_time",
    "to",
    "toTime",
    "time_to",
    "timeTo",
  ]);
  if (direct.isNotEmpty) return direct;
  final range = _extractRangeFromSingleField(item);
  return range == null ? "" : range[1];
}

DateTime? _toTodayDateTime(String value, DateTime now) {
  final minutes = _timeMinutes(value);
  if (minutes < 0 || minutes > (23 * 60 + 59)) return null;
  return DateTime(now.year, now.month, now.day, minutes ~/ 60, minutes % 60);
}

String _extractTimeText(Map<String, dynamic> item, List<String> keys) {
  for (final key in keys) {
    final v = item[key];
    if (v != null && v.toString().trim().isNotEmpty) {
      return v.toString().trim();
    }
  }
  for (final nestedKey in const [
    "time",
    "slot",
    "session",
    "lecture",
    "schedule",
  ]) {
    final nested = item[nestedKey];
    if (nested is Map) {
      for (final key in keys) {
        final v = nested[key];
        if (v != null && v.toString().trim().isNotEmpty) {
          return v.toString().trim();
        }
      }
    }
  }
  return "";
}

List<String>? _extractRangeFromSingleField(Map<String, dynamic> item) {
  const keys = [
    "time",
    "time_range",
    "range",
    "slot",
    "lecture_time",
    "session_time",
    "lectureTime",
    "sessionTime",
  ];
  for (final key in keys) {
    final raw = item[key]?.toString().trim();
    if (raw == null || raw.isEmpty) continue;
    final text = _normalizeDigits(raw);
    final matches = RegExp(r"\d{1,2}(?:[:\.]\d{2})?").allMatches(text);
    if (matches.length >= 2) {
      final start = _normalizeTimeText(matches.elementAt(0).group(0)!);
      final end = _normalizeTimeText(matches.elementAt(1).group(0)!);
      if (start.isNotEmpty && end.isNotEmpty) return [start, end];
    }
  }
  return null;
}

int _timeMinutes(dynamic value) {
  if (value == null) return 9999;
  final text = _normalizeDigits(value.toString().trim());
  if (text.isEmpty) return 9999;

  final parsedDate = DateTime.tryParse(text);
  if (parsedDate != null) {
    return parsedDate.hour * 60 + parsedDate.minute;
  }

  final upper = text.toUpperCase();
  final ampm = RegExp(
    r"^(\d{1,2})(?:([:\.])(\d{2})?)?\s*(AM|PM)$",
  ).firstMatch(upper);
  if (ampm != null) {
    var h = int.tryParse(ampm.group(1)!);
    final sep = ampm.group(2);
    final mmText = ampm.group(3);
    final marker = ampm.group(4);
    if (sep == ":" && mmText == null) return 9999;
    final mm = int.tryParse(mmText ?? "00");
    if (h == null || mm == null || h < 1 || h > 12 || mm > 59) return 9999;
    if (h == 12) h = 0;
    if (marker == "PM") h += 12;
    return h * 60 + mm;
  }

  final m = RegExp(r"^(\d{1,2})(?:[:\.](\d{2})(?:[:\.]\d{2})?)?$").firstMatch(text);
  if (m == null) return 9999;
  final h = int.tryParse(m.group(1)!);
  final mm = int.tryParse(m.group(2) ?? "00");
  if (h == null || mm == null || h > 23 || mm > 59) return 9999;
  return h * 60 + mm;
}

String _normalizeTimeText(String raw) {
  final text = _normalizeDigits(raw);
  final m = RegExp(r"(\d{1,2})(?:[:\.](\d{2}))?").firstMatch(text);
  if (m == null) return "";
  final h = int.tryParse(m.group(1)!);
  final mm = int.tryParse(m.group(2) ?? "00");
  if (h == null || mm == null || h > 23 || mm > 59) return "";
  return "${h.toString().padLeft(2, "0")}:${mm.toString().padLeft(2, "0")}";
}

String _normalizeDigits(String input) {
  const arabicIndic = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  const easternArabicIndic = ["۰", "۱", "۲", "۳", "۴", "۵", "۶", "۷", "۸", "۹"];
  var result = input;
  for (var i = 0; i < 10; i++) {
    result = result.replaceAll(arabicIndic[i], "$i");
    result = result.replaceAll(easternArabicIndic[i], "$i");
  }
  return result;
}

String _weekdayKey(int weekday) {
  switch (weekday) {
    case DateTime.saturday:
      return "sat";
    case DateTime.sunday:
      return "sun";
    case DateTime.monday:
      return "mon";
    case DateTime.tuesday:
      return "tue";
    case DateTime.wednesday:
      return "wed";
    case DateTime.thursday:
      return "thu";
    case DateTime.friday:
      return "fri";
    default:
      return "sat";
  }
}
