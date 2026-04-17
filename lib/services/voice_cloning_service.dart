import 'dart:async';
import 'dart:io';
import 'package:record/record.dart';
import 'package:voicetap/services/api_service.dart';

class VoiceCloningService {
  final _recorder = AudioRecorder();
  ApiService? _apiService;
  
  ApiService get apiService {
    _apiService ??= ApiService();
    return _apiService!;
  }

  Future<bool> hasPermission() async {
    return await _recorder.hasPermission();
  }

  Future<void> startRecording(String filePath) async {
    if (await _recorder.hasPermission()) {
      const config = RecordConfig(encoder: AudioEncoder.wav);
      await _recorder.start(config, path: filePath);
    }
  }

  Future<String?> stopRecording() async {
    return await _recorder.stop();
  }

  Future<String?> uploadCloneSample(File file) async {
    try {
      final result = await apiService.uploadToMinio(file, destDir: 'clones');
      return result;
    } catch (e) {
      print('Clone Upload Error: $e');
      return null;
    }
  }

  void dispose() {
    _recorder.dispose();
  }
}
