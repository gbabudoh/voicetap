import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:minio_new/minio.dart';
import 'package:minio_new/io.dart';
import 'package:uuid/uuid.dart';
import 'package:voicetap/models/tap_message.dart';
import 'package:voicetap/services/config_service.dart';

class ApiService {
  late final http.Client _client;
  late final Minio _minio;

  ApiService() {
    _initializeClient();
    
    // Determine if we should use SSL based on the endpoint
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
    
    if (isSecure && RegExp(r'^\d+\.\d+\.\d+\.\d+$').hasMatch(cleanEndpoint)) {
      print('WARNING: Minio endpoint is an IP address with HTTPS. This often causes "TLSV1_ALERT_UNRECOGNIZED_NAME" (SNI error). Consider using a domain name.');
    }
  }

  void _initializeClient() {
    _client = http.Client();
  }

  /// Uploads a voice file to Minio
  Future<String?> uploadToMinio(File file, {String destDir = 'taps'}) async {
    final extension = file.path.split('.').last;
    final fileName = 'tap_${const Uuid().v4()}.$extension';
    
    try {
      // Ensure bucket exists (optional, could be done once at startup)
      final exists = await _minio.bucketExists(AppConfig.minioBucket);
      if (!exists) {
        await _minio.makeBucket(AppConfig.minioBucket);
      }

      await _minio.fPutObject(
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

  /// Saves Tap metadata to PostgreSQL (via PostgREST)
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

  /// Sends a push notification via ntfy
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

  /// Complex method to send a Tap to multiple recipients
  Future<void> broadcastTap({
    required List<String> recipientIds,
    required String senderId,
    required String senderName,
    required String text,
    required File audioFile,
  }) async {
    // 1. Upload file once
    final audioUrl = await uploadToMinio(audioFile);
    if (audioUrl == null) return;

    // 2. Send to each recipient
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
