import "package:hive/hive.dart";

import "../../../api/api_client.dart";
import "../../../api/endpoints.dart";
import "../models/forum_post_model.dart";
import "../models/forum_posts_cache_entry.dart";
import "forum_posts_repository.dart";

class ForumPostsRepositoryImpl implements ForumPostsRepository {
  static const String _boxName = "forum_cache_box";

  String _firstPageKey(int subId) => "forum_posts:first:$subId";

  Future<Box<dynamic>> _openBox() async {
    if (Hive.isBoxOpen(_boxName)) return Hive.box<dynamic>(_boxName);
    return Hive.openBox<dynamic>(_boxName);
  }

  @override
  Future<ForumPostsCacheEntry?> getCachedFirstPage({required int subId}) async {
    final box = await _openBox();
    final raw = box.get(_firstPageKey(subId));
    if (raw is! Map) return null;
    return ForumPostsCacheEntry.fromMap(raw);
  }

  @override
  Future<ForumPostsSyncResult> syncFirstPage({
    required int subId,
    String? q,
    int pageSize = 20,
  }) async {
    final posts = await fetchPostsPage(
      subId: subId,
      q: q,
      page: 1,
      pageSize: pageSize,
      mine: false,
    );
    final items = posts.map(ForumPostModel.fromJson).toList();

    final shouldCache = (q == null || q.trim().isEmpty);
    var changed = true;
    if (shouldCache) {
      final cached = await getCachedFirstPage(subId: subId);
      changed = _isDifferent(cached?.items ?? const [], items);
      if (changed || cached == null) {
        await saveFirstPage(subId: subId, posts: posts, pageSize: pageSize);
      }
    }

    return ForumPostsSyncResult(
      items: items,
      changed: changed,
      fromNetwork: true,
    );
  }

  @override
  Future<List<Map<String, dynamic>>> fetchPostsPage({
    required int subId,
    String? q,
    required int page,
    required int pageSize,
    bool mine = false,
  }) async {
    final res = await ApiClient.dio.get(
      Endpoints.forumPosts,
      queryParameters: {
        "sub_id": subId,
        "q": q,
        "mine": mine ? 1 : null,
        "page": page,
        "page_size": pageSize,
      }..removeWhere((k, v) => v == null || (v is String && v.trim().isEmpty)),
    );
    return (res.data as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  @override
  Future<void> saveFirstPage({
    required int subId,
    required List<Map<String, dynamic>> posts,
    int pageSize = 20,
  }) async {
    final box = await _openBox();
    final trimmed = posts.take(pageSize).map(ForumPostModel.fromJson).toList();
    final entry = ForumPostsCacheEntry(
      updatedAt: DateTime.now(),
      items: trimmed,
    );
    await box.put(_firstPageKey(subId), entry.toMap());
  }

  @override
  Future<void> clearPostsCache({int? subId}) async {
    final box = await _openBox();
    if (subId != null) {
      await box.delete(_firstPageKey(subId));
      return;
    }
    final keys = box.keys
        .where((k) => k.toString().startsWith("forum_posts:first:"))
        .toList();
    await box.deleteAll(keys);
  }

  bool _isDifferent(List<ForumPostModel> a, List<ForumPostModel> b) {
    if (a.length != b.length) return true;
    for (var i = 0; i < a.length; i++) {
      if (_signature(a[i]) != _signature(b[i])) return true;
    }
    return false;
  }

  String _signature(ForumPostModel model) {
    final map = model.toJson();
    final id = _asInt(map["id"]);
    final title = _asString(map["title"]);
    final body = _asString(map["body"]);
    final upvotes = _asInt(map["upvotes"]);
    final comments = _asInt(
      map["comments_count"] ??
          map["comment_count"] ??
          map["comments"] ??
          map["commentsCount"],
    );
    final createdAt = _asString(map["created_at"]);
    final authorId = _asInt(map["author_id"] ?? map["user_id"]);
    final authorName = _asString(
      map["author_name"] ?? map["user_name"] ?? map["name"],
    );
    final authorAvatar = _asString(map["author_avatar"] ?? map["avatar"]);
    final authorIsOwner = _asBool(map["author_is_owner"]);
    final authorIsAdmin = _asBool(
      map["author_is_admin"] ?? map["author_is_sub_admin"],
    );
    final isOwner = _asBool(map["is_owner"]);
    final canDelete = _asBool(map["can_delete"]);
    final isLiked = _asBool(
      map["is_liked"] ??
          map["is_upvoted"] ??
          map["liked"] ??
          map["upvoted"] ??
          map["liked_by_me"],
    );
    return [
      id,
      title,
      body,
      upvotes,
      comments,
      createdAt,
      authorId,
      authorName,
      authorAvatar,
      authorIsOwner,
      authorIsAdmin,
      isOwner,
      canDelete,
      isLiked,
    ].join("|");
  }

  String _asString(dynamic value) => value?.toString().trim() ?? "";

  int _asInt(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? 0;
    return 0;
  }

  bool _asBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value?.toString().trim().toLowerCase();
    return text == "true" || text == "1" || text == "yes";
  }
}
