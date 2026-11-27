import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../domain/event_entity.dart';
import '../../domain/participant_entity.dart';
import '../events_controller.dart';

/// Compact operational & competitive toolkit rendered inside EventDetailScreen:
/// - Calendar & Google Maps directions
/// - QR Check-in modal
/// - SOS "Son Dakika Oyuncu Lazım" alert toggle
/// - 1-Tap Balanced Team Generator
/// - Expense Splitter + Timed Payment Hold
/// - Post-Match Scoreboard + Elo update
/// - Peer Sportsmanship Endorsements (Dakik / Sportmen / İyi İletişim)
/// - Next-Week Recurring Event Spawner
class EventPowerToolsBar extends ConsumerWidget {
  const EventPowerToolsBar({
    super.key,
    required this.event,
    required this.participants,
    required this.isHost,
    required this.currentUserId,
  });

  final EventEntity event;
  final List<ParticipantEntity> participants;
  final bool isHost;
  final String? currentUserId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final confirmed =
        participants.where((p) => p.joinStatus == JoinStatus.confirmed).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (event.sosActive)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.bolt_rounded, color: AppColors.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'SOS Açık: ${event.sosMessage ?? "Acil eksik oyuncu aranıyor!"}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (event.hasRecordedScore)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.textPrimary,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'A Takımı',
                  style: TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${event.scoreTeamA} : ${event.scoreTeamB}',
                  style: const TextStyle(
                    color: Color(0xFFC6F432),
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Text(
                  'B Takımı',
                  style: TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.qr_code_2_rounded, size: 17),
              label: Text(isHost ? 'QR Yoklama' : 'QR Check-in'),
              onPressed: () => _showQrSheet(context, ref, confirmed),
            ),
            if (event.latitude != null && event.longitude != null)
              ActionChip(
                avatar: const Icon(Icons.directions_rounded, size: 17),
                label: const Text('Yol Tarifi'),
                onPressed: () async {
                  final uri = Uri.parse(
                    'https://www.google.com/maps/search/?api=1&query=${event.latitude},${event.longitude}',
                  );
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                },
              ),
            if (isHost && event.category.hasLineupBoard && confirmed.length >= 2)
              ActionChip(
                avatar: const Icon(Icons.shuffle_rounded, size: 17),
                label: const Text('Takımları Dengele'),
                onPressed: () async {
                  await ref
                      .read(eventsControllerProvider.notifier)
                      .balanceTeams(event.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'A ve B takımları mevki ve güven puanına göre dengelendi.',
                        ),
                      ),
                    );
                  }
                },
              ),
            if (isHost && !event.isPastStartTime && event.remainingSpots > 0)
              ActionChip(
                avatar: Icon(
                  Icons.bolt_rounded,
                  size: 17,
                  color: event.sosActive ? AppColors.danger : null,
                ),
                label: Text(event.sosActive ? 'SOS Kapat' : 'SOS Çağrısı'),
                onPressed: () => _toggleSosDialog(context, ref),
              ),
            if (isHost)
              ActionChip(
                avatar: const Icon(Icons.calculate_outlined, size: 17),
                label: const Text('Masraf Bölüştür'),
                onPressed: () => _showSplitterSheet(context, ref),
              ),
            if (isHost && event.isPastStartTime && event.category.hasLineupBoard)
              ActionChip(
                avatar: const Icon(Icons.emoji_events_outlined, size: 17),
                label: const Text('Maç Skoru Gir'),
                onPressed: () => _showScoreDialog(context, ref),
              ),
            if (currentUserId != null && confirmed.length > 1)
              ActionChip(
                avatar: const Icon(Icons.workspace_premium_outlined, size: 17),
                label: const Text('Sportmenlik Oyu'),
                onPressed: () => _showEndorseSheet(context, ref, confirmed),
              ),
            if (isHost && event.isRecurringWeekly)
              ActionChip(
                avatar: const Icon(Icons.repeat_rounded, size: 17),
                label: const Text('Haftaya Aç (+7g)'),
                onPressed: () async {
                  final created = await ref
                      .read(eventsControllerProvider.notifier)
                      .spawnNextWeeklyEvent(event.id);
                  if (context.mounted && created != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Gelecek haftanın etkinliği oluşturuldu.'),
                      ),
                    );
                    context.push('/events/${created.id}');
                  }
                },
              ),
            if (!isHost && currentUserId != null)
              ActionChip(
                avatar: const Icon(
                  Icons.flag_outlined,
                  size: 17,
                  color: AppColors.danger,
                ),
                label: const Text('Şikayet Et'),
                onPressed: () => _showReportSheet(context, ref),
              ),
          ],
        ),
      ],
    );
  }

  void _showQrSheet(
    BuildContext context,
    WidgetRef ref,
    List<ParticipantEntity> confirmed,
  ) {
    final checkedCount = confirmed.where((p) => p.isCheckedIn).length;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isHost ? 'Sahada QR Yoklama Kodu' : 'Sahada QR Check-in',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.textPrimary, width: 2),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  const Icon(Icons.qr_code_2_rounded, size: 112),
                  Text(
                    event.qrToken,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '$checkedCount / ${confirmed.length} oyuncu check-in yaptı',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () async {
                Navigator.of(ctx).pop();
                final ok = await ref
                    .read(eventsControllerProvider.notifier)
                    .checkInWithQr(eventId: event.id, qrToken: event.qrToken);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Sahada check-in tamamlandı!'
                            : 'Check-in için kadroda olmalısınız.',
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: const Text('Şimdi Sahadayım (Check-in Yap)'),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleSosDialog(BuildContext context, WidgetRef ref) {
    if (event.sosActive) {
      ref.read(eventsControllerProvider.notifier).toggleSos(eventId: event.id);
      return;
    }
    final ctrl = TextEditingController(
      text: 'Son dakika eksik oyuncu — hemen katıl!',
    );
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('SOS Son Dakika Çağrısı'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Kısa duyuru / teşvik'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(eventsControllerProvider.notifier).toggleSos(
                    eventId: event.id,
                    message: ctrl.text,
                  );
            },
            child: const Text('SOS Yayınla'),
          ),
        ],
      ),
    );
  }

  void _showSplitterSheet(BuildContext context, WidgetRef ref) {
    final venueCtrl = TextEditingController(
      text: (event.pricePerPerson * event.maxParticipants).toStringAsFixed(0),
    );
    final extraCtrl = TextEditingController(text: '140');
    int holdMin = event.paymentHoldMinutes ?? 0;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final total = (double.tryParse(venueCtrl.text) ?? 0) +
              (double.tryParse(extraCtrl.text) ?? 0);
          final per = (total / event.maxParticipants).ceilToDouble();
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Masraf Bölüştürücü & Süreli Kontenjan',
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: venueCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Saha / Masa Toplam Ücreti (₺)',
                  ),
                  onChanged: (_) => setModal(() {}),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: extraCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Ek Masraf: Su / Top / Hakem (₺)',
                  ),
                  onChanged: (_) => setModal(() {}),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [0, 60, 120].map((m) {
                    return ChoiceChip(
                      label: Text(m == 0 ? 'Süre Yok' : '$m dk ödeme süresi'),
                      selected: holdMin == m,
                      onSelected: (_) => setModal(() => holdMin = m),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    await ref
                        .read(eventsControllerProvider.notifier)
                        .applyExpenseSplit(
                          eventId: event.id,
                          perPerson: per,
                          paymentHoldMinutes: holdMin,
                        );
                  },
                  child: Text(
                    'Kişi Başı ${per.toStringAsFixed(0)} ₺ Olarak Uygula',
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showScoreDialog(BuildContext context, WidgetRef ref) {
    final aCtrl = TextEditingController(text: '${event.scoreTeamA ?? 5}');
    final bCtrl = TextEditingController(text: '${event.scoreTeamB ?? 4}');
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Maç Skorunu Kaydet'),
        content: Row(
          children: [
            Expanded(
              child: TextField(
                controller: aCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'A Takımı'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: bCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'B Takımı'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(eventsControllerProvider.notifier).recordScore(
                    eventId: event.id,
                    scoreA: int.tryParse(aCtrl.text) ?? 0,
                    scoreB: int.tryParse(bCtrl.text) ?? 0,
                  );
            },
            child: const Text('Kaydet (+16 Elo)'),
          ),
        ],
      ),
    );
  }

  void _showEndorseSheet(
    BuildContext context,
    WidgetRef ref,
    List<ParticipantEntity> confirmed,
  ) {
    final peers =
        confirmed.where((p) => p.userId != null && p.userId != currentUserId).toList();
    if (peers.isEmpty) return;
    String badge = 'fair_play';
    String targetId = peers.first.userId!;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Sportmenlik Etiketi Gönder',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: const [
                  ('punctual', 'Dakik'),
                  ('fair_play', 'Sportmen'),
                  ('communicative', 'İyi İletişim'),
                ].map((b) {
                  return ChoiceChip(
                    label: Text(b.$2),
                    selected: badge == b.$1,
                    onSelected: (_) => setModal(() => badge = b.$1),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: targetId,
                items: peers
                    .map(
                      (p) => DropdownMenuItem(
                        value: p.userId!,
                        child: Text(p.displayName),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModal(() => targetId = v);
                },
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await ref.read(eventsControllerProvider.notifier).endorsePeer(
                        eventId: event.id,
                        toUserId: targetId,
                        badgeKey: badge,
                      );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Sportmenlik oyu kaydedildi!'),
                      ),
                    );
                  }
                },
                child: const Text('Gönder'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showReportSheet(BuildContext context, WidgetRef ref) {
    String selectedReason = 'suspicious_iban';
    final noteCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Etkinliği veya Kaptanı Bildir',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: selectedReason,
                items: const [
                  DropdownMenuItem(
                    value: 'suspicious_iban',
                    child: Text('Şüpheli IBAN / Kapora Talebi'),
                  ),
                  DropdownMenuItem(
                    value: 'fake_event',
                    child: Text('Sahte Saha veya Etkinlik'),
                  ),
                  DropdownMenuItem(
                    value: 'commercial_spam',
                    child: Text('Ticari Bilet Satışı / Spam'),
                  ),
                  DropdownMenuItem(
                    value: 'harassment',
                    child: Text('Uygunsuz İletişim'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setModal(() => selectedReason = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ek Açıklama (İsteğe Bağlı)',
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                ),
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await ref.read(eventsControllerProvider.notifier).reportEvent(
                        eventId: event.id,
                        reason: selectedReason,
                        details: noteCtrl.text,
                      );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Bildiriminiz güvenlik ekibine iletildi.',
                        ),
                      ),
                    );
                  }
                },
                child: const Text('Bildirimi Gönder'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  final blocked = await ref
                      .read(authControllerProvider.notifier)
                      .toggleBlockUser(event.hostId);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          blocked
                              ? '${event.hostName} engellendi.'
                              : '${event.hostName} engeli kaldırıldı.',
                        ),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.block_rounded, size: 17),
                label: const Text('Kaptanı Engelle / Engeli Kaldır'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
