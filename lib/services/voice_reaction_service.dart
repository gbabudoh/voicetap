import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';
import 'package:voicetap/models/voice_reaction.dart';
import 'package:voicetap/models/tap_message.dart';
import 'package:voicetap/services/api_client.dart';
import 'package:voicetap/services/config_service.dart';
import 'package:voicetap/services/local_database.dart';

/// Service for managing voice reactions on taps
/// 
/// Supports:
/// - Preset reaction sounds (laugh, applause, gasp, aww, hmm)
/// - Custom voice recordings (max 5 seconds)
/// - One reaction per user per tap (replacement policy)
class VoiceReactionService extends ChangeNotifier {
  final ApiClient _api = ApiClient();
  final LocalDatabase _db;
  final AudioRecorder _recorder = AudioRecorder();
  
  static const int maxCustomDurationMs = 5000;
  static const int maxCustomDurationSeconds = 5;
  
  bool _isRecording = false;
  DateTime? _recordingStartTime;
  Timer? _recordingTimer;
  String? _currentRecordingPath;
  
  // Cache of reactions by tap ID
  final Map<String, List<VoiceReaction>> _reactionsCache = {};
  
  // Stream controllers for real-time updates
  final _reactionUpdatesController = StreamController<ReactionUpdate>.broadcast();

  VoiceReactionService(this._db);

  bool get isRecording => _isRecording;
  
  Duration get recordingDuration {
    if (_recordingStartTime == null) return Duration.zero;
    return DateTime.now().difference(_recordingStartTime!);
  }

  Stream<ReactionUpdate> get reactionUpdates => _reactionUpdatesController.stream;

  /// Get reactions for a specific tap
  Future<List<VoiceReaction>> getReactions(String tapId) async {
    // Check cache first
    if (_reactionsCache.containsKey(tapId)) {
      return _reactionsCache[tapId]!;
    }
    
    if (!AppConfig.useBackendApi) {
      // Load from local database in mock mode
      final reactions = await _db.getReactionsForTap(tapId);
      _reactionsCache[tapId] = reactions;
      return reactions;
    }
    
    try {
      final response = await _api.get('/taps/$tapId/reactions');
      final reactionsJson = response['reactions'] as List;
      final reactions = reactionsJson
          .map((json) => VoiceReaction.fromJson(json))
          .toList();
      
      _reactionsCache[tapId] = reactions;
      return reactions;
    } catch (e) {
      debugPrint('Get reactions error: $e');
      return [];
    }
  }

  /// Send a preset reaction to a tap
  Future<VoiceReaction?> sendPresetReaction({
    required String tapId,
    required ReactionType type,
    required String senderId,
    required String senderName,
  }) async {
    if (type == ReactionType.custom) {
      throw ArgumentError('Use sendCustomReaction for custom reactions');
    }
    
    final reaction = VoiceReaction(
      id: const Uuid().v4(),
      tapId: tapId,
      senderId: senderId,
      senderName: senderName,
      type: type,
      audioUrl: _getPresetAudioUrl(type),
      createdAt: DateTime.now(),
    );
    
    return _sendReaction(reaction);
  }

