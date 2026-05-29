import 'package:voicetap/models/transcription_result.dart';
import 'package:voicetap/models/sentiment_result.dart';
import 'package:voicetap/models/diarization_result.dart';
import 'package:voicetap/models/deepfake_result.dart';
import 'package:voicetap/models/moderation_result.dart';
import 'package:voicetap/models/voice_reaction.dart';

class TapMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String text;
  final String? audioUrl;
  final DateTime createdAt;
  final DateTime expiresAt;
  final bool isRead;
  final String? recipientId;
  
  // Super App Enhancement Fields
  final String? channelId;
  final TranscriptionResult? transcription;
  final SentimentResult? sentiment;
  final DiarizationResult? diarization;
  final DeepfakeResult? deepfakeAnalysis;
  final List<VoiceReaction> reactions;
  final ModerationResult? moderation;
  final bool isScheduled;
  final DateTime? scheduledTime;
  final String? voiceIdentity;

  TapMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    this.audioUrl,
    required this.createdAt,
    required this.expiresAt,
    this.isRead = false,
    this.recipientId,
    // New fields
    this.channelId,
    this.transcription,
    this.sentiment,
    this.diarization,
    this.deepfakeAnalysis,
    this.reactions = const [],
    this.moderation,
    this.isScheduled = false,
    this.scheduledTime,
    this.voiceIdentity,
  });

  // Computed properties
  bool get isSynthetic => deepfakeAnalysis?.isSynthetic ?? false;
  
  bool get isPlatformVoice => deepfakeAnalysis?.isPlatformGenerated ?? false;
  
  SentimentCategory? get sentimentCategory => sentiment?.category;
  
  bool get hasTranscription => transcription != null && transcription!.text.isNotEmpty;
  
  bool get hasSentiment => sentiment != null;
  
  bool get hasMultipleSpeakers => (diarization?.speakerCount ?? 0) > 1;
  
  bool get isFlagged => moderation?.isFlagged ?? false;
  
  int get reactionCount => reactions.length;

  /// Create a copy with updated fields
  TapMessage copyWith({
    String? id,
    String? senderId,
    String? senderName,
    String? text,
    String? audioUrl,
    DateTime? createdAt,
    DateTime? expiresAt,
    bool? isRead,
    String? recipientId,
    String? channelId,
    TranscriptionResult? transcription,
    SentimentResult? sentiment,
    DiarizationResult? diarization,
    DeepfakeResult? deepfakeAnalysis,
    List<VoiceReaction>? reactions,
    ModerationResult? moderation,
    bool? isScheduled,
    DateTime? scheduledTime,
    String? voiceIdentity,
  }) {
    return TapMessage(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      text: text ?? this.text,
      audioUrl: audioUrl ?? this.audioUrl,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      isRead: isRead ?? this.isRead,
      recipientId: recipientId ?? this.recipientId,
      channelId: channelId ?? this.channelId,
      transcription: transcription ?? this.transcription,
      sentiment: sentiment ?? this.sentiment,
      diarization: diarization ?? this.diarization,
      deepfakeAnalysis: deepfakeAnalysis ?? this.deepfakeAnalysis,
      reactions: reactions ?? this.reactions,
      moderation: moderation ?? this.moderation,
      isScheduled: isScheduled ?? this.isScheduled,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      voiceIdentity: voiceIdentity ?? this.voiceIdentity,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'senderId': senderId,
      'senderName': senderName,
      'text': text,
      'audioUrl': audioUrl,
      'createdAt': createdAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
      'isRead': isRead,
      'recipientId': recipientId,
      'channelId': channelId,
      'transcription': transcription?.toJson(),
      'sentiment': sentiment?.toJson(),
      'diarization': diarization?.toJson(),
      'deepfakeAnalysis': deepfakeAnalysis?.toJson(),
      'reactions': reactions.map((r) => r.toJson()).toList(),
      'moderation': moderation?.toJson(),
      'isScheduled': isScheduled,
      'scheduledTime': scheduledTime?.toIso8601String(),
      'voiceIdentity': voiceIdentity,
    };
  }

  factory TapMessage.fromJson(Map<String, dynamic> json) {
    return TapMessage(
      id: json['id'] ?? '',
      senderId: json['senderId'] ?? '',
      senderName: json['senderName'] ?? 'Unknown',
      text: json['text'] ?? '',
      audioUrl: json['audioUrl'],
      createdAt: DateTime.parse(json['createdAt']),
      expiresAt: DateTime.parse(json['expiresAt']),
      isRead: json['isRead'] ?? false,
      recipientId: json['recipientId'],
      channelId: json['channelId'],
      transcription: json['transcription'] != null 
          ? TranscriptionResult.fromJson(json['transcription']) 
          : null,
      sentiment: json['sentiment'] != null 
          ? SentimentResult.fromJson(json['sentiment']) 
          : null,
      diarization: json['diarization'] != null 
          ? DiarizationResult.fromJson(json['diarization']) 
          : null,
      deepfakeAnalysis: json['deepfakeAnalysis'] != null 
          ? DeepfakeResult.fromJson(json['deepfakeAnalysis']) 
          : null,
      reactions: (json['reactions'] as List<dynamic>?)
          ?.map((r) => VoiceReaction.fromJson(r))
          .toList() ?? [],
      moderation: json['moderation'] != null 
          ? ModerationResult.fromJson(json['moderation']) 
          : null,
      isScheduled: json['isScheduled'] ?? false,
      scheduledTime: json['scheduledTime'] != null 
          ? DateTime.parse(json['scheduledTime']) 
          : null,
      voiceIdentity: json['voiceIdentity'],
    );
  }
}
