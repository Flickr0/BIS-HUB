class ForumSubModel {
  const ForumSubModel(this.raw);

  final Map<String, dynamic> raw;

  factory ForumSubModel.fromJson(Map<String, dynamic> json) {
    return ForumSubModel(Map<String, dynamic>.from(json));
  }

  Map<String, dynamic> toJson() {
    return Map<String, dynamic>.from(raw);
  }
}
