import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:voicetap/models/service_error.dart';
import 'package:voicetap/services/model_cache.dart';

/// A segment of detected speech
class SpeechSegment {
  final Duration start;
  final Duration end;
  final double confidence;

  const SpeechSegment({
    required this.start,
    required this.end,
    required this.confidence,
  });

  Duration get duration => end - start;
}

/// Result of auto-trim operation
class TrimResult {
  final String trimmedPath;
  final Duration originalDuration;
  final Duration trimmedDuration;
  final Duration leadingTrimmed;
  final Duration trailingTrimmed;

  const TrimResult({
    required this.trimmedPath,
    required this.originalDuration,
    required this.trimmedDuration,
    required this.leadingTrimmed,
    required this.trailingTrimmed,
  });
}

/// Interface for voice activity detection
abstract class IVoiceActivityService {
  Future<List<SpeechSegment>> detectSpeech(String audioPath);
  Future<TrimResult> autoTrim(String audioPath);
  Future<bool> isSilent(String audioPath);
}


/// On-device voice activity detection service
class VoiceActivityService implements IVoiceActivityService {
  final ModelCache _modelCache;
  bool _isInitialized = false;
  
  // Trim thresholds
  static const Duration _maxLeadingSilence = Duration(milliseconds: 500);
  static const Duration _maxTrailingSilence = Duration(seconds: 1);
  static const Duration _maxInternalPause = Duration(seconds: 2);
  
  // Silence detection threshold (RMS)
  static const double _silenceThreshold = 0.01;

  VoiceActivityService({required ModelCache modelCache}) : _modelCache = modelCache;

  Future<void> _ensureInitialized() async {
    if (_isInitialized) return;
    try {
      await _modelCache.loadModel(ModelType.voiceActivityDetector);
      _isInitialized = true;
    } catch (e) {
      // Continue without model - use simple energy-based detection
      _isInitialized = true;
    }
  }

  @override
  Future<List<SpeechSegment>> detectSpeech(String audioPath) async {
    await _ensureInitialized();

    final file = File(audioPath);
    if (!await file.exists()) {
      throw ServiceError.fromCode(ErrorCode.audioFileNotFound);
    }

    try {
      final bytes = await file.readAsBytes();
      final segments = await _detectSpeechSegments(bytes);
      return segments;
    } catch (e) {
      throw ServiceError.fromCode(ErrorCode.processingFailed, e.toString());
    }
  }

  @override
  Future<TrimResult> autoTrim(String audioPath) async {
    await _ensureInitialized();

    final file = File(audioPath);
    if (!await file.exists()) {
      throw ServiceError.fromCode(ErrorCode.audioFileNotFound);
    }

    try {
      final bytes = await file.readAsBytes();
      final segments = await _detectSpeechSegments(bytes);
      
      if (segments.isEmpty) {
        // No speech detected - return original
        return TrimResult(
          trimmedPath: audioPath,
          originalDuration: await _getAudioDuration(bytes),
          trimmedDuration: Duration.zero,
          leadingTrimmed: Duration.zero,
          trailingTrimmed: Duration.zero,
        );
      }

      final originalDuration = await _getAudioDuration(bytes);
      
      // Calculate trim points
      Duration leadingTrim = segments.first.start;
      if (leadingTrim > _maxLeadingSilence) {
        leadingTrim = leadingTrim - _maxLeadingSilence;
      } else {
        leadingTrim = Duration.zero;
      }

      Duration trailingTrim = originalDuration - segments.last.end;
      if (trailingTrim > _maxTrailingSilence) {
        trailingTrim = trailingTrim - _maxTrailingSilence;
      } else {
        trailingTrim = Duration.zero;
      }

      // Trim the audio
      final trimmedBytes = await _trimAudio(
        bytes,
        leadingTrim,
        originalDuration - trailingTrim,
      );

      // Save trimmed audio
      final tempDir = await getTemporaryDirectory();
      final outputPath = '${tempDir.path}/trimmed_${DateTime.now().millisecondsSinceEpoch}.wav';
      await File(outputPath).writeAsBytes(trimmedBytes);

      return TrimResult(
        trimmedPath: outputPath,
        originalDuration: originalDuration,
        trimmedDuration: originalDuration - leadingTrim - trailingTrim,
        leadingTrimmed: leadingTrim,
        trailingTrimmed: trailingTrim,
      );
    } catch (e) {
      throw ServiceError.fromCode(ErrorCode.processingFailed, e.toString());
    }
  }


