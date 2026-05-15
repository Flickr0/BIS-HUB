import "forum_sub_model.dart";

class ForumSubsCacheEntry {
  const ForumSubsCacheEntry({required this.updatedAt, required this.items});

  final DateTime updatedAt;
  final List<ForumSubModel> items;

  factory ForumSubsCacheEntry.fromMap(Map<dynamic, dynamic> map) {
    final rawItems = (map["items"] as List? ?? const [])
        .whereType<Map>()
        .map((e) => ForumSubModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    return ForumSubsCacheEntry(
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
