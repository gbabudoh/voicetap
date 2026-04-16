import 'dart:async';
import 'package:voicetap/models/friend.dart';
import 'package:voicetap/services/api_client.dart';
import 'package:voicetap/services/config_service.dart';

class FriendService {
  final ApiClient _api = ApiClient();
  final _friendsController = StreamController<List<VoiceTapFriend>>.broadcast();
  
  List<VoiceTapFriend> _cachedFriends = [];

  FriendService() {
    // Pre-seed mock friends for demo
    if (!AppConfig.useBackendApi) {
      _cachedFriends = [
        VoiceTapFriend(id: '1', name: 'Alex Rivera', phoneNumber: '+1234567890', isAppUser: true),
        VoiceTapFriend(id: '2', name: 'Jordan Smith', phoneNumber: '+1987654321', isAppUser: true),
      ];
    }
  }

  Stream<List<VoiceTapFriend>> getFriends() async* {
    yield _cachedFriends;
    yield* _friendsController.stream;
  }

  Future<void> refreshFriends() async {
    if (!AppConfig.useBackendApi) {
      _friendsController.add(_cachedFriends);
      return;
    }
    
    try {
      final response = await _api.get('/friends');
      final friendsJson = response['friends'] as List;
      
      _cachedFriends = friendsJson.map((json) => VoiceTapFriend(
        id: json['id'],
        name: json['name'],
        phoneNumber: json['phone_number'],
        isAppUser: json['is_app_user'] ?? true,
      )).toList();
      
      _friendsController.add(_cachedFriends);
    } catch (e) {
      print('Refresh friends error: $e');
    }
  }

  Future<bool> addFriend(VoiceTapFriend friend) async {
    if (!AppConfig.useBackendApi) {
      if (!_cachedFriends.any((f) => f.phoneNumber == friend.phoneNumber)) {
        _cachedFriends.add(friend);
        _friendsController.add(_cachedFriends);
      }
      return true;
    }
    
    try {
      await _api.post('/friends', {
        'phone_number': friend.phoneNumber,
        'name': friend.name,
      });
      
      await refreshFriends();
      return true;
    } catch (e) {
      print('Add friend error: $e');
      return false;
    }
  }

  Future<bool> removeFriend(String friendId) async {
    if (!AppConfig.useBackendApi) {
      _cachedFriends.removeWhere((f) => f.id == friendId);
      _friendsController.add(_cachedFriends);
      return true;
    }
    
    try {
      await _api.delete('/friends/$friendId');
      _cachedFriends.removeWhere((f) => f.id == friendId);
      _friendsController.add(_cachedFriends);
      return true;
    } catch (e) {
      print('Remove friend error: $e');
      return false;
    }
  }

  Future<VoiceTapFriend?> findUserByPhone(String phoneNumber) async {
    if (!AppConfig.useBackendApi) {
      return null;
    }
    
    try {
      final response = await _api.get('/users/search?phone=$phoneNumber');
      if (response['user'] != null) {
        return VoiceTapFriend(
          id: response['user']['id'],
          name: response['user']['name'],
          phoneNumber: response['user']['phone_number'],
          isAppUser: true,
        );
      }
      return null;
    } catch (e) {
      print('Find user error: $e');
      return null;
    }
  }

  void dispose() {
    _friendsController.close();
  }
}
