/// Categories for sentiment classification
enum SentimentCategory {
  happy,
  sad,
  angry,
  excited,
  calm,
  neutral;

  String get displayName {
    switch (this) {
      case SentimentCategory.happy:
        return 'Happy';
      case SentimentCategory.sad:
        return 'Sad';
      case SentimentCategory.angry:
        return 'Angry';
      case SentimentCategory.excited:
        return 'Excited';
      case SentimentCategory.calm:
        return 'Calm';
      case SentimentCategory.neutral:
        return 'Neutral';
    }
  }

  String get emoji {
    switch (this) {
      case SentimentCategory.happy:
        return '😊';
      case SentimentCategory.sad:
        return '😢';
      case SentimentCategory.angry:
        return '😠';
      case SentimentCategory.excited:
        return '🤩';
      case SentimentCategory.calm:
        return '😌';
      case SentimentCategory.neutral:
        return '😐';
    }
  }

  static SentimentCategory fromString(String value) {
    return SentimentCategory.values.firstWhere(
      (e) => e.name == value,
      orElse: () => SentimentCategory.neutral,
    );
  }
}

/// Result of audio-based sentiment analysis
class SentimentResult {
  final SentimentCategory category;
  final double score; // -1.0 (negative) to 1.0 (positive)
  final Map<SentimentCategory, double> probabilities;

  const SentimentResult({
    required this.category,
    required this.score,
    this.probabilities = const {},
  });

  /// Whether the sentiment is positive (score > 0.2)
  bool get isPositive => score > 0.2;

  /// Whether the sentiment is negative (score < -0.2)
  bool get isNegative => score < -0.2;

  /// Whether the sentiment is neutral (-0.2 <= score <= 0.2)
  bool get isNeutral => score >= -0.2 && score <= 0.2;

  /// Get the confidence for the detected category
  double get confidence => probabilities[category] ?? 0.0;

  /// Get the second most likely category
  SentimentCategory? get secondaryCategory {
    if (probabilities.length < 2) return null;
    
    final sorted = probabilities.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    
    return sorted.length > 1 ? sorted[1].key : null;
  }

  Map<String, dynamic> toJson() {
    return {
      'category': category.name,
      'score': score,
      'probabilities': probabilities.map(
        (key, value) => MapEntry(key.name, value),
      ),
    };
  }

  factory SentimentResult.fromJson(Map<String, dynamic> json) {
    final probMap = <SentimentCategory, double>{};
    if (json['probabilities'] != null) {
      (json['probabilities'] as Map<String, dynamic>).forEach((key, value) {
        probMap[SentimentCategory.fromString(key)] = (value as num).toDouble();
      });
    }

    return SentimentResult(
      category: SentimentCategory.fromString(json['category'] ?? 'neutral'),
      score: (json['score'] ?? 0.0).toDouble(),
      probabilities: probMap,
    );
  }

  SentimentResult copyWith({
    SentimentCategory? category,
    double? score,
    Map<SentimentCategory, double>? probabilities,
  }) {
    return SentimentResult(
      category: category ?? this.category,
      score: score ?? this.score,
      probabilities: probabilities ?? this.probabilities,
    );
  }
}
