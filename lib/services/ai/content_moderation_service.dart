import 'dart:async';
import 'dart:io';
import 'package:voicetap/models/moderation_result.dart';
import 'package:voicetap/models/service_error.dart';
import 'package:voicetap/services/model_cache.dart';

/// Interface for content moderation
abstract class IContentModerationService {
  Future<ModerationResult> moderate(String audioPath);
  Future<void> setModerationLevel(ModerationLevel level);
}

/// On-device content moderation service
class ContentModerationService implements IContentModerationService {
  final ModelCache _modelCache;
  bool _isInitialized = false;
  ModerationLevel _level = ModerationLevel.standard;
  
  // Maximum processing time
  static const Duration _maxProcessingTime = Duration(seconds: 5);
  // Minimum confidence for flagging
  static const double _minFlagConfidence = 0.90;

  ContentModerationService({required ModelCache modelCache}) : _modelCache = modelCache;

  Future<void> _ensureInitialized() async {
    if (_isInitialized) return;
    try {
      await _modelCache.loadModel(ModelType.contentClassifier);
      _isInitialized = true;
    } catch (e) {
      _isInitialized = true;
    }
  }

  @override
  Future<ModerationResult> moderate(String audioPath) async {
    await _ensureInitialized();

    final file = File(audioPath);
    if (!await file.exists()) {
      throw ServiceError.fromCode(ErrorCode.audioFileNotFound);
    }

    final startTime = DateTime.now();

    try {
      final bytes = await file.readAsBytes();
      
      // Run content classification
      final violations = await _classifyContent(bytes);
      
      // Check processing time
      final elapsed = DateTime.now().difference(startTime);
      if (elapsed > _maxProcessingTime) {
        print('Warning: Moderation took ${elapsed.inMilliseconds}ms');
      }

      // Filter violations by confidence threshold
      final threshold = _level.confidenceThreshold;
      final significantViolations = violations
          .where((v) => v.confidence >= threshold)
          .toList();

      // Calculate overall confidence
      double overallConfidence = 0.0;
      if (significantViolations.isNotEmpty) {
        overallConfidence = significantViolations
            .map((v) => v.confidence)
            .reduce((a, b) => a > b ? a : b);
      }

      // Determine if content should be flagged
      final isFlagged = significantViolations.isNotEmpty && 
                        overallConfidence >= _minFlagConfidence;

      return ModerationResult(
        isFlagged: isFlagged,
        violations: significantViolations,
        overallConfidence: overallConfidence,
        levelUsed: _level,
      );
    } catch (e) {
      throw ServiceError.fromCode(ErrorCode.processingFailed, e.toString());
    }
  }

  @override
  Future<void> setModerationLevel(ModerationLevel level) async {
    _level = level;
  }

  /// Get current moderation level
  ModerationLevel get level => _level;

  /// Classify content for violations
  Future<List<ModerationViolation>> _classifyContent(List<int> bytes) async {
    final model = await _modelCache.getModel(ModelType.contentClassifier);
    final violations = <ModerationViolation>[];

    if (model == null) {
      // Return empty if model not available
      return violations;
    }

    // In production, this would:
    // 1. Extract audio features
    // 2. Run through content classification model
    // 3. Parse output probabilities for each category
    
    // The model would detect:
    // - Explicit language (profanity, vulgar content)
    // - Hate speech (discriminatory content)
    // - Distress signals (cries for help, panic)
    // - Violence (threats, aggressive content)

    // Placeholder: return empty violations
    // Real implementation would run TFLite inference
    return violations;
  }

  /// Check if content should be quarantined
  bool shouldQuarantine(ModerationResult result) {
    return result.isFlagged && result.overallConfidence >= 0.95;
  }

  /// Get violation count for a user (for accumulation tracking)
  Future<int> getViolationCount(String userId, Duration period) async {
    // In production, track violations per user over time
    return 0;
  }

  void dispose() {
    _isInitialized = false;
  }
}
