import "package:dio/dio.dart";

class AdminApi {
  final Dio dio;

  AdminApi(this.dio);

  // ── Dashboard ──
  Future<Map<String, dynamic>> getDashboardStats() async {
    final res = await dio.get("/admin/dashboard/stats");
    return Map<String, dynamic>.from(res.data);
  }

  Future<Map<String, dynamic>> getDashboardAnalytics() async {
    final res = await dio.get("/admin/dashboard/analytics");
    return Map<String, dynamic>.from(res.data);
  }

  Future<Map<String, dynamic>> getScheduleStats({int limit = 200}) async {
    final res = await dio.get("/admin/schedule/stats", queryParameters: {"limit": limit});
    return Map<String, dynamic>.from(res.data);
  }

  // ── Users ──
  Future<List<dynamic>> getUsers({String? search, int? page, int? pageSize}) async {
    final params = <String, dynamic>{};
    if (search != null && search.trim().isNotEmpty) params["search"] = search.trim();
    if (page != null) params["page"] = page;
    if (pageSize != null) params["page_size"] = pageSize;
    final res = await dio.get("/admin/users", queryParameters: params.isNotEmpty ? params : null);
    final data = res.data;
    if (data is List) return data;
    if (data is Map && data["items"] is List) return data["items"] as List;
    return [];
  }

  Future<Map<String, dynamic>> makeAdmin({int? userId, String? universityId}) async {
    final params = <String, dynamic>{};
    if (userId != null) params["target_user_id"] = userId;
    if (universityId != null) params["target_university_id"] = universityId;
    final res = await dio.post("/admin/users/make-admin", queryParameters: params);
    return Map<String, dynamic>.from(res.data);
  }

  Future<Map<String, dynamic>> removeAdmin({int? userId, String? universityId}) async {
    final params = <String, dynamic>{};
    if (userId != null) params["target_user_id"] = userId;
    if (universityId != null) params["target_university_id"] = universityId;
    final res = await dio.post("/admin/users/remove-admin", queryParameters: params);
    return Map<String, dynamic>.from(res.data);
  }

  // ── Notes ──
  Future<Map<String, dynamic>> deleteNote(int noteId) async {
    final res = await dio.delete("/admin/notes/$noteId");
    return Map<String, dynamic>.from(res.data);
  }

  // ── Orders ──
  Future<List<dynamic>> getOrders() async {
    final res = await dio.get("/admin/orders");
    final data = res.data;
    if (data is List) return data;
    if (data is Map && data["items"] is List) return data["items"] as List;
    return [];
  }

  // ── Forum ──
  Future<List<dynamic>> getForumPosts({int page = 1, int pageSize = 20}) async {
    final res = await dio.get("/admin/forum/posts", queryParameters: {"page": page, "page_size": pageSize});
    final data = res.data;
    if (data is List) return data;
    if (data is Map && data["items"] is List) return data["items"] as List;
    return [];
  }

  Future<Map<String, dynamic>> deleteForumPost(int postId) async {
    final res = await dio.delete("/admin/forum/posts/$postId");
    return Map<String, dynamic>.from(res.data);
  }

  Future<Map<String, dynamic>> deleteForumComment(int commentId) async {
    final res = await dio.delete("/admin/forum/comments/$commentId");
    return Map<String, dynamic>.from(res.data);
  }

  // ── Notifications ──
  Future<List<dynamic>> getNotifications() async {
    final res = await dio.get("/admin/notifications");
    if (res.data is List) return res.data as List;
    return [];
  }

  Future<Map<String, dynamic>> deleteNotification(int notifId) async {
    final res = await dio.delete("/admin/notifications/$notifId");
    return Map<String, dynamic>.from(res.data);
  }

  // ── Send Notification ──
  Future<Map<String, dynamic>> sendNotification({
    required int userId,
    required String title,
    required String message,
  }) async {
    final res = await dio.post("/admin/notify", data: {
      "user_id": userId,
      "title": title,
      "message": message,
    });
    return Map<String, dynamic>.from(res.data);
  }

  // ── Announcements ──
  Future<Map<String, dynamic>> createAnnouncement({
    required String targetType,
    String? targetUsername,
    required String title,
    required String message,
    String? linkUrl,
    String? linkLabel,
  }) async {
    final data = <String, dynamic>{
      "target_type": targetType,
      "title": title,
      "message": message,
    };
    if (targetUsername != null) data["target_username"] = targetUsername;
    if (linkUrl != null) data["link_url"] = linkUrl;
    if (linkLabel != null) data["link_label"] = linkLabel;
    final res = await dio.post("/admin/announcements", data: data);
    return Map<String, dynamic>.from(res.data);
  }

  // ── Schedule CRUD ──
  Future<Map<String, dynamic>> getSchedule({
    required String day,
    required String group,
    String? college,
    int? studyYear,
  }) async {
    final params = <String, dynamic>{
      "day": day,
      "group": group,
    };
    if (college != null) params["college"] = college;
    if (studyYear != null) params["study_year"] = studyYear;
    final res = await dio.get("/schedule", queryParameters: params);
    return Map<String, dynamic>.from(res.data);
  }

  Future<Map<String, dynamic>> addScheduleItem({
    required String day,
    required String group,
    required String college,
    required String subject,
    required String startTime,
    required String endTime,
    required String place,
    String? subjectCode,
    int studyYear = 1,
    String type = "lecture",
  }) async {
    final data = <String, dynamic>{
      "day": day,
      "group": group,
      "college": college,
      "subject": subject,
      "start_time": startTime,
      "end_time": endTime,
      "place": place,
      "study_year": studyYear,
      "type": type,
    };
    if (subjectCode != null) data["subject_code"] = subjectCode;
    final res = await dio.post("/schedule", data: data);
    return Map<String, dynamic>.from(res.data);
  }

  Future<Map<String, dynamic>> deleteScheduleItem(int itemId) async {
    final res = await dio.delete("/schedule/$itemId");
    return Map<String, dynamic>.from(res.data);
  }

  // ── Schedule Groups ──
  Future<Map<String, dynamic>> getScheduleGroups({required String college}) async {
    final res = await dio.get("/admin/schedule/groups", queryParameters: {"college": college});
    return Map<String, dynamic>.from(res.data);
  }

  Future<Map<String, dynamic>> setScheduleGroups({
    required String college,
    required List<String> enabledGroups,
  }) async {
    final res = await dio.post("/admin/schedule/groups", data: {
      "college": college,
      "enabled_groups": enabledGroups,
    });
    return Map<String, dynamic>.from(res.data);
  }

  // ── Study ──
  Future<Map<String, dynamic>> addSubject({
    required String name,
    required int year,
    required int term,
  }) async {
    final res = await dio.post("/admin/study/subject", data: {"name": name, "year": year, "term": term});
    return Map<String, dynamic>.from(res.data);
  }

  Future<Map<String, dynamic>> addFile({
    required int subjectId,
    required String title,
    required String driveUrl,
  }) async {
    final res = await dio.post("/admin/study/file", data: {"subject_id": subjectId, "title": title, "drive_url": driveUrl});
    return Map<String, dynamic>.from(res.data);
  }

  Future<Map<String, dynamic>> deleteSubject(int subjectId) async {
    final res = await dio.delete("/admin/study/subject/$subjectId");
    return Map<String, dynamic>.from(res.data);
  }

  Future<Map<String, dynamic>> deleteFile(int fileId) async {
    final res = await dio.delete("/admin/study/file/$fileId");
    return Map<String, dynamic>.from(res.data);
  }
}
