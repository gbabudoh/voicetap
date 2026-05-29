import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

/// ModelCache service for managing TensorFlow Lite models
/// Handles lazy loading, caching, and versioning of ML models
class ModelCache {
  static final ModelCache _instance = ModelCache._internal();
  factory ModelCache() => _instance;
  ModelCache._internal();

  final Map<ModelType, Interpreter?> _loadedModels = {};
  final Map<ModelType, bool> _loadingModels = {};
  
  /// Model file paths in assets
  static const Map<ModelType, String> _modelAssetPaths = {
    ModelType.speechRecognitionEn: 'assets/models/speech_recognition_en.tflite',
    ModelType.speechRecognitionEs: 'assets/models/speech_recognition_es.tflite',
    ModelType.speechRecognitionFr: 'assets/models/speech_recognition_fr.tflite',
    ModelType.speechRecognitionDe: 'assets/models/speech_recognition_de.tflite',
    ModelType.speechRecognitionPt: 'assets/models/speech_recognition_pt.tflite',
    ModelType.speechRecognitionZh: 'assets/models/speech_recognition_zh.tflite',
    ModelType.sentimentClassifier: 'assets/models/sentiment_classifier.tflite',
    ModelType.noiseSuppression: 'assets/models/noise_suppression.tflite',
    ModelType.voiceActivityDetector: 'assets/models/voice_activity_detector.tflite',
    ModelType.speakerEmbedding: 'assets/models/speaker_embedding.tflite',
    ModelType.keywordSpotter: 'assets/models/keyword_spotter.tflite',
    ModelType.contentClassifier: 'assets/models/content_classifier.tflite',
    ModelType.voiceBiometric: 'assets/models/voice_biometric.tflite',
    ModelType.deepfakeDetector: 'assets/models/deepfake_detector.tflite',
  };

  /// Model versions for update checking
  static const Map<ModelType, String> _modelVersions = {
    ModelType.speechRecognitionEn: '1.0.0',
    ModelType.speechRecognitionEs: '1.0.0',
    ModelType.speechRecognitionFr: '1.0.0',
    ModelType.speechRecognitionDe: '1.0.0',
    ModelType.speechRecognitionPt: '1.0.0',
    ModelType.speechRecognitionZh: '1.0.0',
    ModelType.sentimentClassifier: '1.0.0',
    ModelType.noiseSuppression: '1.0.0',
    ModelType.voiceActivityDetector: '1.0.0',
    ModelType.speakerEmbedding: '1.0.0',
    ModelType.keywordSpotter: '1.0.0',
    ModelType.contentClassifier: '1.0.0',
    ModelType.voiceBiometric: '1.0.0',
    ModelType.deepfakeDetector: '1.0.0',
  };

  /// Check if a model is loaded
  bool isModelLoaded(ModelType type) => _loadedModels[type] != null;

  /// Check if a model is currently loading
  bool isModelLoading(ModelType type) => _loadingModels[type] == true;

  /// Get a loaded model interpreter
  Interpreter? getModel(ModelType type) => _loadedModels[type];

  /// Get model version
  String getModelVersion(ModelType type) => _modelVersions[type] ?? '0.0.0';

  /// Load a model lazily (only when first needed)
  Future<Interpreter?> loadModel(ModelType type) async {
    // Return cached model if already loaded
    if (_loadedModels[type] != null) {
      return _loadedModels[type];
    }

    // Wait if already loading
    if (_loadingModels[type] == true) {
      while (_loadingModels[type] == true) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
      return _loadedModels[type];
    }

    _loadingModels[type] = true;

    try {
      final assetPath = _modelAssetPaths[type];
      if (assetPath == null) {
        print('ModelCache: No asset path for model type $type');
        return null;
      }

      // Try to load from local cache first
      final localPath = await _getLocalModelPath(type);
      final localFile = File(localPath);

      Interpreter interpreter;

      if (await localFile.exists()) {
        // Load from local cache
        interpreter = await Interpreter.fromFile(localFile);
        print('ModelCache: Loaded $type from local cache');
      } else {
        // Copy from assets to local storage
        try {
          final byteData = await rootBundle.load(assetPath);
          await localFile.parent.create(recursive: true);
          await localFile.writeAsBytes(byteData.buffer.asUint8List());
          interpreter = await Interpreter.fromFile(localFile);
          print('ModelCache: Loaded $type from assets and cached locally');
        } catch (e) {
          // If asset doesn't exist, create a placeholder
          print('ModelCache: Model $type not found in assets: $e');
          return null;
        }
      }

      _loadedModels[type] = interpreter;
      return interpreter;
    } catch (e) {
      print('ModelCache: Error loading model $type: $e');
      return null;
    } finally {
      _loadingModels[type] = false;
    }
  }

