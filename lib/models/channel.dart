/// Channel model for voice broadcast channels
class Channel {
  final String id;
  final String ownerId;
  final String ownerName;
  final String name;
  final String description;
  final ChannelCategory category;
  final bool isPrivate;
  final int subscriberCount;
  final DateTime createdAt;
  final String? inviteCode;
  final String? avatarUrl;

  Channel({
    required this.id,
    required this.ownerId,
    required this.ownerName,
    required this.name,
    required this.description,
    required this.category,
    this.isPrivate = false,
    this.subscriberCount = 0,
    required this.createdAt,
    this.inviteCode,
    this.avatarUrl,
  });

  Channel copyWith({
    String? id,
    String? ownerId,
    String? ownerName,
    String? name,
    String? description,
    ChannelCategory? category,
    bool? isPrivate,
    int? subscriberCount,
    DateTime? createdAt,
    String? inviteCode,
    String? avatarUrl,
  }) {
    return Channel(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      ownerName: ownerName ?? this.ownerName,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      isPrivate: isPrivate ?? this.isPrivate,
      subscriberCount: subscriberCount ?? this.subscriberCount,
      createdAt: createdAt ?? this.createdAt,
      inviteCode: inviteCode ?? this.inviteCode,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'ownerId': ownerId,
      'ownerName': ownerName,
      'name': name,
      'description': description,
      'category': category.name,
      'isPrivate': isPrivate,
      'subscriberCount': subscriberCount,
      'createdAt': createdAt.toIso8601String(),
      'inviteCode': inviteCode,
      'avatarUrl': avatarUrl,
    };
  }

  factory Channel.fromJson(Map<String, dynamic> json) {
    return Channel(
      id: json['id'] ?? '',
      ownerId: json['ownerId'] ?? '',
      ownerName: json['ownerName'] ?? 'Unknown',
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      category: ChannelCategory.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => ChannelCategory.entertainment,
      ),
      isPrivate: json['isPrivate'] ?? false,
      subscriberCount: json['subscriberCount'] ?? 0,
      createdAt: DateTime.parse(json['createdAt']),
      inviteCode: json['inviteCode'],
      avatarUrl: json['avatarUrl'],
    );
  }
}

/// Channel categories
enum ChannelCategory {
  news,
  entertainment,
  education,
  sports,
  music,
  wellness,
}

extension ChannelCategoryExtension on ChannelCategory {
  String get displayName {
    switch (this) {
      case ChannelCategory.news:
        return 'News';
      case ChannelCategory.entertainment:
        return 'Entertainment';
      case ChannelCategory.education:
        return 'Education';
      case ChannelCategory.sports:
        return 'Sports';
      case ChannelCategory.music:
        return 'Music';
      case ChannelCategory.wellness:
        return 'Wellness';
    }
  }

  String get icon {
    switch (this) {
      case ChannelCategory.news:
        return '📰';
      case ChannelCategory.entertainment:
        return '🎬';
      case ChannelCategory.education:
        return '📚';
      case ChannelCategory.sports:
        return '⚽';
      case ChannelCategory.music:
        return '🎵';
      case ChannelCategory.wellness:
        return '🧘';
    }
  }

  int get colorValue {
    switch (this) {
      case ChannelCategory.news:
        return 0xFF2196F3; // Blue
      case ChannelCategory.entertainment:
        return 0xFFE91E63; // Pink
      case ChannelCategory.education:
        return 0xFF4CAF50; // Green
      case ChannelCategory.sports:
        return 0xFFFF9800; // Orange
      case ChannelCategory.music:
        return 0xFF9C27B0; // Purple
      case ChannelCategory.wellness:
        return 0xFF00BCD4; // Cyan
    }
  }
}
