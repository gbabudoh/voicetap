import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:voicetap/models/diarization_result.dart';
import 'package:voicetap/models/service_error.dart';
import 'package:voicetap/services/model_cache.dart';
import 'package:voicetap/services/local_database.dart';

/// Interface for speaker diarization
abstract class ISpeakerDiarizationService {
  Future<DiarizationResult> diarize(String audioPath);
  Future<void> registerKnownSpeaker(String userId, String audioSamplePath);
  Future<String?> identifySpeaker(String audioPath);
}

/// On-device speaker diarization service
class SpeakerDiarizationService implements ISpeakerDiarizationService {
  final ModelCache _modelCache;
  final LocalDatabase _localDb;
  bool _isInitialized = false;
  
  // Maximum speakers to identify
  static const int _maxSpeakers = 4;
  
  // Speaker colors for UI
  static const List<int> _speakerColors = [
    0xFF4CAF50, // Green
    0xFF2196F3, // Blue
    0xFFFF9800, // Orange
    0xFF9C27B0, // Purple
  ];

  // Cache of known speaker embeddings
  final Map<String, List<double>> _knownSpeakers = {};

  SpeakerDiarizationService({
    required ModelCache modelCache,
    required LocalDatabase localDb,
  })  : _modelCache = modelCache,
        _localDb = localDb;

  Future<void> _ensureInitialized() async {
    if (_isInitialized) return;
    try {
      await _modelCache.loadModel(ModelType.speakerEmbedding);
      await _loadKnownSpeakers();
      _isInitialized = true;
    } catch (e) {
      _isInitialized = true; // Continue without model
    }
  }


  @override
  Future<DiarizationResult> diarize(String audioPath) async {
    await _ensureInitialized();

    final file = File(audioPath);
    if (!await file.exists()) {
      throw ServiceError.fromCode(ErrorCode.audioFileNotFound);
    }

    try {
      final bytes = await file.readAsBytes();
      
      // Segment audio and extract embeddings
      final segments = await _segmentAndEmbed(bytes);
      
      // Cluster embeddings to identify speakers
      final clusteredSegments = await _clusterSpeakers(segments);
      
      // Try to identify known speakers
      final identifiedSegments = await _identifyKnownSpeakers(clusteredSegments);
      
      // Count unique speakers
      final speakerIds = identifiedSegments.map((s) => s.speakerId).toSet();
      
      return DiarizationResult(
        speakerCount: speakerIds.length.clamp(1, _maxSpeakers),
        segments: identifiedSegments,
      );
    } catch (e) {
      throw ServiceError.fromCode(ErrorCode.processingFailed, e.toString());
    }
  }

  @override
  Future<void> registerKnownSpeaker(String userId, String audioSamplePath) async {
    await _ensureInitialized();

    final file = File(audioSamplePath);
    if (!await file.exists()) {
      throw ServiceError.fromCode(ErrorCode.audioFileNotFound);
    }

    try {
      final bytes = await file.readAsBytes();
      final embedding = await _extractEmbedding(bytes);
      
      // Store embedding
      _knownSpeakers[userId] = embedding;
      
      // Persist to database
      await _localDb.setPreference(
        'speaker_embedding_$userId',
        embedding.join(','),
      );
    } catch (e) {
      throw ServiceError.fromCode(ErrorCode.processingFailed, e.toString());
    }
  }

  @override
  Future<String?> identifySpeaker(String audioPath) async {
    await _ensureInitialized();

    final file = File(audioPath);
    if (!await file.exists()) return null;

    try {
      final bytes = await file.readAsBytes();
      final embedding = await _extractEmbedding(bytes);
      
      // Find closest known speaker
      String? bestMatch;
      double bestSimilarity = 0.7; // Minimum threshold
      
      for (final entry in _knownSpeakers.entries) {
        final similarity = _cosineSimilarity(embedding, entry.value);
        if (similarity > bestSimilarity) {
          bestSimilarity = similarity;
          bestMatch = entry.key;
        }
      }
      
      return bestMatch;
    } catch (e) {
      return null;
    }
  }


  /// Load known speakers from database
  Future<void> _loadKnownSpeakers() async {
    // In production, load all stored speaker embeddings
    // This is a simplified implementation
  }

