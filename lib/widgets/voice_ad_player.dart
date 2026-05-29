import 'dart:async';
import 'package:flutter/material.dart';
import 'package:voicetap/models/voice_ad.dart';

/// Widget for playing voice advertisements
class VoiceAdPlayer extends StatefulWidget {
  final VoiceAd ad;
  final VoidCallback onAdComplete;
  final VoidCallback onSkip;
  final Function(int)? onProgress;
  final bool autoPlay;

  const VoiceAdPlayer({
    super.key,
    required this.ad,
    required this.onAdComplete,
    required this.onSkip,
    this.onProgress,
    this.autoPlay = true,
  });

  @override
  State<VoiceAdPlayer> createState() => _VoiceAdPlayerState();
}

class _VoiceAdPlayerState extends State<VoiceAdPlayer> {
  static const int skipButtonDelaySeconds = 5;
  
  bool _isPlaying = false;
  int _currentSeconds = 0;
  Timer? _progressTimer;
  bool _canSkip = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoPlay) {
      _startPlayback();
    }
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    super.dispose();
  }

  void _startPlayback() {
    setState(() {
      _isPlaying = true;
      _currentSeconds = 0;
    });

    _progressTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _currentSeconds++;
        
        // Enable skip button after delay
        if (_currentSeconds >= skipButtonDelaySeconds && !_canSkip) {
          _canSkip = true;
        }
        
        widget.onProgress?.call(_currentSeconds);
        
        // Check if ad is complete
        if (_currentSeconds >= widget.ad.duration.inSeconds) {
          _onAdComplete();
        }
      });
    });
  }

  void _onAdComplete() {
    _progressTimer?.cancel();
    setState(() {
      _isPlaying = false;
    });
    widget.onAdComplete();
  }

  void _onSkip() {
    _progressTimer?.cancel();
    setState(() {
      _isPlaying = false;
    });
    widget.onSkip();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Ad label
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.grey[600],
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'AD',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.ad.advertiserName,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (widget.ad.isCharity) _buildCharityBadge(),
            ],
          ),
          
          const SizedBox(height: 16),
          
          // Playback visualization
          _buildPlaybackVisualization(),
          
          const SizedBox(height: 12),
          
          // Progress bar
          _buildProgressBar(),
          
          const SizedBox(height: 12),
          
          // Controls
          _buildControls(),
        ],
      ),
    );
  }

  Widget _buildCharityBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.green[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green[300]!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.favorite, size: 12, color: Colors.green[700]),
          const SizedBox(width: 4),
          Text(
            'Supporting ${widget.ad.advertiserName}',
            style: TextStyle(
              fontSize: 10,
              color: Colors.green[700],
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaybackVisualization() {
    return Container(
      height: 60,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Center(
        child: _isPlaying
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  return AnimatedContainer(
                    duration: Duration(milliseconds: 200 + (index * 100)),
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    width: 4,
                    height: 20 + (index % 3) * 10.0,
                    decoration: BoxDecoration(
                      color: Colors.blue[400],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                }),
              )
            : Icon(Icons.volume_up, size: 32, color: Colors.grey[400]),
      ),
    );
  }

  Widget _buildProgressBar() {
    final totalSeconds = widget.ad.duration.inSeconds;
    final progress = totalSeconds > 0 ? _currentSeconds / totalSeconds : 0.0;
    final remaining = totalSeconds - _currentSeconds;
    
    return Column(
      children: [
        Stack(
          children: [
            Container(
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            FractionallySizedBox(
              widthFactor: progress.clamp(0.0, 1.0),
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.blue,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _formatTime(_currentSeconds),
              style: TextStyle(fontSize: 11, color: Colors.grey[600]),
            ),
            Text(
              '-${_formatTime(remaining)}',
              style: TextStyle(fontSize: 11, color: Colors.grey[600]),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildControls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Play/Pause button
        IconButton(
          onPressed: () {
            if (_isPlaying) {
              _progressTimer?.cancel();
              setState(() => _isPlaying = false);
            } else {
              _startPlayback();
            }
          },
          icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
          iconSize: 28,
        ),
        
        // Skip button
        if (_canSkip)
          TextButton.icon(
            onPressed: _onSkip,
            icon: const Icon(Icons.skip_next, size: 18),
            label: const Text('Skip Ad'),
            style: TextButton.styleFrom(
              foregroundColor: Colors.grey[700],
            ),
          )
        else
          Text(
            'Skip in ${skipButtonDelaySeconds - _currentSeconds}s',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[500],
            ),
          ),
      ],
    );
  }

  String _formatTime(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
}

/// Compact ad indicator for showing ad is loading
class AdLoadingIndicator extends StatelessWidget {
  const AdLoadingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.grey[400],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Loading ad...',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }
}
