import 'dart:async';
import 'dart:io';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:voicetap/models/keyword_match.dart';
import 'package:voicetap/models/service_error.dart';
import 'package:voicetap/services/model_cache.dart';
import 'package:voicetap/services/local_database.dart';

/// Interface for keyword spotting
abstract class IKeywordSpottingService {
  Future<void> setKeywords(List<String> keywords);
  Future<List<KeywordMatch>> detectKeywords(String audioPath);
  Future<void> setSensitivity(KeywordSensitivity sensitivity);
}

/// On-device keyword spotting service
class KeywordSpottingService implements IKeywordSpottingService {
  final ModelCache _modelCache;
  final LocalDatabase _localDb;
  final FlutterLocalNotificationsPlugin _notifications;
  
  bool _isInitialized = false;
  List<String> _keywords = [];
  KeywordSensitivity _sensitivity = KeywordSensitivity.normal;
  
  // Maximum keywords allowed
  static const int _maxKeywords = 10;
  // Maximum detection time
  static const Duration _maxDetectionTime = Duration(seconds: 1);

  KeywordSpottingService({
    required ModelCache modelCache,
    required LocalDatabase localDb,
    FlutterLocalNotificationsPlugin? notifications,
  })  : _modelCache = modelCache,
        _localDb = localDb,
        _notifications = notifications ?? FlutterLocalNotificationsPlugin();

  Future<void> _ensureInitialized() async {
    if (_isInitialized) return;
    try {
      await _modelCache.loadModel(ModelType.keywordSpotter);
      await _loadSavedKeywords();
      _isInitialized = true;
    } catch (e) {
      _isInitialized = true;
    }
  }


  @override
  Future<void> setKeywords(List<String> keywords) async {
    if (keywords.length > _maxKeywords) {
      throw ServiceError.fromCode(
        ErrorCode.processingFailed,
        'Maximum $_maxKeywords keywords allowed',
      );
    }

    _keywords = keywords.map((k) => k.toLowerCase().trim()).toList();
    
    // Save to database
    for (final keyword in _keywords) {
      await _localDb.addKeyword(keyword, sensitivity: _sensitivity.name);
    }
  }

  @override
  Future<List<KeywordMatch>> detectKeywords(String audioPath) async {
    await _ensureInitialized();

    if (_keywords.isEmpty) return [];

    final file = File(audioPath);
    if (!await file.exists()) {
      throw ServiceError.fromCode(ErrorCode.audioFileNotFound);
    }

    final startTime = DateTime.now();
    final matches = <KeywordMatch>[];

    try {
      // First, transcribe the audio
      final transcription = await _transcribeForKeywords(audioPath);
      
      // Search for keywords in transcription
      for (final keyword in _keywords) {
        final keywordMatches = _findKeywordInText(
          transcription.text,
          keyword,
          transcription.wordTimings,
        );
        matches.addAll(keywordMatches);
      }

      // Check detection time
      final elapsed = DateTime.now().difference(startTime);
      if (elapsed > _maxDetectionTime) {
        print('Warning: Keyword detection took ${elapsed.inMilliseconds}ms');
      }

      // Send notifications for matches
      if (matches.isNotEmpty) {
        await _sendKeywordNotification(matches);
      }

      return matches;
    } catch (e) {
      throw ServiceError.fromCode(ErrorCode.processingFailed, e.toString());
    }
  }

  @override
  Future<void> setSensitivity(KeywordSensitivity sensitivity) async {
    _sensitivity = sensitivity;
    
    // Update all keywords with new sensitivity
    for (final keyword in _keywords) {
      await _localDb.updateKeywordSensitivity(keyword, sensitivity.name);
    }
  }

  /// Get current keywords
  List<String> get keywords => List.unmodifiable(_keywords);

  /// Get current sensitivity
  KeywordSensitivity get sensitivity => _sensitivity;

  /// Load saved keywords from database
  Future<void> _loadSavedKeywords() async {
    final saved = await _localDb.getKeywords();
    _keywords = saved.map((k) => k['keyword'] as String).toList();
    
    if (saved.isNotEmpty) {
      final sensitivityStr = saved.first['sensitivity'] as String?;
      if (sensitivityStr != null) {
        _sensitivity = KeywordSensitivity.fromString(sensitivityStr);
      }
    }
  }


