import 'package:audioplayers/audioplayers.dart';
import 'dart:io';

class AudioService {
  final AudioPlayer _audioPlayer = AudioPlayer();

  Future<void> play(String? path) async {
    if (path == null) return;
    
    try {
      print('AudioService: Attempting to play: $path');
      
      // Verify file exists and has content
      final file = File(path);
      if (!await file.exists()) {
        print('AudioService: File does not exist: $path');
        return;
      }
      
      final fileSize = await file.length();
      print('AudioService: File size: $fileSize bytes');
      
      if (fileSize == 0) {
        print('AudioService: File is empty');
        return;
      }
      
      // Stop any current playback
      await _audioPlayer.stop();
      await _audioPlayer.release();
      
      // Set audio context for Android
      if (Platform.isAndroid) {
        await _audioPlayer.setAudioContext(
          AudioContext(
            android: AudioContextAndroid(
              isSpeakerphoneOn: true,
              stayAwake: true,
              contentType: AndroidContentType.speech,
              usageType: AndroidUsageType.media,
              audioFocus: AndroidAudioFocus.gain,
            ),
          ),
        );
      }
      
      // Set the source first
      await _audioPlayer.setSourceDeviceFile(path);
      print('AudioService: Source set successfully');
      
      // Then play
      await _audioPlayer.resume();
      print('AudioService: Playback started');
    } catch (e) {
      print('AudioService: Error playing audio: $e');
      rethrow;
    }
  }

  Future<void> stop() async {
    await _audioPlayer.stop();
  }

  void dispose() {
    _audioPlayer.dispose();
  }

  Stream<PlayerState> get onPlayerStateChanged => _audioPlayer.onPlayerStateChanged;
  Stream<Duration> get onPositionChanged => _audioPlayer.onPositionChanged;
  Stream<Duration> get onDurationChanged => _audioPlayer.onDurationChanged;
}