  /// Start recording a custom voice reaction
  Future<bool> startCustomRecording() async {
    if (_isRecording) return false;
    
    try {
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) return false;
      
      final tempDir = await getTemporaryDirectory();
      _currentRecordingPath = '${tempDir.path}/reaction_${const Uuid().v4()}.m4a';
      
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 44100,
        ),
        path: _currentRecordingPath!,
      );
      
      _isRecording = true;
      _recordingStartTime = DateTime.now();
      
      // Auto-stop after max duration
      _recordingTimer = Timer(
        const Duration(seconds: maxCustomDurationSeconds),
        () => stopCustomRecording(),
      );
      
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Start recording error: $e');
      return false;
    }
  }

  /// Stop recording and return the audio file path
  Future<String?> stopCustomRecording() async {
    if (!_isRecording) return null;
    
    _recordingTimer?.cancel();
    _recordingTimer = null;
    
    try {
      final path = await _recorder.stop();
      _isRecording = false;
      _recordingStartTime = null;
      notifyListeners();
      return path;
    } catch (e) {
      debugPrint('Stop recording error: $e');
      _isRecording = false;
      _recordingStartTime = null;
      notifyListeners();
      return null;
    }
  }

  /// Cancel the current recording
  Future<void> cancelRecording() async {
    if (!_isRecording) return;
    
    _recordingTimer?.cancel();
    _recordingTimer = null;
    
    try {
      await _recorder.stop();
      
      // Delete the partial recording
      if (_currentRecordingPath != null) {
        final file = File(_currentRecordingPath!);
        if (await file.exists()) {
          await file.delete();
        }
      }
    } catch (e) {
      debugPrint('Cancel recording error: $e');
    } finally {
      _isRecording = false;
      _recordingStartTime = null;
      _currentRecordingPath = null;
      notifyListeners();
    }
  }

  /// Send a custom voice reaction with recorded audio
  Future<VoiceReaction?> sendCustomReaction({
    required String tapId,
    required File audioFile,
    required String senderId,
    required String senderName,
  }) async {
    // Validate duration
    final duration = await _getAudioDuration(audioFile);
    if (duration.inMilliseconds > maxCustomDurationMs) {
      throw ReactionDurationException(
        'Custom reaction must be ${maxCustomDurationSeconds} seconds or less',
      );
    }
    
    final reaction = VoiceReaction(
      id: const Uuid().v4(),
      tapId: tapId,
      senderId: senderId,
      senderName: senderName,
      type: ReactionType.custom,
      audioUrl: audioFile.path,
      createdAt: DateTime.now(),
    );
    
    return _sendReaction(reaction, audioFile: audioFile);
  }

  /// Internal method to send a reaction (handles replacement logic)
  Future<VoiceReaction?> _sendReaction(
    VoiceReaction reaction, {
    File? audioFile,
  }) async {
    // Check for existing reaction from this user on this tap
    final existingReactions = await getReactions(reaction.tapId);
    final existingIndex = existingReactions.indexWhere(
      (r) => r.senderId == reaction.senderId,
    );
    
    if (!AppConfig.useBackendApi) {
      // Mock mode - store locally
      if (existingIndex != -1) {
        // Replace existing reaction
        existingReactions[existingIndex] = reaction;
      } else {
        existingReactions.add(reaction);
      }
      
      _reactionsCache[reaction.tapId] = existingReactions;
      await _db.saveReaction(reaction);
      
      _reactionUpdatesController.add(ReactionUpdate(
        tapId: reaction.tapId,
        reaction: reaction,
        isReplacement: existingIndex != -1,
      ));
      
      notifyListeners();
      return reaction;
    }
    
    try {
      Map<String, dynamic> response;
      
      if (audioFile != null) {
        // Upload custom audio
        response = await _api.postMultipart(
          '/taps/${reaction.tapId}/reactions',
          fields: {
            'type': reaction.type.name,
          },
          file: audioFile,
          fileField: 'audio',
        );
      } else {
        // Preset reaction
        response = await _api.post('/taps/${reaction.tapId}/reactions', {
          'type': reaction.type.name,
        });
      }
      
      final savedReaction = VoiceReaction.fromJson(response);
      
      // Update cache
      if (existingIndex != -1) {
        existingReactions[existingIndex] = savedReaction;
      } else {
        existingReactions.add(savedReaction);
      }
      _reactionsCache[reaction.tapId] = existingReactions;
      
      _reactionUpdatesController.add(ReactionUpdate(
        tapId: reaction.tapId,
        reaction: savedReaction,
        isReplacement: existingIndex != -1,
      ));
      
      notifyListeners();
      return savedReaction;
    } catch (e) {
      debugPrint('Send reaction error: $e');
      return null;
    }
  }

  /// Delete a reaction
  Future<bool> deleteReaction(String tapId, String reactionId) async {
    if (!AppConfig.useBackendApi) {
      // Mock mode
      final reactions = _reactionsCache[tapId] ?? [];
      reactions.removeWhere((r) => r.id == reactionId);
      _reactionsCache[tapId] = reactions;
      await _db.deleteReaction(reactionId);
      notifyListeners();
      return true;
    }
    
    try {
      await _api.delete('/taps/$tapId/reactions/$reactionId');
      
      final reactions = _reactionsCache[tapId] ?? [];
      reactions.removeWhere((r) => r.id == reactionId);
      _reactionsCache[tapId] = reactions;
      
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Delete reaction error: $e');
      return false;
    }
  }

  /// Get the user's reaction on a specific tap (if any)
  Future<VoiceReaction?> getUserReaction(String tapId, String userId) async {
    final reactions = await getReactions(tapId);
    try {
      return reactions.firstWhere((r) => r.senderId == userId);
    } catch (_) {
      return null;
    }
  }

  /// Add a reaction to a tap message and return updated tap
  TapMessage addReactionToTap(TapMessage tap, VoiceReaction reaction) {
    final reactions = List<VoiceReaction>.from(tap.reactions);
    
    // Check for existing reaction from same user
    final existingIndex = reactions.indexWhere(
      (r) => r.senderId == reaction.senderId,
    );
    
    if (existingIndex != -1) {
      reactions[existingIndex] = reaction;
    } else {
      reactions.add(reaction);
    }
    
    return tap.copyWith(reactions: reactions);
  }

  /// Get preset audio URL for a reaction type
  String _getPresetAudioUrl(ReactionType type) {
    // In production, these would be hosted audio files
    // For now, return asset paths
    return 'assets/audio/reactions/${type.name}.mp3';
  }

  /// Get audio duration (simplified - in production use audio metadata)
  Future<Duration> _getAudioDuration(File file) async {
    // In a real implementation, we'd use an audio library to get actual duration
    // For now, estimate based on file size (rough approximation)
    final bytes = await file.length();
    // Assuming ~16KB per second for compressed audio
    final seconds = bytes / 16000;
    return Duration(milliseconds: (seconds * 1000).round());
  }

  /// Clear cache for a specific tap
  void clearCache(String tapId) {
    _reactionsCache.remove(tapId);
  }

  /// Clear all cached reactions
  void clearAllCache() {
    _reactionsCache.clear();
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _recorder.dispose();
    _reactionUpdatesController.close();
    super.dispose();
  }
}

/// Represents an update to reactions
class ReactionUpdate {
  final String tapId;
  final VoiceReaction reaction;
  final bool isReplacement;

  ReactionUpdate({
    required this.tapId,
    required this.reaction,
    this.isReplacement = false,
  });
}

/// Exception for reaction duration violations
class ReactionDurationException implements Exception {
  final String message;
  ReactionDurationException(this.message);
  
  @override
  String toString() => message;
}
