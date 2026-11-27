import 'dart:async';
import 'package:uuid/uuid.dart';
import '../../../core/constants/category_config.dart';
import '../../auth/domain/app_user_profile.dart';
import '../../chat/domain/event_message.dart';
import '../domain/club_entity.dart';
import '../domain/event_entity.dart';
import '../domain/participant_entity.dart';

/// Reactive in-memory backend used when SUPABASE_URL is not configured,
/// enabling immediate end-to-end testing of every MVP workflow:
/// - Auth & Onboarding
/// - Discover (List & Map + Filters)
/// - Dynamic Event Creation + WhatsApp Invite Link
/// - 2D Pitch/Court Lineup Board + Guest Players
/// - IBAN Copy + Receipt Upload + Captain 1-tap VERIFIED
/// - Realtime Event Chat
/// - Post-Event Attendance & -15 Reliability Score on No-Show
class DemoBackendStore {
  DemoBackendStore._() {
    _seedInitialData();
  }

  static final DemoBackendStore instance = DemoBackendStore._();
  final _uuid = const Uuid();

  static const String demoCaptainId = 'u-captain-mert';
  static const String demoPlayerId = 'u-player-caner';

  final Map<String, AppUserProfile> profiles = {};
  final List<EventEntity> events = [];
  final List<ClubEntity> clubs = [];
  final List<Map<String, String>> eventReports = [];
  final Map<String, Set<String>> blockedByUser = {};
  final Map<String, List<ParticipantEntity>> participantsByEvent = {};
  final Map<String, List<EventMessage>> messagesByEvent = {};

  String? currentUserId = demoCaptainId;

  final _authController = StreamController<AppUserProfile?>.broadcast();
  final _eventsController = StreamController<List<EventEntity>>.broadcast();
  final Map<String, StreamController<List<ParticipantEntity>>>
      _participantControllers = {};
  final Map<String, StreamController<List<EventMessage>>> _messageControllers =
      {};

  AppUserProfile? get currentUser =>
      currentUserId != null ? profiles[currentUserId] : null;

  Stream<AppUserProfile?> watchAuth() => _authController.stream;
  Stream<List<EventEntity>> watchEvents() => _eventsController.stream;

  Stream<List<ParticipantEntity>> watchParticipants(String eventId) {
    final ctrl = _participantControllers.putIfAbsent(
      eventId,
      () => StreamController<List<ParticipantEntity>>.broadcast(),
    );
    return ctrl.stream;
  }

  Stream<List<EventMessage>> watchMessages(String eventId) {
    final ctrl = _messageControllers.putIfAbsent(
      eventId,
      () => StreamController<List<EventMessage>>.broadcast(),
    );
    return ctrl.stream;
  }

  void _emitEvents() {
    _eventsController.add(List.unmodifiable(events));
  }

  void _emitParticipants(String eventId) {
    final list = List<ParticipantEntity>.unmodifiable(
      participantsByEvent[eventId] ?? const [],
    );
    _participantControllers[eventId]?.add(list);
  }

  void _emitMessages(String eventId) {
    final list = List<EventMessage>.unmodifiable(
      messagesByEvent[eventId] ?? const [],
    );
    _messageControllers[eventId]?.add(list);
  }

  void switchDemoUser(String userId) {
    if (profiles.containsKey(userId)) {
      currentUserId = userId;
      _authController.add(profiles[userId]);
    }
  }

