/// A note created through VTA
class VTANote {
  final String id;
  final String content;
  final String? title;
  final List<String> tags;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool isPinned;

  VTANote({
    required this.id,
    required this.content,
    this.title,
    this.tags = const [],
    required this.createdAt,
    this.updatedAt,
    this.isPinned = false,
  });

  VTANote copyWith({
    String? content,
    String? title,
    List<String>? tags,
    DateTime? updatedAt,
    bool? isPinned,
  }) => VTANote(
    id: id,
    content: content ?? this.content,
    title: title ?? this.title,
    tags: tags ?? this.tags,
    createdAt: createdAt,
    updatedAt: updatedAt ?? DateTime.now(),
    isPinned: isPinned ?? this.isPinned,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'content': content,
    'title': title,
    'tags': tags,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
    'isPinned': isPinned ? 1 : 0,
  };

  factory VTANote.fromJson(Map<String, dynamic> json) => VTANote(
    id: json['id'],
    content: json['content'],
    title: json['title'],
    tags: json['tags'] is String 
        ? (json['tags'] as String).split(',').where((t) => t.isNotEmpty).toList()
        : List<String>.from(json['tags'] ?? []),
    createdAt: DateTime.parse(json['createdAt']),
    updatedAt: json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
    isPinned: json['isPinned'] == 1 || json['isPinned'] == true,
  );
}
