import "../models/forum_sub_model.dart";
import "../models/forum_subs_cache_entry.dart";

abstract class ForumSubsRepository {
  Future<ForumSubsCacheEntry?> getCachedSubs();

  Future<ForumSubsSyncResult> syncSubs();

  Future<void> saveSubs(List<Map<String, dynamic>> items);

  Future<void> clearSubsCache();
}

class ForumSubsSyncResult {
  const ForumSubsSyncResult({
    required this.items,
    required this.changed,
    required this.fromNetwork,
  });

  final List<ForumSubModel> items;
  final bool changed;
  final bool fromNetwork;
}
