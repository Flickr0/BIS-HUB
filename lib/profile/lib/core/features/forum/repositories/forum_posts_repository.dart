import "../models/forum_post_model.dart";
import "../models/forum_posts_cache_entry.dart";

abstract class ForumPostsRepository {
  Future<ForumPostsCacheEntry?> getCachedFirstPage({required int subId});

  Future<ForumPostsSyncResult> syncFirstPage({
    required int subId,
    String? q,
    int pageSize,
  });

  Future<List<Map<String, dynamic>>> fetchPostsPage({
    required int subId,
    String? q,
    required int page,
    required int pageSize,
    bool mine,
  });

  Future<void> saveFirstPage({
    required int subId,
    required List<Map<String, dynamic>> posts,
    required int pageSize,
  });

  Future<void> clearPostsCache({int? subId});
}

class ForumPostsSyncResult {
  const ForumPostsSyncResult({
    required this.items,
    required this.changed,
    required this.fromNetwork,
  });

  final List<ForumPostModel> items;
  final bool changed;
  final bool fromNetwork;
}