  @override
  Future<bool> isSilent(String audioPath) async {
    await _ensureInitialized();

    final file = File(audioPath);
    if (!await file.exists()) {
      throw ServiceError.fromCode(ErrorCode.audioFileNotFound);
    }

    try {
      final bytes = await file.readAsBytes();
      final rms = _calculateRms(bytes);
      return rms < _silenceThreshold;
    } catch (e) {
      return false;
    }
  }

  /// Detect speech segments using energy-based VAD
  Future<List<SpeechSegment>> _detectSpeechSegments(Uint8List bytes) async {
    final segments = <SpeechSegment>[];
    
    // Frame parameters (assuming 16kHz, 16-bit audio)
    const sampleRate = 16000;
    const frameSize = 512; // ~32ms frames
    const hopSize = 256;   // 50% overlap
    
    final samples = _bytesToSamples(bytes);
    if (samples.isEmpty) return segments;

    bool inSpeech = false;
    Duration? segmentStart;
    
    for (int i = 0; i < samples.length - frameSize; i += hopSize) {
      final frame = samples.sublist(i, i + frameSize);
      final energy = _calculateFrameEnergy(frame);
      final isSpeech = energy > _silenceThreshold;
      
      final currentTime = Duration(
        microseconds: (i * 1000000 / sampleRate).round(),
      );

      if (isSpeech && !inSpeech) {
        // Speech started
        inSpeech = true;
        segmentStart = currentTime;
      } else if (!isSpeech && inSpeech) {
        // Speech ended
        inSpeech = false;
        if (segmentStart != null) {
          segments.add(SpeechSegment(
            start: segmentStart,
            end: currentTime,
            confidence: 0.9,
          ));
        }
      }
    }

    // Handle case where speech continues to end
    if (inSpeech && segmentStart != null) {
      segments.add(SpeechSegment(
        start: segmentStart,
        end: Duration(microseconds: (samples.length * 1000000 / sampleRate).round()),
        confidence: 0.9,
      ));
    }

    // Merge segments with small gaps (< _maxInternalPause)
    return _mergeCloseSegments(segments);
  }

  /// Merge speech segments that are close together
  List<SpeechSegment> _mergeCloseSegments(List<SpeechSegment> segments) {
    if (segments.length < 2) return segments;

    final merged = <SpeechSegment>[];
    var current = segments.first;

    for (int i = 1; i < segments.length; i++) {
      final gap = segments[i].start - current.end;
      if (gap <= _maxInternalPause) {
        // Merge segments
        current = SpeechSegment(
          start: current.start,
          end: segments[i].end,
          confidence: (current.confidence + segments[i].confidence) / 2,
        );
      } else {
        merged.add(current);
        current = segments[i];
      }
    }
    merged.add(current);

    return merged;
  }

  /// Convert bytes to audio samples
  List<double> _bytesToSamples(Uint8List bytes) {
    final samples = <double>[];
    for (int i = 0; i < bytes.length - 1; i += 2) {
      final sample = (bytes[i + 1] << 8) | bytes[i];
      final signedSample = sample > 32767 ? sample - 65536 : sample;
      samples.add(signedSample / 32768.0);
    }
    return samples;
  }

  /// Calculate frame energy
  double _calculateFrameEnergy(List<double> frame) {
    double sum = 0.0;
    for (final sample in frame) {
      sum += sample * sample;
    }
    return sum / frame.length;
  }

  /// Calculate RMS of audio
  double _calculateRms(Uint8List bytes) {
    final samples = _bytesToSamples(bytes);
    if (samples.isEmpty) return 0.0;
    
    double sum = 0.0;
    for (final sample in samples) {
      sum += sample * sample;
    }
    return (sum / samples.length).abs();
  }

  /// Get audio duration from bytes
  Future<Duration> _getAudioDuration(Uint8List bytes) async {
    // Assuming 16kHz, 16-bit mono audio
    const sampleRate = 16000;
    const bytesPerSample = 2;
    final sampleCount = bytes.length ~/ bytesPerSample;
    return Duration(microseconds: (sampleCount * 1000000 / sampleRate).round());
  }

  /// Trim audio bytes
  Future<Uint8List> _trimAudio(Uint8List bytes, Duration start, Duration end) async {
    const sampleRate = 16000;
    const bytesPerSample = 2;
    
    final startByte = (start.inMicroseconds * sampleRate * bytesPerSample / 1000000).round();
    final endByte = (end.inMicroseconds * sampleRate * bytesPerSample / 1000000).round();
    
    final clampedStart = startByte.clamp(0, bytes.length);
    final clampedEnd = endByte.clamp(clampedStart, bytes.length);
    
    return Uint8List.fromList(bytes.sublist(clampedStart, clampedEnd));
  }

  void dispose() {
    _isInitialized = false;
  }
}
