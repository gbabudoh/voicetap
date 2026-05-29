import 'package:voicetap/models/tap_message.dart';

/// Scheduled tap model for future delivery
class ScheduledTap {
  final String id;
  final TapMessage tap;
  final String recipientId;
  final DateTime scheduledTime;
  final ScheduledTapStatus status;
  final DateTime? sentAt;
  final String? failureReason;
  final DateTime createdAt;

  ScheduledTap({
    required this.id,
    required this.tap,
    required this.recipientId,
    required this.scheduledTime,
    this.status = ScheduledTapStatus.pending,
    this.sentAt,
    this.failureReason,
    required this.createdAt,
  });

  /// Check if the scheduled time has passed
  bool get isDue => DateTime.now().isAfter(scheduledTime);

  /// Check if within grace period (1 hour after scheduled time)
  bool get isWithinGracePeriod {
    final gracePeriodEnd = scheduledTime.add(const Duration(hours: 1));
    return DateTime.now().isBefore(gracePeriodEnd);
  }

  /// Time remaining until scheduled delivery
  Duration get timeRemaining {
    final remaining = scheduledTime.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  ScheduledTap copyWith({
    String? id,
    TapMessage? tap,
    String? recipientId,
    DateTime? scheduledTime,
    ScheduledTapStatus? status,
    DateTime? sentAt,
    String? failureReason,
    DateTime? createdAt,
  }) {
    return ScheduledTap(
      id: id ?? this.id,
      tap: tap ?? this.tap,
      recipientId: recipientId ?? this.recipientId,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      status: status ?? this.status,
      sentAt: sentAt ?? this.sentAt,
      failureReason: failureReason ?? this.failureReason,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tap': tap.toJson(),
      'recipientId': recipientId,
      'scheduledTime': scheduledTime.toIso8601String(),
      'status': status.name,
      'sentAt': sentAt?.toIso8601String(),
      'failureReason': failureReason,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory ScheduledTap.fromJson(Map<String, dynamic> json) {
    return ScheduledTap(
      id: json['id'] ?? '',
      tap: TapMessage.fromJson(json['tap']),
      recipientId: json['recipientId'] ?? '',
      scheduledTime: DateTime.parse(json['scheduledTime']),
      status: ScheduledTapStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => ScheduledTapStatus.pending,
      ),
      sentAt: json['sentAt'] != null ? DateTime.parse(json['sentAt']) : null,
      failureReason: json['failureReason'],
      createdAt: DateTime.parse(json['createdAt']),
    );
  }
}

/// Status of a scheduled tap
enum ScheduledTapStatus {
  pending,
  sent,
  failed,
  cancelled,
}

extension ScheduledTapStatusExtension on ScheduledTapStatus {
  String get displayName {
    switch (this) {
      case ScheduledTapStatus.pending:
        return 'Pending';
      case ScheduledTapStatus.sent:
        return 'Sent';
      case ScheduledTapStatus.failed:
        return 'Failed';
      case ScheduledTapStatus.cancelled:
        return 'Cancelled';
    }
  }

  bool get isFinal => this == ScheduledTapStatus.sent || 
                       this == ScheduledTapStatus.failed || 
                       this == ScheduledTapStatus.cancelled;
}
