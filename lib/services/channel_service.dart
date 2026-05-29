import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'package:voicetap/models/channel.dart';
import 'package:voicetap/models/tap_message.dart';
import 'package:voicetap/models/service_error.dart';
import 'package:voicetap/services/local_database.dart';

/// Interface for channel management operations
abstract class IChannelService {
  Future<Channel> createChannel(String name, String description, ChannelCategory category, bool isPrivate);
  Future<void> deleteChannel(String channelId);
  Future<List<Channel>> getMyChannels();
  Future<List<Channel>> getSubscribedChannels();
  Future<List<Channel>> discoverChannels(ChannelCategory? category, String? query);
  Future<void> subscribe(String channelId, {String? inviteCode});
  Future<void> unsubscribe(String channelId);
  Future<void> postToChannel(String channelId, TapMessage tap);
  Stream<List<TapMessage>> getChannelFeed(String channelId);
  Future<String> generateInviteCode(String channelId);
}

/// Service for managing voice channels
class ChannelService implements IChannelService {
  static const String _baseUrl = 'https://api.voicetap.app/v1';
  static const int _maxChannelsFreeTier = 2;
  static const int _maxSubscriptionsFreeTier = 10;
  
  final LocalDatabase _localDb;
  final String? _authToken;
  final String _userId;
  final bool _isPremium;
  
  final _uuid = const Uuid();
  final Map<String, StreamController<List<TapMessage>>> _feedControllers = {};

