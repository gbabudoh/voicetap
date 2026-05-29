import 'dart:async';
import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:voicetap/models/channel.dart';
import 'package:voicetap/models/scheduled_tap.dart';
import 'package:voicetap/models/tap_message.dart';
import 'package:voicetap/models/voice_reaction.dart';

/// LocalDatabase service for managing SQLite storage
/// Handles offline queue, cached taps, cached ads, keywords, voiceprints, and channel subscriptions
class LocalDatabase {
  static final LocalDatabase _instance = LocalDatabase._internal();
  factory LocalDatabase() => _instance;
  LocalDatabase._internal();

  Database? _database;
  static const int _databaseVersion = 2;
  static const String _databaseName = 'voicetap.db';

  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _databaseName);

    return await openDatabase(
      path,
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // Offline queue for pending taps
    await db.execute('''
      CREATE TABLE offline_queue (
        id TEXT PRIMARY KEY,
        tap_json TEXT NOT NULL,
        recipient_id TEXT NOT NULL,
        scheduled_time INTEGER,
        created_at INTEGER NOT NULL,
        retry_count INTEGER DEFAULT 0,
        last_retry_at INTEGER,
        status TEXT DEFAULT 'pending'
      )
    ''');

    // Cached taps for offline playback
    await db.execute('''
      CREATE TABLE cached_taps (
        id TEXT PRIMARY KEY,
        tap_json TEXT NOT NULL,
        audio_path TEXT,
        cached_at INTEGER NOT NULL,
        expires_at INTEGER NOT NULL
      )
    ''');

    // Cached ads for offline playback
    await db.execute('''
      CREATE TABLE cached_ads (
        id TEXT PRIMARY KEY,
        ad_json TEXT NOT NULL,
        audio_path TEXT NOT NULL,
        cached_at INTEGER NOT NULL,
        impression_count INTEGER DEFAULT 0,
        last_shown_at INTEGER
      )
    ''');

    // Alert keywords configuration
    await db.execute('''
      CREATE TABLE alert_keywords (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        keyword TEXT NOT NULL UNIQUE,
        sensitivity TEXT DEFAULT 'normal',
        created_at INTEGER NOT NULL
      )
    ''');

    // Voice biometric data (encrypted)
    await db.execute('''
      CREATE TABLE voiceprint (
        user_id TEXT PRIMARY KEY,
        embedding_encrypted BLOB NOT NULL,
        created_at INTEGER NOT NULL,
        enrollment_samples INTEGER NOT NULL
      )
    ''');

    // Channel subscriptions
    await db.execute('''
      CREATE TABLE channel_subscriptions (
        channel_id TEXT PRIMARY KEY,
        channel_json TEXT NOT NULL,
        subscribed_at INTEGER NOT NULL
      )
    ''');

    // Scheduled taps
    await db.execute('''
      CREATE TABLE scheduled_taps (
        id TEXT PRIMARY KEY,
        tap_json TEXT NOT NULL,
        recipient_id TEXT NOT NULL,
        scheduled_time INTEGER NOT NULL,
        status TEXT DEFAULT 'pending',
        sent_at INTEGER,
        failure_reason TEXT,
        created_at INTEGER NOT NULL
      )
    ''');

    // Ad impressions tracking
    await db.execute('''
      CREATE TABLE ad_impressions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        ad_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        impression_date TEXT NOT NULL,
        listen_duration INTEGER NOT NULL,
        was_skipped INTEGER DEFAULT 0,
        skip_time INTEGER,
        created_at INTEGER NOT NULL
      )
    ''');

    // User preferences
    await db.execute('''
      CREATE TABLE user_preferences (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    // Create indexes for performance
    await db.execute('CREATE INDEX idx_offline_queue_status ON offline_queue(status)');
    await db.execute('CREATE INDEX idx_cached_taps_expires ON cached_taps(expires_at)');
    await db.execute('CREATE INDEX idx_ad_impressions_date ON ad_impressions(ad_id, user_id, impression_date)');

    // Voice reactions table
    await db.execute('''
      CREATE TABLE voice_reactions (
        id TEXT PRIMARY KEY,
        tap_id TEXT NOT NULL,
        sender_id TEXT NOT NULL,
        sender_name TEXT NOT NULL,
        type TEXT NOT NULL,
        audio_url TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_voice_reactions_tap ON voice_reactions(tap_id)');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Handle future migrations here
    if (oldVersion < 2) {
      // Add voice reactions table
      await db.execute('''
        CREATE TABLE IF NOT EXISTS voice_reactions (
          id TEXT PRIMARY KEY,
          tap_id TEXT NOT NULL,
          sender_id TEXT NOT NULL,
          sender_name TEXT NOT NULL,
          type TEXT NOT NULL,
          audio_url TEXT,
          created_at INTEGER NOT NULL
        )
      ''');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_voice_reactions_tap ON voice_reactions(tap_id)');
    }
  }

  // ==================== Offline Queue Operations ====================

  Future<void> queueTap(Map<String, dynamic> tapData) async {
    final db = await database;
    await db.insert('offline_queue', {
      'id': tapData['id'],
      'tap_json': tapData['tap_json'],
      'recipient_id': tapData['recipient_id'],
      'scheduled_time': tapData['scheduled_time'],
      'created_at': DateTime.now().millisecondsSinceEpoch,
      'status': 'pending',
    });
  }

  Future<List<Map<String, dynamic>>> getPendingTaps() async {
    final db = await database;
    return await db.query(
      'offline_queue',
      where: 'status = ?',
      whereArgs: ['pending'],
      orderBy: 'created_at ASC',
    );
  }

  Future<void> updateQueueStatus(String id, String status) async {
    final db = await database;
    await db.update(
      'offline_queue',
      {'status': status, 'last_retry_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> incrementRetryCount(String id) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE offline_queue SET retry_count = retry_count + 1, last_retry_at = ? WHERE id = ?',
      [DateTime.now().millisecondsSinceEpoch, id],
    );
  }

  Future<void> removeFromQueue(String id) async {
    final db = await database;
    await db.delete('offline_queue', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> getQueueCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM offline_queue WHERE status = ?', ['pending']);
    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ==================== Cached Taps Operations ====================

  Future<void> cacheTap(Map<String, dynamic> tapData) async {
    final db = await database;
    await db.insert(
      'cached_taps',
      {
        'id': tapData['id'],
        'tap_json': tapData['tap_json'],
        'audio_path': tapData['audio_path'],
        'cached_at': DateTime.now().millisecondsSinceEpoch,
        'expires_at': tapData['expires_at'],
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getCachedTaps({int limit = 50}) async {
    final db = await database;
    return await db.query(
      'cached_taps',
      orderBy: 'cached_at DESC',
      limit: limit,
    );
  }

  Future<Map<String, dynamic>?> getCachedTap(String id) async {
    final db = await database;
    final results = await db.query('cached_taps', where: 'id = ?', whereArgs: [id]);
    return results.isNotEmpty ? results.first : null;
  }

  Future<void> removeCachedTap(String id) async {
    final db = await database;
    await db.delete('cached_taps', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> cleanExpiredTaps() async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.delete('cached_taps', where: 'expires_at < ?', whereArgs: [now]);
  }

  Future<int> getCachedTapCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM cached_taps');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<void> enforceMaxCachedTaps(int maxCount) async {
    final db = await database;
    final count = await getCachedTapCount();
    if (count > maxCount) {
      final excess = count - maxCount;
      await db.rawDelete(
        'DELETE FROM cached_taps WHERE id IN (SELECT id FROM cached_taps ORDER BY cached_at ASC LIMIT ?)',
        [excess],
      );
    }
  }

  // ==================== Cached Ads Operations ====================

  Future<void> cacheAd(Map<String, dynamic> adData) async {
    final db = await database;
    await db.insert(
      'cached_ads',
      {
        'id': adData['id'],
        'ad_json': adData['ad_json'],
        'audio_path': adData['audio_path'],
        'cached_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getCachedAds({int limit = 5}) async {
    final db = await database;
    return await db.query('cached_ads', orderBy: 'cached_at DESC', limit: limit);
  }

  Future<void> updateAdImpression(String adId) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE cached_ads SET impression_count = impression_count + 1, last_shown_at = ? WHERE id = ?',
      [DateTime.now().millisecondsSinceEpoch, adId],
    );
  }

  Future<void> removeCachedAd(String id) async {
    final db = await database;
    await db.delete('cached_ads', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> getCachedAdCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM cached_ads');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<void> enforceMaxCachedAds(int maxCount) async {
    final db = await database;
    final count = await getCachedAdCount();
    if (count > maxCount) {
      final excess = count - maxCount;
      await db.rawDelete(
        'DELETE FROM cached_ads WHERE id IN (SELECT id FROM cached_ads ORDER BY cached_at ASC LIMIT ?)',
        [excess],
      );
    }
  }

  // ==================== Alert Keywords Operations ====================

  Future<void> addKeyword(String keyword, {String sensitivity = 'normal'}) async {
    final db = await database;
    await db.insert(
      'alert_keywords',
      {
        'keyword': keyword.toLowerCase(),
        'sensitivity': sensitivity,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<Map<String, dynamic>>> getKeywords() async {
    final db = await database;
    return await db.query('alert_keywords', orderBy: 'created_at ASC');
  }

  Future<void> removeKeyword(String keyword) async {
    final db = await database;
    await db.delete('alert_keywords', where: 'keyword = ?', whereArgs: [keyword.toLowerCase()]);
  }

  Future<void> updateKeywordSensitivity(String keyword, String sensitivity) async {
    final db = await database;
    await db.update(
      'alert_keywords',
      {'sensitivity': sensitivity},
      where: 'keyword = ?',
      whereArgs: [keyword.toLowerCase()],
    );
  }

  Future<int> getKeywordCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM alert_keywords');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ==================== Voiceprint Operations ====================

  Future<void> saveVoiceprint(String userId, List<int> encryptedEmbedding, int enrollmentSamples) async {
    final db = await database;
    await db.insert(
      'voiceprint',
      {
        'user_id': userId,
        'embedding_encrypted': encryptedEmbedding,
        'created_at': DateTime.now().millisecondsSinceEpoch,
        'enrollment_samples': enrollmentSamples,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, dynamic>?> getVoiceprint(String userId) async {
    final db = await database;
    final results = await db.query('voiceprint', where: 'user_id = ?', whereArgs: [userId]);
    return results.isNotEmpty ? results.first : null;
  }

  Future<void> deleteVoiceprint(String userId) async {
    final db = await database;
    await db.delete('voiceprint', where: 'user_id = ?', whereArgs: [userId]);
  }

  Future<bool> hasVoiceprint(String userId) async {
    final voiceprint = await getVoiceprint(userId);
    return voiceprint != null;
  }

  // ==================== Channel Subscriptions Operations ====================

  Future<void> insertChannelSubscription(Channel channel) async {
    final db = await database;
    await db.insert(
      'channel_subscriptions',
      {
        'channel_id': channel.id,
        'channel_json': jsonEncode(channel.toJson()),
        'subscribed_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Channel>> getChannelSubscriptions() async {
    final db = await database;
    final results = await db.query('channel_subscriptions', orderBy: 'subscribed_at DESC');
    return results.map((row) {
      final json = jsonDecode(row['channel_json'] as String);
      return Channel.fromJson(json);
    }).toList();
  }

  Future<void> deleteChannelSubscription(String channelId) async {
    final db = await database;
    await db.delete('channel_subscriptions', where: 'channel_id = ?', whereArgs: [channelId]);
  }

  Future<void> subscribeToChannel(Map<String, dynamic> channelData) async {
    final db = await database;
    await db.insert(
      'channel_subscriptions',
      {
        'channel_id': channelData['channel_id'],
        'channel_json': channelData['channel_json'],
        'subscribed_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getSubscribedChannels() async {
    final db = await database;
    return await db.query('channel_subscriptions', orderBy: 'subscribed_at DESC');
  }

  Future<void> unsubscribeFromChannel(String channelId) async {
    final db = await database;
    await db.delete('channel_subscriptions', where: 'channel_id = ?', whereArgs: [channelId]);
  }

  Future<bool> isSubscribedToChannel(String channelId) async {
    final db = await database;
    final results = await db.query('channel_subscriptions', where: 'channel_id = ?', whereArgs: [channelId]);
    return results.isNotEmpty;
  }

  Future<int> getSubscribedChannelCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM channel_subscriptions');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ==================== Scheduled Taps Operations ====================

  Future<void> insertScheduledTap(ScheduledTap scheduledTap) async {
    final db = await database;
    await db.insert(
      'scheduled_taps',
      {
        'id': scheduledTap.id,
        'tap_json': jsonEncode(scheduledTap.tap.toJson()),
        'recipient_id': scheduledTap.recipientId,
        'scheduled_time': scheduledTap.scheduledTime.millisecondsSinceEpoch,
        'status': scheduledTap.status.name,
        'sent_at': scheduledTap.sentAt?.millisecondsSinceEpoch,
        'failure_reason': scheduledTap.failureReason,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<ScheduledTap?> getScheduledTap(String id) async {
    final db = await database;
    final results = await db.query('scheduled_taps', where: 'id = ?', whereArgs: [id]);
    if (results.isEmpty) return null;
    return _scheduledTapFromRow(results.first);
  }

  Future<List<ScheduledTap>> getPendingScheduledTaps() async {
    final db = await database;
    final results = await db.query(
      'scheduled_taps',
      where: 'status = ?',
      whereArgs: ['pending'],
      orderBy: 'scheduled_time ASC',
    );
    return results.map(_scheduledTapFromRow).toList();
  }

  Future<void> updateScheduledTapStatus(String id, ScheduledTapStatus status) async {
    final db = await database;
    await db.update(
      'scheduled_taps',
      {'status': status.name},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateScheduledTapTime(String id, DateTime newTime) async {
    final db = await database;
    await db.update(
      'scheduled_taps',
      {'scheduled_time': newTime.millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateScheduledTapSentAt(String id, DateTime sentAt) async {
    final db = await database;
    await db.update(
      'scheduled_taps',
      {'sent_at': sentAt.millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateScheduledTapFailureReason(String id, String reason) async {
    final db = await database;
    await db.update(
      'scheduled_taps',
      {'failure_reason': reason},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteScheduledTap(String id) async {
    final db = await database;
    await db.delete('scheduled_taps', where: 'id = ?', whereArgs: [id]);
  }

  ScheduledTap _scheduledTapFromRow(Map<String, dynamic> row) {
    final tapJson = jsonDecode(row['tap_json'] as String);
    return ScheduledTap(
      id: row['id'] as String,
      tap: TapMessage.fromJson(tapJson),
      recipientId: row['recipient_id'] as String,
      scheduledTime: DateTime.fromMillisecondsSinceEpoch(row['scheduled_time'] as int),
      status: ScheduledTapStatus.values.firstWhere(
        (e) => e.name == row['status'],
        orElse: () => ScheduledTapStatus.pending,
      ),
      sentAt: row['sent_at'] != null 
          ? DateTime.fromMillisecondsSinceEpoch(row['sent_at'] as int) 
          : null,
      failureReason: row['failure_reason'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
    );
  }

  // ==================== Ad Impressions Operations ====================

  Future<void> recordAdImpression({
    required String adId,
    required String userId,
    required int listenDuration,
    bool wasSkipped = false,
    int? skipTime,
  }) async {
    final db = await database;
    final today = DateTime.now().toIso8601String().substring(0, 10);
    await db.insert('ad_impressions', {
      'ad_id': adId,
      'user_id': userId,
      'impression_date': today,
      'listen_duration': listenDuration,
      'was_skipped': wasSkipped ? 1 : 0,
      'skip_time': skipTime,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<int> getAdImpressionCountToday(String adId, String userId) async {
    final db = await database;
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM ad_impressions WHERE ad_id = ? AND user_id = ? AND impression_date = ?',
      [adId, userId, today],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ==================== User Preferences Operations ====================

  Future<void> setPreference(String key, String value) async {
    final db = await database;
    await db.insert(
      'user_preferences',
      {
        'key': key,
        'value': value,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> getPreference(String key) async {
    final db = await database;
    final results = await db.query('user_preferences', where: 'key = ?', whereArgs: [key]);
    return results.isNotEmpty ? results.first['value'] as String : null;
  }

  Future<void> removePreference(String key) async {
    final db = await database;
    await db.delete('user_preferences', where: 'key = ?', whereArgs: [key]);
  }

  // ==================== Utility Operations ====================

  // ==================== Voice Reactions Operations ====================

  Future<void> saveReaction(VoiceReaction reaction) async {
    final db = await database;
    await db.insert(
      'voice_reactions',
      {
        'id': reaction.id,
        'tap_id': reaction.tapId,
        'sender_id': reaction.senderId,
        'sender_name': reaction.senderName,
        'type': reaction.type.name,
        'audio_url': reaction.audioUrl,
        'created_at': reaction.createdAt.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<VoiceReaction>> getReactionsForTap(String tapId) async {
    final db = await database;
    final results = await db.query(
      'voice_reactions',
      where: 'tap_id = ?',
      whereArgs: [tapId],
      orderBy: 'created_at ASC',
    );
    return results.map((row) => VoiceReaction(
      id: row['id'] as String,
      tapId: row['tap_id'] as String,
      senderId: row['sender_id'] as String,
      senderName: row['sender_name'] as String,
      type: ReactionType.values.firstWhere(
        (t) => t.name == row['type'],
        orElse: () => ReactionType.custom,
      ),
      audioUrl: row['audio_url'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
    )).toList();
  }

  Future<void> deleteReaction(String reactionId) async {
    final db = await database;
    await db.delete('voice_reactions', where: 'id = ?', whereArgs: [reactionId]);
  }

  Future<void> deleteReactionsForTap(String tapId) async {
    final db = await database;
    await db.delete('voice_reactions', where: 'tap_id = ?', whereArgs: [tapId]);
  }

  // ==================== Clear All Data ====================

  Future<void> clearAllData() async {
    final db = await database;
    await db.delete('offline_queue');
    await db.delete('cached_taps');
    await db.delete('cached_ads');
    await db.delete('alert_keywords');
    await db.delete('voiceprint');
    await db.delete('channel_subscriptions');
    await db.delete('ad_impressions');
    await db.delete('user_preferences');
    await db.delete('voice_reactions');
  }

  Future<void> close() async {
    final db = await database;
    await db.close();
    _database = null;
  }
}
