import 'vta_intent.dart';

/// Represents a message in the VTA conversation
class VTAMessage {
  final String id;
  final String content;
  final bool isUser;
  final DateTime timestamp;
  final VTAIntent? intent;
  final String? actionResult;

  VTAMessage({
    required this.id,
    required this.content,
    required this.isUser,
    DateTime? timestamp,
    this.intent,
    this.actionResult,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'content': content,
    'isUser': isUser,
    'timestamp': timestamp.toIso8601String(),
    'intent': intent?.toJson(),
    'actionResult': actionResult,
  };

  factory VTAMessage.fromJson(Map<String, dynamic> json) => VTAMessage(
    id: json['id'],
    content: json['content'],
    isUser: json['isUser'],
    timestamp: DateTime.parse(json['timestamp']),
    intent: json['intent'] != null ? VTAIntent.fromJson(json['intent']) : null,
    actionResult: json['actionResult'],
  );
}

/// A conversation session with VTA
class VTAConversation {
  final String id;
  final List<VTAMessage> messages;
  final DateTime startedAt;
  final DateTime? endedAt;

  VTAConversation({
    required this.id,
    this.messages = const [],
    required this.startedAt,
    this.endedAt,
  });

  VTAConversation addMessage(VTAMessage message) => VTAConversation(
    id: id,
    messages: [...messages, message],
    startedAt: startedAt,
    endedAt: endedAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'messages': messages.map((m) => m.toJson()).toList(),
    'startedAt': startedAt.toIso8601String(),
    'endedAt': endedAt?.toIso8601String(),
  };

  factory VTAConversation.fromJson(Map<String, dynamic> json) => VTAConversation(
    id: json['id'],
    messages: (json['messages'] as List)
        .map((m) => VTAMessage.fromJson(m))
        .toList(),
    startedAt: DateTime.parse(json['startedAt']),
    endedAt: json['endedAt'] != null ? DateTime.parse(json['endedAt']) : null,
  );
}
