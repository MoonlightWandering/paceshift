class PlanModel {
  final String courseId;
  final int currentIndex;
  final int version;

  const PlanModel({
    required this.courseId,
    this.currentIndex = 0,
    this.version = 1,
  });

  factory PlanModel.fromJson(Map<String, dynamic> json) {
    return PlanModel(
      courseId: json['course_id'] as String,
      currentIndex: json['current_index'] as int? ?? 0,
      version: json['version'] as int? ?? 1,
    );
  }
}
