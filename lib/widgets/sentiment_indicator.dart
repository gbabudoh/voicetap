import 'package:flutter/material.dart';
import 'package:voicetap/models/sentiment_result.dart';

/// Widget to display sentiment indicator on tap cards
class SentimentIndicator extends StatelessWidget {
  final SentimentResult? sentiment;
  final bool isLoading;
  final bool showLabel;
  final double size;

  const SentimentIndicator({
    super.key,
    this.sentiment,
    this.isLoading = false,
    this.showLabel = false,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return SizedBox(
        width: size,
        height: size,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: Colors.grey[400],
        ),
      );
    }

    if (sentiment == null) {
      return const SizedBox.shrink();
    }

    final icon = _getIcon(sentiment!.category);
    final color = _getColor(sentiment!.category);

    if (showLabel) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: size, color: color),
          const SizedBox(width: 4),
          Text(
            sentiment!.category.displayName,
            style: TextStyle(
              fontSize: size * 0.65,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      );
    }

    return Tooltip(
      message: sentiment!.category.displayName,
      child: Icon(icon, size: size, color: color),
    );
  }

  IconData _getIcon(SentimentCategory category) {
    switch (category) {
      case SentimentCategory.happy:
        return Icons.sentiment_very_satisfied;
      case SentimentCategory.sad:
        return Icons.sentiment_dissatisfied;
      case SentimentCategory.angry:
        return Icons.sentiment_very_dissatisfied;
      case SentimentCategory.excited:
        return Icons.celebration;
      case SentimentCategory.calm:
        return Icons.spa;
      case SentimentCategory.neutral:
        return Icons.sentiment_neutral;
    }
  }

  Color _getColor(SentimentCategory category) {
    switch (category) {
      case SentimentCategory.happy:
        return Colors.amber[600]!;
      case SentimentCategory.sad:
        return Colors.blue[400]!;
      case SentimentCategory.angry:
        return Colors.red[600]!;
      case SentimentCategory.excited:
        return Colors.orange[500]!;
      case SentimentCategory.calm:
        return Colors.green[500]!;
      case SentimentCategory.neutral:
        return Colors.grey[500]!;
    }
  }
}

/// Detailed sentiment display with score
class SentimentDetailWidget extends StatelessWidget {
  final SentimentResult sentiment;

  const SentimentDetailWidget({
    super.key,
    required this.sentiment,
  });

  @override
  Widget build(BuildContext context) {
    final color = _getColor(sentiment.category);
    
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          SentimentIndicator(
            sentiment: sentiment,
            size: 32,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sentiment.category.displayName,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                _buildScoreBar(color),
              ],
            ),
          ),
          Text(
            '${(sentiment.confidence * 100).round()}%',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreBar(Color color) {
    // Normalize score from -1..1 to 0..1 for display
    final normalizedScore = (sentiment.score + 1) / 2;
    
    return Row(
      children: [
        Text(
          'Negative',
          style: TextStyle(fontSize: 10, color: Colors.grey[500]),
        ),
        const SizedBox(width: 4),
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
                widthFactor: normalizedScore.clamp(0.0, 1.0),
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 4),
        Text(
          'Positive',
          style: TextStyle(fontSize: 10, color: Colors.grey[500]),
        ),
      ],
    );
  }

  Color _getColor(SentimentCategory category) {
    switch (category) {
      case SentimentCategory.happy:
        return Colors.amber[600]!;
      case SentimentCategory.sad:
        return Colors.blue[400]!;
      case SentimentCategory.angry:
        return Colors.red[600]!;
      case SentimentCategory.excited:
        return Colors.orange[500]!;
      case SentimentCategory.calm:
        return Colors.green[500]!;
      case SentimentCategory.neutral:
        return Colors.grey[500]!;
    }
  }
}
