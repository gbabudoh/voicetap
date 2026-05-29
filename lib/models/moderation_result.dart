/// Categories of content that can be flagged by moderation
enum ModerationCategory {
  explicitLanguage,
  hateSpeech,
  distressSignal,
  violence;

  String get displayName {
    switch (this) {
      case ModerationCategory.explicitLanguage:
        return 'Explicit Language';
      case ModerationCategory.hateSpeech:
        return 'Hate Speech';
      case ModerationCategory.distressSignal:
        return 'Distress Signal';
      case ModerationCategory.violence:
        return 'Violence';
    }
  }

  String get description {
    switch (this) {
      case ModerationCategory.explicitLanguage:
        return 'Contains profanity or explicit content';
      case ModerationCategory.hateSpeech:
        return 'Contains discriminatory or hateful content';
      case ModerationCategory.distressSignal:
        return 'May indicate someone in distress';
      case ModerationCategory.violence:
        return 'Contains violent content or threats';
    }
  }

  static ModerationCategory fromString(String value) {
    return ModerationCategory.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ModerationCategory.explicitLanguage,
    );
  }
}

/// Moderation strictness levels
enum ModerationLevel {
  permissive,
  standard,
  strict;

  String get displayName {
    switch (this) {
      case ModerationLevel.permissive:
        return 'Permissive';
      case ModerationLevel.standard:
        return 'Standard';
      case ModerationLevel.strict:
        return 'Strict';
    }
  }

  /// Confidence threshold for flagging content at this level
  double get confidenceThreshold {
    switch (this) {
      case ModerationLevel.permissive:
        return 0.95;
      case ModerationLevel.standard:
        return 0.90;
      case ModerationLevel.strict:
        return 0.80;
    }
  }

  static ModerationLevel fromString(String value) {
    return ModerationLevel.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ModerationLevel.standard,
    );
  }
}

/// A specific violation detected during moderation
class ModerationViolation {
  final ModerationCategory category;
  final double confidence;
  final Duration? timestamp;
  final String? excerpt;

  const ModerationViolation({
    required this.category,
    required this.confidence,
    this.timestamp,
    this.excerpt,
  });

  /// Whether this violation meets the threshold for flagging
  bool meetsThreshold(ModerationLevel level) {
    return confidence >= level.confidenceThreshold;
  }

  Map<String, dynamic> toJson() {
    return {
      'category': category.name,
      'confidence': confidence,
      'timestamp': timestamp?.inMilliseconds,
      'excerpt': excerpt,
    };
  }

  factory ModerationViolation.fromJson(Map<String, dynamic> json) {
    return ModerationViolation(
      category: ModerationCategory.fromString(json['category'] ?? ''),
      confidence: (json['confidence'] ?? 0.0).toDouble(),
      timestamp: json['timestamp'] != null 
          ? Duration(milliseconds: json['timestamp']) 
          : null,
      excerpt: json['excerpt'],
    );
  }
}

/// Result of content moderation analysis
class ModerationResult {
  final bool isFlagged;
  final List<ModerationViolation> violations;
  final double overallConfidence;
  final ModerationLevel levelUsed;

  const ModerationResult({
    required this.isFlagged,
    this.violations = const [],
    required this.overallConfidence,
    this.levelUsed = ModerationLevel.standard,
  });

  /// Whether content should be quarantined (high confidence flagging)
  bool get shouldQuarantine => isFlagged && overallConfidence >= 0.90;

  /// Get the most severe violation
  ModerationViolation? get mostSevereViolation {
    if (violations.isEmpty) return null;
    return violations.reduce((a, b) => a.confidence > b.confidence ? a : b);
  }

  /// Get violations of a specific category
  List<ModerationViolation> getViolationsByCategory(ModerationCategory category) {
    return violations.where((v) => v.category == category).toList();
  }

  /// Check if a specific category was detected
  bool hasCategory(ModerationCategory category) {
    return violations.any((v) => v.category == category);
  }

  /// Get all unique categories detected
  Set<ModerationCategory> get detectedCategories {
    return violations.map((v) => v.category).toSet();
  }

  Map<String, dynamic> toJson() {
    return {
      'isFlagged': isFlagged,
      'violations': violations.map((v) => v.toJson()).toList(),
      'overallConfidence': overallConfidence,
      'levelUsed': levelUsed.name,
    };
  }

  factory ModerationResult.fromJson(Map<String, dynamic> json) {
    return ModerationResult(
      isFlagged: json['isFlagged'] ?? false,
      violations: (json['violations'] as List<dynamic>?)
          ?.map((v) => ModerationViolation.fromJson(v))
          .toList() ?? [],
      overallConfidence: (json['overallConfidence'] ?? 0.0).toDouble(),
      levelUsed: ModerationLevel.fromString(json['levelUsed'] ?? 'standard'),
    );
  }

  ModerationResult copyWith({
    bool? isFlagged,
    List<ModerationViolation>? violations,
    double? overallConfidence,
    ModerationLevel? levelUsed,
  }) {
    return ModerationResult(
      isFlagged: isFlagged ?? this.isFlagged,
      violations: violations ?? this.violations,
      overallConfidence: overallConfidence ?? this.overallConfidence,
      levelUsed: levelUsed ?? this.levelUsed,
    );
  }

  /// Create a clean (no violations) result
  factory ModerationResult.clean() {
    return const ModerationResult(
      isFlagged: false,
      violations: [],
      overallConfidence: 1.0,
    );
  }
}
