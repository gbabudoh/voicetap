import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:voicetap/services/voice_cloning_service.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';

class VoiceCloningDialog extends StatefulWidget {
  const VoiceCloningDialog({super.key});

  @override
  State<VoiceCloningDialog> createState() => _VoiceCloningDialogState();
}

class _VoiceCloningDialogState extends State<VoiceCloningDialog> {
  final _service = VoiceCloningService();
  bool _isRecording = false;
  bool _isUploading = false;
  int _secondsRemaining = 15;
  Timer? _timer;
  String? _recordedPath;

  @override
  void dispose() {
    _timer?.cancel();
    _service.dispose();
    super.dispose();
  }

  void _startRecording() async {
    final tempDir = await getTemporaryDirectory();
    final path = '${tempDir.path}/voice_sample.wav';
    
    await _service.startRecording(path);
    setState(() {
      _isRecording = true;
      _secondsRemaining = 15;
      _recordedPath = path;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_secondsRemaining > 0) {
          _secondsRemaining--;
        } else {
          _stopRecording();
        }
      });
    });
  }

  void _stopRecording() async {
    _timer?.cancel();
    await _service.stopRecording();
    setState(() {
      _isRecording = false;
    });
  }

  void _upload() async {
    if (_recordedPath == null) return;
    setState(() => _isUploading = true);
    
    final url = await _service.uploadCloneSample(File(_recordedPath!));
    
    if (mounted) {
      Navigator.of(context).pop(url);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: GlassContainer(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Clone Your Voice',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppTheme.textHigh,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Record a 15-second sample of your voice. Speak clearly and naturally.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textMed),
            ),
            const SizedBox(height: 32),
            if (_isRecording) ...[
              Text(
                '00:${_secondsRemaining.toString().padLeft(2, '0')}',
                style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 16),
              const LinearProgressIndicator(
                backgroundColor: AppTheme.surface,
                valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary),
              ),
            ] else if (_recordedPath != null && !_isUploading) ...[
              const Icon(Icons.check_circle, color: Colors.green, size: 64),
              const SizedBox(height: 16),
              const Text('Recording Captured!', style: TextStyle(color: AppTheme.textHigh)),
            ] else if (_isUploading) ...[
              const CircularProgressIndicator(color: AppTheme.primary),
              const SizedBox(height: 16),
              const Text('Uploading to your VPS...', style: TextStyle(color: AppTheme.textMed)),
            ] else ...[
              IconButton(
                iconSize: 80,
                icon: const Icon(Icons.mic_none_rounded, color: AppTheme.primary),
                onPressed: _startRecording,
              ),
              const Text('Tap to Start', style: TextStyle(color: AppTheme.textLow)),
            ],
            const SizedBox(height: 32),
            if (_recordedPath != null && !_isRecording && !_isUploading)
              ElevatedButton(
                onPressed: _upload,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                ),
                child: const Text('Save My Voice'),
              ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel', style: TextStyle(color: AppTheme.textLow)),
            ),
          ],
        ),
      ),
    );
  }
}
