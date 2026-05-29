import 'dart:async';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:voicetap/models/transcription_result.dart';
import 'package:voicetap/models/service_error.dart';
import 'package:voicetap/services/model_cache.dart';

/// Interface for speech-to-text operations
abstract class ISpeechToTextService {
  Future<void> initialize(String languageCode);
  Future<TranscriptionResult> transcribe(String audioPath);
  Stream<TranscriptionResult> transcribeStream(Stream<List<int>> audioStream);
  Future<List<String>> getSupportedLanguages();
  bool get isModelLoaded;
}

/// On-device speech recognition service using TFLite models
class SpeechToTextService implements ISpeechToTextService {
  final ModelCache _modelCache;
  final SpeechToText _speechToText = SpeechToText();
  
  String _currentLanguage = 'en-US';
  bool _isInitialized = false;
  bool _isModelLoaded = false;
  
  // Supported languages with their locale codes
  static const Map<String, String> _supportedLanguages = {
    'en': 'en-US',
    'es': 'es-ES',
    'fr': 'fr-FR',
    'de': 'de-DE',
    'pt': 'pt-BR',
    'zh': 'zh-CN',
  };

  SpeechToTextService({required ModelCache modelCache}) : _modelCache = modelCache;


  @override
  bool get isModelLoaded => _isModelLoaded;

  @override
  Future<void> initialize(String languageCode) async {
    final localeId = _supportedLanguages[languageCode] ?? 'en-US';
    _currentLanguage = localeId;

    // Initialize speech recognition
    _isInitialized = await _speechToText.initialize(
      onError: (error) => print('Speech recognition error: $error'),
      onStatus: (status) => print('Speech recognition status: $status'),
    );

    if (!_isInitialized) {
      throw ServiceError.fromCode(ErrorCode.modelLoadFailed, 'Speech recognition not available');
    }

    // Load TFLite model for the language
    try {
      final modelType = _modelCache.getSpeechModelForLanguage(languageCode);
      if (modelType != null) {
        await _modelCache.loadModel(modelType);
      }
      _isModelLoaded = true;
    } catch (e) {
      // Fall back to system speech recognition if TFLite model fails
      _isModelLoaded = false;
    }
  }

  @override
  Future<TranscriptionResult> transcribe(String audioPath) async {
    if (!_isInitialized) {
      await initialize('en');
    }

    final completer = Completer<TranscriptionResult>();
    final wordTimings = <WordTiming>[];
    String fullText = '';
    double confidence = 0.0;

    // For file-based transcription, we use the TFLite model
    // This is a simplified implementation - real implementation would
    // process the audio file through the TFLite interpreter
    try {
      final modelType = _modelCache.getSpeechModelForLanguage(_currentLanguage);
      final model = modelType != null ? await _modelCache.getModel(modelType) : null;
      if (model != null) {
        // Process audio through TFLite model
        // In production, this would involve:
        // 1. Loading audio file
        // 2. Converting to appropriate format (mel spectrogram)
        // 3. Running inference
        // 4. Decoding output to text with timestamps
        
        // Placeholder for actual TFLite inference
        fullText = await _processAudioWithTFLite(audioPath);
        confidence = 0.85;
        
        // Generate word timings (simplified)
        final words = fullText.split(' ');
        var currentTime = Duration.zero;
        const avgWordDuration = Duration(milliseconds: 300);
        
        for (final word in words) {
          if (word.isNotEmpty) {
            wordTimings.add(WordTiming(
              word: word,
              startTime: currentTime,
              endTime: currentTime + avgWordDuration,
            ));
            currentTime += avgWordDuration + const Duration(milliseconds: 50);
          }
        }
      }

      return TranscriptionResult(
        text: fullText,
        confidence: confidence,
        wordTimings: wordTimings,
        detectedLanguage: _currentLanguage.split('-').first,
      );
    } catch (e) {
      throw ServiceError.fromCode(ErrorCode.processingFailed, e.toString());
    }
  }


  @override
  Stream<TranscriptionResult> transcribeStream(Stream<List<int>> audioStream) async* {
    if (!_isInitialized) {
      await initialize('en');
    }

    String accumulatedText = '';
    final wordTimings = <WordTiming>[];
    var currentTime = Duration.zero;

    await for (final chunk in audioStream) {
      // Process each audio chunk through the model
      // This is a simplified implementation
      final partialText = await _processAudioChunk(chunk);
      
      if (partialText.isNotEmpty) {
        accumulatedText += ' $partialText';
        
        // Add word timing for the new words
        final newWords = partialText.split(' ');
        for (final word in newWords) {
          if (word.isNotEmpty) {
            wordTimings.add(WordTiming(
              word: word,
              startTime: currentTime,
              endTime: currentTime + const Duration(milliseconds: 300),
            ));
            currentTime += const Duration(milliseconds: 350);
          }
        }

        yield TranscriptionResult(
          text: accumulatedText.trim(),
          confidence: 0.8,
          wordTimings: List.from(wordTimings),
          detectedLanguage: _currentLanguage.split('-').first,
        );
      }
    }
  }

  @override
  Future<List<String>> getSupportedLanguages() async {
    return _supportedLanguages.keys.toList();
  }

  /// Process audio file through TFLite model
  Future<String> _processAudioWithTFLite(String audioPath) async {
    // In production, this would:
    // 1. Load the audio file
    // 2. Convert to mel spectrogram or other features
    // 3. Run through TFLite interpreter
    // 4. Decode CTC/attention output to text
    
    // Placeholder - returns empty for now
    // Real implementation would use tflite_flutter to run inference
    return '';
  }

  /// Process audio chunk for streaming transcription
  Future<String> _processAudioChunk(List<int> chunk) async {
    // Process a single chunk of audio data
    // Returns partial transcription
    return '';
  }

  /// Use system speech recognition for real-time transcription
  Future<void> startListening({
    required Function(String) onResult,
    required Function() onDone,
  }) async {
    if (!_isInitialized) {
      await initialize('en');
    }

    await _speechToText.listen(
      onResult: (result) {
        onResult(result.recognizedWords);
      },
      localeId: _currentLanguage,
      listenMode: ListenMode.dictation,
      cancelOnError: true,
    );
  }

  Future<void> stopListening() async {
    await _speechToText.stop();
  }

  void dispose() {
    _speechToText.cancel();
  }
}
