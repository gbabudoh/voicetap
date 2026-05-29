import 'package:flutter/material.dart';
import 'package:voicetap/models/deepfake_result.dart';

/// Widget to display deepfake/synthetic voice indicator
class DeepfakeIndicator extends StatelessWidget {
  final DeepfakeResult? result;
  final bool isLoading;
  final VoidCallback? onReportTap;

  const DeepfakeIndicator({
    super.key,
    this.result,
    this.isLoading = false,
    this.onReportTap,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return _buildLoadingState();
    }

    if (result == null) {
      return const SizedBox.shrink();
    }

    // Don't show indicator for natural voices
    if (!result!.isSynthetic) {
      return const SizedBox.shrink();
    }

    // Platform voices get a different treatment
    if (result!.isPlatformGenerated) {
      return _buildPlatformVoiceIndicator();
    }

    // External synthetic voice - show warning
    return _buildSyntheticWarning(context);
  }

  Widget _buildLoadingState() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Colors.grey[400],
          ),
        ),
        const SizedBox(width: 6),
        Text(
          'Analyzing...',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[500],
          ),
        ),
      ],
    );
  }

  Widget _buildPlatformVoiceIndicator() {
    final voiceName = result!.isVerifiedPlatformVoice 
        ? PlatformVoice.getDisplayName(result!.platformVoiceIdentity ?? '')
        : 'Platform Voice';
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue[200]!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.record_voice_over, size: 14, color: Colors.blue[600]),
          const SizedBox(width: 4),
          Text(
            voiceName,
            style: TextStyle(
              fontSize: 12,
              color: Colors.blue[700],
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSyntheticWarning(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.orange[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange[300]!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.warning_amber_rounded, size: 16, color: Colors.orange[700]),
          const SizedBox(width: 6),
          Text(
            'Synthesized Voice',
            style: TextStyle(
              fontSize: 12,
              color: Colors.orange[800],
              fontWeight: FontWeight.w600,
            ),
          ),
          if (onReportTap != null) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => _showReportDialog(context),
              child: Text(
                'Report',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.orange[900],
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showReportDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Report Impersonation'),
        content: const Text(
          'If you believe this synthetic voice is being used to impersonate someone, '
          'please report it. Our team will review the content.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              onReportTap?.call();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange[700],
              foregroundColor: Colors.white,
            ),
            child: const Text('Report'),
          ),
        ],
      ),
    );
  }
}

/// Detailed deepfake analysis display
class DeepfakeDetailWidget extends StatelessWidget {
  final DeepfakeResult result;
  final VoidCallback? onReportTap;

  const DeepfakeDetailWidget({
    super.key,
    required this.result,
    this.onReportTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = result.isSynthetic
        ? (result.isPlatformGenerated ? Colors.blue : Colors.orange)
        : Colors.green;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                result.isSynthetic
                    ? (result.isPlatformGenerated
                        ? Icons.record_voice_over
                        : Icons.warning_amber_rounded)
                    : Icons.verified,
                color: color[700],
                size: 24,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _getTitle(),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: color[800],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _getDescription(),
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[700],
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          _buildConfidenceBar(color),
          if (result.isSynthetic && !result.isPlatformGenerated && onReportTap != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onReportTap,
                icon: const Icon(Icons.flag_outlined, size: 18),
                label: const Text('Report Impersonation'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.orange[700],
                  side: BorderSide(color: Colors.orange[300]!),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _getTitle() {
    if (!result.isSynthetic) {
      return 'Natural Voice';
    }
    if (result.isPlatformGenerated) {
      return result.isVerifiedPlatformVoice 
          ? PlatformVoice.getDisplayName(result.platformVoiceIdentity ?? '')
          : 'Platform Voice';
    }
    return 'Synthesized Voice Detected';
  }

  String _getDescription() {
    if (!result.isSynthetic) {
      return 'This voice appears to be a natural human recording.';
    }
    if (result.isPlatformGenerated) {
      return 'This message was created using a VoiceTap voice identity.';
    }
    return 'This voice shows markers of synthetic generation. '
        'It may have been created using AI voice synthesis technology.';
  }

  Widget _buildConfidenceBar(MaterialColor color) {
    return Row(
      children: [
        Text(
          'Confidence:',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[600],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Stack(
            children: [
              Container(
                height: 6,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              FractionallySizedBox(
                widthFactor: result.confidence.clamp(0.0, 1.0),
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: color[600],
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${(result.confidence * 100).round()}%',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: color[700],
          ),
        ),
      ],
    );
  }
}
