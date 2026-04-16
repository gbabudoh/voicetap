import 'dart:async';
import 'dart:io';
import 'package:uuid/uuid.dart';
import 'package:voicetap/models/tap_message.dart';
import 'package:voicetap/models/friend.dart';
import 'package:voicetap/services/api_service.dart';
import 'package:voicetap/services/config_service.dart';

class MockDataService {
  final _messagesController = StreamController<List<TapMessage>>.broadcast();
  final _friendsController = StreamController<List<VoiceTapFriend>>.broadcast();
  
  final List<TapMessage> _messages = [];
  final List<VoiceTapFriend> _friends = [
    // Pre-seed some mock friends for demo
    VoiceTapFriend(id: '1', name: 'Alex Rivera', phoneNumber: '+1234567890', isAppUser: true),
    VoiceTapFriend(id: '2', name: 'Jordan Smith', phoneNumber: '+1987654321', isAppUser: true),
  ];

  MockDataService() {
    _emit();
    _emitFriends();
  }

  void _emit() {
    final now = DateTime.now();
    final activeMessages = _messages.where((m) => m.expiresAt.isAfter(now)).toList();
    _messagesController.add(activeMessages);
  }

  void _emitFriends() {
    _friendsController.add(List.from(_friends));
  }

  /// Streams incoming Taps that haven't expired.
  Stream<List<TapMessage>> getTaps() async* {
    final now = DateTime.now();
    yield _messages.where((m) => m.expiresAt.isAfter(now)).toList();
    yield* _messagesController.stream;
  }

  /// Streams added friends.
  Stream<List<VoiceTapFriend>> getFriends() async* {
    yield List.from(_friends);
    yield* _friendsController.stream;
  }

  Future<void> addFriend(VoiceTapFriend friend) async {
    if (!_friends.any((f) => f.phoneNumber == friend.phoneNumber)) {
      _friends.add(friend);
      _emitFriends();
    }
  }

  /// sends a local "Tap" or broadcasts to VPS
  Future<void> sendTap({
    required String senderId,
    required String senderName,
    required String text,
    required File audioFile,
    String? recipientId,
  }) async {
    if (AppConfig.useSelfHosted && recipientId != null) {
      final api = ApiService();
      await api.broadcastTap(
        recipientIds: [recipientId],
        senderId: senderId,
        senderName: senderName,
        text: text,
        audioFile: audioFile,
      );
    }

    final message = TapMessage(
      id: const Uuid().v4(),
      senderId: senderId,
      senderName: senderName,
      text: text,
      audioUrl: audioFile.path,
      createdAt: DateTime.now(),
      expiresAt: DateTime.now().add(const Duration(hours: 24)),
      recipientId: recipientId,
    );

    _messages.add(message);
    _emit();
  }

  Future<void> markAsRead(String id) async {
    final index = _messages.indexWhere((m) => m.id == id);
    if (index != -1) {
      final old = _messages[index];
      _messages[index] = TapMessage(
        id: old.id,
        senderId: old.senderId,
        senderName: old.senderName,
        text: old.text,
        audioUrl: old.audioUrl,
        createdAt: old.createdAt,
        expiresAt: old.expiresAt,
        isRead: true,
      );
      _emit();
    }
  }

  void dispose() {
    _messagesController.close();
    _friendsController.close();
  }
}