  AppUserProfile signInDemo({
    required String email,
    String? fullName,
    bool isNewSignup = false,
  }) {
    final normalized = email.trim().toLowerCase();
    for (final profile in profiles.values) {
      if (profile.email?.toLowerCase() == normalized) {
        currentUserId = profile.id;
        _authController.add(profile);
        return profile;
      }
    }

    final newId = _uuid.v4();
    final derivedName = (fullName != null && fullName.trim().isNotEmpty)
        ? fullName.trim()
        : normalized.split('@').first;
    final created = AppUserProfile(
      id: newId,
      fullName: derivedName,
      username:
          '${derivedName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')}_${newId.substring(0, 4)}',
      email: normalized,
      bio: 'Toplan & Oyna üyesi',
      reliabilityScore: 100,
      matchesPlayed: 0,
      noShowCount: 0,
      onboardingCompleted: !isNewSignup ? false : false,
      createdAt: DateTime.now(),
    );
    profiles[newId] = created;
    currentUserId = newId;
    _authController.add(created);
    return created;
  }

  void signOutDemo() {
    currentUserId = null;
    _authController.add(null);
  }

  AppUserProfile updateProfile(AppUserProfile updated) {
    profiles[updated.id] = updated;
    // Sync host reliability/name in events
    for (var i = 0; i < events.length; i++) {
      if (events[i].hostId == updated.id) {
        events[i] = events[i].copyWith(
          hostReliabilityScore: updated.reliabilityScore,
        );
      }
    }
    if (currentUserId == updated.id) {
      _authController.add(updated);
    }
    _emitEvents();
    return updated;
  }

  EventEntity createEvent({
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
  }) {
    final host = currentUser ?? profiles[demoCaptainId]!;
    final eventId = _uuid.v4();
    final inviteCode = eventId.replaceAll('-', '').substring(0, 6).toUpperCase();

    final created = EventEntity(
      id: eventId,
      hostId: host.id,
      hostName: host.fullName,
      hostReliabilityScore: host.reliabilityScore,
      hostUsername: host.username,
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
      currentParticipantsCount: 1,
      pricePerPerson: pricePerPerson,
      paymentInfo: paymentInfo,
      requiresApproval: requiresApproval,
      metadata: metadata,
      status: EventStatus.open,
      inviteCode: inviteCode,
      createdAt: DateTime.now(),
    );

    events.insert(0, created);

    final hostParticipant = ParticipantEntity(
      id: _uuid.v4(),
      eventId: eventId,
      userId: host.id,
      addedByUserId: host.id,
      displayName: host.fullName,
      reliabilityScore: host.reliabilityScore,
      roleOrPosition: category.hasLineupBoard
          ? category.availablePositions.first
          : 'Kaptan',
      slotIndex: 0,
      teamSide: category.hasLineupBoard ? TeamSide.a : TeamSide.none,
      joinStatus: JoinStatus.confirmed,
      paymentStatus: PaymentStatus.verified,
      joinedAt: DateTime.now(),
    );

    participantsByEvent[eventId] = [hostParticipant];
    messagesByEvent[eventId] = [
      EventMessage(
        id: _uuid.v4(),
        eventId: eventId,
        senderId: host.id,
        senderName: host.fullName,
        senderReliability: host.reliabilityScore,
        content:
            'Selamlar! Etkinlik grubu açıldı. Sorularınızı buradan yazabilirsiniz 🙌',
        createdAt: DateTime.now(),
      ),
    ];

    _emitEvents();
    _emitParticipants(eventId);
    _emitMessages(eventId);
    return created;
  }

  void joinEvent({
    required String eventId,
    required String roleOrPosition,
    TeamSide preferredSide = TeamSide.none,
  }) {
    final user = currentUser;
    if (user == null) return;

    final idx = events.indexWhere((e) => e.id == eventId);
    if (idx < 0) return;
    final event = events[idx];

    final list = List<ParticipantEntity>.from(
      participantsByEvent[eventId] ?? const [],
    );
    final existingIdx = list.indexWhere(
      (p) => p.userId == user.id && p.joinStatus != JoinStatus.cancelled,
    );
    if (existingIdx >= 0) return;

    final confirmedCount =
        list.where((p) => p.joinStatus == JoinStatus.confirmed).length;

    JoinStatus status;
    if (confirmedCount >= event.maxParticipants) {
      status = JoinStatus.waitlist;
    } else if (event.requiresApproval && event.hostId != user.id) {
      status = JoinStatus.pending;
    } else {
      status = JoinStatus.confirmed;
    }

    TeamSide assignedSide = preferredSide;
    if (assignedSide == TeamSide.none && event.category.hasLineupBoard) {
      final countA = list
          .where((p) => p.teamSide == TeamSide.a && p.joinStatus == JoinStatus.confirmed)
          .length;
      final countB = list
          .where((p) => p.teamSide == TeamSide.b && p.joinStatus == JoinStatus.confirmed)
          .length;
      assignedSide = countA <= countB ? TeamSide.a : TeamSide.b;
    }

    list.add(
      ParticipantEntity(
        id: _uuid.v4(),
        eventId: eventId,
        userId: user.id,
        addedByUserId: user.id,
        displayName: user.fullName,
        reliabilityScore: user.reliabilityScore,
        roleOrPosition: roleOrPosition,
        teamSide: assignedSide,
        joinStatus: status,
        paymentStatus:
            event.isFree ? PaymentStatus.verified : PaymentStatus.unpaid,
        joinedAt: DateTime.now(),
      ),
    );

    participantsByEvent[eventId] = list;
    _recountEvent(eventId);
  }

  void leaveEvent(String eventId) {
    final user = currentUser;
    if (user == null) return;
    final list = List<ParticipantEntity>.from(
      participantsByEvent[eventId] ?? const [],
    );
    list.removeWhere((p) => p.userId == user.id);
    participantsByEvent[eventId] = list;
    _recountEvent(eventId);
  }

  void addGuestParticipant({
    required String eventId,
    required String guestName,
    required String roleOrPosition,
    required TeamSide teamSide,
  }) {
    final user = currentUser;
    final list = List<ParticipantEntity>.from(
      participantsByEvent[eventId] ?? const [],
    );
    list.add(
      ParticipantEntity(
        id: _uuid.v4(),
        eventId: eventId,
        guestName: guestName.trim(),
        addedByUserId: user?.id,
        displayName: '${guestName.trim()} (Misafir)',
        reliabilityScore: 100,
        roleOrPosition: roleOrPosition,
        teamSide: teamSide,
        joinStatus: JoinStatus.confirmed,
        paymentStatus: PaymentStatus.unpaid,
        joinedAt: DateTime.now(),
      ),
    );
    participantsByEvent[eventId] = list;
    _recountEvent(eventId);
  }

  void updateParticipant({
    required String eventId,
    required String participantId,
    TeamSide? teamSide,
    String? roleOrPosition,
    int? slotIndex,
    JoinStatus? joinStatus,
    PaymentStatus? paymentStatus,
    String? receiptUrl,
  }) {
    final list = List<ParticipantEntity>.from(
      participantsByEvent[eventId] ?? const [],
    );
    final idx = list.indexWhere((p) => p.id == participantId);
    if (idx < 0) return;

    list[idx] = list[idx].copyWith(
      teamSide: teamSide,
      roleOrPosition: roleOrPosition,
      slotIndex: slotIndex,
      joinStatus: joinStatus,
      paymentStatus: paymentStatus,
      receiptUrl: receiptUrl,
    );
    participantsByEvent[eventId] = list;
    _recountEvent(eventId);
  }

  void removeParticipant({
    required String eventId,
    required String participantId,
  }) {
    final list = List<ParticipantEntity>.from(
      participantsByEvent[eventId] ?? const [],
    );
    list.removeWhere((p) => p.id == participantId);
    participantsByEvent[eventId] = list;
    _recountEvent(eventId);
  }

  void sendMessage({
    required String eventId,
    required String content,
  }) {
    final user = currentUser;
    if (user == null || content.trim().isEmpty) return;
    final msgs = List<EventMessage>.from(messagesByEvent[eventId] ?? const []);
    msgs.add(
      EventMessage(
        id: _uuid.v4(),
        eventId: eventId,
        senderId: user.id,
        senderName: user.fullName,
        senderReliability: user.reliabilityScore,
        content: content.trim(),
        createdAt: DateTime.now(),
      ),
    );
    messagesByEvent[eventId] = msgs;
    _emitMessages(eventId);
  }

  /// Applies MVP Reliability Rule:
  /// Attended -> matchesPlayed + 1, reliability +2 (max 100)
  /// No-Show  -> noShowCount + 1, reliability -15 (min 0)
  void submitAttendance({
    required String eventId,
    required Map<String, bool> attendanceByParticipantId,
  }) {
    final list = List<ParticipantEntity>.from(
      participantsByEvent[eventId] ?? const [],
    );

    for (var i = 0; i < list.length; i++) {
      final p = list[i];
      if (!attendanceByParticipantId.containsKey(p.id)) continue;
      final didAttend = attendanceByParticipantId[p.id]!;
      var newScore = p.reliabilityScore;

      if (p.userId != null && profiles.containsKey(p.userId)) {
        final prof = profiles[p.userId!]!;
        if (didAttend) {
          newScore = (prof.reliabilityScore + 2).clamp(0, 100);
          profiles[prof.id] = prof.copyWith(
            matchesPlayed: prof.matchesPlayed + 1,
            reliabilityScore: newScore,
          );
        } else {
          newScore = (prof.reliabilityScore - 15).clamp(0, 100);
          profiles[prof.id] = prof.copyWith(
            noShowCount: prof.noShowCount + 1,
            reliabilityScore: newScore,
          );
        }
        if (currentUserId == prof.id) {
          _authController.add(profiles[prof.id]);
        }
      }

      list[i] = p.copyWith(
        attended: didAttend,
        reliabilityScore: newScore,
      );
    }

    participantsByEvent[eventId] = list;

    final evIdx = events.indexWhere((e) => e.id == eventId);
    if (evIdx >= 0) {
      events[evIdx] = events[evIdx].copyWith(
        status: EventStatus.completed,
        attendanceCompleted: true,
      );
    }

    _emitParticipants(eventId);
    _emitEvents();
  }

  void _recountEvent(String eventId) {
    final list = participantsByEvent[eventId] ?? const [];
    final confirmedCount =
        list.where((p) => p.joinStatus == JoinStatus.confirmed).length;

    final idx = events.indexWhere((e) => e.id == eventId);
    if (idx >= 0) {
      final ev = events[idx];
      var nextStatus = ev.status;
      if (ev.status != EventStatus.completed &&
          ev.status != EventStatus.cancelled) {
        nextStatus = confirmedCount >= ev.maxParticipants
            ? EventStatus.full
            : EventStatus.open;
      }
      events[idx] = ev.copyWith(
        currentParticipantsCount: confirmedCount,
        status: nextStatus,
      );
    }

    _emitParticipants(eventId);
    _emitEvents();
  }

  /// Balances confirmed players across Team A and Team B by reliability score
  /// and goalkeeper distribution.
  void balanceTeams(String eventId) {
    final list = List<ParticipantEntity>.from(
      participantsByEvent[eventId] ?? const [],
    );
    final confirmedIdx = <int>[];
    for (var i = 0; i < list.length; i++) {
      if (list[i].joinStatus == JoinStatus.confirmed) confirmedIdx.add(i);
    }
    confirmedIdx.sort((a, b) {
      final aGk = list[a].roleOrPosition == 'GK' ? 1 : 0;
      final bGk = list[b].roleOrPosition == 'GK' ? 1 : 0;
      if (aGk != bGk) return bGk.compareTo(aGk);
      return list[b].reliabilityScore.compareTo(list[a].reliabilityScore);
    });

    var sumA = 0;
    var sumB = 0;
    var slotA = 0;
    var slotB = 0;
    for (final idx in confirmedIdx) {
      final p = list[idx];
      final toA = sumA <= sumB;
      list[idx] = p.copyWith(
        teamSide: toA ? TeamSide.a : TeamSide.b,
        slotIndex: toA ? slotA++ : slotB++,
      );
      if (toA) {
        sumA += p.reliabilityScore;
      } else {
        sumB += p.reliabilityScore;
      }
    }
    participantsByEvent[eventId] = list;
    _emitParticipants(eventId);
  }

  void toggleSos({required String eventId, String? message}) {
    final idx = events.indexWhere((e) => e.id == eventId);
    if (idx < 0) return;
    final ev = events[idx];
    final nextMeta = Map<String, dynamic>.from(ev.metadata);
    final nextActive = !ev.sosActive;
    nextMeta['sos_active'] = nextActive;
    if (message != null && message.trim().isNotEmpty) {
      nextMeta['sos_message'] = message.trim();
    }
    events[idx] = ev.copyWith(metadata: nextMeta);
    _emitEvents();
  }

  bool checkInWithQr({required String eventId, required String userId}) {
    final list = List<ParticipantEntity>.from(
      participantsByEvent[eventId] ?? const [],
    );
    var updated = false;
    for (var i = 0; i < list.length; i++) {
      if (list[i].userId == userId &&
          list[i].joinStatus == JoinStatus.confirmed) {
        list[i] = list[i].copyWith(
          checkedInAt: DateTime.now(),
          attended: true,
        );
        updated = true;
      }
    }
    if (updated) {
      participantsByEvent[eventId] = list;
      _emitParticipants(eventId);
    }
    return updated;
  }

  void recordScore({
    required String eventId,
    required int scoreA,
    required int scoreB,
    String? summary,
  }) {
    final idx = events.indexWhere((e) => e.id == eventId);
    if (idx < 0) return;
    final ev = events[idx];
    final nextMeta = Map<String, dynamic>.from(ev.metadata)
      ..['score_team_a'] = scoreA
      ..['score_team_b'] = scoreB;
    if (summary != null) {
      nextMeta['score_summary'] = summary;
    }
    events[idx] = ev.copyWith(metadata: nextMeta);

    final winner = scoreA > scoreB
        ? TeamSide.a
        : (scoreB > scoreA ? TeamSide.b : TeamSide.none);
    if (winner != TeamSide.none) {
      final list = participantsByEvent[eventId] ?? const [];
      for (final p in list) {
        if (p.joinStatus != JoinStatus.confirmed || p.userId == null) continue;
        final prof = profiles[p.userId!];
        if (prof == null) continue;
        if (p.teamSide == winner) {
          profiles[prof.id] = prof.copyWith(
            winsCount: prof.winsCount + 1,
            eloRating: prof.eloRating + 16,
          );
        } else if (p.teamSide != TeamSide.none) {
          profiles[prof.id] = prof.copyWith(
            eloRating: (prof.eloRating - 12).clamp(800, 3000),
          );
        }
        if (currentUserId == prof.id) {
          _authController.add(profiles[prof.id]);
        }
      }
    }
    _emitEvents();
  }

  void applyExpenseSplit({
    required String eventId,
    required double perPerson,
    required int? paymentHoldMinutes,
  }) {
    final idx = events.indexWhere((e) => e.id == eventId);
    if (idx < 0) return;
    final ev = events[idx];
    final nextMeta = Map<String, dynamic>.from(ev.metadata);
    if (paymentHoldMinutes != null && paymentHoldMinutes > 0) {
      nextMeta['payment_hold_minutes'] = paymentHoldMinutes;
    } else {
      nextMeta.remove('payment_hold_minutes');
    }
    events[idx] = ev.copyWith(
      pricePerPerson: perPerson,
      metadata: nextMeta,
    );
    _emitEvents();
  }

  void endorsePeer({
    required String toUserId,
    required String badgeKey,
  }) {
    final prof = profiles[toUserId];
    if (prof == null) return;
    final next = Map<String, int>.from(prof.endorsementCounts);
    next[badgeKey] = (next[badgeKey] ?? 0) + 1;
    profiles[toUserId] = prof.copyWith(endorsementCounts: next);
    if (currentUserId == toUserId) {
      _authController.add(profiles[toUserId]);
    }
  }

  EventEntity spawnNextWeeklyEvent(String sourceEventId) {
    final src = events.firstWhere((e) => e.id == sourceEventId);
    final newId = _uuid.v4();
    final nextMeta = Map<String, dynamic>.from(src.metadata)
      ..['is_recurring_weekly'] = true;
    final created = EventEntity(
      id: newId,
      hostId: src.hostId,
      hostName: src.hostName,
      hostReliabilityScore: src.hostReliabilityScore,
      hostUsername: src.hostUsername,
      category: src.category,
      title: src.title,
      description: src.description,
      venueName: src.venueName,
      latitude: src.latitude,
      longitude: src.longitude,
      city: src.city,
      district: src.district,
      startTime: src.startTime.add(const Duration(days: 7)),
      durationMinutes: src.durationMinutes,
      maxParticipants: src.maxParticipants,
      currentParticipantsCount: 1,
      pricePerPerson: src.pricePerPerson,
      paymentInfo: src.paymentInfo,
      requiresApproval: src.requiresApproval,
      metadata: nextMeta,
      inviteCode: _uuid.v4().substring(0, 6).toUpperCase(),
      createdAt: DateTime.now(),
    );
    events.insert(0, created);
    participantsByEvent[newId] = [
      ParticipantEntity(
        id: _uuid.v4(),
        eventId: newId,
        userId: src.hostId,
        displayName: src.hostName,
        reliabilityScore: src.hostReliabilityScore,
        roleOrPosition: src.category.availablePositions.first,
        teamSide: TeamSide.a,
        paymentStatus: PaymentStatus.verified,
        joinedAt: DateTime.now(),
      ),
    ];
    messagesByEvent[newId] = [];
    _emitEvents();
    return created;
  }

  void toggleClubMembership({required String clubId, required String userId}) {
    final idx = clubs.indexWhere((c) => c.id == clubId);
    if (idx < 0) return;
    final current = List<String>.from(clubs[idx].memberIds);
    if (current.contains(userId)) {
      current.remove(userId);
    } else {
      current.add(userId);
    }
    clubs[idx] = clubs[idx].copyWith(memberIds: current);
  }

  ClubEntity createClub({
    required String ownerId,
    required String name,
    required EventCategory category,
    required String district,
  }) {
    final club = ClubEntity(
      id: _uuid.v4(),
      ownerId: ownerId,
      name: name.trim(),
      description: 'Haftalık sabit ${category.label.toLowerCase()} grubu.',
      category: category,
      district: district,
      memberIds: [ownerId],
    );
    clubs.insert(0, club);
    return club;
  }

  void reportEvent({
    required String eventId,
    required String reporterId,
    required String reason,
    String? details,
  }) {
    eventReports.add({
      'event_id': eventId,
      'reporter_id': reporterId,
      'reason': reason,
      if (details != null && details.trim().isNotEmpty)
        'details': details.trim(),
    });
  }

  Set<String> getBlockedUsers(String userId) {
    return Set<String>.unmodifiable(blockedByUser[userId] ?? const <String>{});
  }

  bool toggleBlockUser({
    required String blockerId,
    required String targetId,
  }) {
    if (blockerId == targetId) return false;
    final set = blockedByUser.putIfAbsent(blockerId, () => <String>{});
    if (set.contains(targetId)) {
      set.remove(targetId);
      return false;
    } else {
      set.add(targetId);
      return true;
    }
  }

  void deleteCurrentAccount() {
    final uid = currentUserId;
    if (uid == null) return;
    for (var i = 0; i < events.length; i++) {
      final ev = events[i];
      if (ev.hostId == uid && !ev.isPastStartTime) {
        events[i] = ev.copyWith(status: EventStatus.cancelled);
      }
    }
    for (final entry in participantsByEvent.entries) {
      entry.value.removeWhere((p) => p.userId == uid);
    }
    blockedByUser.remove(uid);
    profiles.remove(uid);
    currentUserId = null;
    _authController.add(null);
    _emitEvents();
  }

  void _seedInitialData() {
    final now = DateTime.now();

    // Seed Profiles
    final mert = AppUserProfile(
      id: demoCaptainId,
      fullName: 'Mert Yılmaz',
      username: 'mertyilmaz',
      email: 'mert@toplanoyna.app',
      bio: 'Her Çarşamba & Cuma Moda halı saha organizatörü. Fair-play önceliğimiz!',
      city: 'İstanbul',
      district: 'Kadıköy',
      favoriteCategories: const ['football', 'basketball', 'board_game'],
      preferredPositions: const {'football': 'MID', 'basketball': 'PG'},
      reliabilityScore: 98,
      matchesPlayed: 34,
      noShowCount: 0,
      eloRating: 1480,
      winsCount: 22,
      endorsementCounts: const {
        'punctual': 18,
        'fair_play': 24,
        'communicative': 15,
      },
      onboardingCompleted: true,
      createdAt: now.subtract(const Duration(days: 120)),
    );

    final caner = AppUserProfile(
      id: demoPlayerId,
      fullName: 'Caner Kaya',
      username: 'canerkaya',
      email: 'caner@toplanoyna.app',
      bio: 'Kaleci ve masa oyunları tutkunu. Kadıköy - Ataşehir çevresi aktif.',
      city: 'İstanbul',
      district: 'Kadıköy',
      favoriteCategories: const ['football', 'esports', 'board_game'],
      preferredPositions: const {'football': 'GK', 'basketball': 'C'},
      reliabilityScore: 92,
      matchesPlayed: 14,
      noShowCount: 1,
      eloRating: 1365,
      winsCount: 9,
      endorsementCounts: const {
        'punctual': 7,
        'fair_play': 11,
        'communicative': 6,
      },
      onboardingCompleted: true,
      createdAt: now.subtract(const Duration(days: 60)),
    );

    final selin = AppUserProfile(
      id: 'u-selin',
      fullName: 'Selin Demir',
      username: 'selindemir',
      email: 'selin@toplanoyna.app',
      bio: 'Tenis (ITN 6) & Catan geceleri organizatörü.',
      city: 'İstanbul',
      district: 'Beşiktaş',
      favoriteCategories: const ['tennis', 'board_game', 'social'],
      preferredPositions: const {'tennis': 'Çiftler Partner'},
      reliabilityScore: 100,
      matchesPlayed: 22,
      noShowCount: 0,
      eloRating: 1440,
      winsCount: 15,
      endorsementCounts: const {
        'punctual': 16,
        'fair_play': 19,
        'communicative': 14,
      },
      onboardingCompleted: true,
      createdAt: now.subtract(const Duration(days: 90)),
    );

    final burak = AppUserProfile(
      id: 'u-burak',
      fullName: 'Burak Özkan',
      username: 'burakozkan',
      email: 'burak@toplanoyna.app',
      city: 'İstanbul',
      district: 'Şişli',
      favoriteCategories: const ['football', 'basketball'],
      preferredPositions: const {'football': 'DEF', 'basketball': 'SF'},
      reliabilityScore: 80,
      matchesPlayed: 9,
      noShowCount: 2,
      eloRating: 1190,
      winsCount: 4,
      onboardingCompleted: true,
      createdAt: now.subtract(const Duration(days: 45)),
    );

    final emre = AppUserProfile(
      id: 'u-emre',
      fullName: 'Emre Aydın',
      username: 'emreaydin',
      email: 'emre@toplanoyna.app',
      city: 'İstanbul',
      district: 'Üsküdar',
      favoriteCategories: const ['esports', 'football'],
      preferredPositions: const {'football': 'FWD'},
      reliabilityScore: 95,
      matchesPlayed: 18,
      noShowCount: 0,
      eloRating: 1410,
      winsCount: 11,
      endorsementCounts: const {
        'punctual': 9,
        'fair_play': 12,
        'communicative': 10,
      },
      onboardingCompleted: true,
      createdAt: now.subtract(const Duration(days: 50)),
    );

    for (final p in [mert, caner, selin, burak, emre]) {
      profiles[p.id] = p;
    }

    clubs.addAll([
      ClubEntity(
        id: 'cl-moda',
        ownerId: mert.id,
        name: 'Kadıköy Çarşamba 7v7 Ekibi',
        description: 'Her hafta Moda ve Ataşehir sabit halı saha serisi.',
        category: EventCategory.football,
        district: 'Kadıköy',
        memberIds: [mert.id, caner.id, emre.id],
      ),
      ClubEntity(
        id: 'cl-catan',
        ownerId: selin.id,
        name: 'Anadolu Yakası Kutu Oyunu Kulübü',
        description: 'Haftalık Catan, Avalon ve strateji masa oyunları.',
        category: EventCategory.boardGame,
        district: 'Kadıköy',
        memberIds: [selin.id, caner.id],
      ),
      ClubEntity(
        id: 'cl-valo',
        ownerId: emre.id,
        name: 'İstanbul Valorant Scrim Lobisi',
        description: 'Diamond+ toksiksiz akşam 5v5 antrenman maçları.',
        category: EventCategory.esports,
        district: 'Üsküdar',
        memberIds: [emre.id, caner.id],
      ),
    ]);

    // Event 1: Kadıköy Moda Halı Saha 7v7 - Son 2 Kişi! (12/14)
    const ev1Id = 'ev-moda-7v7';
    events.add(
      EventEntity(
        id: ev1Id,
        hostId: mert.id,
        hostName: mert.fullName,
        hostReliabilityScore: mert.reliabilityScore,
        hostUsername: mert.username,
        category: EventCategory.football,
        title: 'Kadıköy Moda Halı Saha 7v7 - Kaleci & Orta Saha Lazım',
        description:
            'Çarşamba akşamı klasik tempolu maçımız. Saha kapora ödemesi yapıldı, lütfen maçtan 15 dk önce tesiste olalım. Krampon yerine halı saha ayakkabısı önerilir.',
        venueName: 'Moda Spor Kompleksi Halı Saha',
        latitude: 40.9808,
        longitude: 29.0265,
        city: 'İstanbul',
        district: 'Kadıköy',
        startTime: now.add(const Duration(hours: 6)),
        durationMinutes: 60,
        maxParticipants: 14,
        currentParticipantsCount: 12,
        pricePerPerson: 220,
        paymentInfo:
            'TR44 0006 2000 1890 0006 2981 10 - Mert Yılmaz (Açıklamaya Ad Soyad + Moda yazın)',
        requiresApproval: false,
        metadata: const {
          'format': '7v7',
          'needed_positions': ['GK', 'MID'],
          'skill_level': 'Orta - İyi',
          'is_recurring_weekly': true,
          'payment_hold_minutes': 120,
          'sos_active': true,
          'sos_message': 'Son dakika kaleci eksiği — gelen kaleciden ücret alınmayacak!',
        },
        status: EventStatus.open,
        inviteCode: 'MODA77',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    );

    participantsByEvent[ev1Id] = [
      ParticipantEntity(
        id: 'p-1',
        eventId: ev1Id,
        userId: mert.id,
        displayName: mert.fullName,
        reliabilityScore: mert.reliabilityScore,
        roleOrPosition: 'MID',
        slotIndex: 3,
        teamSide: TeamSide.a,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(days: 2)),
      ),
      ParticipantEntity(
        id: 'p-2',
        eventId: ev1Id,
        userId: burak.id,
        displayName: burak.fullName,
        reliabilityScore: burak.reliabilityScore,
        roleOrPosition: 'DEF',
        slotIndex: 1,
        teamSide: TeamSide.a,
        paymentStatus: PaymentStatus.receiptUploaded,
        receiptUrl: 'demo://dekont_burak_220tl.png',
        joinedAt: now.subtract(const Duration(days: 1, hours: 6)),
      ),
      ParticipantEntity(
        id: 'p-3',
        eventId: ev1Id,
        userId: emre.id,
        displayName: emre.fullName,
        reliabilityScore: emre.reliabilityScore,
        roleOrPosition: 'FWD',
        slotIndex: 6,
        teamSide: TeamSide.a,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(days: 1, hours: 3)),
      ),
      ParticipantEntity(
        id: 'p-4',
        eventId: ev1Id,
        guestName: 'Kerem Şahin',
        addedByUserId: mert.id,
        displayName: 'Kerem Şahin (Misafir)',
        reliabilityScore: 100,
        roleOrPosition: 'DEF',
        slotIndex: 2,
        teamSide: TeamSide.a,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(hours: 20)),
      ),
      ParticipantEntity(
        id: 'p-5',
        eventId: ev1Id,
        guestName: 'Oğuzhan T.',
        addedByUserId: mert.id,
        displayName: 'Oğuzhan T. (Misafir)',
        reliabilityScore: 100,
        roleOrPosition: 'MID',
        slotIndex: 4,
        teamSide: TeamSide.a,
        paymentStatus: PaymentStatus.unpaid,
        joinedAt: now.subtract(const Duration(hours: 18)),
      ),
      ParticipantEntity(
        id: 'p-6',
        eventId: ev1Id,
        guestName: 'Kaan Arslan',
        addedByUserId: mert.id,
        displayName: 'Kaan Arslan (Misafir)',
        reliabilityScore: 100,
        roleOrPosition: 'GK',
        slotIndex: 0,
        teamSide: TeamSide.a,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(hours: 17)),
      ),
      // Team B (6 players so far -> needs GK + MID across squads!)
      ParticipantEntity(
        id: 'p-7',
        eventId: ev1Id,
        guestName: 'Tolga Çelik',
        addedByUserId: mert.id,
        displayName: 'Tolga Çelik (Misafir)',
        reliabilityScore: 100,
        roleOrPosition: 'DEF',
        slotIndex: 1,
        teamSide: TeamSide.b,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(hours: 15)),
      ),
      ParticipantEntity(
        id: 'p-8',
        eventId: ev1Id,
        guestName: 'Serkan Y.',
        addedByUserId: mert.id,
        displayName: 'Serkan Y. (Misafir)',
        reliabilityScore: 100,
        roleOrPosition: 'DEF',
        slotIndex: 2,
        teamSide: TeamSide.b,
        paymentStatus: PaymentStatus.receiptUploaded,
        receiptUrl: 'demo://dekont_serkan_220tl.png',
        joinedAt: now.subtract(const Duration(hours: 12)),
      ),
      ParticipantEntity(
        id: 'p-9',
        eventId: ev1Id,
        guestName: 'Onur Koç',
        addedByUserId: mert.id,
        displayName: 'Onur Koç (Misafir)',
        reliabilityScore: 100,
        roleOrPosition: 'MID',
        slotIndex: 3,
        teamSide: TeamSide.b,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(hours: 10)),
      ),
      ParticipantEntity(
        id: 'p-10',
        eventId: ev1Id,
        guestName: 'deniz_k',
        addedByUserId: mert.id,
        displayName: 'Deniz Karaca',
        reliabilityScore: 94,
        roleOrPosition: 'MID',
        slotIndex: 5,
        teamSide: TeamSide.b,
        paymentStatus: PaymentStatus.unpaid,
        joinedAt: now.subtract(const Duration(hours: 8)),
      ),
      ParticipantEntity(
        id: 'p-11',
        eventId: ev1Id,
        guestName: 'Barış Acar',
        addedByUserId: mert.id,
        displayName: 'Barış Acar',
        reliabilityScore: 96,
        roleOrPosition: 'FWD',
        slotIndex: 6,
        teamSide: TeamSide.b,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(hours: 5)),
      ),
      ParticipantEntity(
        id: 'p-12',
        eventId: ev1Id,
        userId: selin.id,
        displayName: selin.fullName,
        reliabilityScore: selin.reliabilityScore,
        roleOrPosition: 'MID',
        slotIndex: 5,
        teamSide: TeamSide.a,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(hours: 3)),
      ),
    ];

    messagesByEvent[ev1Id] = [
      EventMessage(
        id: 'm-1',
        eventId: ev1Id,
        senderId: mert.id,
        senderName: mert.fullName,
        senderReliability: mert.reliabilityScore,
        content:
            'Arkadaşlar saha onaylandı! Son 2 kişilik yerimiz kaldı (B takımı Kaleci ve Orta Saha). IBAN bilgisini ödeme sekmesinden kopyalayabilirsiniz.',
        createdAt: now.subtract(const Duration(hours: 4)),
      ),
      EventMessage(
        id: 'm-2',
        eventId: ev1Id,
        senderId: burak.id,
        senderName: burak.fullName,
        senderReliability: burak.reliabilityScore,
        content: 'Kaptan selam, 220 TL EFT yaptım dekontu da yükledim 👍',
        createdAt: now.subtract(const Duration(hours: 2, minutes: 20)),
      ),
      EventMessage(
        id: 'm-3',
        eventId: ev1Id,
        senderId: emre.id,
        senderName: emre.fullName,
        senderReliability: emre.reliabilityScore,
        content: 'Yelek var mı tesiste yoksa beyaz/siyah tişört getirelim mi?',
        createdAt: now.subtract(const Duration(minutes: 45)),
      ),
    ];

    // Event 2: Beşiktaş 3x3 Sokak Basketbolu
    const ev2Id = 'ev-bjk-3x3';
    events.add(
      EventEntity(
        id: ev2Id,
        hostId: caner.id,
        hostName: caner.fullName,
        hostReliabilityScore: caner.reliabilityScore,
        hostUsername: caner.username,
        category: EventCategory.basketball,
        title: 'Beşiktaş Abbasağa Parkı 3x3 Pickup Maç - Uzun Lazım',
        description:
            'Akşamüstü 3x3 yarı saha maç çeviriyoruz. Kendi topumuz var, suyunuzu alıp gelin!',
        venueName: 'Abbasağa Parkı Basketbol Sahası',
        latitude: 41.0468,
        longitude: 29.0056,
        city: 'İstanbul',
        district: 'Beşiktaş',
        startTime: now.add(const Duration(days: 1, hours: 3)),
        durationMinutes: 90,
        maxParticipants: 6,
        currentParticipantsCount: 4,
        pricePerPerson: 0,
        paymentInfo: 'Ücretsiz açık hava etkinliği',
        requiresApproval: false,
        metadata: const {
          'format': '3x3 Yarı Saha',
          'needed_positions': ['PF', 'C'],
          'skill_level': 'Orta',
        },
        status: EventStatus.open,
        inviteCode: 'BJK3X3',
        createdAt: now.subtract(const Duration(hours: 18)),
      ),
    );
    participantsByEvent[ev2Id] = [
      ParticipantEntity(
        id: 'p-20',
        eventId: ev2Id,
        userId: caner.id,
        displayName: caner.fullName,
        reliabilityScore: caner.reliabilityScore,
        roleOrPosition: 'C',
        slotIndex: 0,
        teamSide: TeamSide.a,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(hours: 18)),
      ),
      ParticipantEntity(
        id: 'p-21',
        eventId: ev2Id,
        userId: mert.id,
        displayName: mert.fullName,
        reliabilityScore: mert.reliabilityScore,
        roleOrPosition: 'PG',
        slotIndex: 1,
        teamSide: TeamSide.a,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(hours: 14)),
      ),
      ParticipantEntity(
        id: 'p-22',
        eventId: ev2Id,
        userId: burak.id,
        displayName: burak.fullName,
        reliabilityScore: burak.reliabilityScore,
        roleOrPosition: 'SF',
        slotIndex: 0,
        teamSide: TeamSide.b,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(hours: 9)),
      ),
      ParticipantEntity(
        id: 'p-23',
        eventId: ev2Id,
        guestName: 'Arda K.',
        addedByUserId: caner.id,
        displayName: 'Arda K. (Misafir)',
        reliabilityScore: 100,
        roleOrPosition: 'SG',
        slotIndex: 1,
        teamSide: TeamSide.b,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(hours: 5)),
      ),
    ];
    messagesByEvent[ev2Id] = [
      EventMessage(
        id: 'm-20',
        eventId: ev2Id,
        senderId: caner.id,
        senderName: caner.fullName,
        senderReliability: caner.reliabilityScore,
        content: 'Hava parçalı bulutlu 19 derece görünüyor, tam basket havası 🏀',
        createdAt: now.subtract(const Duration(hours: 6)),
      ),
    ];

    // Event 3: Board Game - Catan & Ticket to Ride Gecesi
    const ev3Id = 'ev-catan-kadikoy';
    events.add(
      EventEntity(
        id: ev3Id,
        hostId: selin.id,
        hostName: selin.fullName,
        hostReliabilityScore: selin.reliabilityScore,
        hostUsername: selin.username,
        category: EventCategory.boardGame,
        title: 'Catan: Cities & Knights + Avalon Masa Oyunu Buluşması',
        description:
            'Masa rezervasyonumuz hazır. Kuralları bilmeyenlere ilk 15 dakika anlatıyoruz, sıcak-samimi bir masa!',
        venueName: 'Goblin Oyun Kafe - Kadıköy',
        latitude: 40.9879,
        longitude: 29.0286,
        city: 'İstanbul',
        district: 'Kadıköy',
        startTime: now.add(const Duration(days: 2, hours: 5)),
        durationMinutes: 180,
        maxParticipants: 6,
        currentParticipantsCount: 5,
        pricePerPerson: 120,
        paymentInfo: 'Mekanda masa açılış ücreti kişi başı elden ödenecektir.',
        requiresApproval: true,
        metadata: const {
          'format': 'Strateji',
          'game_name': 'Catan & The Resistance: Avalon',
          'needed_positions': ['Masa Oyuncusu'],
          'skill_level': 'Başlangıç - Orta',
        },
        status: EventStatus.open,
        inviteCode: 'CATAN6',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    );
    participantsByEvent[ev3Id] = [
      ParticipantEntity(
        id: 'p-30',
        eventId: ev3Id,
        userId: selin.id,
        displayName: selin.fullName,
        reliabilityScore: selin.reliabilityScore,
        roleOrPosition: 'Game Master (Anlatıcı)',
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(days: 1)),
      ),
      ParticipantEntity(
        id: 'p-31',
        eventId: ev3Id,
        userId: caner.id,
        displayName: caner.fullName,
        reliabilityScore: caner.reliabilityScore,
        roleOrPosition: 'Masa Oyuncusu',
        paymentStatus: PaymentStatus.unpaid,
        joinedAt: now.subtract(const Duration(hours: 20)),
      ),
      ParticipantEntity(
        id: 'p-32',
        eventId: ev3Id,
        guestName: 'Zeynep T.',
        addedByUserId: selin.id,
        displayName: 'Zeynep T.',
        reliabilityScore: 100,
        roleOrPosition: 'Masa Oyuncusu',
        paymentStatus: PaymentStatus.unpaid,
        joinedAt: now.subtract(const Duration(hours: 18)),
      ),
      ParticipantEntity(
        id: 'p-33',
        eventId: ev3Id,
        guestName: 'Murat A.',
        addedByUserId: selin.id,
        displayName: 'Murat A.',
        reliabilityScore: 98,
        roleOrPosition: 'Masa Oyuncusu',
        paymentStatus: PaymentStatus.unpaid,
        joinedAt: now.subtract(const Duration(hours: 12)),
      ),
      ParticipantEntity(
        id: 'p-34',
        eventId: ev3Id,
        userId: emre.id,
        displayName: emre.fullName,
        reliabilityScore: emre.reliabilityScore,
        roleOrPosition: 'Masa Oyuncusu',
        paymentStatus: PaymentStatus.unpaid,
        joinedAt: now.subtract(const Duration(hours: 6)),
      ),
    ];
    messagesByEvent[ev3Id] = [];

    // Event 4: E-Spor - Valorant 5v5 Premier Hazırlık Scrim
    const ev4Id = 'ev-valorant-5v5';
    events.add(
      EventEntity(
        id: ev4Id,
        hostId: emre.id,
        hostName: emre.fullName,
        hostReliabilityScore: emre.reliabilityScore,
        hostUsername: emre.username,
        category: EventCategory.esports,
        title: 'Valorant Premier 5v5 Scrim - Ascendant/Diamond Controller Arıyoruz',
        description:
            'Hafta sonu Premier maçları öncesi 2 harita (Ascent & Bind) ciddi antrenman maçı atacağız. Mikrofon zorunludur.',
        venueName: 'Online - Discord: discord.gg/toplan-valo',
        latitude: null,
        longitude: null,
        city: 'İstanbul',
        district: 'Üsküdar',
        startTime: now.add(const Duration(hours: 10)),
        durationMinutes: 120,
        maxParticipants: 5,
        currentParticipantsCount: 4,
        pricePerPerson: 0,
        paymentInfo: 'Ücretsiz Online Etkinlik',
        requiresApproval: false,
        metadata: const {
          'format': '5v5 Rekabetçi',
          'game_name': 'Valorant',
          'rank_range': 'Diamond 2 - Ascendant 3',
          'needed_positions': ['Controller / Support'],
        },
        status: EventStatus.open,
        inviteCode: 'VALO55',
        createdAt: now.subtract(const Duration(hours: 9)),
      ),
    );
    participantsByEvent[ev4Id] = [
      ParticipantEntity(
        id: 'p-40',
        eventId: ev4Id,
        userId: emre.id,
        displayName: emre.fullName,
        reliabilityScore: emre.reliabilityScore,
        roleOrPosition: 'IGL',
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(hours: 9)),
      ),
      ParticipantEntity(
        id: 'p-41',
        eventId: ev4Id,
        userId: caner.id,
        displayName: caner.fullName,
        reliabilityScore: caner.reliabilityScore,
        roleOrPosition: 'Duelist / Carry',
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(hours: 7)),
      ),
      ParticipantEntity(
        id: 'p-42',
        eventId: ev4Id,
        guestName: 'AlpG',
        addedByUserId: emre.id,
        displayName: 'AlpG',
        reliabilityScore: 100,
        roleOrPosition: 'Flex',
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(hours: 5)),
      ),
      ParticipantEntity(
        id: 'p-43',
        eventId: ev4Id,
        guestName: 'BerkayV',
        addedByUserId: emre.id,
        displayName: 'BerkayV',
        reliabilityScore: 100,
        roleOrPosition: 'Duelist / Carry',
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(hours: 3)),
      ),
    ];
    messagesByEvent[ev4Id] = [];

    // Event 5: Past Football Event (Hosted by Mert) -> Ready to test Post-Event Attendance & -15 Reliability!
    const evPastId = 'ev-past-atasehir';
    events.add(
      EventEntity(
        id: evPastId,
        hostId: mert.id,
        hostName: mert.fullName,
        hostReliabilityScore: mert.reliabilityScore,
        hostUsername: mert.username,
        category: EventCategory.football,
        title: 'Ataşehir Arena 5v5 Akşam Maçı (Yoklama Bekliyor)',
        description:
            'Maç saati geçti! Kaptan olarak yoklama alıp gelmeyen (No-Show) oyuncuların güven skorunu güncelleyebilirsiniz.',
        venueName: 'Ataşehir Arena Spor Tesisleri',
        latitude: 40.9923,
        longitude: 29.1244,
        city: 'İstanbul',
        district: 'Ataşehir',
        startTime: now.subtract(const Duration(hours: 3)),
        durationMinutes: 60,
        maxParticipants: 10,
        currentParticipantsCount: 4,
        pricePerPerson: 200,
        paymentInfo: 'TR44 0006 2000 1890 0006 2981 10 - Mert Yılmaz',
        requiresApproval: false,
        metadata: const {
          'format': '5v5',
          'needed_positions': ['DEF'],
          'skill_level': 'Orta',
        },
        status: EventStatus.open,
        attendanceCompleted: false,
        inviteCode: 'ATAS55',
        createdAt: now.subtract(const Duration(days: 3)),
      ),
    );
    participantsByEvent[evPastId] = [
      ParticipantEntity(
        id: 'p-50',
        eventId: evPastId,
        userId: mert.id,
        displayName: mert.fullName,
        reliabilityScore: mert.reliabilityScore,
        roleOrPosition: 'MID',
        teamSide: TeamSide.a,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(days: 3)),
      ),
      ParticipantEntity(
        id: 'p-51',
        eventId: evPastId,
        userId: caner.id,
        displayName: caner.fullName,
        reliabilityScore: caner.reliabilityScore,
        roleOrPosition: 'GK',
        teamSide: TeamSide.a,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(days: 2)),
      ),
      ParticipantEntity(
        id: 'p-52',
        eventId: evPastId,
        userId: burak.id,
        displayName: burak.fullName,
        reliabilityScore: burak.reliabilityScore,
        roleOrPosition: 'DEF',
        teamSide: TeamSide.b,
        paymentStatus: PaymentStatus.unpaid,
        joinedAt: now.subtract(const Duration(days: 2)),
      ),
      ParticipantEntity(
        id: 'p-53',
        eventId: evPastId,
        userId: emre.id,
        displayName: emre.fullName,
        reliabilityScore: emre.reliabilityScore,
        roleOrPosition: 'FWD',
        teamSide: TeamSide.b,
        paymentStatus: PaymentStatus.verified,
        joinedAt: now.subtract(const Duration(days: 1)),
      ),
    ];
    messagesByEvent[evPastId] = [
      EventMessage(
        id: 'm-50',
        eventId: evPastId,
        senderId: mert.id,
        senderName: mert.fullName,
        senderReliability: mert.reliabilityScore,
        content: 'Maç tamamlandı! Ayağınıza sağlık, birazdan yoklamayı giriyorum.',
        createdAt: now.subtract(const Duration(hours: 1, minutes: 30)),
      ),
    ];
  }
}
