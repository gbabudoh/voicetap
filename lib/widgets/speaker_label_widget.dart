import 'package:flutter/material.dart';
import 'package:voicetap/models/diarization_result.dart';

/// Widget to display speaker labels in transcription
class SpeakerLabelWidget extends StatelessWidget {
  final DiarizationResult diarization;
  final String? transcriptionText;
  final Duration currentPosition;
  final bool isPlaying;

  const SpeakerLabelWidget({
    super.key,
    required this.diarization,
    this.transcriptionText,
    this.currentPosition = Duration.zero,
    this.isPlaying = false,
  });

  @override
  Widget build(BuildContext context) {
    if (diarization.segments.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Speaker legend
        _buildSpeakerLegend(),
        const SizedBox(height: 12),
        // Segmented transcription
        _buildSegmentedTranscription(),
      ],
    );
  }

  Widget _buildSpeakerLegend() {
    final uniqueSpeakers = diarization.segments
        .map((s) => s.speakerId)
        .toSet()
        .toList();

    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: uniqueSpeakers.map((speakerId) {
        final color = _getSpeakerColor(speakerId);
        final segment = diarization.segments.firstWhere((s) => s.speakerId == speakerId);
        final label = segment.displayLabel;
        
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[700],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildSegmentedTranscription() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: diarization.segments.map((segment) {
        final isActive = _isSegmentActive(segment);
        final color = _getSpeakerColor(segment.speakerId);
        final label = segment.displayLabel;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isActive ? color.withValues(alpha: 0.15) : Colors.grey[50],
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isActive ? color : Colors.grey[200]!,
              width: isActive ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_formatDuration(segment.start.inMilliseconds)} - ${_formatDuration(segment.end.inMilliseconds)}',
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
              if (segment.transcription.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  segment.transcription,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[800],
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  bool _isSegmentActive(SpeakerSegment segment) {
    if (!isPlaying) return false;
    return segment.containsPosition(currentPosition);
  }

  Color _getSpeakerColor(int speakerId) {
    final colors = [
      Colors.blue[600]!,
      Colors.green[600]!,
      Colors.orange[600]!,
      Colors.purple[600]!,
    ];
    return colors[speakerId % colors.length];
  }

  String _formatDuration(int milliseconds) {
    final duration = Duration(milliseconds: milliseconds);
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}

/// Compact speaker indicator showing number of speakers
class SpeakerCountIndicator extends StatelessWidget {
  final int speakerCount;
  final double size;

  const SpeakerCountIndicator({
    super.key,
    required this.speakerCount,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    if (speakerCount <= 1) {
      return const SizedBox.shrink();
    }

    return Tooltip(
      message: '$speakerCount speakers detected',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.blue[50],
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.blue[200]!),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.people, size: size * 0.8, color: Colors.blue[600]),
            const SizedBox(width: 4),
            Text(
              '$speakerCount',
              style: TextStyle(
                fontSize: size * 0.7,
                fontWeight: FontWeight.w600,
                color: Colors.blue[700],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
