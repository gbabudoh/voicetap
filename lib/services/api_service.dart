import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:minio_new/minio.dart';
import 'package:minio_new/io.dart';
import 'package:uuid/uuid.dart';
import 'package:voicetap/models/tap_message.dart';
import 'package:voicetap/services/config_service.dart';

class ApiService {
  late final http.Client _client;
  Minio? _minio;

  ApiService() {
    _initializeClient();
  }
  
  void _initMinio() {
    if (_minio != null) return;
    
    try {
      final isSecure = AppConfig.minioEndpoint.startsWith('https');
      final cleanEndpoint = AppConfig.minioEndpoint
          .replaceFirst('https://', '')
          .replaceFirst('http://', '');

      _minio = Minio(
        endPoint: cleanEndpoint,
        accessKey: AppConfig.minioAccessKey,
        secretKey: AppConfig.minioSecretKey,
        useSSL: isSecure,
      );
    } catch (e) {
      print('MinIO init error: $e');
    }
  }

  void _initializeClient() {
    _client = http.Client();
  }

  Future<String?> uploadToMinio(File file, {String destDir = 'taps'}) async {
    _initMinio();
    if (_minio == null) return null;
    
    final extension = file.path.split('.').last;
    final fileName = 'tap_${const Uuid().v4()}.$extension';
    
    try {
      final exists = await _minio!.bucketExists(AppConfig.minioBucket);
      if (!exists) {
        await _minio!.makeBucket(AppConfig.minioBucket);
      }

      await _minio!.fPutObject(
        AppConfig.minioBucket,
        '$destDir/$fileName',
        file.path,
      );

      return '${AppConfig.minioEndpoint}/${AppConfig.minioBucket}/$destDir/$fileName';
    } catch (e) {
      print('Minio Upload Error: $e');
      return null;
    }
  }

  Future<bool> saveToPostgres(TapMessage message) async {
    try {
      final response = await _client.post(
        Uri.parse('${AppConfig.postgrestEndpoint}/taps'),
        headers: {
          'Content-Type': 'application/json',
          'apikey': AppConfig.postgrestApiKey,
          'Authorization': 'Bearer ${AppConfig.postgrestApiKey}',
        },
        body: message.toJson(),
      );
      return response.statusCode == 201;
    } catch (e) {
      print('Postgres Save Error: $e');
      return false;
    }
  }

  Future<void> sendNotification(String recipientId, String senderName) async {
    try {
      await _client.post(
        Uri.parse('${AppConfig.ntfyEndpoint}/voicetap_$recipientId'),
        body: 'New VoiceTap from $senderName',
        headers: {
          'Title': 'VOICETAP',
          'Priority': 'high',
          'Tags': 'loudspeaker',
        },
      );
    } catch (e) {
      print('ntfy Notification Error: $e');
    }
  }

  Future<void> broadcastTap({
    required List<String> recipientIds,
    required String senderId,
    required String senderName,
    required String text,
    required File audioFile,
  }) async {
    final audioUrl = await uploadToMinio(audioFile);
    if (audioUrl == null) return;

    for (final recipientId in recipientIds) {
      final message = TapMessage(
        id: const Uuid().v4(),
        senderId: senderId,
        senderName: senderName,
        text: text,
        audioUrl: audioUrl,
        createdAt: DateTime.now(),
        expiresAt: DateTime.now().add(const Duration(hours: 24)),
        recipientId: recipientId,
      );

      await saveToPostgres(message);
      await sendNotification(recipientId, senderName);
    }
  }
}
