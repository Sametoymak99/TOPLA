import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/supabase_service.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/mock_seed_data.dart';
import '../domain/event_entity.dart';
import '../domain/participant_entity.dart';
import 'events_controller.dart';
import 'widgets/event_card.dart';

class MyEventsScreen extends ConsumerStatefulWidget {
  const MyEventsScreen({super.key});

  @override
  ConsumerState<MyEventsScreen> createState() => _MyEventsScreenState();
}

class _MyEventsScreenState extends ConsumerState<MyEventsScreen> {
  int _segment = 0; // 0 upcoming, 1 past, 2 hosted

  bool _isMyEvent(EventEntity ev, String userId) {
    if (ev.hostId == userId) return true;
    if (!SupabaseService.isLive) {
      final list =
          DemoBackendStore.instance.participantsByEvent[ev.id] ?? const [];
      return list.any(
        (p) => p.userId == userId && p.joinStatus != JoinStatus.cancelled,
      );
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).value;
    final eventsAsync = ref.watch(eventsControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Maçlarım')),
      body: eventsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Hata: $err')),
        data: (events) {
          if (user == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.person_outline_rounded,
                      size: 48,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Misafir Modundasınız',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Katıldığınız ve kurduğunuz maçları takip etmek için giriş yapın.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () => context.push('/login'),
                      icon: const Icon(Icons.login_rounded),
                      label: const Text('Giriş Yap / Kayıt Ol'),
                    ),
                  ],
                ),
              ),
            );
          }
          final mine = events.where((e) => _isMyEvent(e, user.id)).toList();
          final upcoming = mine.where((e) => !e.isPastStartTime).toList();
          final past = mine.where((e) => e.isPastStartTime).toList();
          final hosted = mine.where((e) => e.hostId == user.id).toList();
          final shown = _segment == 0
              ? upcoming
              : _segment == 1
                  ? past
                  : hosted;

          final needsAttendance = hosted
              .where((e) => e.isPastStartTime && !e.attendanceCompleted)
              .toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
            children: [
              for (final ev in needsAttendance)
                Card(
                  color: AppColors.accent.withValues(alpha: 0.12),
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const Icon(
                      Icons.fact_check_rounded,
                      color: AppColors.accent,
                    ),
                    title: const Text(
                      'Yoklama Bekliyor',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(ev.title),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/events/${ev.id}'),
                  ),
                ),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: 0,
                    label: Text('Yaklaşan (${upcoming.length})'),
                  ),
                  ButtonSegment(
                    value: 1,
                    label: Text('Geçmiş (${past.length})'),
                  ),
                  ButtonSegment(
                    value: 2,
                    label: Text('Kurduklarım (${hosted.length})'),
                  ),
                ],
                selected: {_segment},
                onSelectionChanged: (s) => setState(() => _segment = s.first),
              ),
              const SizedBox(height: 14),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 42),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.event_busy_rounded,
                        size: 46,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Bu sekmede henüz etkinlik yok.',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => context.push('/create-event'),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Etkinlik Kur'),
                      ),
                    ],
                  ),
                )
              else
                for (final ev in shown) ...[
                  EventCard(
                    event: ev,
                    currentUserId: user.id,
                    onTap: () => context.push('/events/${ev.id}'),
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          );
        },
      ),
    );
  }
}
