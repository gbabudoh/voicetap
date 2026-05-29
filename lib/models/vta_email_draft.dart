/// An email draft created through VTA
class VTAEmailDraft {
  final String id;
  final String? to;
  final String? subject;
  final String body;
  final DateTime createdAt;
  final bool isSent;

  VTAEmailDraft({
    required this.id,
    this.to,
    this.subject,
    required this.body,
    required this.createdAt,
    this.isSent = false,
  });

  VTAEmailDraft copyWith({
    String? to,
    String? subject,
    String? body,
    bool? isSent,
  }) => VTAEmailDraft(
    id: id,
    to: to ?? this.to,
    subject: subject ?? this.subject,
    body: body ?? this.body,
    createdAt: createdAt,
    isSent: isSent ?? this.isSent,
  );

  /// Generate mailto URI for sharing to email apps
  Uri toMailtoUri() {
    final params = <String, String>{};
    if (subject != null && subject!.isNotEmpty) {
      params['subject'] = subject!;
    }
    if (body.isNotEmpty) {
      params['body'] = body;
    }
    return Uri(
      scheme: 'mailto',
      path: to ?? '',
      queryParameters: params.isNotEmpty ? params : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'to': to,
    'subject': subject,
    'body': body,
    'createdAt': createdAt.toIso8601String(),
    'isSent': isSent ? 1 : 0,
  };

  factory VTAEmailDraft.fromJson(Map<String, dynamic> json) => VTAEmailDraft(
    id: json['id'],
    to: json['to'],
    subject: json['subject'],
    body: json['body'],
    createdAt: DateTime.parse(json['createdAt']),
    isSent: json['isSent'] == 1 || json['isSent'] == true,
  );
}
