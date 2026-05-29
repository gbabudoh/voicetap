/// Types of synthetic voice that can be detected
enum SyntheticVoiceType {
  tts,
  voiceClone,
  deepfake,
  unknown;

  String get displayName {
    switch (this) {
      case SyntheticVoiceType.tts:
        return 'Text-to-Speech';
      case SyntheticVoiceType.voiceClone:
        return 'Voice Clone';
      case SyntheticVoiceType.deepfake:
        return 'Deepfake';
      case SyntheticVoiceType.unknown:
        return 'Unknown Synthetic';
    }
  }

  String get description {
    switch (this) {
      case SyntheticVoiceType.tts:
        return 'Generated using text-to-speech technology';
      case SyntheticVoiceType.voiceClone:
        return 'Created by cloning another voice';
      case SyntheticVoiceType.deepfake:
        return 'AI-generated voice impersonation';
      case SyntheticVoiceType.unknown:
        return 'Synthetic voice of unknown origin';
    }
  }

  static SyntheticVoiceType fromString(String value) {
    return SyntheticVoiceType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => SyntheticVoiceType.unknown,
    );
  }
}

/// Platform voice identities (built-in TTS voices)
class PlatformVoice {
  static const String aurora = 'aurora';
  static const String echo = 'echo';
  static const String cyber = 'cyber';
  static const String shadow = 'shadow';

  static const List<String> all = [aurora, echo, cyber, shadow];

  static bool isPlatformVoice(String? voiceIdentity) {
    if (voiceIdentity == null) return false;
    return all.contains(voiceIdentity.toLowerCase());
  }

  static String getDisplayName(String voiceIdentity) {
    switch (voiceIdentity.toLowerCase()) {
      case aurora:
        return 'Aurora';
      case echo:
        return 'Echo';
      case cyber:
        return 'Cyber';
      case shadow:
        return 'Shadow';
      default:
        return voiceIdentity;
    }
  }
}

/// Result of deepfake/synthetic voice detection analysis
class DeepfakeResult {
  final bool isSynthetic;
  final double confidence;
  final SyntheticVoiceType? detectedType;
  final bool isPlatformGenerated;
  final String? platformVoiceIdentity;

  const DeepfakeResult({
    required this.isSynthetic,
    required this.confidence,
    this.detectedType,
    this.isPlatformGenerated = false,
    this.platformVoiceIdentity,
  });

  /// Whether to show a warning indicator (synthetic but not platform voice)
  bool get shouldShowWarning => isSynthetic && !isPlatformGenerated && confidence >= 0.85;

  /// Whether this is a verified platform voice
  bool get isVerifiedPlatformVoice => isPlatformGenerated && platformVoiceIdentity != null;

  /// Get display text for the detection result
  String get displayText {
    if (!isSynthetic) return 'Natural Voice';
    if (isPlatformGenerated) {
      return 'Platform Voice: ${PlatformVoice.getDisplayName(platformVoiceIdentity ?? '')}';
    }
    return 'Synthesized Voice';
  }

  /// Get warning level based on confidence
  DeepfakeWarningLevel get warningLevel {
    if (!isSynthetic || isPlatformGenerated) return DeepfakeWarningLevel.none;
    if (confidence >= 0.95) return DeepfakeWarningLevel.high;
    if (confidence >= 0.85) return DeepfakeWarningLevel.medium;
    return DeepfakeWarningLevel.low;
  }

  Map<String, dynamic> toJson() {
    return {
      'isSynthetic': isSynthetic,
      'confidence': confidence,
      'detectedType': detectedType?.name,
      'isPlatformGenerated': isPlatformGenerated,
      'platformVoiceIdentity': platformVoiceIdentity,
    };
  }

  factory DeepfakeResult.fromJson(Map<String, dynamic> json) {
    return DeepfakeResult(
      isSynthetic: json['isSynthetic'] ?? false,
      confidence: (json['confidence'] ?? 0.0).toDouble(),
      detectedType: json['detectedType'] != null 
          ? SyntheticVoiceType.fromString(json['detectedType']) 
          : null,
      isPlatformGenerated: json['isPlatformGenerated'] ?? false,
      platformVoiceIdentity: json['platformVoiceIdentity'],
    );
  }

  DeepfakeResult copyWith({
    bool? isSynthetic,
    double? confidence,
    SyntheticVoiceType? detectedType,
    bool? isPlatformGenerated,
    String? platformVoiceIdentity,
  }) {
    return DeepfakeResult(
      isSynthetic: isSynthetic ?? this.isSynthetic,
      confidence: confidence ?? this.confidence,
      detectedType: detectedType ?? this.detectedType,
      isPlatformGenerated: isPlatformGenerated ?? this.isPlatformGenerated,
      platformVoiceIdentity: platformVoiceIdentity ?? this.platformVoiceIdentity,
    );
  }

  /// Create a result for natural (non-synthetic) voice
  factory DeepfakeResult.natural() {
    return const DeepfakeResult(
      isSynthetic: false,
      confidence: 1.0,
    );
  }

  /// Create a result for a platform-generated voice
  factory DeepfakeResult.platformVoice(String voiceIdentity) {
    return DeepfakeResult(
      isSynthetic: true,
      confidence: 1.0,
      detectedType: SyntheticVoiceType.tts,
      isPlatformGenerated: true,
      platformVoiceIdentity: voiceIdentity,
    );
  }
}

/// Warning levels for deepfake detection
enum DeepfakeWarningLevel {
  none,
  low,
  medium,
  high;

  String get displayName {
    switch (this) {
      case DeepfakeWarningLevel.none:
        return 'No Warning';
      case DeepfakeWarningLevel.low:
        return 'Low Confidence';
      case DeepfakeWarningLevel.medium:
        return 'Medium Confidence';
      case DeepfakeWarningLevel.high:
        return 'High Confidence';
    }
  }
}
