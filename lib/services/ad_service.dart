import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:voicetap/models/voice_ad.dart';
import 'package:voicetap/models/service_error.dart';
import 'package:voicetap/services/local_database.dart';

/// Context for ad targeting
class AdContext {
  final String? language;
  final String? location;
  final List<String>? channelInterests;
  final int? userAge;

  const AdContext({
    this.language,
    this.location,
    this.channelInterests,
    this.userAge,
  });

  Map<String, dynamic> toJson() => {
    if (language != null) 'language': language,
    if (location != null) 'location': location,
    if (channelInterests != null) 'channelInterests': channelInterests,
    if (userAge != null) 'userAge': userAge,
  };
}

/// Interface for ad delivery operations
abstract class IAdService {
  Future<VoiceAd?> getNextAd(AdContext context);
  Future<void> recordImpression(String adId, Duration listenDuration);
  Future<void> recordSkip(String adId, Duration skipTime);
  Future<void> cacheAds(int count);
  Future<List<VoiceAd>> getCachedAds();
  bool shouldShowAd(int tapPlayCount);
}


/// Service for managing voice ad delivery
class AdService implements IAdService {
  static const String _baseUrl = 'https://api.voicetap.app/v1';
  static const int _adFrequency = 5; // Show ad every 5th tap for free users
  static const int _maxCachedAds = 5;
  static const int _dailyFrequencyCap = 3; // Max 3 impressions per ad per day
  static const Duration _minImpressionDuration = Duration(seconds: 3);
  static const Duration _skipButtonDelay = Duration(seconds: 5);
  
  final LocalDatabase _localDb;
  final String _userId;
  final String? _authToken;
  final bool _isPremium;

  AdService({
    required LocalDatabase localDb,
    required String userId,
    String? authToken,
    bool isPremium = false,
  })  : _localDb = localDb,
        _userId = userId,
        _authToken = authToken,
        _isPremium = isPremium;

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (_authToken != null) 'Authorization': 'Bearer $_authToken',
  };

  @override
  bool shouldShowAd(int tapPlayCount) {
    // Premium users never see ads
    if (_isPremium) return false;
    
    // Show ad every 5th tap (5, 10, 15, etc.)
    return tapPlayCount > 0 && tapPlayCount % _adFrequency == 0;
  }

  @override
  Future<VoiceAd?> getNextAd(AdContext context) async {
    // Premium users don't get ads
    if (_isPremium) return null;

    // Try cached ads first
    final cached = await getCachedAds();
    for (final ad in cached) {
      // Check frequency cap
      final impressions = await _localDb.getAdImpressionCountToday(ad.id, _userId);
      if (impressions < _dailyFrequencyCap) {
        return ad;
      }
    }

    // Fetch from server if no cached ads available
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/ads/next'),
        headers: _headers,
        body: jsonEncode({
          'userId': _userId,
          'context': context.toJson(),
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data != null) {
          return VoiceAd.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      // Return cached ad if network fails
      return cached.isNotEmpty ? cached.first : null;
    }
  }


  @override
  Future<void> recordImpression(String adId, Duration listenDuration) async {
    // Only record impression if listened for at least 3 seconds
    if (listenDuration < _minImpressionDuration) return;

    // Record locally
    await _localDb.recordAdImpression(
      adId: adId,
      userId: _userId,
      listenDuration: listenDuration.inMilliseconds,
    );

    // Update cached ad impression count
    await _localDb.updateAdImpression(adId);

    // Send to server
    try {
      await http.post(
        Uri.parse('$_baseUrl/ads/$adId/impression'),
        headers: _headers,
        body: jsonEncode({
          'userId': _userId,
          'listenDuration': listenDuration.inMilliseconds,
        }),
      );
    } catch (e) {
      // Silently fail - impression is recorded locally
    }
  }

  @override
  Future<void> recordSkip(String adId, Duration skipTime) async {
    // Record locally
    await _localDb.recordAdImpression(
      adId: adId,
      userId: _userId,
      listenDuration: skipTime.inMilliseconds,
      wasSkipped: true,
      skipTime: skipTime.inMilliseconds,
    );

    // Send to server
    try {
      await http.post(
        Uri.parse('$_baseUrl/ads/$adId/skip'),
        headers: _headers,
        body: jsonEncode({
          'userId': _userId,
          'skipTime': skipTime.inMilliseconds,
        }),
      );
    } catch (e) {
      // Silently fail
    }
  }

  @override
  Future<void> cacheAds(int count) async {
    final currentCount = await _localDb.getCachedAdCount();
    if (currentCount >= _maxCachedAds) return;

    final toFetch = (_maxCachedAds - currentCount).clamp(0, count);
    if (toFetch == 0) return;

    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/ads/batch?count=$toFetch&userId=$_userId'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        for (final adJson in data) {
          final ad = VoiceAd.fromJson(adJson);
          await _localDb.cacheAd({
            'id': ad.id,
            'ad_json': jsonEncode(ad.toJson()),
            'audio_path': ad.audioUrl,
          });
        }
        
        // Enforce max cache limit
        await _localDb.enforceMaxCachedAds(_maxCachedAds);
      }
    } catch (e) {
      // Silently fail
    }
  }

  @override
  Future<List<VoiceAd>> getCachedAds() async {
    final cached = await _localDb.getCachedAds(limit: _maxCachedAds);
    return cached.map((row) {
      final json = jsonDecode(row['ad_json'] as String);
      return VoiceAd.fromJson(json);
    }).toList();
  }

  /// Check if skip button should be shown
  bool canSkipAd(Duration playedDuration) {
    return playedDuration >= _skipButtonDelay;
  }

  /// Get the delay before skip button appears
  Duration get skipButtonDelay => _skipButtonDelay;

  /// Get the minimum duration for an impression to count
  Duration get minImpressionDuration => _minImpressionDuration;
}
