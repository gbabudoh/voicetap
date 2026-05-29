/// Result of speech-to-text transcription
class TranscriptionResult {
  final String text;
  final double confidence;
  final List<WordTiming> wordTimings;
  final String detectedLanguage;

  const TranscriptionResult({
    required this.text,
    required this.confidence,
    this.wordTimings = const [],
    this.detectedLanguage = 'en',
  });

  bool get isEmpty => text.isEmpty;
  bool get hasWordTimings => wordTimings.isNotEmpty;

  /// Get the word at a specific playback position
  WordTiming? getWordAtPosition(Duration position) {
    for (final timing in wordTimings) {
      if (position >= timing.startTime && position <= timing.endTime) {
        return timing;
      }
    }
    return null;
  }

  /// Get the index of the word at a specific playback position
  int? getWordIndexAtPosition(Duration position) {
    for (int i = 0; i < wordTimings.length; i++) {
      if (position >= wordTimings[i].startTime && 
          position <= wordTimings[i].endTime) {
        return i;
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() {
    return {
      'text': text,
      'confidence': confidence,
      'wordTimings': wordTimings.map((w) => w.toJson()).toList(),
      'detectedLanguage': detectedLanguage,
    };
  }

  factory TranscriptionResult.fromJson(Map<String, dynamic> json) {
    return TranscriptionResult(
      text: json['text'] ?? '',
      confidence: (json['confidence'] ?? 0.0).toDouble(),
      wordTimings: (json['wordTimings'] as List<dynamic>?)
          ?.map((w) => WordTiming.fromJson(w))
          .toList() ?? [],
      detectedLanguage: json['detectedLanguage'] ?? 'en',
    );
  }

  TranscriptionResult copyWith({
    String? text,
    double? confidence,
    List<WordTiming>? wordTimings,
    String? detectedLanguage,
  }) {
    return TranscriptionResult(
      text: text ?? this.text,
      confidence: confidence ?? this.confidence,
      wordTimings: wordTimings ?? this.wordTimings,
      detectedLanguage: detectedLanguage ?? this.detectedLanguage,
    );
  }
}

/// Timing information for a single word in transcription
class WordTiming {
  final String word;
  final Duration startTime;
  final Duration endTime;

  const WordTiming({
    required this.word,
    required this.startTime,
    required this.endTime,
  });

  Duration get duration => endTime - startTime;

  /// Check if a position falls within this word's timing (with tolerance)
  bool containsPosition(Duration position, {Duration tolerance = const Duration(milliseconds: 100)}) {
    final adjustedStart = startTime - tolerance;
    final adjustedEnd = endTime + tolerance;
    return position >= adjustedStart && position <= adjustedEnd;
  }

  Map<String, dynamic> toJson() {
    return {
      'word': word,
      'startTime': startTime.inMilliseconds,
      'endTime': endTime.inMilliseconds,
    };
  }

  factory WordTiming.fromJson(Map<String, dynamic> json) {
    return WordTiming(
      word: json['word'] ?? '',
      startTime: Duration(milliseconds: json['startTime'] ?? 0),
      endTime: Duration(milliseconds: json['endTime'] ?? 0),
    );
  }
}