  /// Transcribe audio for keyword detection
  Future<_TranscriptionForKeywords> _transcribeForKeywords(String audioPath) async {
    // In production, use SpeechToTextService
    // This is a simplified placeholder
    return _TranscriptionForKeywords(
      text: '',
      wordTimings: [],
    );
  }

  /// Find keyword matches in transcribed text
  List<KeywordMatch> _findKeywordInText(
    String text,
    String keyword,
    List<_WordTiming> wordTimings,
  ) {
    final matches = <KeywordMatch>[];
    final lowerText = text.toLowerCase();
    final lowerKeyword = keyword.toLowerCase();
    
    int index = 0;
    while ((index = lowerText.indexOf(lowerKeyword, index)) != -1) {
      // Find the word timing for this position
      Duration timestamp = Duration.zero;
      for (final timing in wordTimings) {
        if (timing.startIndex <= index && timing.endIndex >= index) {
          timestamp = timing.time;
          break;
        }
      }

      final isFuzzy = _sensitivity == KeywordSensitivity.fuzzy;
      final confidence = _calculateMatchConfidence(
        text.substring(index, index + keyword.length),
        keyword,
      );

      if (confidence >= _getConfidenceThreshold()) {
        matches.add(KeywordMatch(
          keyword: keyword,
          timestamp: timestamp,
          confidence: confidence,
          isFuzzyMatch: isFuzzy,
        ));
      }

      index += keyword.length;
    }

    return matches;
  }

  /// Calculate match confidence
  double _calculateMatchConfidence(String found, String keyword) {
    if (found.toLowerCase() == keyword.toLowerCase()) {
      return 1.0;
    }
    
    // Calculate Levenshtein distance for fuzzy matching
    final distance = _levenshteinDistance(found.toLowerCase(), keyword.toLowerCase());
    final maxLen = found.length > keyword.length ? found.length : keyword.length;
    return 1.0 - (distance / maxLen);
  }

  /// Get confidence threshold based on sensitivity
  double _getConfidenceThreshold() {
    switch (_sensitivity) {
      case KeywordSensitivity.strict:
        return 1.0;
      case KeywordSensitivity.normal:
        return 0.8;
      case KeywordSensitivity.fuzzy:
        return 0.6;
    }
  }

  /// Calculate Levenshtein distance
  int _levenshteinDistance(String s1, String s2) {
    if (s1 == s2) return 0;
    if (s1.isEmpty) return s2.length;
    if (s2.isEmpty) return s1.length;

    List<int> v0 = List.generate(s2.length + 1, (i) => i);
    List<int> v1 = List.filled(s2.length + 1, 0);

    for (int i = 0; i < s1.length; i++) {
      v1[0] = i + 1;
      for (int j = 0; j < s2.length; j++) {
        final cost = s1[i] == s2[j] ? 0 : 1;
        v1[j + 1] = [v1[j] + 1, v0[j + 1] + 1, v0[j] + cost].reduce((a, b) => a < b ? a : b);
      }
      final temp = v0;
      v0 = v1;
      v1 = temp;
    }

    return v0[s2.length];
  }

  /// Send notification for keyword matches
  Future<void> _sendKeywordNotification(List<KeywordMatch> matches) async {
    final keywords = matches.map((m) => m.keyword).toSet().join(', ');
    
    const androidDetails = AndroidNotificationDetails(
      'keyword_alerts',
      'Keyword Alerts',
      channelDescription: 'Notifications for detected keywords',
      importance: Importance.high,
      priority: Priority.high,
    );
    
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notifications.show(
      DateTime.now().millisecondsSinceEpoch % 100000,
      'Keyword Detected',
      'Found: $keywords',
      details,
    );
  }

  void dispose() {
    _isInitialized = false;
    _keywords.clear();
  }
}

/// Internal transcription result for keyword detection
class _TranscriptionForKeywords {
  final String text;
  final List<_WordTiming> wordTimings;

  _TranscriptionForKeywords({required this.text, required this.wordTimings});
}

/// Internal word timing for keyword detection
class _WordTiming {
  final int startIndex;
  final int endIndex;
  final Duration time;

  _WordTiming({required this.startIndex, required this.endIndex, required this.time});
}
