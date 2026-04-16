class VoiceTapFriend {
  final String id;
  final String name;
  final String phoneNumber;
  final bool isAppUser;

  VoiceTapFriend({
    required this.id,
    required this.name,
    required this.phoneNumber,
    this.isAppUser = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phoneNumber': phoneNumber,
    'isAppUser': isAppUser,
  };

  factory VoiceTapFriend.fromJson(Map<String, dynamic> json) => VoiceTapFriend(
    id: json['id'],
    name: json['name'],
    phoneNumber: json['phoneNumber'],
    isAppUser: json['isAppUser'] ?? false,
  );
}
