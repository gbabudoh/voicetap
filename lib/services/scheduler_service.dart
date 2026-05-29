import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'package:workmanager/workmanager.dart';
import 'package:voicetap/models/tap_message.dart';
import 'package:voicetap/models/scheduled_tap.dart';
import 'package:voicetap/models/service_error.dart';
import 'package:voicetap/services/local_database.dart';

/// Interface for scheduled tap operations
abstract class ISchedulerService {
  Future<ScheduledTap> scheduleTap(TapMessage tap, DateTime scheduledTime, String recipientId);
  Future<void> cancelScheduledTap(String scheduledTapId);
  Future<void> reschedule(String scheduledTapId, DateTime newTime);
  Future<List<ScheduledTap>> getPendingScheduledTaps();
  Stream<ScheduledTapStatus> watchScheduledTap(String scheduledTapId);
}

/// Background task name for scheduled tap delivery
const String scheduledTapTaskName = 'com.voicetap.scheduledTap';

/// Service for managing scheduled tap delivery
class SchedulerService implements ISchedulerService {
  static const String _baseUrl = 'https://api.voicetap.app/v1';
  static const Duration _minimumOffset = Duration(minutes: 5);
  static const Duration _offlineGracePeriod = Duration(hours: 1);
  
  final LocalDatabase _localDb;
  final String? _authToken;
  final _uuid = const Uuid();
  
  final Map<String, StreamController<ScheduledTapStatus>> _statusControllers = {};

