import "../../api/api_client.dart";
import "../../api/endpoints.dart";


class ForumApi {
  static List<dynamic>? _subsCache;
  static Future<List<dynamic>>? _subsInFlight;

  static List<dynamic>? get subsCache => _subsCache;

  static void setSubsCache(List<dynamic> data) {
    _subsCache = data;
  }

  static void clearSubsCache() {
    _subsCache = null;
  }

  static Future<void> prefetchSubs() async {
    if (_subsCache != null || _subsInFlight != null) return;
    try {
      await getSubs();
    } catch (_) {
      // ignore prefetch errors
    }
  }

  static Future<List<dynamic>> getSubs() async {
    if (_subsCache != null) return _subsCache!;
    if (_subsInFlight != null) return await _subsInFlight!;
    final future = ApiClient.dio.get(Endpoints.forumSubs).then((res) {
      final data = (res.data as List).map((e) => e).toList();
      _subsCache = data;
      return data;
    }).whenComplete(() => _subsInFlight = null);
    _subsInFlight = future;
    return await future;
  }

  static Future<List<dynamic>> getSubsFresh() async {
    _subsCache = null;
    return await getSubs();
  }

  static Future<List<dynamic>> getPosts({
    required int subId,
    String? q,
    bool? mine,
    int page = 1,
    int pageSize = 20,
  }) async {
    final res = await ApiClient.dio.get(
      Endpoints.forumPosts,
      queryParameters: {
        "sub_id": subId,
        "q": q,
        "mine": mine == true ? 1 : null,
        "page": page,
        "page_size": pageSize,
      }
        ..removeWhere((k, v) =>
        v == null || (v is String && v
            .trim()
            .isEmpty)),
    );
    return (res.data as List).map((e) => e).toList();
  }

  static Future<Map<String, dynamic>> createPost({
    required int subId,
    String? title,
    required String body,
  }) async {
    final normalizedBody = body.trim();
    final normalizedTitle = (title ?? "").trim();
    final fallbackTitle = normalizedBody.length <= 60
        ? normalizedBody
        : "${normalizedBody.substring(0, 60)}...";
    final res = await ApiClient.dio.post(
      Endpoints.forumPosts,
      data: {
        "sub_id": subId,
        "title": normalizedTitle.isEmpty ? fallbackTitle : normalizedTitle,
        "body": normalizedBody,
      },
    );
    return Map<String, dynamic>.from(res.data);
  }

  static Future<List<dynamic>> getComments({
    required int postId,
  }) async {
    final res = await ApiClient.dio.get(
      Endpoints.forumComments,
      queryParameters: {"post_id": postId},
    );
    return (res.data as List).map((e) => e).toList();
  }

  static Future<void> deletePost({
    required int postId,
  }) async {
    await ApiClient.dio.delete("${Endpoints.forumPosts}/$postId");
  }

  static Future<void> deleteComment({
    required int commentId,
  }) async {
    await ApiClient.dio.delete("${Endpoints.forumComments}/$commentId");
  }

  static Future<Map<String, dynamic>> addComment({
    required int postId,
    required String body,
    int? parentCommentId,
  }) async {
    final res = await ApiClient.dio.post(
      Endpoints.forumComments,
      data: {
        "post_id": postId,
        "body": body,
        if (parentCommentId != null) "parent_comment_id": parentCommentId,
      },
    );
    return Map<String, dynamic>.from(res.data);
  }

  static Future<Map<String, dynamic>> upvote({
    required int postId,
  }) async {
    final res = await ApiClient.dio.post(
      Endpoints.forumUpvote,
      queryParameters: {
        'post_id': postId,
      },
    );
    return Map<String, dynamic>.from(res.data);
  }

  static Future<Map<String, dynamic>> joinSub({
    required int subId,
  }) async {
    final res = await ApiClient.dio.post(
      Endpoints.forumJoin,
      queryParameters: {'sub_id': subId},
    );
    return Map<String, dynamic>.from(res.data);
  }

  static Future<Map<String, dynamic>> leaveSub({
    required int subId,
  }) async {
    final res = await ApiClient.dio.post(
      Endpoints.forumLeave,
      queryParameters: {'sub_id': subId},
    );
    return Map<String, dynamic>.from(res.data);
  }

  static Future<List<dynamic>> getMembers({
    required int subId,
  }) async {
    final res = await ApiClient.dio.get(
      Endpoints.forumMembers,
      queryParameters: {'sub_id': subId},
    );
    return (res.data as List).map((e) => e).toList();
  }

  static Future<Map<String, dynamic>> getUserPublicProfile({
    required int userId,
  }) async {
    final res = await ApiClient.dio.get("/users/$userId/profile");
    return Map<String, dynamic>.from(res.data);
  }

  static Future<Map<String, dynamic>> kickMember({
    required int subId,
    required int targetUserId,
  }) async {
    final res = await ApiClient.dio.delete(
      "/forum/subs/$subId/members/$targetUserId",
    );
    return Map<String, dynamic>.from(res.data);
  }

  static Future<Map<String, dynamic>> assignGroupAdmin({
    required int subId,
    required int targetUserId,
  }) async {
    final res = await ApiClient.dio.post(
      "/forum/subs/$subId/admins/assign",
      queryParameters: {'target_user_id': targetUserId},
    );
    return Map<String, dynamic>.from(res.data);
  }

  static Future<Map<String, dynamic>> revokeGroupAdmin({
    required int subId,
    required int targetUserId,
  }) async {
    final res = await ApiClient.dio.post(
      "/forum/subs/$subId/admins/revoke",
      queryParameters: {'target_user_id': targetUserId},
    );
    return Map<String, dynamic>.from(res.data);
  }
}
