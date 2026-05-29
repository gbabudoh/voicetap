import 'dart:async';
import 'dart:io';
import 'package:voicetap/models/deepfake_result.dart';
import 'package:voicetap/models/service_error.dart';
import 'package:voicetap/services/model_cache.dart';

/// Interface for deepfake detection
abstract class IDeepfakeDetectionService {
  Future<DeepfakeResult> analyze(String audioPath);
  bool isPlatformVoice(String voiceIdentity);
}

/// On-device deepfake/synthetic voice detection service
class DeepfakeDetectionService implements IDeepfakeDetectionService {
  final ModelCache _modelCache;
  bool _isInitialized = false;
  
  // Confidence threshold for showing warning
  static const double _warningThreshold = 0.85;

  DeepfakeDetectionService({required ModelCache modelCache}) : _modelCache = modelCache;

  Future<void> _ensureInitialized() async {
    if (_isInitialized) return;
    try {
      await _modelCache.loadModel(ModelType.deepfakeDetector);
      _isInitialized = true;
    } catch (e) {
      _isInitialized = true;
    }
  }

  @override
  Future<DeepfakeResult> analyze(String audioPath) async {
    await _ensureInitialized();

    final file = File(audioPath);
    if (!await file.exists()) {
      throw ServiceError.fromCode(ErrorCode.audioFileNotFound);
    }

    try {
      final bytes = await file.readAsBytes();
      
      // Run deepfake detection
      final result = await _detectSynthetic(bytes);
      
      return result;
    } catch (e) {
      throw ServiceError.fromCode(ErrorCode.processingFailed, e.toString());
    }
  }

  @override
  bool isPlatformVoice(String voiceIdentity) {
    return PlatformVoice.isPlatformVoice(voiceIdentity);
  }


  /// Detect if audio is synthetic/deepfake
  Future<DeepfakeResult> _detectSynthetic(List<int> bytes) async {
    final model = await _modelCache.getModel(ModelType.deepfakeDetector);

    if (model == null) {
      // Return natural if model not available
      return DeepfakeResult.natural();
    }

    // In production, this would:
    // 1. Extract audio features (spectral, prosodic, etc.)
    // 2. Run through deepfake detection model
    // 3. Classify as natural, TTS, voice clone, or deepfake
    
    // The model would look for:
    // - Unnatural spectral patterns
    // - Missing micro-variations in pitch
    // - Artifacts from neural vocoder
    // - Inconsistent prosody
    
    // Placeholder: return natural voice
    return DeepfakeResult.natural();
  }

  /// Analyze audio with known voice identity
  Future<DeepfakeResult> analyzeWithIdentity(
    String audioPath,
    String? voiceIdentity,
  ) async {
    // Check if it's a platform voice first
    if (voiceIdentity != null && isPlatformVoice(voiceIdentity)) {
      return DeepfakeResult.platformVoice(voiceIdentity);
    }

    // Run standard analysis
    final result = await analyze(audioPath);

    // If synthetic but matches a platform voice pattern, mark as platform
    if (result.isSynthetic) {
      final detectedPlatformVoice = await _detectPlatformVoicePattern(audioPath);
      if (detectedPlatformVoice != null) {
        return DeepfakeResult.platformVoice(detectedPlatformVoice);
      }
    }

    return result;
  }

  /// Detect if audio matches a platform voice pattern
  Future<String?> _detectPlatformVoicePattern(String audioPath) async {
    // In production, compare audio characteristics with known platform voices
    // Each platform voice (Aurora, Echo, Cyber, Shadow) has unique characteristics
    
    // This would use a separate classifier trained on platform voice samples
    return null;
  }

  /// Get the synthetic voice type from analysis
  SyntheticVoiceType? classifySyntheticType(DeepfakeResult result) {
    if (!result.isSynthetic) return null;
    return result.detectedType;
  }

  /// Check if warning should be displayed
  bool shouldShowWarning(DeepfakeResult result) {
    return result.shouldShowWarning;
  }

  /// Get warning message for UI
  String getWarningMessage(DeepfakeResult result) {
    if (!result.isSynthetic) {
      return '';
    }

    if (result.isPlatformGenerated) {
      return 'This message uses ${PlatformVoice.getDisplayName(result.platformVoiceIdentity ?? '')} voice';
    }

    switch (result.detectedType) {
      case SyntheticVoiceType.tts:
        return 'This voice appears to be computer-generated';
      case SyntheticVoiceType.voiceClone:
        return 'This voice may be a clone of another person';
      case SyntheticVoiceType.deepfake:
        return 'Warning: This voice may be artificially generated';
      default:
        return 'This voice appears to be synthetic';
    }
  }

  void dispose() {
    _isInitialized = false;
  }
}
