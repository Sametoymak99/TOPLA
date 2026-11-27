class EventMessage {
  const EventMessage({
    required this.id,
    required this.eventId,
    required this.senderId,
    required this.senderName,
    this.senderReliability = 100,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String eventId;
  final String senderId;
  final String senderName;
  final int senderReliability;
  final String content;
  final DateTime createdAt;

  factory EventMessage.fromSupabaseJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>?;
    return EventMessage(
      id: json['id'] as String,
      eventId: json['event_id'] as String,
      senderId: json['sender_id'] as String,
      senderName: (profile?['full_name'] as String?) ?? 'Katılımcı',
      senderReliability:
          (profile?['reliability_score'] as num?)?.toInt() ?? 100,
      content: (json['content'] as String?) ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'].toString()).toLocal()
          : DateTime.now(),
    );
  }
}
