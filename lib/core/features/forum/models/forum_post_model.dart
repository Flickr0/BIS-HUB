class ForumPostModel {
  const ForumPostModel(this.raw);

  final Map<String, dynamic> raw;

  factory ForumPostModel.fromJson(Map<String, dynamic> json) {
    return ForumPostModel(Map<String, dynamic>.from(json));
  }

  Map<String, dynamic> toJson() {
    return Map<String, dynamic>.from(raw);
  }
}
