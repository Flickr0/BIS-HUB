import "package:dio/dio.dart";
import "../../api/api_client.dart";
import "../../api/endpoints.dart";


class StudyApi {
  // ====== SCHEDULE ======
  static Future<Map<String, dynamic>> getSchedule(
    String token, {
    String? day,
    String? group,
    int? studyYear,
  }) async {
    final params = <String, dynamic>{
      if (day != null) "day": day,
      if (group != null) "group": group,
      if (studyYear != null) "study_year": studyYear,
    };
    final res = await ApiClient.dio.get(
      "/schedule",
      queryParameters: params,
      options: Options(
        headers: {
          "Authorization": "Bearer $token",
        },
      ),
    );
    return Map<String, dynamic>.from(res.data);
  }

  static Future<List<String>> getScheduleGroups(
    String token, {
    String? college,
  }) async {
    final res = await ApiClient.dio.get(
      "/schedule/groups",
      queryParameters: {
        if (college != null) "college": college,
      },
      options: Options(
        headers: {
          "Authorization": "Bearer $token",
        },
      ),
    );

    final data = Map<String, dynamic>.from(res.data);
    final groupsRaw = (data["groups"] as List? ?? const []);
    final groups = groupsRaw
        .map((e) => e.toString().trim().toUpperCase())
        .where((e) => e.isNotEmpty)
        .toList();
    if (groups.isEmpty) return const ["A"];
    return groups;
  }

  static Future<List<dynamic>> getSubjects({
    required int year,
    required int term,
  }) async {
    final res = await ApiClient.dio.get(
      Endpoints.studySubjects,
      queryParameters: {
        "year": year,
        "term": term,
      },
    );
    return (res.data as List).map((e) => e).toList();
  }


  static Future<List<dynamic>> getFiles({
    required int subjectId,
  }) async {
    final res = await ApiClient.dio.get(
      Endpoints.studyFiles,
      queryParameters: {
        "subject_id": subjectId,
      },
    );
    return (res.data as List).map((e) => e).toList();
  }
}
