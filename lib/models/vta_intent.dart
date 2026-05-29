/// VTA (VoiceTap Agent) intent types
enum VTAIntentType {
  planDay,
  ideate,
  takeNote,
  writeEmail,
  askTime,
  askDate,
  setReminder,
  listTasks,
  unknown,
}

extension VTAIntentTypeExtension on VTAIntentType {
  String get displayName {
    switch (this) {
      case VTAIntentType.planDay:
        return 'Plan Day';
      case VTAIntentType.ideate:
        return 'Ideate';
      case VTAIntentType.takeNote:
        return 'Take Note';
      case VTAIntentType.writeEmail:
        return 'Write Email';
      case VTAIntentType.askTime:
        return 'Current Time';
      case VTAIntentType.askDate:
        return 'Current Date';
      case VTAIntentType.setReminder:
        return 'Set Reminder';
      case VTAIntentType.listTasks:
        return 'List Tasks';
      case VTAIntentType.unknown:
        return 'Unknown';
    }
  }

  String get icon {
    switch (this) {
      case VTAIntentType.planDay:
        return '📅';
      case VTAIntentType.ideate:
        return '💡';
      case VTAIntentType.takeNote:
        return '📝';
      case VTAIntentType.writeEmail:
        return '✉️';
      case VTAIntentType.askTime:
        return '🕐';
      case VTAIntentType.askDate:
        return '📆';
      case VTAIntentType.setReminder:
        return '⏰';
      case VTAIntentType.listTasks:
        return '📋';
      case VTAIntentType.unknown:
        return '❓';
    }
  }
}

/// Represents a classified intent from user voice input
class VTAIntent {
  final VTAIntentType type;
  final String rawText;
  final Map<String, dynamic> entities;
  final double confidence;
  final DateTime timestamp;

  VTAIntent({
    required this.type,
    required this.rawText,
    this.entities = const {},
    this.confidence = 1.0,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'rawText': rawText,
    'entities': entities,
    'confidence': confidence,
    'timestamp': timestamp.toIso8601String(),
  };

  factory VTAIntent.fromJson(Map<String, dynamic> json) => VTAIntent(
    type: VTAIntentType.values.firstWhere(
      (e) => e.name == json['type'],
      orElse: () => VTAIntentType.unknown,
    ),
    rawText: json['rawText'] ?? '',
    entities: Map<String, dynamic>.from(json['entities'] ?? {}),
    confidence: (json['confidence'] ?? 1.0).toDouble(),
    timestamp: DateTime.parse(json['timestamp']),
  );
}
