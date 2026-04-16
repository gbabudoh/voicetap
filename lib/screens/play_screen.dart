import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:voicetap/models/tap_message.dart';
import 'package:voicetap/services/audio_service.dart';
import 'package:voicetap/services/tts_service.dart';
import 'package:voicetap/services/tap_service.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';
import 'package:audioplayers/audioplayers.dart';

class PlayScreen extends StatefulWidget {
  final TapMessage message;

  const PlayScreen({super.key, required this.message});

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> with SingleTickerProviderStateMixin {
  late AnimationController _waveController;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void dispose() {
    _waveController.dispose();
    super.dispose();
  }

  void _handlePlay() async {
    final audioService = Provider.of<AudioService>(context, listen: false);
    final ttsService = Provider.of<TTSService>(context, listen: false);
    final tapService = Provider.of<TapService>(context, listen: false);

    if (_isPlaying) {
      await audioService.stop();
      await ttsService.stop();
      _waveController.stop();
      setState(() => _isPlaying = false);
    } else {
      setState(() => _isPlaying = true);
      _waveController.repeat();
      
      try {
        // Check if this is a text file (iOS fallback) or audio file
        if (widget.message.audioUrl?.endsWith('.txt') == true) {
          // iOS fallback: use TTS speak directly
          print('PlayScreen: Using TTS speak for iOS');
          await ttsService.speak(widget.message.text);
          await tapService.markAsRead(widget.message.id);
          // Simulate completion after estimated duration
          await Future.delayed(Duration(milliseconds: widget.message.text.length * 50));
          if (mounted) {
            setState(() => _isPlaying = false);
            _waveController.stop();
          }
        } else {
          // Normal audio file playback
          await audioService.play(widget.message.audioUrl);
          await tapService.markAsRead(widget.message.id);
          
          audioService.onPlayerStateChanged.listen((state) {
            if (state == PlayerState.completed && mounted) {
              setState(() => _isPlaying = false);
              _waveController.stop();
            }
          });
        }
      } catch (e) {
        print('Playback error: $e');
        if (mounted) {
          setState(() => _isPlaying = false);
          _waveController.stop();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: AppTheme.textHigh),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: DynamicAura(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(),
                Text(
                  widget.message.senderName.toUpperCase(),
                  style: const TextStyle(
                    color: AppTheme.textHigh,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 4.0,
                  ),
                ),
                const SizedBox(height: 60),
                // Dynamic Waveform
                SizedBox(
                  height: 200,
                  width: double.infinity,
                  child: AnimatedBuilder(
                    animation: _waveController,
                    builder: (context, child) {
                      return CustomPaint(
                        painter: WaveformPainter(
                          animation: _waveController.value,
                          isPlaying: _isPlaying,
                          color: _isPlaying ? AppTheme.primary : AppTheme.textLow,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 60),
                GestureDetector(
                  onTap: _handlePlay,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isPlaying ? AppTheme.primary : AppTheme.surface,
                      boxShadow: [
                        BoxShadow(
                          color: (_isPlaying ? AppTheme.primary : AppTheme.surface).withOpacity(0.3),
                          blurRadius: 30,
                          spreadRadius: 5,
                        )
                      ],
                    ),
                    child: Icon(
                      _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 48,
                      color: _isPlaying ? Colors.white : AppTheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 48),
                const Text(
                  'EXPIRES IN',
                  style: TextStyle(
                    color: AppTheme.textLow,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2.0,
                  ),
                ),
                const SizedBox(height: 8),
                _CountdownTimer(expiresAt: widget.message.expiresAt),
                const Spacer(),
                const Text(
                  'This Tap is playable until it expires.',
                  style: TextStyle(color: AppTheme.textLow, fontStyle: FontStyle.italic),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CountdownTimer extends StatefulWidget {
  final DateTime expiresAt;
  const _CountdownTimer({required this.expiresAt});

  @override
  State<_CountdownTimer> createState() => _CountdownTimerState();
}

class _CountdownTimerState extends State<_CountdownTimer> {
  late Timer _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = widget.expiresAt.difference(DateTime.now());
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _remaining = widget.expiresAt.difference(DateTime.now());
          if (_remaining.isNegative) {
            timer.cancel();
            Navigator.pop(context);
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_remaining.isNegative) return const SizedBox();

    String twoDigits(int n) => n.toString().padLeft(2, "0");
    final h = twoDigits(_remaining.inHours);
    final m = twoDigits(_remaining.inMinutes.remainder(60));
    final s = twoDigits(_remaining.inSeconds.remainder(60));

    return Text(
      "$h:$m:$s",
      style: const TextStyle(
        color: AppTheme.accent,
        fontSize: 32,
        fontWeight: FontWeight.bold,
        fontFamily: 'monospace',
      ),
    );
  }
}

class WaveformPainter extends CustomPainter {
  final double animation;
  final bool isPlaying;
  final Color color;

  WaveformPainter({
    required this.animation,
    required this.isPlaying,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final middle = size.height / 2;
    const barCount = 40;
    final barSpacing = size.width / barCount;

    for (int i = 0; i < barCount; i++) {
      double x = i * barSpacing;
      double height = isPlaying 
        ? (math.sin(animation * 2 * math.pi + (i * 0.5)) * 40).abs() + 10
        : (math.sin(i * 0.2) * 10).abs() + 5;
      
      canvas.drawLine(
        Offset(x, middle - height),
        Offset(x, middle + height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant WaveformPainter oldDelegate) => true;
}
