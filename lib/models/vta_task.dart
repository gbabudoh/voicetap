/// Priority levels for tasks
enum TaskPriority { low, medium, high }

extension TaskPriorityExtension on TaskPriority {
  String get displayName {
    switch (this) {
      case TaskPriority.low: return 'Low';
      case TaskPriority.medium: return 'Medium';
      case TaskPriority.high: return 'High';
    }
  }

  int get colorValue {
    switch (this) {
      case TaskPriority.low: return 0xFF4CAF50;
      case TaskPriority.medium: return 0xFFFF9800;
      case TaskPriority.high: return 0xFFF44336;
    }
  }
}

/// A task/reminder created through VTA
class VTATask {
  final String id;
  final String title;
  final String? description;
  final DateTime createdAt;
  final DateTime? dueAt;
  final DateTime? reminderAt;
  final bool isCompleted;
  final TaskPriority priority;

  VTATask({
    required this.id,
    required this.title,
    this.description,
    required this.createdAt,
    this.dueAt,
    this.reminderAt,
    this.isCompleted = false,
    this.priority = TaskPriority.medium,
  });

  VTATask copyWith({
    String? title,
    String? description,
    DateTime? dueAt,
    DateTime? reminderAt,
    bool? isCompleted,
    TaskPriority? priority,
  }) => VTATask(
    id: id,
    title: title ?? this.title,
    description: description ?? this.description,
    createdAt: createdAt,
    dueAt: dueAt ?? this.dueAt,
    reminderAt: reminderAt ?? this.reminderAt,
    isCompleted: isCompleted ?? this.isCompleted,
    priority: priority ?? this.priority,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'createdAt': createdAt.toIso8601String(),
    'dueAt': dueAt?.toIso8601String(),
    'reminderAt': reminderAt?.toIso8601String(),
    'isCompleted': isCompleted ? 1 : 0,
    'priority': priority.name,
  };

  factory VTATask.fromJson(Map<String, dynamic> json) => VTATask(
    id: json['id'],
    title: json['title'],
    description: json['description'],
    createdAt: DateTime.parse(json['createdAt']),
    dueAt: json['dueAt'] != null ? DateTime.parse(json['dueAt']) : null,
    reminderAt: json['reminderAt'] != null ? DateTime.parse(json['reminderAt']) : null,
    isCompleted: json['isCompleted'] == 1 || json['isCompleted'] == true,
    priority: TaskPriority.values.firstWhere(
      (e) => e.name == json['priority'],
      orElse: () => TaskPriority.medium,
    ),
  );
}