  /// Segment audio and extract embeddings for each segment
  Future<List<_EmbeddedSegment>> _segmentAndEmbed(Uint8List bytes) async {
    final segments = <_EmbeddedSegment>[];
    
    // Segment audio into ~2 second chunks
    const sampleRate = 16000;
    const segmentDuration = Duration(seconds: 2);
    const bytesPerSample = 2;
    final segmentBytes = segmentDuration.inMicroseconds * sampleRate * bytesPerSample ~/ 1000000;
    
    for (int i = 0; i < bytes.length; i += segmentBytes) {
      final end = (i + segmentBytes).clamp(0, bytes.length);
      final segmentData = bytes.sublist(i, end);
      
      if (segmentData.length < segmentBytes ~/ 2) continue; // Skip short segments
      
      final embedding = await _extractEmbedding(segmentData);
      final startTime = Duration(microseconds: i * 1000000 ~/ (sampleRate * bytesPerSample));
      final endTime = Duration(microseconds: end * 1000000 ~/ (sampleRate * bytesPerSample));
      
      segments.add(_EmbeddedSegment(
        start: startTime,
        end: endTime,
        embedding: embedding,
      ));
    }
    
    return segments;
  }

  /// Extract speaker embedding from audio
  Future<List<double>> _extractEmbedding(Uint8List bytes) async {
    final model = await _modelCache.getModel(ModelType.speakerEmbedding);
    
    if (model == null) {
      // Return random embedding if model not available
      return List.generate(256, (i) => (i % 10) / 10.0);
    }

    // In production, this would:
    // 1. Preprocess audio (MFCC or mel spectrogram)
    // 2. Run through speaker embedding model
    // 3. Return normalized embedding vector
    
    return List.generate(256, (i) => (i % 10) / 10.0);
  }

  /// Cluster segments by speaker
  Future<List<SpeakerSegment>> _clusterSpeakers(List<_EmbeddedSegment> segments) async {
    if (segments.isEmpty) return [];
    
    // Simple clustering: assign speakers based on embedding similarity
    final clusters = <int, List<_EmbeddedSegment>>{};
    var nextSpeakerId = 0;
    
    for (final segment in segments) {
      int? assignedSpeaker;
      double bestSimilarity = 0.7; // Threshold for same speaker
      
      // Find most similar existing cluster
      for (final entry in clusters.entries) {
        final clusterEmbedding = _averageEmbedding(entry.value);
        final similarity = _cosineSimilarity(segment.embedding, clusterEmbedding);
        
        if (similarity > bestSimilarity) {
          bestSimilarity = similarity;
          assignedSpeaker = entry.key;
        }
      }
      
      // Assign to existing cluster or create new one
      if (assignedSpeaker != null) {
        clusters[assignedSpeaker]!.add(segment);
      } else if (nextSpeakerId < _maxSpeakers) {
        clusters[nextSpeakerId] = [segment];
        nextSpeakerId++;
      } else {
        // Max speakers reached, assign to most similar
        clusters[0]!.add(segment);
      }
    }
    
    // Convert to SpeakerSegments
    final result = <SpeakerSegment>[];
    for (final entry in clusters.entries) {
      for (final segment in entry.value) {
        result.add(SpeakerSegment(
          speakerId: entry.key,
          start: segment.start,
          end: segment.end,
          colorIndex: entry.key % _speakerColors.length,
        ));
      }
    }
    
    // Sort by start time
    result.sort((a, b) => a.start.compareTo(b.start));
    return result;
  }

  /// Try to identify known speakers in segments
  Future<List<SpeakerSegment>> _identifyKnownSpeakers(List<SpeakerSegment> segments) async {
    // In production, compare segment embeddings with known speakers
    return segments;
  }

  /// Calculate average embedding for a cluster
  List<double> _averageEmbedding(List<_EmbeddedSegment> segments) {
    if (segments.isEmpty) return [];
    
    final dim = segments.first.embedding.length;
    final avg = List.filled(dim, 0.0);
    
    for (final segment in segments) {
      for (int i = 0; i < dim; i++) {
        avg[i] += segment.embedding[i];
      }
    }
    
    for (int i = 0; i < dim; i++) {
      avg[i] /= segments.length;
    }
    
    return avg;
  }

  /// Calculate cosine similarity between two embeddings
  double _cosineSimilarity(List<double> a, List<double> b) {
    if (a.length != b.length || a.isEmpty) return 0.0;
    
    double dotProduct = 0.0;
    double normA = 0.0;
    double normB = 0.0;
    
    for (int i = 0; i < a.length; i++) {
      dotProduct += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }
    
    if (normA == 0 || normB == 0) return 0.0;
    return dotProduct / (normA * normB).abs();
  }

  void dispose() {
    _isInitialized = false;
    _knownSpeakers.clear();
  }
}

/// Internal class for embedded audio segment
class _EmbeddedSegment {
  final Duration start;
  final Duration end;
  final List<double> embedding;

  _EmbeddedSegment({
    required this.start,
    required this.end,
    required this.embedding,
  });
}
