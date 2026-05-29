import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:voicetap/services/local_database.dart';

/// OfflineQueue service for managing pending operations when offline
/// Handles queuing, persistence, and auto-sync when connectivity is restored
class OfflineQueue {
  static final OfflineQueue _instance = OfflineQueue._internal();
  factory OfflineQueue() => _instance;
  OfflineQueue._internal();

  final LocalDatabase _db = LocalDatabase();
  final Connectivity _connectivity = Connectivity();
  
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isOnline = true;
  bool _isSyncing = false;
  
  final _queueController = StreamController<int>.broadcast();
  final _syncController = StreamController<SyncStatus>.broadcast();
  
  /// Stream of queue count changes
  Stream<int> get queueCountStream => _queueController.stream;
  
  /// Stream of sync status updates
  Stream<SyncStatus> get syncStatusStream => _syncController.stream;
  
  /// Current online status
  bool get isOnline => _isOnline;
  
  /// Whether sync is in progress
  bool get isSyncing => _isSyncing;

  /// Initialize the offline queue and start monitoring connectivity
  Future<void> initialize() async {
    // Check initial connectivity
    final results = await _connectivity.checkConnectivity();
    _isOnline = !results.contains(ConnectivityResult.none);
    
    // Listen for connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(_onConnectivityChanged);
    
    // Emit initial queue count
    final count = await _db.getQueueCount();
    _queueController.add(count);
  }

  void _onConnectivityChanged(List<ConnectivityResult> results) async {
    final wasOffline = !_isOnline;
    _isOnline = !results.contains(ConnectivityResult.none);
    
    // If we just came online, trigger sync
    if (wasOffline && _isOnline) {
      await syncPendingItems();
    }
  }

  /// Queue a tap for later sending
  Future<void> queueTap({
    required String id,
    required Map<String, dynamic> tapData,
    required String recipientId,
    DateTime? scheduledTime,
  }) async {
    await _db.queueTap({
      'id': id,
      'tap_json': jsonEncode(tapData),
      'recipient_id': recipientId,
      'scheduled_time': scheduledTime?.millisecondsSinceEpoch,
    });
    
    final count = await _db.getQueueCount();
    _queueController.add(count);
    
    // If online, try to sync immediately
    if (_isOnline && !_isSyncing) {
      await syncPendingItems();
    }
  }

  /// Get all pending items in the queue
  Future<List<QueuedTap>> getPendingItems() async {
    final items = await _db.getPendingTaps();
    return items.map((item) => QueuedTap.fromMap(item)).toList();
  }

  /// Get the current queue count
  Future<int> getQueueCount() async {
    return await _db.getQueueCount();
  }

  /// Check if queue exceeds warning threshold
  Future<bool> isQueueOverThreshold({int threshold = 20}) async {
    final count = await getQueueCount();
    return count > threshold;
  }

  /// Sync all pending items
  /// Returns the number of successfully synced items
  Future<SyncResult> syncPendingItems() async {
    if (_isSyncing || !_isOnline) {
      return SyncResult(synced: 0, failed: 0, remaining: await getQueueCount());
    }
    
    _isSyncing = true;
    _syncController.add(SyncStatus.syncing);
    
    int synced = 0;
    int failed = 0;
    
    try {
      final pendingItems = await getPendingItems();
      final startTime = DateTime.now();
      
      for (final item in pendingItems) {
        // Check if we've exceeded 30 second sync window
        if (DateTime.now().difference(startTime).inSeconds > 30) {
          break;
        }
        
        try {
          // Mark as processing
          await _db.updateQueueStatus(item.id, 'processing');
          
          // Attempt to send (this would call the actual TapService)
          final success = await _sendQueuedTap(item);
          
          if (success) {
            await _db.removeFromQueue(item.id);
            synced++;
          } else {
            await _db.incrementRetryCount(item.id);
            await _db.updateQueueStatus(item.id, 'pending');
            failed++;
          }
        } catch (e) {
          print('OfflineQueue: Error syncing item ${item.id}: $e');
          await _db.incrementRetryCount(item.id);
          await _db.updateQueueStatus(item.id, 'pending');
          failed++;
        }
      }
      
      final remaining = await getQueueCount();
      _queueController.add(remaining);
      _syncController.add(remaining > 0 ? SyncStatus.partial : SyncStatus.complete);
      
      return SyncResult(synced: synced, failed: failed, remaining: remaining);
    } finally {
      _isSyncing = false;
    }
  }

  /// Send a queued tap (placeholder - will be connected to TapService)
  Future<bool> _sendQueuedTap(QueuedTap item) async {
    // This will be implemented to call the actual TapService
    // For now, simulate network call
    await Future.delayed(const Duration(milliseconds: 100));
    
    // In real implementation:
    // final tapService = TapService();
    // return await tapService.sendQueuedTap(item);
    
    return true; // Placeholder
  }

  /// Remove a specific item from the queue
  Future<void> removeItem(String id) async {
    await _db.removeFromQueue(id);
    final count = await _db.getQueueCount();
    _queueController.add(count);
  }

  /// Clear all items from the queue
  Future<void> clearQueue() async {
    final items = await getPendingItems();
    for (final item in items) {
      await _db.removeFromQueue(item.id);
    }
    _queueController.add(0);
  }

  /// Dispose resources
  void dispose() {
    _connectivitySubscription?.cancel();
    _queueController.close();
    _syncController.close();
  }
}

/// Represents a queued tap waiting to be sent
class QueuedTap {
  final String id;
  final Map<String, dynamic> tapData;
  final String recipientId;
  final DateTime? scheduledTime;
  final DateTime createdAt;
  final int retryCount;
  final String status;

  QueuedTap({
    required this.id,
    required this.tapData,
    required this.recipientId,
    this.scheduledTime,
    required this.createdAt,
    required this.retryCount,
    required this.status,
  });

  factory QueuedTap.fromMap(Map<String, dynamic> map) {
    return QueuedTap(
      id: map['id'] as String,
      tapData: jsonDecode(map['tap_json'] as String) as Map<String, dynamic>,
      recipientId: map['recipient_id'] as String,
      scheduledTime: map['scheduled_time'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(map['scheduled_time'] as int)
          : null,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      retryCount: map['retry_count'] as int? ?? 0,
      status: map['status'] as String? ?? 'pending',
    );
  }
}

/// Result of a sync operation
class SyncResult {
  final int synced;
  final int failed;
  final int remaining;

  SyncResult({
    required this.synced,
    required this.failed,
    required this.remaining,
  });

  bool get isComplete => remaining == 0;
}

/// Status of sync operation
enum SyncStatus {
  idle,
  syncing,
  complete,
  partial,
  failed,
}
