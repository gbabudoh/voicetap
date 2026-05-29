import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:voicetap/models/sentiment_result.dart';
import 'package:voicetap/models/service_error.dart';
import 'package:voicetap/services/model_cache.dart';

/// Interface for audio-based sentiment analysis
abstract class ISentimentService {
  Future<SentimentResult> analyze(String audioPath);
  Future<void> loadModel();
  void dispose();
}

/// On-device sentiment analysis service using TFLite
class SentimentService implements ISentimentService {
  final ModelCache _modelCache;
  bool _isModelLoaded = false;

  SentimentService({required ModelCache modelCache}) : _modelCache = modelCache;

  bool get isModelLoaded => _isModelLoaded;

  @override
  Future<void> loadModel() async {
    if (_isModelLoaded) return;
    
    try {
      await _modelCache.loadModel(ModelType.sentimentClassifier);
      _isModelLoaded = true;
    } catch (e) {
      throw ServiceError.fromCode(ErrorCode.modelLoadFailed, e.toString());
    }
  }

  @override
  Future<SentimentResult> analyze(String audioPath) async {
    if (!_isModelLoaded) {
      await loadModel();
    }

    try {
      // Load and preprocess audio
      final audioFeatures = await _extractAudioFeatures(audioPath);
      
      // Run inference
      final probabilities = await _runInference(audioFeatures);
      
      // Find the category with highest probability
      SentimentCategory topCategory = SentimentCategory.neutral;
      double topScore = 0.0;
      
      probabilities.forEach((category, prob) {
        if (prob > topScore) {
          topScore = prob;
          topCategory = category;
        }
      });

      // Calculate overall score (-1.0 to 1.0)
      final score = _calculateSentimentScore(probabilities);

      return SentimentResult(
        category: topCategory,
        score: score,
        probabilities: probabilities,
      );
    } catch (e) {
      throw ServiceError.fromCode(ErrorCode.processingFailed, e.toString());
    }
  }

  /// Extract audio features for sentiment analysis
  Future<Float32List> _extractAudioFeatures(String audioPath) async {
    final file = File(audioPath);
    if (!await file.exists()) {
      throw ServiceError.fromCode(ErrorCode.audioFileNotFound);
    }

    final bytes = await file.readAsBytes();
    
    // In production, this would:
    // 1. Decode audio to PCM
    // 2. Extract MFCC or mel spectrogram features
    // 3. Normalize and reshape for model input
    
    // Placeholder: return empty features
    // Real implementation would use audio processing library
    return Float32List(128 * 64); // Example: 128 mel bins x 64 time frames
  }

  /// Run TFLite inference for sentiment classification
  Future<Map<SentimentCategory, double>> _runInference(Float32List features) async {
    final model = await _modelCache.getModel(ModelType.sentimentClassifier);
    
    if (model == null) {
      // Return neutral if model not available
      return {
        SentimentCategory.happy: 0.1,
        SentimentCategory.sad: 0.1,
        SentimentCategory.angry: 0.1,
        SentimentCategory.excited: 0.1,
        SentimentCategory.calm: 0.2,
        SentimentCategory.neutral: 0.4,
      };
    }

    // In production, this would run the TFLite interpreter
    // and return actual probabilities from the model output
    
    // Placeholder probabilities
    return {
      SentimentCategory.happy: 0.15,
      SentimentCategory.sad: 0.10,
      SentimentCategory.angry: 0.05,
      SentimentCategory.excited: 0.10,
      SentimentCategory.calm: 0.20,
      SentimentCategory.neutral: 0.40,
    };
  }

  /// Calculate overall sentiment score from probabilities
  double _calculateSentimentScore(Map<SentimentCategory, double> probs) {
    // Positive sentiments contribute positive scores
    // Negative sentiments contribute negative scores
    double score = 0.0;
    
    score += (probs[SentimentCategory.happy] ?? 0) * 0.8;
    score += (probs[SentimentCategory.excited] ?? 0) * 0.6;
    score += (probs[SentimentCategory.calm] ?? 0) * 0.3;
    score -= (probs[SentimentCategory.sad] ?? 0) * 0.6;
    score -= (probs[SentimentCategory.angry] ?? 0) * 0.8;
    // Neutral doesn't affect score
    
    return score.clamp(-1.0, 1.0);
  }

  @override
  void dispose() {
    _isModelLoaded = false;
  }
}
