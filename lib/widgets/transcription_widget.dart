import 'package:flutter/material.dart';
import 'package:voicetap/models/transcription_result.dart';

/// Widget to display transcription text with word highlighting during playback
class TranscriptionWidget extends StatefulWidget {
  final TranscriptionResult? transcription;
  final Duration currentPosition;
  final bool isPlaying;
  final VoidCallback? onRetry;
  final bool isLoading;
  final String? errorMessage;

  const TranscriptionWidget({
    super.key,
    this.transcription,
    this.currentPosition = Duration.zero,
    this.isPlaying = false,
    this.onRetry,
    this.isLoading = false,
    this.errorMessage,
  });

  @override
  State<TranscriptionWidget> createState() => _TranscriptionWidgetState();
}

class _TranscriptionWidgetState extends State<TranscriptionWidget> {
  @override
  Widget build(BuildContext context) {
    if (widget.isLoading) {
      return _buildLoadingState();
    }

    if (widget.errorMessage != null) {
      return _buildErrorState();
    }

    if (widget.transcription == null || widget.transcription!.text.isEmpty) {
      return _buildUnavailableState();
    }

    return _buildTranscriptionText();
  }

  Widget _buildLoadingState() {
    return Container(
      padding: const EdgeInsets.all(12),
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
            'Transcribing...',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 13,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Container(
      padding: const EdgeInsets.all(12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, size: 16, color: Colors.orange[700]),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              widget.errorMessage ?? 'Transcription failed',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 13,
              ),
            ),
          ),
          if (widget.onRetry != null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: widget.onRetry,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Retry', style: TextStyle(fontSize: 12)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUnavailableState() {
    return Container(
      padding: const EdgeInsets.all(12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.subtitles_off, size: 16, color: Colors.grey[400]),
          const SizedBox(width: 8),
          Text(
            'Transcription unavailable',
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 13,
              fontStyle: FontStyle.italic,
            ),
          ),
          if (widget.onRetry != null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: widget.onRetry,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Try again', style: TextStyle(fontSize: 12)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTranscriptionText() {
    final transcription = widget.transcription!;
    
    // If we have word timings, show highlighted text
    if (transcription.wordTimings.isNotEmpty && widget.isPlaying) {
      return Container(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 4,
          runSpacing: 4,
          children: transcription.wordTimings.map((wordTiming) {
            final isHighlighted = _isWordHighlighted(wordTiming);
            return AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
              decoration: BoxDecoration(
                color: isHighlighted ? Colors.blue.withValues(alpha: 0.2) : Colors.transparent,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                wordTiming.word,
                style: TextStyle(
                  color: isHighlighted ? Colors.blue[700] : Colors.grey[800],
                  fontSize: 14,
                  fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            );
          }).toList(),
        ),
      );
    }

    // Simple text display without highlighting
    return Container(
      padding: const EdgeInsets.all(12),
      child: Text(
        transcription.text,
        style: TextStyle(
          color: Colors.grey[800],
          fontSize: 14,
          height: 1.4,
        ),
      ),
    );
  }

  bool _isWordHighlighted(WordTiming wordTiming) {
    final positionMs = widget.currentPosition.inMilliseconds;
    return positionMs >= wordTiming.startTime.inMilliseconds && positionMs < wordTiming.endTime.inMilliseconds;
  }
}

/// Compact transcription display for tap cards
class CompactTranscriptionWidget extends StatelessWidget {
  final TranscriptionResult? transcription;
  final int maxLines;
  final bool showIcon;

  const CompactTranscriptionWidget({
    super.key,
    this.transcription,
    this.maxLines = 2,
    this.showIcon = true,
  });

  @override
  Widget build(BuildContext context) {
    if (transcription == null || transcription!.text.isEmpty) {
      return const SizedBox.shrink();
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showIcon) ...[
          Icon(Icons.subtitles, size: 14, color: Colors.grey[500]),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Text(
            transcription!.text,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 13,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}
