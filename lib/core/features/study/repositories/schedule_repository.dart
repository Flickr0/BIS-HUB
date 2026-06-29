import "../models/home_schedule_snapshot_model.dart";
import "../models/schedule_cache_entry.dart";
import "../models/schedule_item_model.dart";

abstract class ScheduleRepository {
  Future<ScheduleCacheEntry?> getCachedSchedule({
    required String scope,
    required int studyYear,
    required String day,
    required String group,
  });

  Future<ScheduleSyncResult> syncSchedule({
    required String token,
    required String scope,
    required int studyYear,
    required String day,
    required String group,
  });

  Future<void> clearScheduleCache();

  Future<ScheduleCacheEntry?> getCachedFullSchedule({
    required String scope,
    required int studyYear,
    required String group,
  });

  Future<ScheduleSyncResult> syncFullSchedule({
    required String token,
    required String scope,
    required int studyYear,
    required String group,
  });

  Future<HomeScheduleSnapshotModel?> getCachedHomeSnapshot({
    required String scope,
    required int studyYear,
    required String group,
  });

  Future<HomeSnapshotReadResult> readHomeSnapshot({
    required String scope,
    required int studyYear,
    required String group,
  });

  Stream<HomeScheduleSnapshotModel?> watchHomeSnapshot({
    required String scope,
    required int studyYear,
    required String group,
  });

  Future<HomeScheduleSyncResult> syncHomeSnapshot({
    required String token,
    required String scope,
    required int studyYear,
    required String group,
  });

  Future<HomeScheduleSyncResult> syncHomeSnapshotIfNeeded({
    required String token,
    required String scope,
    required int studyYear,
    required String group,
    bool forceRefresh = false,
  });
}

class ScheduleSyncResult {
  const ScheduleSyncResult({
    required this.items,
    required this.changed,
    required this.fromNetwork,
  });

  final List<ScheduleItemModel> items;
  final bool changed;
  final bool fromNetwork;
}

class HomeScheduleSyncResult {
  const HomeScheduleSyncResult({
    required this.snapshot,
    required this.changed,
    required this.fromNetwork,
    required this.addedCount,
    required this.removedCount,
    required this.updatedCount,
    this.skipped = false,
  });

  final HomeScheduleSnapshotModel snapshot;
  final bool changed;
  final bool fromNetwork;
  final int addedCount;
  final int removedCount;
  final int updatedCount;
  final bool skipped;
}

class HomeSnapshotReadResult {
  const HomeSnapshotReadResult({
    required this.snapshot,
    required this.hasCache,
    required this.expired,
  });

  final HomeScheduleSnapshotModel? snapshot;
  final bool hasCache;
  final bool expired;
}
