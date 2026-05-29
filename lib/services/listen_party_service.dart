import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:voicetap/models/listen_party.dart';
import 'package:voicetap/models/voice_reaction.dart';
import 'package:voicetap/models/service_error.dart';

/// Interface for listen party operations
abstract class IListenPartyService {
  Future<ListenParty> createParty(String tapId);
  Future<void> inviteToParty(String partyId, List<String> userIds);
  Future<void> joinParty(String partyId);
  Future<void> leaveParty(String partyId);
  Future<void> play(String partyId);
  Future<void> pause(String partyId);
  Future<void> sendReaction(String partyId, VoiceReaction reaction);
  Stream<ListenPartyState> watchPartyState(String partyId);
  Stream<List<VoiceReaction>> watchReactions(String partyId);
}

/// State updates for listen party
class ListenPartyState {
  final ListenPartyPlaybackState playbackState;
  final Duration currentPosition;
  final List<PartyParticipant> participants;
  final String? hostId;

  const ListenPartyState({
    required this.playbackState,
    required this.currentPosition,
    required this.participants,
    this.hostId,
  });

  factory ListenPartyState.fromJson(Map<String, dynamic> json) {
    return ListenPartyState(
      playbackState: ListenPartyPlaybackState.values.firstWhere(
        (e) => e.name == json['playbackState'],
        orElse: () => ListenPartyPlaybackState.waiting,
      ),
      currentPosition: Duration(milliseconds: json['currentPosition'] ?? 0),
      participants: (json['participants'] as List<dynamic>?)
          ?.map((p) => PartyParticipant.fromJson(p))
          .toList() ?? [],
      hostId: json['hostId'],
    );
  }
}


/// Service for managing synchronized listen parties
class ListenPartyService implements IListenPartyService {
  static const String _baseUrl = 'https://api.voicetap.app/v1';
  static const String _wsUrl = 'wss://api.voicetap.app/ws';
  static const int _maxParticipants = 8;
  static const Duration _reconnectTimeout = Duration(seconds: 30);
  
  final String? _authToken;
  final String _userId;
  final _uuid = const Uuid();
  
  WebSocketChannel? _channel;
  String? _currentPartyId;
  Timer? _reconnectTimer;
  
  final _stateController = StreamController<ListenPartyState>.broadcast();
  final _reactionsController = StreamController<List<VoiceReaction>>.broadcast();
  final List<VoiceReaction> _recentReactions = [];

