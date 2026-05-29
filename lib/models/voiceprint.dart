/// Voice biometric data for authentication
class Voiceprint {
  final String id;
  final String userId;
  final List<double> embedding; // 256-dimensional vector
  final DateTime createdAt;
  final DateTime? lastUsedAt;
  final int enrollmentSamples;

  const Voiceprint({
    required this.id,
    required this.userId,
    required this.embedding,
    required this.createdAt,
    this.lastUsedAt,
    required this.enrollmentSamples,
  });

  bool get isValid => embedding.length == 256 && enrollmentSamples >= 3;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'embedding': embedding,
      'createdAt': createdAt.toIso8601String(),
      'lastUsedAt': lastUsedAt?.toIso8601String(),
      'enrollmentSamples': enrollmentSamples,
    };
  }

  factory Voiceprint.fromJson(Map<String, dynamic> json) {
    return Voiceprint(
      id: json['id'] ?? '',
      userId: json['userId'] ?? '',
      embedding: (json['embedding'] as List<dynamic>?)
          ?.map((e) => (e as num).toDouble())
          .toList() ?? [],
      createdAt: DateTime.parse(json['createdAt']),
      lastUsedAt: json['lastUsedAt'] != null 
          ? DateTime.parse(json['lastUsedAt']) 
          : null,
      enrollmentSamples: json['enrollmentSamples'] ?? 0,
    );
  }
}


/// Reasons for voice authentication failure
enum AuthFailureReason {
  noMatch,
  tooShort,
  tooNoisy,
  spoofDetected;

  String get displayName {
    switch (this) {
      case AuthFailureReason.noMatch:
        return 'Voice Not Recognized';
      case AuthFailureReason.tooShort:
        return 'Sample Too Short';
      case AuthFailureReason.tooNoisy:
        return 'Too Much Background Noise';
      case AuthFailureReason.spoofDetected:
        return 'Possible Spoof Detected';
    }
  }

  static AuthFailureReason fromString(String value) {
    return AuthFailureReason.values.firstWhere(
      (e) => e.name == value,
      orElse: () => AuthFailureReason.noMatch,
    );
  }
}

/// Record of a voice authentication attempt
class VoiceAuthAttempt {
  final String id;
  final String userId;
  final bool success;
  final double confidence;
  final DateTime attemptedAt;
  final AuthFailureReason? failureReason;

  const VoiceAuthAttempt({
    required this.id,
    required this.userId,
    required this.success,
    required this.confidence,
    required this.attemptedAt,
    this.failureReason,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'success': success,
      'confidence': confidence,
      'attemptedAt': attemptedAt.toIso8601String(),
      'failureReason': failureReason?.name,
    };
  }

  factory VoiceAuthAttempt.fromJson(Map<String, dynamic> json) {
    return VoiceAuthAttempt(
      id: json['id'] ?? '',
      userId: json['userId'] ?? '',
      success: json['success'] ?? false,
      confidence: (json['confidence'] ?? 0.0).toDouble(),
      attemptedAt: DateTime.parse(json['attemptedAt']),
      failureReason: json['failureReason'] != null 
          ? AuthFailureReason.fromString(json['failureReason']) 
          : null,
    );
  }
}