  SchedulerService({
    required LocalDatabase localDb,
    String? authToken,
  })  : _localDb = localDb,
        _authToken = authToken;

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (_authToken != null) 'Authorization': 'Bearer $_authToken',
  };

  /// Initialize the scheduler service and register background tasks
  Future<void> initialize() async {
    await Workmanager().initialize(
      _callbackDispatcher,
      isInDebugMode: false,
    );
  }

  @override
  Future<ScheduledTap> scheduleTap(
    TapMessage tap,
    DateTime scheduledTime,
    String recipientId,
  ) async {
    // Validate minimum offset (5 minutes in the future)
    final now = DateTime.now();
    final minimumTime = now.add(_minimumOffset);
    
    if (scheduledTime.isBefore(minimumTime)) {
      throw ServiceError.fromCode(
        ErrorCode.scheduledTimeTooSoon,
        'Scheduled time must be at least 5 minutes in the future',
      );
    }

    final scheduledTapId = _uuid.v4();
    final scheduledTap = ScheduledTap(
      id: scheduledTapId,
      tap: tap,
      recipientId: recipientId,
      scheduledTime: scheduledTime,
      status: ScheduledTapStatus.pending,
      createdAt: now,
    );

    // Store locally for persistence
    await _localDb.insertScheduledTap(scheduledTap);

    // Register background task
    final delay = scheduledTime.difference(now);
    await Workmanager().registerOneOffTask(
      scheduledTapId,
      scheduledTapTaskName,
      initialDelay: delay,
      inputData: {
        'scheduledTapId': scheduledTapId,
        'tapJson': jsonEncode(tap.toJson()),
        'recipientId': recipientId,
      },
      constraints: Constraints(
        networkType: NetworkType.connected,
      ),
    );

    return scheduledTap;
  }


  @override
  Future<void> cancelScheduledTap(String scheduledTapId) async {
    // Cancel background task
    await Workmanager().cancelByUniqueName(scheduledTapId);
    
    // Update local status
    await _localDb.updateScheduledTapStatus(scheduledTapId, ScheduledTapStatus.cancelled);
    
    // Notify listeners
    _emitStatus(scheduledTapId, ScheduledTapStatus.cancelled);
  }

  @override
  Future<void> reschedule(String scheduledTapId, DateTime newTime) async {
    // Validate minimum offset
    final now = DateTime.now();
    final minimumTime = now.add(_minimumOffset);
    
    if (newTime.isBefore(minimumTime)) {
      throw ServiceError.fromCode(
        ErrorCode.scheduledTimeTooSoon,
        'Scheduled time must be at least 5 minutes in the future',
      );
    }

    // Get existing scheduled tap
    final existing = await _localDb.getScheduledTap(scheduledTapId);
    if (existing == null) {
      throw ServiceError.fromCode(ErrorCode.scheduledTapNotFound);
    }

    if (existing.status != ScheduledTapStatus.pending) {
      throw ServiceError.fromCode(
        ErrorCode.scheduledTapExpired,
        'Can only reschedule pending taps',
      );
    }

    // Cancel existing task
    await Workmanager().cancelByUniqueName(scheduledTapId);

    // Update local storage
    await _localDb.updateScheduledTapTime(scheduledTapId, newTime);

    // Register new background task
    final delay = newTime.difference(now);
    await Workmanager().registerOneOffTask(
      scheduledTapId,
      scheduledTapTaskName,
      initialDelay: delay,
      inputData: {
        'scheduledTapId': scheduledTapId,
        'tapJson': jsonEncode(existing.tap.toJson()),
        'recipientId': existing.recipientId,
      },
      constraints: Constraints(
        networkType: NetworkType.connected,
      ),
    );
  }

  @override
  Future<List<ScheduledTap>> getPendingScheduledTaps() async {
    return await _localDb.getPendingScheduledTaps();
  }


  @override
  Stream<ScheduledTapStatus> watchScheduledTap(String scheduledTapId) {
    if (_statusControllers.containsKey(scheduledTapId)) {
      return _statusControllers[scheduledTapId]!.stream;
    }

    final controller = StreamController<ScheduledTapStatus>.broadcast(
      onCancel: () {
        _statusControllers[scheduledTapId]?.close();
        _statusControllers.remove(scheduledTapId);
      },
    );
    
    _statusControllers[scheduledTapId] = controller;
    
    // Emit current status
    _localDb.getScheduledTap(scheduledTapId).then((tap) {
      if (tap != null && !controller.isClosed) {
        controller.add(tap.status);
      }
    });
    
    return controller.stream;
  }

  void _emitStatus(String scheduledTapId, ScheduledTapStatus status) {
    if (_statusControllers.containsKey(scheduledTapId) &&
        !_statusControllers[scheduledTapId]!.isClosed) {
      _statusControllers[scheduledTapId]!.add(status);
    }
  }

  /// Send a scheduled tap (called from background task)
  Future<void> sendScheduledTap(String scheduledTapId, String tapJson, String recipientId) async {
    try {
      final tap = TapMessage.fromJson(jsonDecode(tapJson));
      
      final response = await http.post(
        Uri.parse('$_baseUrl/taps'),
        headers: _headers,
        body: jsonEncode({
          'tap': tap.toJson(),
          'recipientId': recipientId,
        }),
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        await _localDb.updateScheduledTapStatus(scheduledTapId, ScheduledTapStatus.sent);
        await _localDb.updateScheduledTapSentAt(scheduledTapId, DateTime.now());
        _emitStatus(scheduledTapId, ScheduledTapStatus.sent);
      } else {
        await _localDb.updateScheduledTapStatus(scheduledTapId, ScheduledTapStatus.failed);
        await _localDb.updateScheduledTapFailureReason(scheduledTapId, response.body);
        _emitStatus(scheduledTapId, ScheduledTapStatus.failed);
      }
    } catch (e) {
      await _localDb.updateScheduledTapStatus(scheduledTapId, ScheduledTapStatus.failed);
      await _localDb.updateScheduledTapFailureReason(scheduledTapId, e.toString());
      _emitStatus(scheduledTapId, ScheduledTapStatus.failed);
    }
  }

  /// Check for expired scheduled taps (past grace period)
  Future<void> checkExpiredTaps() async {
    final pending = await getPendingScheduledTaps();
    final now = DateTime.now();
    
    for (final tap in pending) {
      final gracePeriodEnd = tap.scheduledTime.add(_offlineGracePeriod);
      if (now.isAfter(gracePeriodEnd)) {
        await _localDb.updateScheduledTapStatus(tap.id, ScheduledTapStatus.failed);
        await _localDb.updateScheduledTapFailureReason(
          tap.id, 
          'Offline grace period expired',
        );
        _emitStatus(tap.id, ScheduledTapStatus.failed);
      }
    }
  }

  void dispose() {
    for (final controller in _statusControllers.values) {
      controller.close();
    }
    _statusControllers.clear();
  }
}

/// Background task callback dispatcher
@pragma('vm:entry-point')
void _callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task == scheduledTapTaskName && inputData != null) {
      // Note: In a real implementation, you'd need to initialize the service
      // and database here. This is a simplified version.
      final scheduledTapId = inputData['scheduledTapId'] as String;
      final tapJson = inputData['tapJson'] as String;
      final recipientId = inputData['recipientId'] as String;
      
      // Send the tap via HTTP
      try {
        final response = await http.post(
          Uri.parse('https://api.voicetap.app/v1/taps'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'tap': jsonDecode(tapJson),
            'recipientId': recipientId,
          }),
        );
        return response.statusCode == 201 || response.statusCode == 200;
      } catch (e) {
        return false;
      }
    }
    return true;
  });
}
