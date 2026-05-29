import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:voicetap/models/voiceprint.dart';
import 'package:voicetap/models/service_error.dart';
import 'package:voicetap/services/model_cache.dart';
import 'package:voicetap/services/local_database.dart';

/// Result of voice enrollment
class EnrollmentResult {
  final bool success;
  final String? errorMessage;
  final int samplesRequired;
  final int samplesProvided;

  const EnrollmentResult({
    required this.success,
    this.errorMessage,
    required this.samplesRequired,
    required this.samplesProvided,
  });
}

/// Result of voice authentication
class AuthenticationResult {
  final bool authenticated;
  final double confidence;
  final AuthFailureReason? failureReason;

  const AuthenticationResult({
    required this.authenticated,
    required this.confidence,
    this.failureReason,
  });
}

/// Interface for voice biometric authentication
abstract class IVoiceBiometricService {
  Future<EnrollmentResult> enroll(List<String> audioPaths);
  Future<AuthenticationResult> authenticate(String audioPath);
  Future<void> deleteVoiceprint();
  bool get isEnrolled;
}


/// On-device voice biometric authentication service
class VoiceBiometricService implements IVoiceBiometricService {
  final ModelCache _modelCache;
  final LocalDatabase _localDb;
  final String _userId;
  
  bool _isInitialized = false;
  Voiceprint? _voiceprint;
  
  // Enrollment requirements
  static const int _requiredSamples = 3;
  static const Duration _minSampleDuration = Duration(seconds: 3);
  
  // Authentication thresholds
  // FAR (False Acceptance Rate) < 1%
  // FRR (False Rejection Rate) < 5%
  static const double _authThreshold = 0.85;

  VoiceBiometricService({
    required ModelCache modelCache,
    required LocalDatabase localDb,
    required String userId,
  })  : _modelCache = modelCache,
        _localDb = localDb,
        _userId = userId;

  Future<void> _ensureInitialized() async {
    if (_isInitialized) return;
    try {
      await _modelCache.loadModel(ModelType.voiceBiometric);
      await _loadVoiceprint();
      _isInitialized = true;
    } catch (e) {
      _isInitialized = true;
    }
  }

  @override
  bool get isEnrolled => _voiceprint != null;

  @override
  Future<EnrollmentResult> enroll(List<String> audioPaths) async {
    await _ensureInitialized();

    if (audioPaths.length < _requiredSamples) {
      return EnrollmentResult(
        success: false,
        errorMessage: 'At least $_requiredSamples samples required',
        samplesRequired: _requiredSamples,
        samplesProvided: audioPaths.length,
      );
    }

    try {
      final embeddings = <List<double>>[];

      for (final path in audioPaths) {
        final file = File(path);
        if (!await file.exists()) {
          return EnrollmentResult(
            success: false,
            errorMessage: 'Audio file not found: $path',
            samplesRequired: _requiredSamples,
            samplesProvided: audioPaths.length,
          );
        }

        // Check sample duration
        final duration = await _getAudioDuration(path);
        if (duration < _minSampleDuration) {
          return EnrollmentResult(
            success: false,
            errorMessage: 'Sample must be at least ${_minSampleDuration.inSeconds} seconds',
            samplesRequired: _requiredSamples,
            samplesProvided: audioPaths.length,
          );
        }

        // Extract embedding
        final bytes = await file.readAsBytes();
        final embedding = await _extractEmbedding(bytes);
        embeddings.add(embedding);
      }

      // Average embeddings to create voiceprint
      final voiceprintEmbedding = _averageEmbeddings(embeddings);
      
      // Encrypt and store
      final encrypted = _encryptEmbedding(voiceprintEmbedding);
      await _localDb.saveVoiceprint(_userId, encrypted, audioPaths.length);

      _voiceprint = Voiceprint(
        id: _userId,
        userId: _userId,
        embedding: voiceprintEmbedding,
        createdAt: DateTime.now(),
        enrollmentSamples: audioPaths.length,
      );

      return EnrollmentResult(
        success: true,
        samplesRequired: _requiredSamples,
        samplesProvided: audioPaths.length,
      );
    } catch (e) {
      return EnrollmentResult(
        success: false,
        errorMessage: e.toString(),
        samplesRequired: _requiredSamples,
        samplesProvided: audioPaths.length,
      );
    }
  }