  ChannelService({
    required LocalDatabase localDb,
    required String userId,
    String? authToken,
    bool isPremium = false,
  })  : _localDb = localDb,
        _userId = userId,
        _authToken = authToken,
        _isPremium = isPremium;

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (_authToken != null) 'Authorization': 'Bearer $_authToken',
  };

  @override
  Future<Channel> createChannel(
    String name,
    String description,
    ChannelCategory category,
    bool isPrivate,
  ) async {
    // Check tier-based limits for free users
    if (!_isPremium) {
      final myChannels = await getMyChannels();
      if (myChannels.length >= _maxChannelsFreeTier) {
        throw ServiceError.fromCode(
          ErrorCode.channelLimitReached,
          'Free tier users can create up to $_maxChannelsFreeTier channels',
        );
      }
    }

    final channelId = _uuid.v4();
    final now = DateTime.now();
    
    final channel = Channel(
      id: channelId,
      ownerId: _userId,
      ownerName: '', // Will be populated from user profile
      name: name,
      description: description,
      category: category,
      isPrivate: isPrivate,
      subscriberCount: 1, // Owner is auto-subscribed
      createdAt: now,
      inviteCode: isPrivate ? _generateInviteCodeString() : null,
    );

    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/channels'),
        headers: _headers,
        body: jsonEncode(channel.toJson()),
      );

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return Channel.fromJson(data);
      } else if (response.statusCode == 401) {
        throw ServiceError.fromCode(ErrorCode.unauthorized);
      } else {
        throw ServiceError.fromCode(ErrorCode.serverError, response.body);
      }
    } catch (e) {
      if (e is ServiceError) rethrow;
      throw ServiceError.network(e.toString());
    }
  }


  @override
  Future<void> deleteChannel(String channelId) async {
    try {
      final response = await http.delete(
        Uri.parse('$_baseUrl/channels/$channelId'),
        headers: _headers,
      );

      if (response.statusCode == 204 || response.statusCode == 200) {
        // Remove from local cache
        await _localDb.deleteChannelSubscription(channelId);
        return;
      } else if (response.statusCode == 404) {
        throw ServiceError.fromCode(ErrorCode.channelNotFound);
      } else if (response.statusCode == 403) {
        throw ServiceError.fromCode(ErrorCode.forbidden, 'Only channel owner can delete');
      } else {
        throw ServiceError.fromCode(ErrorCode.serverError, response.body);
      }
    } catch (e) {
      if (e is ServiceError) rethrow;
      throw ServiceError.network(e.toString());
    }
  }

  @override
  Future<List<Channel>> getMyChannels() async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/channels/mine'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((json) => Channel.fromJson(json)).toList();
      } else {
        throw ServiceError.fromCode(ErrorCode.serverError, response.body);
      }
    } catch (e) {
      if (e is ServiceError) rethrow;
      throw ServiceError.network(e.toString());
    }
  }

  @override
  Future<List<Channel>> getSubscribedChannels() async {
    try {
      // First try to get from local cache
      final cached = await _localDb.getChannelSubscriptions();
      if (cached.isNotEmpty) {
        return cached;
      }

      // Fetch from server
      final response = await http.get(
        Uri.parse('$_baseUrl/channels/subscribed'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final channels = data.map((json) => Channel.fromJson(json)).toList();
        
        // Cache locally
        for (final channel in channels) {
          await _localDb.insertChannelSubscription(channel);
        }
        
        return channels;
      } else {
        throw ServiceError.fromCode(ErrorCode.serverError, response.body);
      }
    } catch (e) {
      if (e is ServiceError) rethrow;
      throw ServiceError.network(e.toString());
    }
  }


  @override
  Future<List<Channel>> discoverChannels(ChannelCategory? category, String? query) async {
    try {
      final queryParams = <String, String>{};
      if (category != null) queryParams['category'] = category.name;
      if (query != null && query.isNotEmpty) queryParams['q'] = query;

      final uri = Uri.parse('$_baseUrl/channels/discover').replace(queryParameters: queryParams);
      final response = await http.get(uri, headers: _headers);

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        return data.map((json) => Channel.fromJson(json)).toList();
      } else {
        throw ServiceError.fromCode(ErrorCode.serverError, response.body);
      }
    } catch (e) {
      if (e is ServiceError) rethrow;
      throw ServiceError.network(e.toString());
    }
  }

  @override
  Future<void> subscribe(String channelId, {String? inviteCode}) async {
    // Check tier-based limits for free users
    if (!_isPremium) {
      final subscribed = await getSubscribedChannels();
      if (subscribed.length >= _maxSubscriptionsFreeTier) {
        throw ServiceError.fromCode(
          ErrorCode.subscriptionLimitReached,
          'Free tier users can subscribe to up to $_maxSubscriptionsFreeTier channels',
        );
      }
    }

    try {
      final body = <String, dynamic>{'channelId': channelId};
      if (inviteCode != null) body['inviteCode'] = inviteCode;

      final response = await http.post(
        Uri.parse('$_baseUrl/channels/$channelId/subscribe'),
        headers: _headers,
        body: jsonEncode(body),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final channel = Channel.fromJson(data);
        await _localDb.insertChannelSubscription(channel);
        return;
      } else if (response.statusCode == 403) {
        throw ServiceError.fromCode(ErrorCode.invalidInviteCode, 'Invalid or missing invite code');
      } else if (response.statusCode == 404) {
        throw ServiceError.fromCode(ErrorCode.channelNotFound);
      } else {
        throw ServiceError.fromCode(ErrorCode.serverError, response.body);
      }
    } catch (e) {
      if (e is ServiceError) rethrow;
      throw ServiceError.network(e.toString());
    }
  }

  @override
  Future<void> unsubscribe(String channelId) async {
    try {
      final response = await http.delete(
        Uri.parse('$_baseUrl/channels/$channelId/subscribe'),
        headers: _headers,
      );

      if (response.statusCode == 200 || response.statusCode == 204) {
        await _localDb.deleteChannelSubscription(channelId);
        return;
      } else if (response.statusCode == 404) {
        throw ServiceError.fromCode(ErrorCode.channelNotFound);
      } else {
        throw ServiceError.fromCode(ErrorCode.serverError, response.body);
      }
    } catch (e) {
      if (e is ServiceError) rethrow;
      throw ServiceError.network(e.toString());
    }
  }


  @override
  Future<void> postToChannel(String channelId, TapMessage tap) async {
    try {
      final tapWithChannel = tap.copyWith(channelId: channelId);
      
      final response = await http.post(
        Uri.parse('$_baseUrl/channels/$channelId/taps'),
        headers: _headers,
        body: jsonEncode(tapWithChannel.toJson()),
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        return;
      } else if (response.statusCode == 403) {
        throw ServiceError.fromCode(ErrorCode.forbidden, 'Not authorized to post to this channel');
      } else if (response.statusCode == 404) {
        throw ServiceError.fromCode(ErrorCode.channelNotFound);
      } else {
        throw ServiceError.fromCode(ErrorCode.serverError, response.body);
      }
    } catch (e) {
      if (e is ServiceError) rethrow;
      throw ServiceError.network(e.toString());
    }
  }

  @override
  Stream<List<TapMessage>> getChannelFeed(String channelId) {
    if (_feedControllers.containsKey(channelId)) {
      return _feedControllers[channelId]!.stream;
    }

    final controller = StreamController<List<TapMessage>>.broadcast(
      onListen: () => _startFeedPolling(channelId),
      onCancel: () => _stopFeedPolling(channelId),
    );
    
    _feedControllers[channelId] = controller;
    return controller.stream;
  }

  Future<void> _startFeedPolling(String channelId) async {
    // Initial fetch
    await _fetchAndEmitFeed(channelId);
    
    // Poll every 30 seconds for updates
    Timer.periodic(const Duration(seconds: 30), (timer) async {
      if (!_feedControllers.containsKey(channelId) || 
          _feedControllers[channelId]!.isClosed) {
        timer.cancel();
        return;
      }
      await _fetchAndEmitFeed(channelId);
    });
  }

  Future<void> _fetchAndEmitFeed(String channelId) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/channels/$channelId/taps'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final taps = data.map((json) => TapMessage.fromJson(json)).toList();
        
        if (_feedControllers.containsKey(channelId) && 
            !_feedControllers[channelId]!.isClosed) {
          _feedControllers[channelId]!.add(taps);
        }
      }
    } catch (e) {
      // Silently fail on polling errors
    }
  }

  void _stopFeedPolling(String channelId) {
    _feedControllers[channelId]?.close();
    _feedControllers.remove(channelId);
  }


  @override
  Future<String> generateInviteCode(String channelId) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/channels/$channelId/invite'),
        headers: _headers,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return data['inviteCode'] as String;
      } else if (response.statusCode == 403) {
        throw ServiceError.fromCode(ErrorCode.forbidden, 'Only channel owner can generate invite codes');
      } else if (response.statusCode == 404) {
        throw ServiceError.fromCode(ErrorCode.channelNotFound);
      } else {
        throw ServiceError.fromCode(ErrorCode.serverError, response.body);
      }
    } catch (e) {
      if (e is ServiceError) rethrow;
      throw ServiceError.network(e.toString());
    }
  }

  String _generateInviteCodeString() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = DateTime.now().millisecondsSinceEpoch;
    return List.generate(8, (i) => chars[(random + i * 7) % chars.length]).join();
  }

  /// Clean up resources
  void dispose() {
    for (final controller in _feedControllers.values) {
      controller.close();
    }
    _feedControllers.clear();
  }
}
