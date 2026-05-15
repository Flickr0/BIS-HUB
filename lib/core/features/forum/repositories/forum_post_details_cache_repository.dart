import "dart:convert";

import "package:hive/hive.dart";

class ForumPostDetailsCacheEntry {
  const ForumPostDetailsCacheEntry({
    required this.updatedAt,
    required this.post,
    required this.comments,
  });

  final DateTime updatedAt;
  final Map<String, dynamic> post;
  final List<Map<String, dynamic>> comments;

  factory ForumPostDetailsCacheEntry.fromMap(Map<dynamic, dynamic> map) {
    final rawPost = (map["post"] as Map?) ?? const {};
    final rawComments = (map["comments"] as List?) ?? const [];

    return ForumPostDetailsCacheEntry(
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map["updated_at"] as int?) ?? 0,
      ),
      post: Map<String, dynamic>.from(rawPost),
      comments: rawComments
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      "updated_at": updatedAt.millisecondsSinceEpoch,
      "post": post,
      "comments": comments,
    };
  }
}

class ForumPostDetailsCacheRepository {
  static const String _boxName = "forum_cache_box";

  String _entryKey(int postId) => "forum_post_details:$postId";

  Future<Box<dynamic>> _openBox() async {
    if (Hive.isBoxOpen(_boxName)) return Hive.box<dynamic>(_boxName);
    return Hive.openBox<dynamic>(_boxName);
  }

  Future<ForumPostDetailsCacheEntry?> getCached({required int postId}) async {
    final box = await _openBox();
    final raw = box.get(_entryKey(postId));
    if (raw is! Map) return null;
    return ForumPostDetailsCacheEntry.fromMap(raw);
  }

  Future<void> save({
    required int postId,
    required Map<String, dynamic> post,
    required List<Map<String, dynamic>> comments,
  }) async {
    final box = await _openBox();
    final entry = ForumPostDetailsCacheEntry(
      updatedAt: DateTime.now(),
      post: Map<String, dynamic>.from(post),
      comments: comments
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false),
    );
    await box.put(_entryKey(postId), entry.toMap());
  }

  bool isDifferent(
    List<Map<String, dynamic>> a,
    List<Map<String, dynamic>> b,
  ) {
    if (a.length != b.length) return true;
    for (var i = 0; i < a.length; i++) {
      if (_normalize(a[i]) != _normalize(b[i])) return true;
    }
    return false;
  }

  String _normalize(Map<String, dynamic> map) {
    dynamic norm(dynamic value) {
      if (value is Map) {
        final entries = value.entries.toList()
          ..sort((x, y) => x.key.toString().compareTo(y.key.toString()));
        return Map<String, dynamic>.fromEntries(
          entries.map((e) => MapEntry(e.key.toString(), norm(e.value))),
        );
      }
      if (value is List) return value.map(norm).toList();
      return value;
    }

    return jsonEncode(norm(map));
  }
}

