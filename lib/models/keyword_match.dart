/// Sensitivity levels for keyword detection
enum KeywordSensitivity {
  strict,
  normal,
  fuzzy;

  String get displayName {
    switch (this) {
      case KeywordSensitivity.strict:
        return 'Strict';
      case KeywordSensitivity.normal:
        return 'Normal';
      case KeywordSensitivity.fuzzy:
        return 'Fuzzy';
    }
  }

  String get description {
    switch (this) {
      case KeywordSensitivity.strict:
        return 'Exact match only';
      case KeywordSensitivity.normal:
        return 'Standard matching';
      case KeywordSensitivity.fuzzy:
        return 'Allows similar words';
    }
  }

  static KeywordSensitivity fromString(String value) {
    return KeywordSensitivity.values.firstWhere(
      (e) => e.name == value,
      orElse: () => KeywordSensitivity.normal,
    );
  }
}


/// A keyword match detected in audio
class KeywordMatch {
  final String keyword;
  final Duration timestamp;
  final double confidence;
  final bool isFuzzyMatch;

  const KeywordMatch({
    required this.keyword,
    required this.timestamp,
    required this.confidence,
    this.isFuzzyMatch = false,
  });

  /// Whether this is a high-confidence match
  bool get isHighConfidence => confidence >= 0.9;

  Map<String, dynamic> toJson() {
    return {
      'keyword': keyword,
      'timestamp': timestamp.inMilliseconds,
      'confidence': confidence,
      'isFuzzyMatch': isFuzzyMatch,
    };
  }

  factory KeywordMatch.fromJson(Map<String, dynamic> json) {
    return KeywordMatch(
      keyword: json['keyword'] ?? '',
      timestamp: Duration(milliseconds: json['timestamp'] ?? 0),
      confidence: (json['confidence'] ?? 0.0).toDouble(),
      isFuzzyMatch: json['isFuzzyMatch'] ?? false,
    );
  }
}

/// Default keyword suggestions for alert configuration
class DefaultKeywords {
  static const List<String> suggestions = [
    'urgent',
    'emergency',
    'call me',
    'important',
    'ASAP',
    'help',
    'deadline',
    'meeting',
    'reminder',
    'action required',
  ];
}