  ListenPartyService({
    required String userId,
    String? authToken,
  })  : _userId = userId,
        _authToken = authToken;

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (_authToken != null) 'Authorization': 'Bearer $_authToken',
  };

  @override
  Future<ListenParty> createParty(String tapId) async {
    try {
      final partyId = _uuid.v4();
      
      final response = await http.post(
        Uri.parse('$_baseUrl/parties'),
        headers: _headers,
        body: jsonEncode({
          'id': partyId,
          'tapId': tapId,
          'hostId': _userId,
        }),
      );

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final party = ListenParty.fromJson(data);
        
        // Connect to WebSocket for real-time updates
        await _connectToParty(party.id);
        
        return party;
      } else {
        throw ServiceError.fromCode(ErrorCode.serverError, response.body);
      }
    } catch (e) {
      if (e is ServiceError) rethrow;
      throw ServiceError.network(e.toString());
    }
  }


  @override
  Future<void> inviteToParty(String partyId, List<String> userIds) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/parties/$partyId/invite'),
        headers: _headers,
        body: jsonEncode({'userIds': userIds}),
      );

      if (response.statusCode != 200 && response.statusCode != 201) {
        if (response.statusCode == 404) {
          throw ServiceError.fromCode(ErrorCode.partyNotFound);
        }
        throw ServiceError.fromCode(ErrorCode.serverError, response.body);
      }
    } catch (e) {
      if (e is ServiceError) rethrow;
      throw ServiceError.network(e.toString());
    }
  }

  @override
  Future<void> joinParty(String partyId) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/parties/$partyId/join'),
        headers: _headers,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final participantCount = data['participantCount'] as int? ?? 0;
        
        if (participantCount >= _maxParticipants) {
          throw ServiceError.fromCode(ErrorCode.partyFull);
        }
        
        await _connectToParty(partyId);
      } else if (response.statusCode == 404) {
        throw ServiceError.fromCode(ErrorCode.partyNotFound);
      } else if (response.statusCode == 409) {
        throw ServiceError.fromCode(ErrorCode.alreadyInParty);
      } else {
        throw ServiceError.fromCode(ErrorCode.serverError, response.body);
      }
    } catch (e) {
      if (e is ServiceError) rethrow;
      throw ServiceError.network(e.toString());
    }
  }

  @override
  Future<void> leaveParty(String partyId) async {
    try {
      await http.post(
        Uri.parse('$_baseUrl/parties/$partyId/leave'),
        headers: _headers,
      );
      
      _disconnectFromParty();
    } catch (e) {
      _disconnectFromParty();
      if (e is ServiceError) rethrow;
      throw ServiceError.network(e.toString());
    }
  }


  @override
  Future<void> play(String partyId) async {
    _sendWebSocketMessage({
      'type': 'play',
      'partyId': partyId,
      'userId': _userId,
    });
  }

  @override
  Future<void> pause(String partyId) async {
    _sendWebSocketMessage({
      'type': 'pause',
      'partyId': partyId,
      'userId': _userId,
    });
  }

  @override
  Future<void> sendReaction(String partyId, VoiceReaction reaction) async {
    _sendWebSocketMessage({
      'type': 'reaction',
      'partyId': partyId,
      'reaction': reaction.toJson(),
    });
  }

  @override
  Stream<ListenPartyState> watchPartyState(String partyId) {
    return _stateController.stream;
  }

  @override
  Stream<List<VoiceReaction>> watchReactions(String partyId) {
    return _reactionsController.stream;
  }

  Future<void> _connectToParty(String partyId) async {
    _disconnectFromParty();
    _currentPartyId = partyId;
    
    final wsUri = Uri.parse('$_wsUrl/parties/$partyId');
    _channel = WebSocketChannel.connect(wsUri);
    
    // Send auth message
    _sendWebSocketMessage({
      'type': 'auth',
      'token': _authToken,
      'userId': _userId,
    });
    
    // Listen for messages
    _channel!.stream.listen(
      _handleWebSocketMessage,
      onError: _handleWebSocketError,
      onDone: _handleWebSocketDone,
    );
  }

  void _disconnectFromParty() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _channel?.sink.close();
    _channel = null;
    _currentPartyId = null;
    _recentReactions.clear();
  }


  void _sendWebSocketMessage(Map<String, dynamic> message) {
    if (_channel != null) {
      _channel!.sink.add(jsonEncode(message));
    }
  }

  void _handleWebSocketMessage(dynamic message) {
    try {
      final data = jsonDecode(message as String) as Map<String, dynamic>;
      final type = data['type'] as String?;
      
      switch (type) {
        case 'state':
          final state = ListenPartyState.fromJson(data['state']);
          _stateController.add(state);
          break;
          
        case 'reaction':
          final reaction = VoiceReaction.fromJson(data['reaction']);
          _recentReactions.add(reaction);
          // Keep only last 20 reactions
          if (_recentReactions.length > 20) {
            _recentReactions.removeAt(0);
          }
          _reactionsController.add(List.from(_recentReactions));
          break;
          
        case 'participant_joined':
        case 'participant_left':
          // State update will include new participant list
          if (data['state'] != null) {
            final state = ListenPartyState.fromJson(data['state']);
            _stateController.add(state);
          }
          break;
          
        case 'error':
          // Handle error messages from server
          break;
      }
    } catch (e) {
      // Ignore malformed messages
    }
  }

  void _handleWebSocketError(dynamic error) {
    // Attempt reconnection
    _startReconnectTimer();
  }

  void _handleWebSocketDone() {
    // Connection closed, attempt reconnection if we were in a party
    if (_currentPartyId != null) {
      _startReconnectTimer();
    }
  }

  void _startReconnectTimer() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(_reconnectTimeout, () {
      // If still disconnected after timeout, remove from party
      if (_currentPartyId != null && _channel == null) {
        final partyId = _currentPartyId!;
        _currentPartyId = null;
        
        // Emit disconnected state
        _stateController.add(ListenPartyState(
          playbackState: ListenPartyPlaybackState.ended,
          currentPosition: Duration.zero,
          participants: [],
        ));
      }
    });
    
    // Try to reconnect immediately
    if (_currentPartyId != null) {
      _connectToParty(_currentPartyId!);
    }
  }

  void dispose() {
    _disconnectFromParty();
    _stateController.close();
    _reactionsController.close();
  }
}
