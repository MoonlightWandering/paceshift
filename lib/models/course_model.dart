class CourseModule {
  final String id;
  final String title;
  final String description;
  final double estimatedHours;
  final int order;

  const CourseModule({
    required this.id,
    required this.title,
    this.description = '',
    this.estimatedHours = 1.0,
    this.order = 0,
  });

  factory CourseModule.fromJson(Map<String, dynamic> json) {
    return CourseModule(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      estimatedHours: (json['estimated_hours'] as num?)?.toDouble() ?? 1.0,
      order: json['order'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'estimated_hours': estimatedHours,
        'order': order,
      };
}

class Course {
  final String courseId;
  final List<CourseModule> modules;

  const Course({required this.courseId, required this.modules});

  factory Course.fromJson(Map<String, dynamic> json) {
    return Course(
      courseId: json['course_id'] as String,
      modules: (json['modules'] as List<dynamic>?)
              ?.map((e) => CourseModule.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}
