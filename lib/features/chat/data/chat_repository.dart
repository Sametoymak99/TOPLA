import 'dart:async';
import '../../../core/services/supabase_service.dart';
import '../../events/data/mock_seed_data.dart';
import '../domain/event_message.dart';

class ChatRepository {
  ChatRepository();

  final DemoBackendStore _demo = DemoBackendStore.instance;

  Stream<List<EventMessage>> watchMessages(String eventId) {
    if (!SupabaseService.isLive) {
      final controller = StreamController<List<EventMessage>>();
      controller.add(
        List<EventMessage>.unmodifiable(
          _demo.messagesByEvent[eventId] ?? const [],
        ),
      );
      final sub = _demo.watchMessages(eventId).listen(controller.add);
      controller.onCancel = sub.cancel;
      return controller.stream;
    }

    // Supabase Realtime stream scoped to event_id
    return SupabaseService.client
        .from('event_messages')
        .stream(primaryKey: ['id'])
        .eq('event_id', eventId)
        .order('created_at', ascending: true)
        .asyncMap((rows) async {
          if (rows.isEmpty) return const <EventMessage>[];
          final senderIds =
              rows.map((r) => r['sender_id'].toString()).toSet().toList();
          final profilesRes = await SupabaseService.client
              .from('profiles')
              .select('id, full_name, reliability_score')
              .inFilter('id', senderIds);

          final profileMap = <String, Map<String, dynamic>>{};
          for (final p in (profilesRes as List)) {
            final map = Map<String, dynamic>.from(p as Map);
            profileMap[map['id'].toString()] = map;
          }

          return rows.map((r) {
            final senderId = r['sender_id'].toString();
            return EventMessage.fromSupabaseJson({
              ...r,
              'profiles': profileMap[senderId],
            });
          }).toList();
        });
  }

  Future<void> sendMessage({
    required String eventId,
    required String senderId,
    required String content,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;

    if (!SupabaseService.isLive) {
      _demo.sendMessage(eventId: eventId, content: trimmed);
      return;
    }

    await SupabaseService.client.from('event_messages').insert({
      'event_id': eventId,
      'sender_id': senderId,
      'content': trimmed,
    });
  }
}