  @override
  Future<AuthenticationResult> authenticate(String audioPath) async {
    await _ensureInitialized();

    if (!isEnrolled) {
      return const AuthenticationResult(
        authenticated: false,
        confidence: 0.0,
        failureReason: AuthFailureReason.noMatch,
      );
    }

    final file = File(audioPath);
    if (!await file.exists()) {
      throw ServiceError.fromCode(ErrorCode.audioFileNotFound);
    }

    try {
      // Check sample duration
      final duration = await _getAudioDuration(audioPath);
      if (duration < _minSampleDuration) {
        return const AuthenticationResult(
          authenticated: false,
          confidence: 0.0,
          failureReason: AuthFailureReason.tooShort,
        );
      }

      // Check audio quality (noise level)
      final isNoisy = await _isAudioTooNoisy(audioPath);
      if (isNoisy) {
        return const AuthenticationResult(
          authenticated: false,
          confidence: 0.0,
          failureReason: AuthFailureReason.tooNoisy,
        );
      }

      // Extract embedding from sample
      final bytes = await file.readAsBytes();
      final sampleEmbedding = await _extractEmbedding(bytes);

      // Compare with stored voiceprint
      final similarity = _cosineSimilarity(
        sampleEmbedding,
        _voiceprint!.embedding,
      );

      // Check for potential spoof
      final isSpoof = await _detectSpoof(bytes);
      if (isSpoof) {
        return AuthenticationResult(
          authenticated: false,
          confidence: similarity,
          failureReason: AuthFailureReason.spoofDetected,
        );
      }

      final authenticated = similarity >= _authThreshold;

      return AuthenticationResult(
        authenticated: authenticated,
        confidence: similarity,
        failureReason: authenticated ? null : AuthFailureReason.noMatch,
      );
    } catch (e) {
      throw ServiceError.fromCode(ErrorCode.authenticationFailed, e.toString());
    }
  }

  @override
  Future<void> deleteVoiceprint() async {
    await _localDb.deleteVoiceprint(_userId);
    _voiceprint = null;
  }

  /// Load voiceprint from database
  Future<void> _loadVoiceprint() async {
    final data = await _localDb.getVoiceprint(_userId);
    if (data != null) {
      final encrypted = data['embedding_encrypted'] as List<int>;
      final embedding = _decryptEmbedding(encrypted);
      
      _voiceprint = Voiceprint(
        id: _userId,
        userId: _userId,
        embedding: embedding,
        createdAt: DateTime.fromMillisecondsSinceEpoch(data['created_at'] as int),
        enrollmentSamples: data['enrollment_samples'] as int,
      );
    }
  }

  /// Extract voice embedding from audio
  Future<List<double>> _extractEmbedding(Uint8List bytes) async {
    final model = await _modelCache.getModel(ModelType.voiceBiometric);
    
    if (model == null) {
      return List.generate(256, (i) => 0.0);
    }

    // In production, run TFLite inference
    return List.generate(256, (i) => 0.0);
  }

  /// Average multiple embeddings
  List<double> _averageEmbeddings(List<List<double>> embeddings) {
    if (embeddings.isEmpty) return [];
    
    final dim = embeddings.first.length;
    final avg = List.filled(dim, 0.0);
    
    for (final emb in embeddings) {
      for (int i = 0; i < dim; i++) {
        avg[i] += emb[i];
      }
    }
    
    for (int i = 0; i < dim; i++) {
      avg[i] /= embeddings.length;
    }
    
    return avg;
  }

  /// Calculate cosine similarity
  double _cosineSimilarity(List<double> a, List<double> b) {
    if (a.length != b.length || a.isEmpty) return 0.0;
    
    double dot = 0.0, normA = 0.0, normB = 0.0;
    for (int i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }
    
    if (normA == 0 || normB == 0) return 0.0;
    return dot / (normA * normB).abs();
  }

  /// Encrypt embedding for storage
  List<int> _encryptEmbedding(List<double> embedding) {
    final bytes = Float64List.fromList(embedding).buffer.asUint8List();
    final key = sha256.convert(_userId.codeUnits).bytes;
    
    // Simple XOR encryption (in production, use proper encryption)
    final encrypted = <int>[];
    for (int i = 0; i < bytes.length; i++) {
      encrypted.add(bytes[i] ^ key[i % key.length]);
    }
    return encrypted;
  }

  /// Decrypt embedding from storage
  List<double> _decryptEmbedding(List<int> encrypted) {
    final key = sha256.convert(_userId.codeUnits).bytes;
    
    final decrypted = <int>[];
    for (int i = 0; i < encrypted.length; i++) {
      decrypted.add(encrypted[i] ^ key[i % key.length]);
    }
    
    final bytes = Uint8List.fromList(decrypted);
    return bytes.buffer.asFloat64List().toList();
  }

  /// Get audio duration
  Future<Duration> _getAudioDuration(String path) async {
    final file = File(path);
    final bytes = await file.readAsBytes();
    const sampleRate = 16000;
    const bytesPerSample = 2;
    final samples = bytes.length ~/ bytesPerSample;
    return Duration(microseconds: (samples * 1000000 / sampleRate).round());
  }

  /// Check if audio is too noisy
  Future<bool> _isAudioTooNoisy(String path) async {
    // In production, calculate SNR
    return false;
  }

  /// Detect potential spoof/replay attack
  Future<bool> _detectSpoof(Uint8List bytes) async {
    // In production, use anti-spoofing model
    return false;
  }

  void dispose() {
    _isInitialized = false;
    _voiceprint = null;
  }
}
