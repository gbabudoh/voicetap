import 'dart:async';
import 'dart:io';
import 'package:uuid/uuid.dart';
import 'package:voicetap/models/tap_message.dart';
import 'package:voicetap/services/api_client.dart';
import 'package:voicetap/services/config_service.dart';

class TapService {
  final ApiClient _api = ApiClient();
  final _tapsController = StreamController<List<TapMessage>>.broadcast();
  
  List<TapMessage> _cachedTaps = [];
  Timer? _refreshTimer;

  TapService() {
    // Auto-refresh taps every 30 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      refreshTaps();
    });
  }

  Stream<List<TapMessage>> getTaps() async* {
    yield _cachedTaps;
    yield* _tapsController.stream;
  }

  Future<void> refreshTaps() async {
    if (!AppConfig.useBackendApi) {
      return;
    }
    
    try {
      final response = await _api.get('/taps');
      final tapsJson = response['taps'] as List;
      
      _cachedTaps = tapsJson.map((json) => TapMessage(
        id: json['id'],
        senderId: json['sender_id'],
        senderName: json['sender_name'],
        text: json['text'],
        audioUrl: json['audio_url'],
        createdAt: DateTime.parse(json['created_at']),
        expiresAt: DateTime.parse(json['expires_at']),
        isRead: json['is_read'] ?? false,
      )).toList();
      
      _tapsController.add(_cachedTaps);
    } catch (e) {
      print('Refresh taps error: $e');
    }
  }

  Future<TapMessage?> sendTap({
    required String recipientId,
    required String text,
    required File audioFile,
    int expiresHours = 24,
  }) async {
    if (!AppConfig.useBackendApi) {
      // Mock mode - create local tap
      final tap = TapMessage(
        id: const Uuid().v4(),
        senderId: 'local_user',
        senderName: 'You',
        text: text,
        audioUrl: audioFile.path,
        createdAt: DateTime.now(),
        expiresAt: DateTime.now().add(Duration(hours: expiresHours)),
      );
      _cachedTaps.insert(0, tap);
      _tapsController.add(_cachedTaps);
      return tap;
    }
    
    try {
      final response = await _api.postMultipart(
        '/taps',
        fields: {
          'recipient_id': recipientId,
          'text': text,
          'expires_hours': expiresHours.toString(),
        },
        file: audioFile,
        fileField: 'audio',
      );
      
      final tap = TapMessage(
        id: response['id'],
        senderId: response['sender_id'],
        senderName: response['sender_name'],
        text: response['text'],
        audioUrl: response['audio_url'],
        createdAt: DateTime.parse(response['created_at']),
        expiresAt: DateTime.parse(response['expires_at']),
        isRead: response['is_read'] ?? false,
      );
      
      return tap;
    } on ApiException catch (e) {
      if (e.isRateLimited) {
        throw TapLimitException('Daily tap limit reached. Upgrade to premium for unlimited taps.');
      }
      rethrow;
    } catch (e) {
      print('Send tap error: $e');
      return null;
    }
  }

  Future<void> markAsRead(String tapId) async {
    if (!AppConfig.useBackendApi) {
      // Mock mode
      final index = _cachedTaps.indexWhere((t) => t.id == tapId);
      if (index != -1) {
        final old = _cachedTaps[index];
        _cachedTaps[index] = TapMessage(
          id: old.id,
          senderId: old.senderId,
          senderName: old.senderName,
          text: old.text,
          audioUrl: old.audioUrl,
          createdAt: old.createdAt,
          expiresAt: old.expiresAt,
          isRead: true,
        );
        _tapsController.add(_cachedTaps);
      }
      return;
    }
    
    try {
      await _api.post('/taps/$tapId/read', {});
      
      // Update local cache
      final index = _cachedTaps.indexWhere((t) => t.id == tapId);
      if (index != -1) {
        final old = _cachedTaps[index];
        _cachedTaps[index] = TapMessage(
          id: old.id,
          senderId: old.senderId,
          senderName: old.senderName,
          text: old.text,
          audioUrl: old.audioUrl,
          createdAt: old.createdAt,
          expiresAt: old.expiresAt,
          isRead: true,
        );
        _tapsController.add(_cachedTaps);
      }
    } catch (e) {
      print('Mark as read error: $e');
    }
  }

  Future<void> deleteTap(String tapId) async {
    if (!AppConfig.useBackendApi) {
      _cachedTaps.removeWhere((t) => t.id == tapId);
      _tapsController.add(_cachedTaps);
      return;
    }
    
    try {
      await _api.delete('/taps/$tapId');
      _cachedTaps.removeWhere((t) => t.id == tapId);
      _tapsController.add(_cachedTaps);
    } catch (e) {
      print('Delete tap error: $e');
    }
  }

  void dispose() {
    _refreshTimer?.cancel();
    _tapsController.close();
  }
}

class TapLimitException implements Exception {
  final String message;
  TapLimitException(this.message);
  
  @override
  String toString() => message;
}
