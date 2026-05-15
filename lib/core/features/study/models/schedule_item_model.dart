class ScheduleItemModel {
  const ScheduleItemModel(this.raw);

  final Map<String, dynamic> raw;

  factory ScheduleItemModel.fromJson(Map<String, dynamic> json) {
    return ScheduleItemModel(Map<String, dynamic>.from(json));
  }

  Map<String, dynamic> toJson() {
    return Map<String, dynamic>.from(raw);
  }
}
