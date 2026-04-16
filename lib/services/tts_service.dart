import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:voicetap/services/config_service.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class TTSService {
  final FlutterTts _flutterTts = FlutterTts();
  bool _isInitialized = false;
  bool _isSynthesizing = false;

  TTSService() {
    _init();
  }

  Future<void> _init() async {
    try {
      await _flutterTts.setLanguage("en-US");
      await _flutterTts.setSpeechRate(0.5);
      await _flutterTts.setVolume(1.0);
      await _flutterTts.setPitch(1.0);

      if (Platform.isAndroid) {
        await _flutterTts.awaitSpeakCompletion(true);
      } else if (Platform.isIOS) {
        await _flutterTts.setSharedInstance(true);
        await _flutterTts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
            IosTextToSpeechAudioCategoryOptions.mixWithOthers,
          ],
          IosTextToSpeechAudioMode.defaultMode,
        );
      }
      
      _isInitialized = true;
      print('TTS initialized successfully');
    } catch (e) {
      print('TTS initialization error: $e');
    }
  }

  /// Speaks the given text on-device.
  Future<void> speak(String text) async {
    if (!_isInitialized) {
      await _init();
    }
    await _flutterTts.speak(text);
  }

  /// Synthesizes the given text to a local file and returns the file path.
  Future<String?> synthesizeToFile(String text, {String? speakerWav}) async {
    if (AppConfig.useSelfHosted) {
      return await _synthesizeRemote(text, speakerWav: speakerWav);
    }
    
    // iOS doesn't support synthesizeToFile reliably, use alternative approach
    if (Platform.isIOS) {
      return await _synthesizeToFileIOS(text);
    }
    
    // Prevent concurrent synthesis
    if (_isSynthesizing) {
      print('TTS: Already synthesizing, waiting...');
      await Future.delayed(const Duration(milliseconds: 500));
      if (_isSynthesizing) {
        print('TTS: Still busy, aborting');
        return null;
      }
    }
    
    _isSynthesizing = true;
    
    try {
      if (!_isInitialized) {
        await _init();
      }
      
      // Stop any ongoing TTS
      await _flutterTts.stop();
      await Future.delayed(const Duration(milliseconds: 100));
      
      final Directory tempDir = await getTemporaryDirectory();
      
      // Use timestamp-based filename to avoid conflicts
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final String filePath = '${tempDir.path}/tts_$timestamp.wav';
      
      // Clean up old TTS files
      try {
        final dir = Directory(tempDir.path);
        await for (var entity in dir.list()) {
          if (entity is File && entity.path.contains('tts_')) {
            final age = DateTime.now().millisecondsSinceEpoch - 
                        await entity.lastModified().then((d) => d.millisecondsSinceEpoch);
            if (age > 60000) { // Delete files older than 1 minute
              try {
                await entity.delete();
              } catch (_) {}
            }
          }
        }
      } catch (e) {
        print('TTS: Error cleaning old files: $e');
      }
      
      print('TTS: Starting synthesis to: $filePath');
      
      // Pass the FULL path to synthesizeToFile
      final result = await _flutterTts.synthesizeToFile(text, filePath);
      print('TTS: synthesizeToFile returned: $result');
      
      if (result != 1) {
        print('TTS: synthesizeToFile failed with result: $result');
        return null;
      }
      
      // Poll for file existence with timeout
      final file = File(filePath);
      final startTime = DateTime.now();
      const maxWaitTime = Duration(seconds: 10);
      const pollInterval = Duration(milliseconds: 200);
      
      while (DateTime.now().difference(startTime) < maxWaitTime) {
        if (await file.exists()) {
          final fileSize = await file.length();
          if (fileSize > 0) {
            print('TTS: File created successfully: $filePath (${fileSize} bytes)');
            return filePath;
          }
        }
        await Future.delayed(pollInterval);
      }
      
      print('TTS: Timeout - File not created within ${maxWaitTime.inSeconds} seconds');
      return null;
      
    } catch (e) {
      print('TTS: Error: $e');
      return null;
    } finally {
      _isSynthesizing = false;
    }
  }

  /// iOS-specific implementation using AVSpeechSynthesizer through platform channel
  /// Since flutter_tts synthesizeToFile doesn't work on iOS, we use speak and record
  Future<String?> _synthesizeToFileIOS(String text) async {
    try {
      print('TTS iOS: Using alternative synthesis method');
      
      final Directory tempDir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final String filePath = '${tempDir.path}/tts_$timestamp.m4a';
      
      // For iOS, we'll use the remote synthesis as a fallback
      // or implement a proper native iOS solution
      // For now, let's just speak it directly and return a placeholder
      
      // Alternative: Use a simple HTTP TTS service or return null to indicate
      // that we should use speak() instead of file-based playback
      
      print('TTS iOS: synthesizeToFile not supported, returning null to use direct speech');
      return null;
      
    } catch (e) {
      print('TTS iOS Error: $e');
      return null;
    }
  }

  /// Calls Open Voice OS (self-hosted) to get character audio
  Future<String?> _synthesizeRemote(String text, {String? speakerWav}) async {
    try {
      String url = '${AppConfig.openVoiceOsEndpoint}/say?text=${Uri.encodeComponent(text)}';
      if (speakerWav != null) {
        url += '&speaker_wav=${Uri.encodeComponent(speakerWav)}';
      }

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final tempDir = await getTemporaryDirectory();
        final filePath = '${tempDir.path}/remote_tap_${const Uuid().v4()}.mp3';
        final file = File(filePath);
        await file.writeAsBytes(response.bodyBytes);
        return filePath;
      }
    } catch (e) {
      print('Remote TTS Error: $e');
    }
    return null;
  }

  Future<void> stop() async {
    await _flutterTts.stop();
  }
  
  void dispose() {
    _flutterTts.stop();
  }
}
