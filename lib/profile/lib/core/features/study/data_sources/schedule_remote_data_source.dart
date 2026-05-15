import "../models/schedule_item_model.dart";
import "../study_api.dart";

class ScheduleRemoteDataSource {
  static const List<String> days = [
    "sat",
    "sun",
    "mon",
    "tue",
    "wed",
    "thu",
    "fri",
  ];

  Future<List<ScheduleItemModel>> fetchDaySchedule({
    required String token,
    required String day,
    required String group,
  }) async {
    final res = await StudyApi.getSchedule(token, day: day, group: group);
    return (res["items"] as List? ?? const [])
        .whereType<Map>()
        .map((e) => ScheduleItemModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<ScheduleItemModel>> fetchFullSchedule({
    required String token,
    required String group,
  }) async {
    final responses = await Future.wait(
      days.map((day) => StudyApi.getSchedule(token, day: day, group: group)),
    );

    final items = <ScheduleItemModel>[];
    for (var i = 0; i < responses.length; i++) {
      final day = days[i];
      final list = (responses[i]["items"] as List? ?? const [])
          .whereType<Map>()
          .map((e) {
            final mapped = Map<String, dynamic>.from(e);
            final existingDay = mapped["day"]?.toString().trim();
            if (existingDay == null || existingDay.isEmpty) {
              mapped["day"] = day;
            }
            mapped["_cache_day_key"] = day;
            return ScheduleItemModel.fromJson(mapped);
          })
          .toList();
      items.addAll(list);
    }
    return items;
  }
}
