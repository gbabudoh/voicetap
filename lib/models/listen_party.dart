/// Listen party model for synchronized group listening
class ListenParty {
  final String id;
  final String hostId;
  final String tapId;
  final List<PartyParticipant> participants;
  final ListenPartyPlaybackState playbackState;
  final Duration currentPosition;
  final DateTime createdAt;

  ListenParty({
    required this.id,
    required this.hostId,
    required this.tapId,
    this.participants = const [],
    this.playbackState = ListenPartyPlaybackState.waiting,
    this.currentPosition = Duration.zero,
    required this.createdAt,
  });

  /// Maximum participants allowed
  static const int maxParticipants = 8;

  /// Check if party is full
  bool get isFull => participants.length >= maxParticipants;

  /// Check if user is the host
  bool isHost(String userId) => hostId == userId;

  /// Get connected participants
  List<PartyParticipant> get connectedParticipants =>
      participants.where((p) => p.isConnected).toList();

  /// Get participant by ID
  PartyParticipant? getParticipant(String userId) {
    try {
      return participants.firstWhere((p) => p.id == userId);
    } catch (_) {
      return null;
    }
  }

  ListenParty copyWith({
    String? id,
    String? hostId,
    String? tapId,
    List<PartyParticipant>? participants,
    ListenPartyPlaybackState? playbackState,
    Duration? currentPosition,
    DateTime? createdAt,
  }) {
    return ListenParty(
      id: id ?? this.id,
      hostId: hostId ?? this.hostId,
      tapId: tapId ?? this.tapId,
      participants: participants ?? this.participants,
      playbackState: playbackState ?? this.playbackState,
      currentPosition: currentPosition ?? this.currentPosition,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'hostId': hostId,
      'tapId': tapId,
      'participants': participants.map((p) => p.toJson()).toList(),
      'playbackState': playbackState.name,
      'currentPosition': currentPosition.inMilliseconds,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory ListenParty.fromJson(Map<String, dynamic> json) {
    return ListenParty(
      id: json['id'] ?? '',
      hostId: json['hostId'] ?? '',
      tapId: json['tapId'] ?? '',
      participants: (json['participants'] as List<dynamic>?)
          ?.map((p) => PartyParticipant.fromJson(p))
          .toList() ?? [],
      playbackState: ListenPartyPlaybackState.values.firstWhere(
        (s) => s.name == json['playbackState'],
        orElse: () => ListenPartyPlaybackState.waiting,
      ),
      currentPosition: Duration(milliseconds: json['currentPosition'] ?? 0),
      createdAt: DateTime.parse(json['createdAt']),
    );
  }
}

/// Participant in a listen party
class PartyParticipant {
  final String id;
  final String name;
  final String? avatarUrl;
  final bool isConnected;
  final DateTime joinedAt;
  final DateTime? disconnectedAt;

  PartyParticipant({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.isConnected = true,
    required this.joinedAt,
    this.disconnectedAt,
  });

  /// Reconnection timeout in seconds
  static const int reconnectionTimeout = 30;

  /// Check if participant can still reconnect
  bool get canReconnect {
    if (isConnected) return true;
    if (disconnectedAt == null) return false;
    final elapsed = DateTime.now().difference(disconnectedAt!);
    return elapsed.inSeconds < reconnectionTimeout;
  }

  PartyParticipant copyWith({
    String? id,
    String? name,
    String? avatarUrl,
    bool? isConnected,
    DateTime? joinedAt,
    DateTime? disconnectedAt,
  }) {
    return PartyParticipant(
      id: id ?? this.id,
      name: name ?? this.name,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isConnected: isConnected ?? this.isConnected,
      joinedAt: joinedAt ?? this.joinedAt,
      disconnectedAt: disconnectedAt ?? this.disconnectedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'avatarUrl': avatarUrl,
      'isConnected': isConnected,
      'joinedAt': joinedAt.toIso8601String(),
      'disconnectedAt': disconnectedAt?.toIso8601String(),
    };
  }

  factory PartyParticipant.fromJson(Map<String, dynamic> json) {
    return PartyParticipant(
      id: json['id'] ?? '',
      name: json['name'] ?? 'Unknown',
      avatarUrl: json['avatarUrl'],
      isConnected: json['isConnected'] ?? true,
      joinedAt: DateTime.parse(json['joinedAt']),
      disconnectedAt: json['disconnectedAt'] != null 
          ? DateTime.parse(json['disconnectedAt']) 
          : null,
    );
  }
}

/// Playback state of a listen party
enum ListenPartyPlaybackState {
  waiting,
  playing,
  paused,
  ended,
}

extension ListenPartyPlaybackStateExtension on ListenPartyPlaybackState {
  String get displayName {
    switch (this) {
      case ListenPartyPlaybackState.waiting:
        return 'Waiting';
      case ListenPartyPlaybackState.playing:
        return 'Playing';
      case ListenPartyPlaybackState.paused:
        return 'Paused';
      case ListenPartyPlaybackState.ended:
        return 'Ended';
    }
  }

  bool get isActive => this == ListenPartyPlaybackState.playing || 
                        this == ListenPartyPlaybackState.paused;
}
