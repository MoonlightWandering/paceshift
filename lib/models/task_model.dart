enum TaskStatus { pending, completed, skipped }

TaskStatus taskStatusFromString(String s) {
  switch (s) {
    case 'completed':
      return TaskStatus.completed;
    case 'skipped':
      return TaskStatus.skipped;
    default:
      return TaskStatus.pending;
  }
}

class StudyTask {
  final String id;
  final String moduleId;
  final String moduleTitle;
  final String description;
  final String scheduledDate;
  final int estimatedMinutes;
  TaskStatus status;
  final int order;

  StudyTask({
    required this.id,
    required this.moduleId,
    required this.moduleTitle,
    this.description = '',
    required this.scheduledDate,
    this.estimatedMinutes = 30,
    this.status = TaskStatus.pending,
    this.order = 0,
  });

  factory StudyTask.fromJson(Map<String, dynamic> json) {
    return StudyTask(
      id: json['id'] as String,
      moduleId: json['module_id'] as String,
      moduleTitle: json['module_title'] as String,
      description: json['description'] as String? ?? '',
      scheduledDate: json['scheduled_date'] as String,
      estimatedMinutes: json['estimated_minutes'] as int? ?? 30,
      status: taskStatusFromString(json['status'] as String? ?? 'pending'),
      order: json['order'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'module_id': moduleId,
        'module_title': moduleTitle,
        'description': description,
        'scheduled_date': scheduledDate,
        'estimated_minutes': estimatedMinutes,
        'status': status.name,
        'order': order,
      };
}
