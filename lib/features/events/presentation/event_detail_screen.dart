import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/category_config.dart';
import '../../../core/widgets/category_badge.dart';
import '../../../core/widgets/reliability_badge.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/event_entity.dart';
import '../domain/participant_entity.dart';
import 'events_controller.dart';
import 'widgets/attendance_sheet.dart';
import 'widgets/event_power_tools_bar.dart';
import 'widgets/payment_tracker_card.dart';
import 'widgets/pitch_lineup_board.dart';
import 'widgets/whatsapp_share_sheet.dart';

class EventDetailScreen extends ConsumerWidget {
  const EventDetailScreen({
    super.key,
    required this.eventId,
  });

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    final eventAsync = ref.watch(singleEventProvider(eventId));

    return eventAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Hata: $err')),
      ),
      data: (event) {
        if (event == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Etkinlik Bulunamadı')),
            body: const Center(
              child: Text('Aradığınız etkinlik mevcut değil veya silinmiş.'),
            ),
          );
        }

        final participantsAsync =
            ref.watch(eventParticipantsProvider(event.id));
        final isHost = user != null && user.id == event.hostId;

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: Text(event.category.label),
              actions: [
                IconButton(
                  tooltip: 'Etkinlik Sohbeti',
                  onPressed: () => context.push('/events/${event.id}/chat'),
                  icon: const Icon(Icons.forum_outlined),
                ),
                IconButton(
                  tooltip: "WhatsApp'ta Paylaş",
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: AppColors.surface,
                      shape: const RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(24)),
                      ),
                      builder: (_) => WhatsAppShareSheet(event: event),
                    );
                  },
                  icon: const Icon(Icons.share_outlined),
                ),
              ],
            ),
            body: participantsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Hata: $err')),
              data: (participants) {
                ParticipantEntity? myParticipation;
                if (user != null) {
                  for (final p in participants) {
                    if (p.userId == user.id &&
                        p.joinStatus != JoinStatus.cancelled) {
                      myParticipation = p;
                      break;
                    }
                  }
                }

                final pendingRequests = participants
                    .where((p) => p.joinStatus == JoinStatus.pending)
                    .toList();
                final confirmedParticipants = participants
                    .where((p) => p.joinStatus == JoinStatus.confirmed)
                    .toList();

                return Column(
                  children: [
                    Expanded(
                      child: NestedScrollView(
                        headerSliverBuilder: (context, _) => [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 12, 16, 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Post-Event Attendance Callout for Captain
                                  if (isHost &&
                                      event.isPastStartTime &&
                                      !event.attendanceCompleted) ...[
                                    _AttendanceBanner(
                                      onOpenAttendance: () =>
                                          _openAttendanceSheet(
                                        context,
                                        ref,
                                        event,
                                        confirmedParticipants,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                  ],

                                  // Pending Captain Approval Banner
                                  if (isHost && pendingRequests.isNotEmpty) ...[
                                    _PendingApprovalsCard(
                                      eventId: event.id,
                                      pendingList: pendingRequests,
                                    ),
                                    const SizedBox(height: 12),
                                  ],

                                  _EventHeaderSummary(event: event),
                                  const SizedBox(height: 10),
                                  EventPowerToolsBar(
                                    event: event,
                                    participants: participants,
                                    isHost: isHost,
                                    currentUserId: user?.id,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SliverPersistentHeader(
                            pinned: true,
                            delegate: _TabHeaderDelegate(
                              TabBar(
                                labelColor: AppColors.primaryDark,
                                unselectedLabelColor: AppColors.textSecondary,
                                indicatorColor: AppColors.primary,
                                labelStyle: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                                tabs: [
                                  Tab(
                                    text: event.category.hasLineupBoard
                                        ? 'Kadro & 2D Saha (${confirmedParticipants.length}/${event.maxParticipants})'
                                        : 'Katılımcılar (${confirmedParticipants.length}/${event.maxParticipants})',
                                  ),
                                  const Tab(text: 'IBAN & Dekont Takibi'),
                                ],
                              ),
                            ),
                          ),
                        ],
                        body: TabBarView(
                          children: [
                            // TAB 1: Squad & 2D Lineup Board
                            SingleChildScrollView(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 16, 16, 96),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (event.category.hasLineupBoard) ...[
                                    PitchLineupBoard(
                                      event: event,
                                      participants: participants,
                                      isHost: isHost,
                                      currentUserId: user?.id,
                                      onUpdateMember: ({
                                        required participant,
                                        teamSide,
                                        roleOrPosition,
                                      }) =>
                                          ref
                                              .read(eventsControllerProvider
                                                  .notifier)
                                              .updateSquadMember(
                                                eventId: event.id,
                                                participantId: participant.id,
                                                teamSide: teamSide,
                                                roleOrPosition: roleOrPosition,
                                              ),
                                      onAddGuest: ({
                                        required guestName,
                                        required roleOrPosition,
                                        required teamSide,
                                      }) =>
                                          ref
                                              .read(eventsControllerProvider
                                                  .notifier)
                                              .addGuestPlayer(
                                                eventId: event.id,
                                                guestName: guestName,
                                                roleOrPosition: roleOrPosition,
                                                teamSide: teamSide,
                                              ),
                                      onRemoveMember: (p) => ref
                                          .read(
                                              eventsControllerProvider.notifier)
                                          .removeParticipant(
                                            eventId: event.id,
                                            participantId: p.id,
                                          ),
                                    ),
                                    const SizedBox(height: 20),
                                  ] else if (isHost &&
                                      event.remainingSpots > 0) ...[
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: FilledButton.tonalIcon(
                                        onPressed: () =>
                                            _showSimpleAddGuestDialog(
                                                context, ref, event),
                                        icon: const Icon(
                                            Icons.person_add_alt_1_rounded,
                                            size: 17),
                                        label:
                                            const Text('Misafir Arkadaş Ekle'),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                  ],

                                  // Full Squad List with Reliability Scores
                                  const Text(
                                    'Kayıtlı Kadro Listesi',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Card(
                                    child: ListView.separated(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      itemCount: confirmedParticipants.length,
                                      separatorBuilder: (_, _) =>
                                          const Divider(
                                              height: 1,
                                              color: AppColors.border),
                                      itemBuilder: (context, idx) {
                                        final p = confirmedParticipants[idx];
                                        final isCaptainRow =
                                            p.userId == event.hostId;
                                        return ListTile(
                                          dense: true,
                                          leading: CircleAvatar(
                                            backgroundColor: event
                                                .category.color
                                                .withValues(alpha: 0.14),
                                            child: Text(
                                              p.initials,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: event.category.color,
                                              ),
                                            ),
                                          ),
                                          title: Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  p.displayName,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                              if (isCaptainRow) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        AppColors.primaryLight,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            6),
                                                  ),
                                                  child: const Text(
                                                    'Kaptan',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color:
                                                          AppColors.primaryDark,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          subtitle: Text(
                                            '${p.roleOrPosition}'
                                            '${p.teamSide != TeamSide.none ? " • ${p.teamSide.label}" : ""}'
                                            '${p.attended != null ? (p.attended! ? " • Geldi ✅" : " • Gelmedi (-15) ❌") : ""}',
                                            style: const TextStyle(
                                                fontSize: 12),
                                          ),
                                          trailing: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (!p.isGuest)
                                                ReliabilityBadge(
                                                  score: p.reliabilityScore,
                                                  compact: true,
                                                ),
                                              if (isHost && !isCaptainRow)
                                                IconButton(
                                                  tooltip: 'Kadrodan Çıkar',
                                                  icon: const Icon(
                                                    Icons.close_rounded,
                                                    size: 18,
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                                  onPressed: () => ref
                                                      .read(
                                                          eventsControllerProvider
                                                              .notifier)
                                                      .removeParticipant(
                                                        eventId: event.id,
                                                        participantId: p.id,
                                                      ),
                                                ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // TAB 2: IBAN & Receipt Verification Module
                            SingleChildScrollView(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 16, 16, 96),
                              child: PaymentTrackerCard(
                                event: event,
                                participants: participants,
                                currentUserId: user?.id,
                                isHost: isHost,
                                onUploadReceipt: ({
                                  required participant,
                                  required fileName,
                                  fileBytes,
                                }) =>
                                    ref
                                        .read(eventsControllerProvider.notifier)
                                        .uploadReceipt(
                                          eventId: event.id,
                                          participantId: participant.id,
                                          fileName: fileName,
                                          fileBytes: fileBytes,
                                        ),
                                onSetPaymentStatus: ({
                                  required participant,
                                  required status,
                                }) =>
                                    ref
                                        .read(eventsControllerProvider.notifier)
                                        .setPaymentStatus(
                                          eventId: event.id,
                                          participantId: participant.id,
                                          status: status,
                                        ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Bottom Action Bar (Join / Leave / Chat)
                    _BottomParticipationBar(
                      event: event,
                      isHost: isHost,
                      myParticipation: myParticipation,
                      onJoinPressed: () => _showJoinModal(context, ref, event),
                      onLeavePressed: () async {
                        await ref
                            .read(eventsControllerProvider.notifier)
                            .leaveEvent(event.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Etkinlik kadrosundan ayrıldınız.'),
                            ),
                          );
                        }
                      },
                      onOpenChat: () => context.push('/events/${event.id}/chat'),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  void _openAttendanceSheet(
    BuildContext context,
    WidgetRef ref,
    EventEntity event,
    List<ParticipantEntity> confirmed,
  ) {
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AttendanceSheet(
        participants: confirmed,
        onSubmit: (records) =>
            ref.read(eventsControllerProvider.notifier).submitAttendance(
                  eventId: event.id,
                  attendanceByParticipantId: records,
                ),
      ),
    ).then((done) {
      if (done == true && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Yoklama tamamlandı! Güven puanları ve maç sayıları güncellendi.',
            ),
          ),
        );
      }
    });
  }

  void _showJoinModal(
    BuildContext context,
    WidgetRef ref,
    EventEntity event,
  ) {
    if (ref.read(authControllerProvider).value == null) {
      context.push('/login');
      return;
    }
    final positions = event.category.availablePositions;
    var selectedRole = event.neededPositions.isNotEmpty &&
            positions.contains(event.neededPositions.first)
        ? event.neededPositions.first
        : positions.first;
    var selectedSide =
        event.category.hasLineupBoard ? TeamSide.b : TeamSide.none;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    event.requiresApproval
                        ? 'Katılım Başvurusu Gönder'
                        : 'Kadroya Katıl',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    event.requiresApproval
                        ? 'Bu etkinlik kaptan onaylıdır. Başvurunuz kaptana iletilecektir.'
                        : 'Oynamak istediğiniz mevkiyi seçerek hemen kadroda yerinizi alın.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: selectedRole,
                    decoration: const InputDecoration(
                      labelText: 'Mevki / Rol Seçiniz',
                    ),
                    items: positions
                        .map(
                          (pos) => DropdownMenuItem(
                            value: pos,
                            child: Text(positionDisplayLabel(pos)),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => selectedRole = v);
                    },
                  ),
                  if (event.category.hasLineupBoard) ...[
                    const SizedBox(height: 14),
                    SegmentedButton<TeamSide>(
                      segments: const [
                        ButtonSegment(
                          value: TeamSide.a,
                          label: Text('A Takımı'),
                        ),
                        ButtonSegment(
                          value: TeamSide.b,
                          label: Text('B Takımı'),
                        ),
                      ],
                      selected: {selectedSide},
                      onSelectionChanged: (s) {
                        setModalState(() => selectedSide = s.first);
                      },
                    ),
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await ref.read(eventsControllerProvider.notifier).joinEvent(
                            event: event,
                            roleOrPosition: selectedRole,
                            preferredSide: selectedSide,
                          );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              event.requiresApproval
                                  ? 'Başvurunuz kaptana iletildi!'
                                  : 'Tebrikler, kadroya katıldınız! 🎉',
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.sports_handball_rounded),
                    label: Text(
                      event.requiresApproval
                          ? 'Onaya Gönder'
                          : 'Hemen Kadroya Katıl',
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showSimpleAddGuestDialog(
    BuildContext context,
    WidgetRef ref,
    EventEntity event,
  ) {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Misafir Katılımcı Ekle'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Arkadaşınızın Adı Soyadı',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (ctrl.text.trim().isEmpty) return;
              Navigator.of(ctx).pop();
              await ref.read(eventsControllerProvider.notifier).addGuestPlayer(
                    eventId: event.id,
                    guestName: ctrl.text.trim(),
                    roleOrPosition: event.category.availablePositions.first,
                    teamSide: TeamSide.none,
                  );
            },
            child: const Text('Ekle'),
          ),
        ],
      ),
    );
  }
}

class _EventHeaderSummary extends StatelessWidget {
  const _EventHeaderSummary({required this.event});

  final EventEntity event;

  @override
  Widget build(BuildContext context) {
    final fullDate = DateFormat('dd.MM.yyyy • HH:mm').format(event.startTime);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CategoryBadge(category: event.category),
                const SizedBox(width: 8),
                if (event.format != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      event.format!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                const Spacer(),
                Text(
                  'Kod: ${event.inviteCode}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              event.title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                height: 1.25,
              ),
            ),
            if (event.description != null &&
                event.description!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                event.description!,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 15,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 6),
                Text(
                  '$fullDate (${event.durationMinutes} dk)',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.place_outlined,
                  size: 16,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${event.venueName}${event.district != null ? " (${event.district}, ${event.city})" : ""}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, color: AppColors.border),
            ),
            Row(
              children: [
                const Text(
                  'Organizatör: ',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                ),
                Expanded(
                  child: Text(
                    event.hostName,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                ReliabilityBadge(score: event.hostReliabilityScore),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AttendanceBanner extends StatelessWidget {
  const _AttendanceBanner({required this.onOpenAttendance});

  final VoidCallback onOpenAttendance;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Icon(Icons.fact_check_rounded, color: AppColors.warning),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Etkinlik Saati Geçti • Yoklama Alın',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
                Text(
                  'Gelmeyen (No-Show) oyuncuların güven skoru 15 puan düşürülür.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.warning,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            onPressed: onOpenAttendance,
            child: const Text('Yoklama Al', style: TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}

class _PendingApprovalsCard extends ConsumerWidget {
  const _PendingApprovalsCard({
    required this.eventId,
    required this.pendingList,
  });

  final String eventId;
  final List<ParticipantEntity> pendingList;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.secondary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.secondary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Kaptan Onayı Bekleyen Başvurular (${pendingList.length})',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
          ),
          const SizedBox(height: 8),
          ...pendingList.map(
            (p) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${p.displayName} (${p.roleOrPosition})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  ReliabilityBadge(score: p.reliabilityScore, compact: true),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Reddet',
                    icon: const Icon(Icons.close, color: AppColors.danger),
                    onPressed: () => ref
                        .read(eventsControllerProvider.notifier)
                        .removeParticipant(
                          eventId: eventId,
                          participantId: p.id,
                        ),
                  ),
                  IconButton(
                    tooltip: 'Kadroya Onayla',
                    icon: const Icon(Icons.check_circle, color: AppColors.success),
                    onPressed: () => ref
                        .read(eventsControllerProvider.notifier)
                        .updateSquadMember(
                          eventId: eventId,
                          participantId: p.id,
                          joinStatus: JoinStatus.confirmed,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomParticipationBar extends StatelessWidget {
  const _BottomParticipationBar({
    required this.event,
    required this.isHost,
    required this.myParticipation,
    required this.onJoinPressed,
    required this.onLeavePressed,
    required this.onOpenChat,
  });

  final EventEntity event;
  final bool isHost;
  final ParticipantEntity? myParticipation;
  final VoidCallback onJoinPressed;
  final VoidCallback onLeavePressed;
  final VoidCallback onOpenChat;

  @override
  Widget build(BuildContext context) {
    final isRegistered =
        isHost ||
        (myParticipation != null &&
            myParticipation!.joinStatus == JoinStatus.confirmed);

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          if (isRegistered) ...[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onOpenChat,
                icon: const Icon(Icons.forum_outlined, size: 18),
                label: const Text('Etkinlik Sohbeti'),
              ),
            ),
            if (!isHost) ...[
              const SizedBox(width: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                ),
                onPressed: onLeavePressed,
                child: const Text('Ayrıl'),
              ),
            ],
          ] else if (myParticipation?.joinStatus == JoinStatus.pending) ...[
            const Expanded(
              child: Text(
                '⏳ Kaptan onayı bekleniyor...',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.warning,
                ),
              ),
            ),
            OutlinedButton(
              onPressed: onLeavePressed,
              child: const Text('İptal Et'),
            ),
          ] else ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  event.isFree
                      ? 'Ücretsiz'
                      : '${event.pricePerPerson.toStringAsFixed(0)} ₺ / kişi',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                Text(
                  event.remainingSpots > 0
                      ? '${event.remainingSpots} kişilik kontenjan açık'
                      : 'Kadro dolu (Yedek liste)',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: event.status == EventStatus.completed
                    ? null
                    : onJoinPressed,
                icon: const Icon(Icons.flash_on_rounded, size: 18),
                label: Text(
                  event.remainingSpots > 0 ? 'Kadroya Katıl' : 'Yedeğe Yazıl',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TabHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _TabHeaderDelegate(this.tabBar);

  final TabBar tabBar;

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ColoredBox(color: AppColors.surface, child: tabBar);
  }

  @override
  bool shouldRebuild(covariant _TabHeaderDelegate oldDelegate) => false;
}
