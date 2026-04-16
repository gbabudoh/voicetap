class TapMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String text;
  final String? audioUrl;
  final DateTime createdAt;
  final DateTime expiresAt;
  final bool isRead;
  final String? recipientId;

  TapMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    this.audioUrl,
    required this.createdAt,
    required this.expiresAt,
    this.isRead = false,
    this.recipientId,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'senderId': senderId,
      'senderName': senderName,
      'text': text,
      'audioUrl': audioUrl,
      'createdAt': createdAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
      'isRead': isRead,
      'recipientId': recipientId,
    };
  }

  factory TapMessage.fromJson(Map<String, dynamic> json) {
    return TapMessage(
      id: json['id'] ?? '',
      senderId: json['senderId'] ?? '',
      senderName: json['senderName'] ?? 'Unknown',
      text: json['text'] ?? '',
      audioUrl: json['audioUrl'],
      createdAt: DateTime.parse(json['createdAt']),
      expiresAt: DateTime.parse(json['expiresAt']),
      isRead: json['isRead'] ?? false,
      recipientId: json['recipientId'],
    );
  }
}
