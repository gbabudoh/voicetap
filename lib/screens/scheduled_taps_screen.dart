import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:voicetap/models/scheduled_tap.dart';
import 'package:voicetap/services/scheduler_service.dart';
import 'package:voicetap/utils/theme.dart';
import 'package:voicetap/widgets/premium_widgets.dart';

class ScheduledTapsScreen extends StatefulWidget {
  const ScheduledTapsScreen({super.key});

  @override
  State<ScheduledTapsScreen> createState() => _ScheduledTapsScreenState();
}

class _ScheduledTapsScreenState extends State<ScheduledTapsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DynamicAura(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              Expanded(child: _buildScheduledTapsList()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'SCHEDULED TAPS',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppTheme.textHigh,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Manage your scheduled voice messages',
            style: TextStyle(color: AppTheme.textLow, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildScheduledTapsList() {
    return Consumer<SchedulerService>(
      builder: (context, schedulerService, _) {
        return FutureBuilder<List<ScheduledTap>>(
          future: schedulerService.getPendingScheduledTaps(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final scheduledTaps = snapshot.data ?? [];

            if (scheduledTaps.isEmpty) {
              return _buildEmptyState();
            }

            return ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              itemCount: scheduledTaps.length,
              itemBuilder: (context, index) => _buildScheduledTapCard(
                scheduledTaps[index],
                schedulerService,
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.schedule, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            const Text(
              'No Scheduled Taps',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textHigh,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Schedule a tap to send it at a specific time.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textLow),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScheduledTapCard(ScheduledTap scheduledTap, SchedulerService service) {
    final statusColor = _getStatusColor(scheduledTap.status);
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassContainer(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _getStatusIcon(scheduledTap.status),
                        size: 14,
                        color: statusColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        scheduledTap.status.displayName,
                        style: TextStyle(
                          fontSize: 12,
                          color: statusColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (scheduledTap.status == ScheduledTapStatus.pending)
                  PopupMenuButton<String>(
                    onSelected: (value) => _handleAction(value, scheduledTap, service),
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'reschedule',
                        child: Row(
                          children: [
                            Icon(Icons.edit_calendar, size: 20),
                            SizedBox(width: 8),
                            Text('Reschedule'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'cancel',
                        child: Row(
                          children: [
                            Icon(Icons.cancel, size: 20, color: Colors.red),
                            SizedBox(width: 8),
                            Text('Cancel', style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AppTheme.primary.withValues(alpha: 0.1),
                  child: const Icon(Icons.person, color: AppTheme.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'To: ${scheduledTap.recipientId}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textHigh,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        scheduledTap.tap.text.isNotEmpty 
                            ? scheduledTap.tap.text 
                            : 'Voice message',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.textLow,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.schedule, size: 18, color: AppTheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Scheduled for ${_formatDateTime(scheduledTap.scheduledTime)}',
                    style: const TextStyle(
                      color: AppTheme.textMed,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (scheduledTap.failureReason != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, size: 18, color: Colors.red[700]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        scheduledTap.failureReason!,
                        style: TextStyle(
                          color: Colors.red[700],
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(ScheduledTapStatus status) {
    switch (status) {
      case ScheduledTapStatus.pending:
        return Colors.blue;
      case ScheduledTapStatus.sent:
        return Colors.green;
      case ScheduledTapStatus.failed:
        return Colors.red;
      case ScheduledTapStatus.cancelled:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(ScheduledTapStatus status) {
    switch (status) {
      case ScheduledTapStatus.pending:
        return Icons.schedule;
      case ScheduledTapStatus.sent:
        return Icons.check_circle;
      case ScheduledTapStatus.failed:
        return Icons.error;
      case ScheduledTapStatus.cancelled:
        return Icons.cancel;
    }
  }

  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final isToday = dateTime.day == now.day && 
                    dateTime.month == now.month && 
                    dateTime.year == now.year;
    
    final tomorrow = now.add(const Duration(days: 1));
    final isTomorrow = dateTime.day == tomorrow.day && 
                       dateTime.month == tomorrow.month && 
                       dateTime.year == tomorrow.year;
    
    final time = '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    
    if (isToday) {
      return 'Today at $time';
    } else if (isTomorrow) {
      return 'Tomorrow at $time';
    } else {
      return '${dateTime.month}/${dateTime.day}/${dateTime.year} at $time';
    }
  }

  void _handleAction(String action, ScheduledTap scheduledTap, SchedulerService service) {
    switch (action) {
      case 'reschedule':
        _showRescheduleDialog(scheduledTap, service);
        break;
      case 'cancel':
        _cancelScheduledTap(scheduledTap, service);
        break;
    }
  }

  Future<void> _showRescheduleDialog(ScheduledTap scheduledTap, SchedulerService service) async {
    final now = DateTime.now();
    final minTime = now.add(const Duration(minutes: 5));
    
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: scheduledTap.scheduledTime.isAfter(minTime) 
          ? scheduledTap.scheduledTime 
          : minTime,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    
    if (selectedDate == null || !mounted) return;
    
    final selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(scheduledTap.scheduledTime),
    );
    
    if (selectedTime == null || !mounted) return;
    
    final newDateTime = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );
    
    if (newDateTime.isBefore(minTime)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Scheduled time must be at least 5 minutes from now')),
      );
      return;
    }
    
    HapticFeedback.mediumImpact();
    
    try {
      await service.reschedule(scheduledTap.id, newDateTime);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tap rescheduled')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _cancelScheduledTap(ScheduledTap scheduledTap, SchedulerService service) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Scheduled Tap?'),
        content: const Text('This tap will not be sent.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Cancel Tap'),
          ),
        ],
      ),
    );
    
    if (confirmed == true) {
      HapticFeedback.mediumImpact();
      
      try {
        await service.cancelScheduledTap(scheduledTap.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Scheduled tap cancelled')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: ${e.toString()}')),
          );
        }
      }
    }
  }
}
