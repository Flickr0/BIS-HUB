import "forum_post_model.dart";

class ForumPostsCacheEntry {
  const ForumPostsCacheEntry({required this.updatedAt, required this.items});

  final DateTime updatedAt;
  final List<ForumPostModel> items;

  factory ForumPostsCacheEntry.fromMap(Map<dynamic, dynamic> map) {
    final rawItems = (map["items"] as List? ?? const [])
        .whereType<Map>()
        .map((e) => ForumPostModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    return ForumPostsCacheEntry(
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