  /// Preload multiple models
  Future<void> preloadModels(List<ModelType> types) async {
    await Future.wait(types.map((type) => loadModel(type)));
  }

  /// Unload a model to free memory
  void unloadModel(ModelType type) {
    final interpreter = _loadedModels[type];
    if (interpreter != null) {
      interpreter.close();
      _loadedModels[type] = null;
      print('ModelCache: Unloaded model $type');
    }
  }

  /// Unload all models
  void unloadAllModels() {
    for (final type in ModelType.values) {
      unloadModel(type);
    }
  }

  /// Get local path for a model
  Future<String> _getLocalModelPath(ModelType type) async {
    final appDir = await getApplicationDocumentsDirectory();
    final modelDir = Directory('${appDir.path}/models');
    return '${modelDir.path}/${type.name}.tflite';
  }

  /// Check if a model update is available
  Future<bool> isUpdateAvailable(ModelType type) async {
    // In a real implementation, this would check a remote server
    // For now, always return false
    return false;
  }

  /// Download and update a model
  Future<bool> updateModel(ModelType type) async {
    // In a real implementation, this would download from a server
    // For now, just reload from assets
    unloadModel(type);
    
    final localPath = await _getLocalModelPath(type);
    final localFile = File(localPath);
    if (await localFile.exists()) {
      await localFile.delete();
    }
    
    final interpreter = await loadModel(type);
    return interpreter != null;
  }

  /// Get total size of cached models
  Future<int> getCachedModelsSize() async {
    int totalSize = 0;
    final appDir = await getApplicationDocumentsDirectory();
    final modelDir = Directory('${appDir.path}/models');
    
    if (await modelDir.exists()) {
      await for (final entity in modelDir.list()) {
        if (entity is File) {
          totalSize += await entity.length();
        }
      }
    }
    
    return totalSize;
  }

  /// Clear all cached models
  Future<void> clearCache() async {
    unloadAllModels();
    
    final appDir = await getApplicationDocumentsDirectory();
    final modelDir = Directory('${appDir.path}/models');
    
    if (await modelDir.exists()) {
      await modelDir.delete(recursive: true);
    }
  }

  /// Get speech recognition model for a language
  ModelType? getSpeechModelForLanguage(String languageCode) {
    switch (languageCode.toLowerCase()) {
      case 'en':
      case 'en-us':
      case 'en-gb':
        return ModelType.speechRecognitionEn;
      case 'es':
      case 'es-es':
      case 'es-mx':
        return ModelType.speechRecognitionEs;
      case 'fr':
      case 'fr-fr':
        return ModelType.speechRecognitionFr;
      case 'de':
      case 'de-de':
        return ModelType.speechRecognitionDe;
      case 'pt':
      case 'pt-br':
      case 'pt-pt':
        return ModelType.speechRecognitionPt;
      case 'zh':
      case 'zh-cn':
      case 'zh-tw':
        return ModelType.speechRecognitionZh;
      default:
        return null;
    }
  }

  /// Get list of supported languages
  List<String> getSupportedLanguages() {
    return ['en', 'es', 'fr', 'de', 'pt', 'zh'];
  }
}

/// Types of ML models used in the app
enum ModelType {
  // Speech recognition models (per language)
  speechRecognitionEn,
  speechRecognitionEs,
  speechRecognitionFr,
  speechRecognitionDe,
  speechRecognitionPt,
  speechRecognitionZh,
  
  // Audio analysis models
  sentimentClassifier,
  noiseSuppression,
  voiceActivityDetector,
  speakerEmbedding,
  keywordSpotter,
  contentClassifier,
  
  // Security models
  voiceBiometric,
  deepfakeDetector,
}
