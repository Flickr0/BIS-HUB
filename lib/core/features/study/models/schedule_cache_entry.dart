import "schedule_item_model.dart";

class ScheduleCacheEntry {
  const ScheduleCacheEntry({
    required this.updatedAt,
    required this.items,
  });

  final DateTime updatedAt;
  final List<ScheduleItemModel> items;

  bool isExpired(Duration ttl) {
    return DateTime.now().difference(updatedAt) > ttl;
  }

  factory ScheduleCacheEntry.fromMap(Map<dynamic, dynamic> map) {
    final rawItems = (map["items"] as List? ?? const [])
        .whereType<Map>()
        .map((e) => ScheduleItemModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return ScheduleCacheEntry(
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map["updated_at"] as int?) ?? 0,
      ),
      items: rawItems,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      "updated_at": updatedAt.millisecondsSinceEpoch,
      "items": items.map((e) => e.toJson()).toList(),
    };
  }
}
