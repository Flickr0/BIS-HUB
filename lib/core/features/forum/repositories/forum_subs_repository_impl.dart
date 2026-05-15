import "package:hive/hive.dart";

import "../../../api/api_client.dart";
import "../../../api/endpoints.dart";
import "../models/forum_sub_model.dart";
import "../models/forum_subs_cache_entry.dart";
import "forum_subs_repository.dart";

class ForumSubsRepositoryImpl implements ForumSubsRepository {
  static const String _boxName = "forum_cache_box";
  static const String _subsKey = "forum_subs:list";

  Future<Box<dynamic>> _openBox() async {
    if (Hive.isBoxOpen(_boxName)) return Hive.box<dynamic>(_boxName);
    return Hive.openBox<dynamic>(_boxName);
  }

  @override
  Future<ForumSubsCacheEntry?> getCachedSubs() async {
    final box = await _openBox();
    final raw = box.get(_subsKey);
    if (raw is! Map) return null;
    return ForumSubsCacheEntry.fromMap(raw);
  }

  @override
  Future<ForumSubsSyncResult> syncSubs() async {
    final cached = await getCachedSubs();
    final res = await ApiClient.dio.get(Endpoints.forumSubs);
    final items = (res.data as List? ?? const [])
        .whereType<Map>()
        .map((e) => ForumSubModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    final changed = _isDifferent(cached?.items ?? const [], items);
    if (changed || cached == null) {
      final box = await _openBox();
      final next = ForumSubsCacheEntry(updatedAt: DateTime.now(), items: items);
      await box.put(_subsKey, next.toMap());
    }

    return ForumSubsSyncResult(
      items: items,
      changed: changed,
      fromNetwork: true,
    );
  }

  @override
  Future<void> saveSubs(List<Map<String, dynamic>> items) async {
    final box = await _openBox();
    final next = ForumSubsCacheEntry(
      updatedAt: DateTime.now(),
      items: items.map(ForumSubModel.fromJson).toList(),
    );
    await box.put(_subsKey, next.toMap());
  }

  @override
  Future<void> clearSubsCache() async {
    final box = await _openBox();
    await box.delete(_subsKey);
  }

  bool _isDifferent(List<ForumSubModel> a, List<ForumSubModel> b) {
    if (a.length != b.length) return true;
    for (var i = 0; i < a.length; i++) {
      if (_signature(a[i]) != _signature(b[i])) return true;
    }
    return false;
  }

  String _signature(ForumSubModel model) {
    final map = model.toJson();
    final id = _asInt(map["id"]);
    final name = _asString(map["subject_name"]);
    final category = _asString(map["category"]);
    final description = _asString(
      map["description"] ?? map["about"] ?? map["summary"],
    );
    final cover = _asString(
      map["cover_url"] ?? map["cover"] ?? map["image_url"] ?? map["image"],
    );
    final posts = _asInt(map["posts_count"] ?? map["posts"] ?? map["post_count"]);
    final members = _asInt(
      map["members_count"] ?? map["members"] ?? map["member_count"],
    );
    final isMember = _asBool(map["is_member"]);
    final isOwner = _asBool(map["is_owner"]);
    final isAdmin = _asBool(map["is_admin"]);
    final isSubAdmin = _asBool(map["is_sub_admin"]);
    final canManageAdmins = _asBool(map["can_manage_admins"]);
    final canKickMembers = _asBool(map["can_kick_members"]);
    return [
      id,
      name,
      category,
      description,
      cover,
      posts,
      members,
      isMember,
      isOwner,
      isAdmin,
      isSubAdmin,
      canManageAdmins,
      canKickMembers,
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
