import 'dart:async';
import 'dart:io';
import 'package:record/record.dart';
import 'package:voicetap/services/api_service.dart';

class VoiceCloningService {
  final _recorder = AudioRecorder();
  final ApiService _apiService = ApiService();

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

  Future<String?> recordAndUploadSample() async {
    // This is a high-level orchestration method
    // In a real UI, we'd probably want to show progress
    return null; 
  }

  /// Uploads the reference voice sample to MinIO in the clones/ bucket
  Future<String?> uploadCloneSample(File file) async {
    try {
      final result = await _apiService.uploadToMinio(file, destDir: 'clones');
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
