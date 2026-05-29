import 'dart:async';
import 'package:flutter/material.dart';
import 'package:voicetap/models/voice_reaction.dart';

/// Widget to display voice reactions on a tap
class VoiceReactionWidget extends StatelessWidget {
  final List<VoiceReaction> reactions;
  final VoidCallback? onReactionTap;
  final Function(VoiceReaction)? onPlayReaction;

  const VoiceReactionWidget({
    super.key,
    required this.reactions,
    this.onReactionTap,
    this.onPlayReaction,
  });

  @override
  Widget build(BuildContext context) {
    if (reactions.isEmpty) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: reactions.map((reaction) {
        return ReactionBubble(
          reaction: reaction,
          onTap: onPlayReaction != null ? () => onPlayReaction!(reaction) : null,
        );
      }).toList(),
    );
  }
}

/// Individual reaction bubble
class ReactionBubble extends StatelessWidget {
  final VoiceReaction reaction;
  final VoidCallback? onTap;

  const ReactionBubble({
    super.key,
    required this.reaction,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey[300]!),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              reaction.type.emoji,
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(width: 4),
            Text(
              reaction.senderName,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[700],
              ),
            ),
            if (reaction.isCustom) ...[
              const SizedBox(width: 4),
              Icon(Icons.play_circle_outline, size: 14, color: Colors.grey[600]),
            ],
          ],
        ),
      ),
    );
  }
}

/// Button to add a reaction to a tap
class ReactionButton extends StatelessWidget {
  final VoidCallback onTap;
  final bool hasUserReaction;

  const ReactionButton({
    super.key,
    required this.onTap,
    this.hasUserReaction = false,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(
        hasUserReaction ? Icons.emoji_emotions : Icons.emoji_emotions_outlined,
        color: hasUserReaction ? Colors.blue : Colors.grey[600],
      ),
      tooltip: 'React',
      iconSize: 22,
    );
  }
}

/// Bottom sheet for selecting a reaction
class ReactionPickerSheet extends StatefulWidget {
  final Function(ReactionType) onPresetSelected;
  final VoidCallback onCustomRecordStart;
  final VoidCallback? onCustomRecordStop;
  final bool isRecording;
  final Duration recordingDuration;

  const ReactionPickerSheet({
    super.key,
    required this.onPresetSelected,
    required this.onCustomRecordStart,
    this.onCustomRecordStop,
    this.isRecording = false,
    this.recordingDuration = Duration.zero,
  });

  @override
  State<ReactionPickerSheet> createState() => _ReactionPickerSheetState();
}

class _ReactionPickerSheetState extends State<ReactionPickerSheet> {
  Timer? _recordingTimer;
  Duration _displayDuration = Duration.zero;

  @override
  void initState() {
    super.initState();
    if (widget.isRecording) {
      _startTimer();
    }
  }

  @override
  void didUpdateWidget(ReactionPickerSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRecording && !oldWidget.isRecording) {
      _startTimer();
    } else if (!widget.isRecording && oldWidget.isRecording) {
      _stopTimer();
    }
  }

  void _startTimer() {
    _displayDuration = widget.recordingDuration;
    _recordingTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      setState(() {
        _displayDuration += const Duration(milliseconds: 100);
      });
    });
  }

  void _stopTimer() {
    _recordingTimer?.cancel();
    _recordingTimer = null;
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Add Reaction',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 20),
          
          // Preset reactions
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: ReactionType.values
                .where((t) => t != ReactionType.custom)
                .map((type) => _PresetReactionButton(
                      type: type,
                      onTap: () => widget.onPresetSelected(type),
                    ))
                .toList(),
          ),
          
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 16),
          
          // Custom recording
          if (widget.isRecording)
            _buildRecordingUI()
          else
            _buildRecordButton(),
          
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildRecordButton() {
    return Column(
      children: [
        Text(
          'Or record a custom reaction',
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: widget.onCustomRecordStart,
          icon: const Icon(Icons.mic),
          label: const Text('Record (max 5s)'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildRecordingUI() {
    final seconds = _displayDuration.inMilliseconds / 1000;
    final progress = seconds / 5.0; // 5 second max

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Recording... ${seconds.toStringAsFixed(1)}s',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LinearProgressIndicator(
          value: progress.clamp(0.0, 1.0),
          backgroundColor: Colors.grey[200],
          valueColor: const AlwaysStoppedAnimation<Color>(Colors.red),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: widget.onCustomRecordStop,
          icon: const Icon(Icons.stop),
          label: const Text('Stop Recording'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
        ),
      ],
    );
  }
}

class _PresetReactionButton extends StatelessWidget {
  final ReactionType type;
  final VoidCallback onTap;

  const _PresetReactionButton({
    required this.type,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.grey[100],
              shape: BoxShape.circle,
              border: Border.all(color: Colors.grey[300]!),
            ),
            child: Center(
              child: Text(
                type.emoji,
                style: const TextStyle(fontSize: 28),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            type.displayName,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }
}
