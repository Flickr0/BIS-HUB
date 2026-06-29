import "package:hive/hive.dart";

import "../models/home_schedule_snapshot_cache_entry.dart";
import "../models/schedule_cache_entry.dart";

class ScheduleLocalDataSource {
  static const String boxName = "schedule_cache_box";

  Future<Box<dynamic>> _openBox() async {
    if (Hive.isBoxOpen(boxName)) return Hive.box<dynamic>(boxName);
    return Hive.openBox<dynamic>(boxName);
  }

  String dayKey({
    required String scope,
    required int studyYear,
    required String day,
    required String group,
  }) {
    return "schedule:$scope:$studyYear:$day:$group";
  }

  String fullKey({required String scope, required int studyYear, required String group}) {
    return "schedule_full:$scope:$studyYear:$group";
  }

  String homeSnapshotKey({required String scope, required int studyYear, required String group}) {
    return "schedule_home_snapshot:$scope:$studyYear:$group";
  }

  Future<ScheduleCacheEntry?> getDaySchedule({
    required String scope,
    required int studyYear,
    required String day,
    required String group,
  }) async {
    final box = await _openBox();
    final raw = box.get(dayKey(scope: scope, studyYear: studyYear, day: day, group: group));
    if (raw is! Map) return null;
    return ScheduleCacheEntry.fromMap(raw);
  }

  Future<void> saveDaySchedule({
    required String scope,
    required int studyYear,
    required String day,
    required String group,
    required ScheduleCacheEntry entry,
  }) async {
    final box = await _openBox();
    await box.put(dayKey(scope: scope, studyYear: studyYear, day: day, group: group), entry.toMap());
  }

  Future<ScheduleCacheEntry?> getFullSchedule({
    required String scope,
    required int studyYear,
    required String group,
  }) async {
    final box = await _openBox();
    final raw = box.get(fullKey(scope: scope, studyYear: studyYear, group: group));
    if (raw is! Map) return null;
    return ScheduleCacheEntry.fromMap(raw);
  }

  Future<void> saveFullSchedule({
    required String scope,
    required int studyYear,
    required String group,
    required ScheduleCacheEntry entry,
  }) async {
    final box = await _openBox();
    await box.put(fullKey(scope: scope, studyYear: studyYear, group: group), entry.toMap());
  }

  Future<HomeScheduleSnapshotCacheEntry?> getHomeSnapshot({
    required String scope,
    required int studyYear,
    required String group,
  }) async {
    final box = await _openBox();
    final raw = box.get(homeSnapshotKey(scope: scope, studyYear: studyYear, group: group));
    if (raw is! Map) return null;
    return HomeScheduleSnapshotCacheEntry.fromMap(raw);
  }

  Future<void> saveHomeSnapshot({
    required String scope,
    required int studyYear,
    required String group,
    required HomeScheduleSnapshotCacheEntry entry,
  }) async {
    final box = await _openBox();
    await box.put(homeSnapshotKey(scope: scope, studyYear: studyYear, group: group), entry.toMap());
  }

  Stream<HomeScheduleSnapshotCacheEntry?> watchHomeSnapshot({
    required String scope,
    required int studyYear,
    required String group,
  }) async* {
    final box = await _openBox();
    final key = homeSnapshotKey(scope: scope, studyYear: studyYear, group: group);

    final initial = box.get(key);
    if (initial is Map) {
      yield HomeScheduleSnapshotCacheEntry.fromMap(initial);
    } else {
      yield null;
    }

    await for (final event in box.watch(key: key)) {
      final value = event.value;
      if (value is Map) {
        yield HomeScheduleSnapshotCacheEntry.fromMap(value);
      } else {
        yield null;
      }
    }
  }

  Future<void> clearScheduleCache() async {
    final box = await _openBox();
    final keys = box.keys.where((k) {
      final key = k.toString();
      return key.startsWith("schedule:") ||
          key.startsWith("schedule_full:") ||
          key.startsWith("schedule_home_snapshot:");
    }).toList();
    await box.deleteAll(keys);
  }
}
