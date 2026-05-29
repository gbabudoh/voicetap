/// Voice reaction model for quick audio responses to taps
class VoiceReaction {
  final String id;
  final String tapId;
  final String senderId;
  final String senderName;
  final ReactionType type;
  final String? audioUrl;
  final DateTime createdAt;

  VoiceReaction({
    required this.id,
    required this.tapId,
    required this.senderId,
    required this.senderName,
    required this.type,
    this.audioUrl,
    required this.createdAt,
  });

  bool get isCustom => type == ReactionType.custom;
  bool get hasAudio => audioUrl != null && audioUrl!.isNotEmpty;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tapId': tapId,
      'senderId': senderId,
      'senderName': senderName,
      'type': type.name,
      'audioUrl': audioUrl,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory VoiceReaction.fromJson(Map<String, dynamic> json) {
    return VoiceReaction(
      id: json['id'] ?? '',
      tapId: json['tapId'] ?? '',
      senderId: json['senderId'] ?? '',
      senderName: json['senderName'] ?? 'Unknown',
      type: ReactionType.values.firstWhere(
        (r) => r.name == json['type'],
        orElse: () => ReactionType.custom,
      ),
      audioUrl: json['audioUrl'],
      createdAt: DateTime.parse(json['createdAt']),
    );
  }
}

/// Types of voice reactions
enum ReactionType {
  laugh,
  applause,
  gasp,
  aww,
  hmm,
  custom,
}

extension ReactionTypeExtension on ReactionType {
  String get displayName {
    switch (this) {
      case ReactionType.laugh:
        return 'Laugh';
      case ReactionType.applause:
        return 'Applause';
      case ReactionType.gasp:
        return 'Gasp';
      case ReactionType.aww:
        return 'Aww';
      case ReactionType.hmm:
        return 'Hmm';
      case ReactionType.custom:
        return 'Custom';
    }
  }

  String get emoji {
    switch (this) {
      case ReactionType.laugh:
        return '😂';
      case ReactionType.applause:
        return '👏';
      case ReactionType.gasp:
        return '😮';
      case ReactionType.aww:
        return '🥰';
      case ReactionType.hmm:
        return '🤔';
      case ReactionType.custom:
        return '🎤';
    }
  }

  /// Duration of preset reaction sounds in milliseconds
  int get presetDuration {
    switch (this) {
      case ReactionType.laugh:
        return 2000;
      case ReactionType.applause:
        return 3000;
      case ReactionType.gasp:
        return 1000;
      case ReactionType.aww:
        return 1500;
      case ReactionType.hmm:
        return 1000;
      case ReactionType.custom:
        return 5000; // Max custom duration
    }
  }
}
