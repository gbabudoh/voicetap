/// Result of speaker diarization analysis
class DiarizationResult {
  final int speakerCount;
  final List<SpeakerSegment> segments;

  const DiarizationResult({
    required this.speakerCount,
    this.segments = const [],
  });

  bool get hasMultipleSpeakers => speakerCount > 1;
  bool get isEmpty => segments.isEmpty;

  /// Get all segments for a specific speaker
  List<SpeakerSegment> getSegmentsForSpeaker(int speakerId) {
    return segments.where((s) => s.speakerId == speakerId).toList();
  }

  /// Get the speaker at a specific time position
  SpeakerSegment? getSpeakerAtPosition(Duration position) {
    for (final segment in segments) {
      if (position >= segment.start && position <= segment.end) {
        return segment;
      }
    }
    return null;
  }

  /// Get total speaking time for a specific speaker
  Duration getTotalSpeakingTime(int speakerId) {
    final speakerSegments = getSegmentsForSpeaker(speakerId);
    return speakerSegments.fold(
      Duration.zero,
      (total, segment) => total + segment.duration,
    );
  }

  /// Get unique speaker IDs
  Set<int> get uniqueSpeakerIds => segments.map((s) => s.speakerId).toSet();

  Map<String, dynamic> toJson() {
    return {
      'speakerCount': speakerCount,
      'segments': segments.map((s) => s.toJson()).toList(),
    };
  }

  factory DiarizationResult.fromJson(Map<String, dynamic> json) {
    return DiarizationResult(
      speakerCount: json['speakerCount'] ?? 0,
      segments: (json['segments'] as List<dynamic>?)
          ?.map((s) => SpeakerSegment.fromJson(s))
          .toList() ?? [],
    );
  }

  DiarizationResult copyWith({
    int? speakerCount,
    List<SpeakerSegment>? segments,
  }) {
    return DiarizationResult(
      speakerCount: speakerCount ?? this.speakerCount,
      segments: segments ?? this.segments,
    );
  }
}

/// A segment of audio attributed to a specific speaker
class SpeakerSegment {
  final int speakerId;
  final String? knownUserId;
  final String? knownUserName;
  final Duration start;
  final Duration end;
  final String transcription;
  final int colorIndex;

  const SpeakerSegment({
    required this.speakerId,
    this.knownUserId,
    this.knownUserName,
    required this.start,
    required this.end,
    this.transcription = '',
    this.colorIndex = 0,
  });

  Duration get duration => end - start;

  /// Whether this speaker has been identified as a known contact
  bool get isKnownSpeaker => knownUserId != null;

  /// Display label for this speaker
  String get displayLabel {
    if (knownUserName != null) return knownUserName!;
    return 'Speaker ${speakerId + 1}';
  }

  /// Check if a position falls within this segment
  bool containsPosition(Duration position) {
    return position >= start && position <= end;
  }

  Map<String, dynamic> toJson() {
    return {
      'speakerId': speakerId,
      'knownUserId': knownUserId,
      'knownUserName': knownUserName,
      'start': start.inMilliseconds,
      'end': end.inMilliseconds,
      'transcription': transcription,
      'colorIndex': colorIndex,
    };
  }

  factory SpeakerSegment.fromJson(Map<String, dynamic> json) {
    return SpeakerSegment(
      speakerId: json['speakerId'] ?? 0,
      knownUserId: json['knownUserId'],
      knownUserName: json['knownUserName'],
      start: Duration(milliseconds: json['start'] ?? 0),
      end: Duration(milliseconds: json['end'] ?? 0),
      transcription: json['transcription'] ?? '',
      colorIndex: json['colorIndex'] ?? 0,
    );
  }

  SpeakerSegment copyWith({
    int? speakerId,
    String? knownUserId,
    String? knownUserName,
    Duration? start,
    Duration? end,
    String? transcription,
    int? colorIndex,
  }) {
    return SpeakerSegment(
      speakerId: speakerId ?? this.speakerId,
      knownUserId: knownUserId ?? this.knownUserId,
      knownUserName: knownUserName ?? this.knownUserName,
      start: start ?? this.start,
      end: end ?? this.end,
      transcription: transcription ?? this.transcription,
      colorIndex: colorIndex ?? this.colorIndex,
    );
  }
}
