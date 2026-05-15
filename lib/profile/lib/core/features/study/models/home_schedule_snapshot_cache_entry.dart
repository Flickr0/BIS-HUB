import "home_schedule_snapshot_model.dart";

class HomeScheduleSnapshotCacheEntry {
  const HomeScheduleSnapshotCacheEntry({
    required this.updatedAt,
    required this.snapshot,
  });

  final DateTime updatedAt;
  final HomeScheduleSnapshotModel snapshot;

  bool isExpired(Duration ttl) {
    return DateTime.now().difference(updatedAt) > ttl;
  }

  factory HomeScheduleSnapshotCacheEntry.fromMap(Map<dynamic, dynamic> map) {
    final snapshotRaw = map["snapshot"];
    return HomeScheduleSnapshotCacheEntry(
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map["updated_at"] as int?) ?? 0,
      ),
      snapshot: snapshotRaw is Map
          ? HomeScheduleSnapshotModel.fromMap(snapshotRaw)
          : const HomeScheduleSnapshotModel(
              currentActiveClass: null,
              nextUpcomingClass: null,
              remainingTodayClasses: [],
            ),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      "updated_at": updatedAt.millisecondsSinceEpoch,
      "snapshot": snapshot.toMap(),
    };
  }
}
