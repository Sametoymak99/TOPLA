import 'dart:typed_data';
import '../../../core/constants/category_config.dart';
import '../../../core/services/supabase_service.dart';
import '../domain/event_entity.dart';
import '../domain/participant_entity.dart';
import 'mock_seed_data.dart';

class EventsRepository {
  EventsRepository();

  final DemoBackendStore _demo = DemoBackendStore.instance;

  Future<List<EventEntity>> fetchEvents() async {
    if (!SupabaseService.isLive) {
      return List<EventEntity>.from(_demo.events);
    }

    final rows = await SupabaseService.client
        .from('events')
        .select('*, profiles!events_host_id_fkey(full_name, username, reliability_score)')
        .order('start_time', ascending: true);

    return (rows as List)
        .map((e) => EventEntity.fromSupabaseJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<EventEntity?> fetchEventById(String eventId) async {
    if (!SupabaseService.isLive) {
      for (final ev in _demo.events) {
        if (ev.id == eventId || ev.inviteCode.toUpperCase() == eventId.toUpperCase()) {
          return ev;
        }
      }
      return null;
    }

    final row = await SupabaseService.client
        .from('events')
        .select('*, profiles!events_host_id_fkey(full_name, username, reliability_score)')
        .eq('id', eventId)
        .maybeSingle();

    if (row == null) return null;
    return EventEntity.fromSupabaseJson(Map<String, dynamic>.from(row));
  }

  Future<List<ParticipantEntity>> fetchParticipants(String eventId) async {
    if (!SupabaseService.isLive) {
      return List<ParticipantEntity>.from(
        _demo.participantsByEvent[eventId] ?? const [],
      );
    }

    final rows = await SupabaseService.client
        .from('event_participants')
        .select('*, profiles!event_participants_user_id_fkey(full_name, reliability_score)')
        .eq('event_id', eventId)
        .neq('join_status', 'CANCELLED')
        .order('joined_at', ascending: true);

    return (rows as List)
        .map((e) => ParticipantEntity.fromSupabaseJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<EventEntity> createEvent({
    required String hostId,
    required EventCategory category,
    required String title,
    String? description,
    required String venueName,
    double? latitude,
    double? longitude,
    String? city,
    String? district,
    required DateTime startTime,
    required int durationMinutes,
    required int maxParticipants,
    required double pricePerPerson,
    String? paymentInfo,
    required bool requiresApproval,
    required Map<String, dynamic> metadata,
  }) async {
    if (!SupabaseService.isLive) {
      return _demo.createEvent(
        category: category,
        title: title,
        description: description,
        venueName: venueName,
        latitude: latitude,
        longitude: longitude,
        city: city,
        district: district,
        startTime: startTime,
        durationMinutes: durationMinutes,
        maxParticipants: maxParticipants,
        pricePerPerson: pricePerPerson,
        paymentInfo: paymentInfo,
        requiresApproval: requiresApproval,
        metadata: metadata,
      );
    }

    final inserted = await SupabaseService.client
        .from('events')
        .insert({
          'host_id': hostId,
          'category': category.dbValue,
          'title': title,
          'description': description,
          'venue_name': venueName,
          'latitude': latitude,
          'longitude': longitude,
          'city': city,
          'district': district,
          'start_time': startTime.toUtc().toIso8601String(),
          'duration_minutes': durationMinutes,
          'max_participants': maxParticipants,
          'price_per_person': pricePerPerson,
          'payment_info': paymentInfo,
          'requires_approval': requiresApproval,
          'metadata': metadata,
        })
        .select('*, profiles!events_host_id_fkey(full_name, username, reliability_score)')
        .single();

    return EventEntity.fromSupabaseJson(Map<String, dynamic>.from(inserted));
  }

  Future<void> joinEvent({
    required EventEntity event,
    required String userId,
    required String roleOrPosition,
    TeamSide preferredSide = TeamSide.none,
  }) async {
    if (!SupabaseService.isLive) {
      _demo.joinEvent(
        eventId: event.id,
        roleOrPosition: roleOrPosition,
        preferredSide: preferredSide,
      );
      return;
    }

    final joinStatus = event.remainingSpots <= 0
        ? 'WAITLIST'
        : (event.requiresApproval ? 'PENDING' : 'CONFIRMED');

    await SupabaseService.client.from('event_participants').insert({
      'event_id': event.id,
      'user_id': userId,
      'added_by': userId,
      'role_or_position': roleOrPosition,
      'team_side': preferredSide.dbValue,
      'join_status': joinStatus,
      'payment_status': event.isFree ? 'VERIFIED' : 'UNPAID',
    });
  }

  Future<void> leaveEvent({
    required String eventId,
    required String userId,
  }) async {
    if (!SupabaseService.isLive) {
      _demo.leaveEvent(eventId);
      return;
    }

    await SupabaseService.client
        .from('event_participants')
        .delete()
        .eq('event_id', eventId)
        .eq('user_id', userId);
  }

  Future<void> addGuestPlayer({
    required String eventId,
    required String hostId,
    required String guestName,
    required String roleOrPosition,
    required TeamSide teamSide,
  }) async {
    if (!SupabaseService.isLive) {
      _demo.addGuestParticipant(
        eventId: eventId,
        guestName: guestName,
        roleOrPosition: roleOrPosition,
        teamSide: teamSide,
      );
      return;
    }

    await SupabaseService.client.from('event_participants').insert({
      'event_id': eventId,
      'guest_name': guestName.trim(),
      'added_by': hostId,
      'role_or_position': roleOrPosition,
      'team_side': teamSide.dbValue,
      'join_status': 'CONFIRMED',
      'payment_status': 'UNPAID',
    });
  }

  Future<void> updateParticipantSquadInfo({
    required String eventId,
    required String participantId,
    TeamSide? teamSide,
    String? roleOrPosition,
    int? slotIndex,
    JoinStatus? joinStatus,
  }) async {
    if (!SupabaseService.isLive) {
      _demo.updateParticipant(
        eventId: eventId,
        participantId: participantId,
        teamSide: teamSide,
        roleOrPosition: roleOrPosition,
        slotIndex: slotIndex,
        joinStatus: joinStatus,
      );
      return;
    }

    final payload = <String, dynamic>{};
    if (teamSide != null) payload['team_side'] = teamSide.dbValue;
    if (roleOrPosition != null) payload['role_or_position'] = roleOrPosition;
    if (slotIndex != null) payload['slot_index'] = slotIndex;
    if (joinStatus != null) payload['join_status'] = joinStatus.dbValue;

    await SupabaseService.client
        .from('event_participants')
        .update(payload)
        .eq('id', participantId);
  }

  Future<void> uploadReceipt({
    required String eventId,
    required String participantId,
    required String fileName,
    Uint8List? fileBytes,
  }) async {
    if (!SupabaseService.isLive) {
      _demo.updateParticipant(
        eventId: eventId,
        participantId: participantId,
        paymentStatus: PaymentStatus.receiptUploaded,
        receiptUrl: 'demo://receipts/$fileName',
      );
      return;
    }

    String? publicUrl;
    if (fileBytes != null) {
      final storagePath = '$eventId/${participantId}_$fileName';
      await SupabaseService.client.storage
          .from('receipts')
          .uploadBinary(storagePath, fileBytes);
      publicUrl = SupabaseService.client.storage
          .from('receipts')
          .getPublicUrl(storagePath);
    }

    await SupabaseService.client.from('event_participants').update({
      'payment_status': 'RECEIPT_UPLOADED',
      'receipt_url': ?publicUrl,
    }).eq('id', participantId);
  }

  Future<void> updatePaymentVerification({
    required String eventId,
    required String participantId,
    required PaymentStatus status,
  }) async {
    if (!SupabaseService.isLive) {
      _demo.updateParticipant(
        eventId: eventId,
        participantId: participantId,
        paymentStatus: status,
      );
      return;
    }

    await SupabaseService.client
        .from('event_participants')
        .update({'payment_status': status.dbValue})
        .eq('id', participantId);
  }

  Future<void> removeParticipant({
    required String eventId,
    required String participantId,
  }) async {
    if (!SupabaseService.isLive) {
      _demo.removeParticipant(eventId: eventId, participantId: participantId);
      return;
    }

    await SupabaseService.client
        .from('event_participants')
        .delete()
        .eq('id', participantId);
  }

  Future<void> submitEventAttendance({
    required String eventId,
    required Map<String, bool> attendanceByParticipantId,
  }) async {
    if (!SupabaseService.isLive) {
      _demo.submitAttendance(
        eventId: eventId,
        attendanceByParticipantId: attendanceByParticipantId,
      );
      return;
    }

    final records = attendanceByParticipantId.entries
        .map((e) => {'participant_id': e.key, 'attended': e.value})
        .toList();

    await SupabaseService.client.rpc(
      'submit_event_attendance',
      params: {
        'p_event_id': eventId,
        'p_records': records,
      },
    );
  }

  Future<void> balanceTeams(String eventId) async {
    if (!SupabaseService.isLive) {
      _demo.balanceTeams(eventId);
      return;
    }
    final list = await fetchParticipants(eventId);
    final confirmed =
        list.where((p) => p.joinStatus == JoinStatus.confirmed).toList()
          ..sort((a, b) => b.reliabilityScore.compareTo(a.reliabilityScore));
    var sumA = 0;
    var sumB = 0;
    for (final p in confirmed) {
      final toA = sumA <= sumB;
      await updateParticipantSquadInfo(
        eventId: eventId,
        participantId: p.id,
        teamSide: toA ? TeamSide.a : TeamSide.b,
      );
      if (toA) {
        sumA += p.reliabilityScore;
      } else {
        sumB += p.reliabilityScore;
      }
    }
  }

  Future<void> toggleSos({required String eventId, String? message}) async {
    if (!SupabaseService.isLive) {
      _demo.toggleSos(eventId: eventId, message: message);
      return;
    }
    final ev = await fetchEventById(eventId);
    if (ev == null) return;
    await SupabaseService.client.from('events').update({
      'sos_active': !ev.sosActive,
      'sos_message': ?message,
    }).eq('id', eventId);
  }

  Future<bool> checkInWithQr({
    required String eventId,
    required String userId,
    required String qrToken,
  }) async {
    if (!SupabaseService.isLive) {
      return _demo.checkInWithQr(eventId: eventId, userId: userId);
    }
    final res = await SupabaseService.client.rpc(
      'checkin_with_qr',
      params: {'p_event_id': eventId, 'p_token': qrToken},
    );
    return res == true;
  }

  Future<void> recordScore({
    required String eventId,
    required int scoreA,
    required int scoreB,
    String? summary,
  }) async {
    if (!SupabaseService.isLive) {
      _demo.recordScore(
        eventId: eventId,
        scoreA: scoreA,
        scoreB: scoreB,
        summary: summary,
      );
      return;
    }
    await SupabaseService.client.rpc(
      'record_event_score',
      params: {
        'p_event_id': eventId,
        'p_score_a': scoreA,
        'p_score_b': scoreB,
        'p_summary': summary,
      },
    );
  }

  Future<void> applyExpenseSplit({
    required String eventId,
    required double perPerson,
    int? paymentHoldMinutes,
  }) async {
    if (!SupabaseService.isLive) {
      _demo.applyExpenseSplit(
        eventId: eventId,
        perPerson: perPerson,
        paymentHoldMinutes: paymentHoldMinutes,
      );
      return;
    }
    await SupabaseService.client.from('events').update({
      'price_per_person': perPerson,
      'payment_hold_minutes': paymentHoldMinutes,
    }).eq('id', eventId);
  }

  Future<void> endorsePeer({
    required String eventId,
    required String fromUserId,
    required String toUserId,
    required String badgeKey,
  }) async {
    if (!SupabaseService.isLive) {
      _demo.endorsePeer(toUserId: toUserId, badgeKey: badgeKey);
      return;
    }
    await SupabaseService.client.from('player_endorsements').upsert({
      'event_id': eventId,
      'from_user_id': fromUserId,
      'to_user_id': toUserId,
      'badge': badgeKey,
    });
  }

  Future<EventEntity?> spawnNextWeeklyEvent(String eventId) async {
    if (!SupabaseService.isLive) {
      return _demo.spawnNextWeeklyEvent(eventId);
    }
    final newId = await SupabaseService.client.rpc(
      'spawn_next_weekly_event',
      params: {'p_event_id': eventId},
    );
    return fetchEventById(newId.toString());
  }

  Future<void> reportEvent({
    required String eventId,
    required String reporterId,
    required String reason,
    String? details,
  }) async {
    if (!SupabaseService.isLive) {
      _demo.reportEvent(
        eventId: eventId,
        reporterId: reporterId,
        reason: reason,
        details: details,
      );
      return;
    }
    await SupabaseService.client.from('event_reports').upsert({
      'event_id': eventId,
      'reporter_id': reporterId,
      'reason': reason,
      if (details != null && details.trim().isNotEmpty)
        'details': details.trim(),
    });
  }
}
