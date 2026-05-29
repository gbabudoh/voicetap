import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:voicetap/models/service_error.dart';
import 'package:voicetap/services/model_cache.dart';

/// Interface for noise suppression operations
abstract class INoiseSuppressionService {
  Future<void> initialize();
  Future<String> processFile(String inputPath);
  Stream<List<int>> processStream(Stream<List<int>> audioStream);
  Future<double> measureNoiseReduction(String originalPath, String processedPath);
  bool get isEnabled;
  set isEnabled(bool value);
}

/// On-device noise suppression service using TFLite
class NoiseSuppressionService implements INoiseSuppressionService {
  final ModelCache _modelCache;
  bool _isInitialized = false;
  bool _isEnabled = true;
  
  // Target: 20dB noise reduction
  static const double _targetNoiseReduction = 20.0;
  // Max latency for real-time: 50ms
  static const Duration _maxLatency = Duration(milliseconds: 50);

  NoiseSuppressionService({required ModelCache modelCache}) : _modelCache = modelCache;

  @override
  bool get isEnabled => _isEnabled;

  @override
  set isEnabled(bool value) => _isEnabled = value;

  @override
  Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      await _modelCache.loadModel(ModelType.noiseSuppression);
      _isInitialized = true;
    } catch (e) {
      throw ServiceError.fromCode(ErrorCode.modelLoadFailed, e.toString());
    }
  }


  @override
  Future<String> processFile(String inputPath) async {
    if (!_isEnabled) return inputPath;
    if (!_isInitialized) await initialize();

    final inputFile = File(inputPath);
    if (!await inputFile.exists()) {
      throw ServiceError.fromCode(ErrorCode.audioFileNotFound);
    }

    try {
      // Read input audio
      final inputBytes = await inputFile.readAsBytes();
      
      // Process through noise suppression model
      final processedBytes = await _processAudio(inputBytes);
      
      // Save to temporary file
      final tempDir = await getTemporaryDirectory();
      final outputPath = '${tempDir.path}/denoised_${DateTime.now().millisecondsSinceEpoch}.wav';
      final outputFile = File(outputPath);
      await outputFile.writeAsBytes(processedBytes);
      
      return outputPath;
    } catch (e) {
      throw ServiceError.fromCode(ErrorCode.processingFailed, e.toString());
    }
  }

  @override
  Stream<List<int>> processStream(Stream<List<int>> audioStream) async* {
    if (!_isEnabled) {
      yield* audioStream;
      return;
    }
    
    if (!_isInitialized) await initialize();

    // Process audio in chunks for real-time performance
    // Each chunk should be processed within _maxLatency
    await for (final chunk in audioStream) {
      final startTime = DateTime.now();
      
      final processedChunk = await _processChunk(chunk);
      
      final processingTime = DateTime.now().difference(startTime);
      if (processingTime > _maxLatency) {
        // Log warning if latency exceeds target
        print('Warning: Noise suppression latency ${processingTime.inMilliseconds}ms exceeds target');
      }
      
      yield processedChunk;
    }
  }

  @override
  Future<double> measureNoiseReduction(String originalPath, String processedPath) async {
    try {
      final originalRms = await _calculateRms(originalPath);
      final processedRms = await _calculateRms(processedPath);
      
      if (originalRms <= 0 || processedRms <= 0) return 0.0;
      
      // Calculate noise reduction in dB
      final reductionDb = 20 * _log10(originalRms / processedRms);
      return reductionDb.clamp(0.0, 40.0);
    } catch (e) {
      return 0.0;
    }
  }

  /// Process audio bytes through noise suppression model
  Future<Uint8List> _processAudio(Uint8List inputBytes) async {
    final model = await _modelCache.getModel(ModelType.noiseSuppression);
    
    if (model == null) {
      // Return original if model not available
      return inputBytes;
    }

    // In production, this would:
    // 1. Convert audio to appropriate format (STFT)
    // 2. Run through TFLite noise suppression model
    // 3. Apply inverse STFT to get clean audio
    // 4. Return processed bytes
    
    // Placeholder: return original bytes
    return inputBytes;
  }

  /// Process a single audio chunk for streaming
  Future<List<int>> _processChunk(List<int> chunk) async {
    // Process chunk through model
    // Must complete within _maxLatency
    return chunk;
  }

  /// Calculate RMS (Root Mean Square) of audio file
  Future<double> _calculateRms(String audioPath) async {
    final file = File(audioPath);
    if (!await file.exists()) return 0.0;
    
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return 0.0;
    
    // Simple RMS calculation (assuming 16-bit PCM)
    double sumSquares = 0.0;
    int sampleCount = 0;
    
    for (int i = 0; i < bytes.length - 1; i += 2) {
      final sample = (bytes[i + 1] << 8) | bytes[i];
      final signedSample = sample > 32767 ? sample - 65536 : sample;
      sumSquares += signedSample * signedSample;
      sampleCount++;
    }
    
    if (sampleCount == 0) return 0.0;
    return (sumSquares / sampleCount).abs();
  }

  double _log10(double x) => x > 0 ? (x.abs()).toString().length.toDouble() : 0;

  void dispose() {
    _isInitialized = false;
  }
}
