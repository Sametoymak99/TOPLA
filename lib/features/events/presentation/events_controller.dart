import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/category_config.dart';
import '../../auth/domain/app_user_profile.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../chat/data/chat_repository.dart';
import '../../chat/domain/event_message.dart';
import '../data/events_repository.dart';
import '../domain/club_entity.dart';
import '../domain/event_entity.dart';
import '../domain/participant_entity.dart';

final eventsRepositoryProvider = Provider<EventsRepository>((ref) {
  return EventsRepository();
});

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository();
});

enum DateFilterOption {
  all('Tümü'),
  today('Bugün'),
  thisWeek('Bu Hafta'),
  urgentOnly('Son Kontenjanlar');

  const DateFilterOption(this.label);
  final String label;
}

class DiscoverFilterState {
  const DiscoverFilterState({
    this.category,
    this.district,
    this.dateOption = DateFilterOption.all,
    this.isMapView = false,
    this.searchQuery = '',
  });

  final EventCategory? category;
  final String? district;
  final DateFilterOption dateOption;
  final bool isMapView;
  final String searchQuery;

  DiscoverFilterState copyWith({
    EventCategory? category,
    bool clearCategory = false,
    String? district,
    bool clearDistrict = false,
    DateFilterOption? dateOption,
    bool? isMapView,
    String? searchQuery,
  }) {
    return DiscoverFilterState(
      category: clearCategory ? null : (category ?? this.category),
      district: clearDistrict ? null : (district ?? this.district),
      dateOption: dateOption ?? this.dateOption,
      isMapView: isMapView ?? this.isMapView,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class DiscoverFilterNotifier extends Notifier<DiscoverFilterState> {
  @override
  DiscoverFilterState build() => const DiscoverFilterState();

  void setCategory(EventCategory? cat) {
    if (cat == null) {
      state = state.copyWith(clearCategory: true);
    } else if (state.category == cat) {
      state = state.copyWith(clearCategory: true);
    } else {
      state = state.copyWith(category: cat);
    }
  }

  void setDistrict(String? dist) {
    if (dist == null || dist.isEmpty) {
      state = state.copyWith(clearDistrict: true);
    } else {
      state = state.copyWith(district: dist);
    }
  }

  void setDateOption(DateFilterOption option) {
    state = state.copyWith(dateOption: option);
  }

  void toggleMapView(bool isMap) {
    state = state.copyWith(isMapView: isMap);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void resetFilters() {
    state = DiscoverFilterState(isMapView: state.isMapView);
  }
}

final discoverFilterProvider =
    NotifierProvider<DiscoverFilterNotifier, DiscoverFilterState>(
  DiscoverFilterNotifier.new,
);

class EventsController extends AsyncNotifier<List<EventEntity>> {
  @override
  Future<List<EventEntity>> build() async {
    return ref.read(eventsRepositoryProvider).fetchEvents();
  }

  Future<void> reload() async {
    final events = await ref.read(eventsRepositoryProvider).fetchEvents();
    state = AsyncData(events);
  }

  Future<EventEntity> createEvent({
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
    final user = ref.read(authControllerProvider).value;
    if (user == null) {
      throw Exception('Etkinlik oluşturmak için giriş yapmalısınız.');
    }

    final created = await ref.read(eventsRepositoryProvider).createEvent(
          hostId: user.id,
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

    await reload();
    return created;
  }

  Future<void> joinEvent({
    required EventEntity event,
    required String roleOrPosition,
    TeamSide preferredSide = TeamSide.none,
  }) async {
    final user = ref.read(authControllerProvider).value;
    if (user == null) return;
    await ref.read(eventsRepositoryProvider).joinEvent(
          event: event,
          userId: user.id,
          roleOrPosition: roleOrPosition,
          preferredSide: preferredSide,
        );
    ref.invalidate(eventParticipantsProvider(event.id));
    ref.invalidate(myJoinedEventIdsProvider);
    await reload();
  }

  Future<void> leaveEvent(String eventId) async {
    final user = ref.read(authControllerProvider).value;
    if (user == null) return;
    await ref.read(eventsRepositoryProvider).leaveEvent(
          eventId: eventId,
          userId: user.id,
        );
    ref.invalidate(eventParticipantsProvider(eventId));
    ref.invalidate(myJoinedEventIdsProvider);
    await reload();
  }

  Future<void> addGuestPlayer({
    required String eventId,
    required String guestName,
    required String roleOrPosition,
    required TeamSide teamSide,
  }) async {
    final user = ref.read(authControllerProvider).value;
    if (user == null) return;
    await ref.read(eventsRepositoryProvider).addGuestPlayer(
          eventId: eventId,
          hostId: user.id,
          guestName: guestName,
          roleOrPosition: roleOrPosition,
          teamSide: teamSide,
        );
    ref.invalidate(eventParticipantsProvider(eventId));
    await reload();
  }

  Future<void> updateSquadMember({
    required String eventId,
    required String participantId,
    TeamSide? teamSide,
    String? roleOrPosition,
    int? slotIndex,
    JoinStatus? joinStatus,
  }) async {
    await ref.read(eventsRepositoryProvider).updateParticipantSquadInfo(
          eventId: eventId,
          participantId: participantId,
          teamSide: teamSide,
          roleOrPosition: roleOrPosition,
          slotIndex: slotIndex,
          joinStatus: joinStatus,
        );
    ref.invalidate(eventParticipantsProvider(eventId));
    await reload();
  }

  Future<void> uploadReceipt({
    required String eventId,
    required String participantId,
    required String fileName,
    Uint8List? fileBytes,
  }) async {
    await ref.read(eventsRepositoryProvider).uploadReceipt(
          eventId: eventId,
          participantId: participantId,
          fileName: fileName,
          fileBytes: fileBytes,
        );
    ref.invalidate(eventParticipantsProvider(eventId));
  }

  Future<void> setPaymentStatus({
    required String eventId,
    required String participantId,
    required PaymentStatus status,
  }) async {
    await ref.read(eventsRepositoryProvider).updatePaymentVerification(
          eventId: eventId,
          participantId: participantId,
          status: status,
        );
    ref.invalidate(eventParticipantsProvider(eventId));
  }

  Future<void> removeParticipant({
    required String eventId,
    required String participantId,
  }) async {
    await ref.read(eventsRepositoryProvider).removeParticipant(
          eventId: eventId,
          participantId: participantId,
        );
    ref.invalidate(eventParticipantsProvider(eventId));
    await reload();
  }

  Future<void> submitAttendance({
    required String eventId,
    required Map<String, bool> attendanceByParticipantId,
  }) async {
    await ref.read(eventsRepositoryProvider).submitEventAttendance(
          eventId: eventId,
          attendanceByParticipantId: attendanceByParticipantId,
        );
    ref.invalidate(eventParticipantsProvider(eventId));
    await ref.read(authControllerProvider.notifier).refreshProfile();
    await reload();
  }

  Future<void> balanceTeams(String eventId) async {
    await ref.read(eventsRepositoryProvider).balanceTeams(eventId);
    ref.invalidate(eventParticipantsProvider(eventId));
    await reload();
  }

  Future<void> toggleSos({required String eventId, String? message}) async {
    await ref
        .read(eventsRepositoryProvider)
        .toggleSos(eventId: eventId, message: message);
    await reload();
  }

  Future<bool> checkInWithQr({
    required String eventId,
    required String qrToken,
  }) async {
    final user = ref.read(authControllerProvider).value;
    if (user == null) return false;
    final ok = await ref.read(eventsRepositoryProvider).checkInWithQr(
          eventId: eventId,
          userId: user.id,
          qrToken: qrToken,
        );
    ref.invalidate(eventParticipantsProvider(eventId));
    return ok;
  }

  Future<void> recordScore({
    required String eventId,
    required int scoreA,
    required int scoreB,
    String? summary,
  }) async {
    await ref.read(eventsRepositoryProvider).recordScore(
          eventId: eventId,
          scoreA: scoreA,
          scoreB: scoreB,
          summary: summary,
        );
    await ref.read(authControllerProvider.notifier).refreshProfile();
    await reload();
  }

  Future<void> applyExpenseSplit({
    required String eventId,
    required double perPerson,
    int? paymentHoldMinutes,
  }) async {
    await ref.read(eventsRepositoryProvider).applyExpenseSplit(
          eventId: eventId,
          perPerson: perPerson,
          paymentHoldMinutes: paymentHoldMinutes,
        );
    await reload();
  }

  Future<void> endorsePeer({
    required String eventId,
    required String toUserId,
    required String badgeKey,
  }) async {
    final user = ref.read(authControllerProvider).value;
    if (user == null) return;
    await ref.read(eventsRepositoryProvider).endorsePeer(
          eventId: eventId,
          fromUserId: user.id,
          toUserId: toUserId,
          badgeKey: badgeKey,
        );
    await ref.read(authControllerProvider.notifier).refreshProfile();
  }

  Future<EventEntity?> spawnNextWeeklyEvent(String eventId) async {
    final created =
        await ref.read(eventsRepositoryProvider).spawnNextWeeklyEvent(eventId);
    await reload();
    return created;
  }

  Future<void> reportEvent({
    required String eventId,
    required String reason,
    String? details,
  }) async {
    final user = ref.read(authControllerProvider).value;
    if (user == null) return;
    await ref.read(eventsRepositoryProvider).reportEvent(
          eventId: eventId,
          reporterId: user.id,
          reason: reason,
          details: details,
        );
  }
}

final eventsControllerProvider =
    AsyncNotifierProvider<EventsController, List<EventEntity>>(
  EventsController.new,
);

final filteredEventsProvider = Provider<AsyncValue<List<EventEntity>>>((ref) {
  final eventsAsync = ref.watch(eventsControllerProvider);
  final filter = ref.watch(discoverFilterProvider);

  return eventsAsync.whenData((events) {
    final now = DateTime.now();
    return events.where((ev) {
      if (ev.status == EventStatus.cancelled) return false;

      if (filter.category != null && ev.category != filter.category) {
        return false;
      }

      if (filter.district != null &&
          filter.district!.isNotEmpty &&
          ev.district != filter.district) {
        return false;
      }

      if (filter.searchQuery.trim().isNotEmpty) {
        final q = filter.searchQuery.trim().toLowerCase();
        final haystack =
            '${ev.title} ${ev.venueName} ${ev.district ?? ""} ${ev.inviteCode}'
                .toLowerCase();
        if (!haystack.contains(q)) return false;
      }

      switch (filter.dateOption) {
        case DateFilterOption.all:
          break;
        case DateFilterOption.today:
          final sameDay = ev.startTime.year == now.year &&
              ev.startTime.month == now.month &&
              ev.startTime.day == now.day;
          if (!sameDay) return false;
        case DateFilterOption.thisWeek:
          final diff = ev.startTime.difference(now).inDays;
          if (diff < -1 || diff > 7) return false;
        case DateFilterOption.urgentOnly:
          if (!ev.isUrgentSpots) return false;
      }

      return true;
    }).toList();
  });
});

final singleEventProvider =
    FutureProvider.family<EventEntity?, String>((ref, eventId) async {
  final list = await ref.watch(eventsControllerProvider.future);
  for (final e in list) {
    if (e.id == eventId || e.inviteCode.toUpperCase() == eventId.toUpperCase()) {
      return e;
    }
  }
  return ref.read(eventsRepositoryProvider).fetchEventById(eventId);
});

final eventParticipantsProvider =
    FutureProvider.family<List<ParticipantEntity>, String>((ref, eventId) async {
  return ref.read(eventsRepositoryProvider).fetchParticipants(eventId);
});

final eventMessagesStreamProvider =
    StreamProvider.family<List<EventMessage>, String>((ref, eventId) {
  return ref.read(chatRepositoryProvider).watchMessages(eventId);
});

final allProfilesProvider = FutureProvider<List<AppUserProfile>>((ref) async {
  return ref.read(eventsRepositoryProvider).fetchAllProfiles();
});

final clubsProvider = FutureProvider<List<ClubEntity>>((ref) async {
  return ref.read(eventsRepositoryProvider).fetchClubs();
});

final myJoinedEventIdsProvider = FutureProvider<Set<String>>((ref) async {
  final user = ref.watch(authControllerProvider).value;
  if (user == null) return const <String>{};
  return ref.read(eventsRepositoryProvider).fetchMyJoinedEventIds(user.id);
});
