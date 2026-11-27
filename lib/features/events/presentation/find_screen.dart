import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/category_config.dart';
import '../../../core/constants/location_constants.dart';
import '../../../core/widgets/category_badge.dart';
import '../../../core/widgets/reliability_badge.dart';
import '../../auth/domain/app_user_profile.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/event_entity.dart';
import 'events_controller.dart';
import 'widgets/event_card.dart';

class FindScreen extends ConsumerStatefulWidget {
  const FindScreen({super.key});

  @override
  ConsumerState<FindScreen> createState() => _FindScreenState();
}

class _FindScreenState extends ConsumerState<FindScreen> {
  int _mode = 0; // 0: Harita, 1: Oyuncu, 2: Kulüpler, 3: Lig
  EventCategory? _categoryFilter;
  String _positionFilter = 'Tümü';
  EventEntity? _selectedMapEvent;

  static const _positionChips = <String>[
    'Tümü',
    'GK',
    'DEF',
    'MID',
    'FWD',
    'PG',
    'C',
  ];

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).value;
    final eventsAsync = ref.watch(eventsControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bul'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(50),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('Harita')),
                  ButtonSegment(value: 1, label: Text('Oyuncu')),
                  ButtonSegment(value: 2, label: Text('Kulüpler')),
                  ButtonSegment(value: 3, label: Text('Lig')),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() => _mode = s.first),
              ),
            ),
          ),
        ),
      ),
      body: switch (_mode) {
        1 => _buildPlayerFinder(context, user),
        2 => _buildClubsTab(context, user),
        3 => _buildLeaderboardTab(context, user),
        _ => eventsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Hata: $err')),
            data: (events) => _buildEventFinder(context, events, user?.id),
          ),
      },
    );
  }

  Widget _buildEventFinder(
    BuildContext context,
    List<EventEntity> allEvents,
    String? currentUserId,
  ) {
    final active = allEvents
        .where((e) =>
            e.status != EventStatus.cancelled &&
            (_categoryFilter == null || e.category == _categoryFilter))
        .toList();
    final mapEvents = active
        .where((e) => e.latitude != null && e.longitude != null)
        .toList();

    final center = mapEvents.isNotEmpty
        ? LatLng(mapEvents.first.latitude!, mapEvents.first.longitude!)
        : LocationConstants.defaultIstanbulCenter;

    final selected = _selectedMapEvent != null &&
            mapEvents.any((e) => e.id == _selectedMapEvent!.id)
        ? _selectedMapEvent
        : (mapEvents.isNotEmpty ? mapEvents.first : null);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
      children: [
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('Tüm Kategoriler'),
                  selected: _categoryFilter == null,
                  onSelected: (_) => setState(() => _categoryFilter = null),
                ),
              ),
              ...EventCategory.values.map((cat) {
                final on = _categoryFilter == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(cat.icon, size: 16, color: cat.color),
                    label: Text(cat.label),
                    selected: on,
                    onSelected: (_) =>
                        setState(() => _categoryFilter = on ? null : cat),
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: 230,
            child: FlutterMap(
              options: MapOptions(initialCenter: center, initialZoom: 11.8),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.toplanoyna.toplan_oyna',
                ),
                MarkerLayer(
                  markers: mapEvents.map((ev) {
                    final isSel = selected?.id == ev.id;
                    return Marker(
                      point: LatLng(ev.latitude!, ev.longitude!),
                      width: 48,
                      height: 48,
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedMapEvent = ev),
                        child: Container(
                          decoration: BoxDecoration(
                            color: isSel
                                ? AppColors.textPrimary
                                : ev.category.color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: isSel ? 3 : 2,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${ev.remainingSpots}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
        if (selected != null) ...[
          const SizedBox(height: 12),
          EventCard(
            event: selected,
            currentUserId: currentUserId,
            onTap: () => context.push('/events/${selected.id}'),
          ),
        ],
        const SizedBox(height: 18),
        Text(
          'Yakındaki Etkinlikler (${active.length})',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 10),
        for (final ev in active) ...[
          EventCard(
            event: ev,
            currentUserId: currentUserId,
            onTap: () => context.push('/events/${ev.id}'),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildPlayerFinder(BuildContext context, AppUserProfile? me) {
    final allProfiles =
        ref.watch(allProfilesProvider).value ?? const <AppUserProfile>[];
    final blockedIds =
        ref.watch(blockedUsersProvider).value ?? const <String>{};
    final players = allProfiles
        .where((p) => p.id != me?.id && !blockedIds.contains(p.id))
        .where((p) {
          if (_positionFilter == 'Tümü') return true;
          return p.preferredPositions.values.any(
            (v) => v.toUpperCase() == _positionFilter,
          );
        })
        .toList()
      ..sort((a, b) => b.reliabilityScore.compareTo(a.reliabilityScore));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
      children: [
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: _positionChips.map((pos) {
              final on = _positionFilter == pos;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(
                    pos == 'Tümü' ? 'Tüm Mevkiler' : positionDisplayLabel(pos),
                  ),
                  selected: on,
                  onSelected: (_) => setState(() => _positionFilter = pos),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        if (players.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: Text(
                'Henüz bu mevkide kayıtlı başka oyuncu bulunmuyor.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ),
        for (final p in players)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.primaryLight,
                    child: Text(
                      p.initials,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                p.fullName,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            ReliabilityBadge(
                              score: p.reliabilityScore,
                              compact: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${p.district ?? p.city ?? "İstanbul"} • ${p.matchesPlayed} maç • ${p.eloRating} Elo',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('${p.fullName} maça davet edildi.'),
                        ),
                      );
                    },
                    child: const Text('Davet Et'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildClubsTab(BuildContext context, AppUserProfile? me) {
    final clubs = ref.watch(clubsProvider).value ?? const [];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
      children: [
        FilledButton.icon(
          onPressed: () {
            if (me == null) {
              context.push('/login');
              return;
            }
            _showCreateClubDialog(context, me);
          },
          icon: const Icon(Icons.group_add_rounded),
          label: const Text('Yeni Kulüp / Sabit Grup Kur'),
        ),
        const SizedBox(height: 12),
        if (clubs.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'Henüz kulüp yok. İlk sabit grubu sen oluştur!',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ),
        for (final club in clubs)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      CategoryBadge(category: club.category, compact: true),
                      Text(
                        '${club.district} • ${club.memberIds.length} üye',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    club.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    club.description,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonal(
                      onPressed: () async {
                        if (me == null) {
                          context.push('/login');
                          return;
                        }
                        await ref
                            .read(eventsRepositoryProvider)
                            .toggleClubMembership(
                              clubId: club.id,
                              userId: me.id,
                              currentlyMember: club.isMember(me.id),
                            );
                        ref.invalidate(clubsProvider);
                      },
                      child: Text(
                        club.isMember(me?.id) ? 'Üyesin ✓' : 'Kulübe Katıl',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  void _showCreateClubDialog(BuildContext context, AppUserProfile me) {
    final ctrl = TextEditingController();
    EventCategory cat = EventCategory.football;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: const Text('Yeni Kulüp Kur'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(
                  labelText: 'Kulüp / Grup Adı',
                  hintText: 'Örn: Moda Perşembe 7v7 Ekibi',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<EventCategory>(
                initialValue: cat,
                items: EventCategory.values
                    .map(
                      (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModal(() => cat = v);
                },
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
                if (ctrl.text.trim().isEmpty) return;
                Navigator.of(ctx).pop();
                await ref.read(eventsRepositoryProvider).createClub(
                      ownerId: me.id,
                      name: ctrl.text,
                      category: cat,
                      district: me.district ?? 'Kadıköy',
                    );
                ref.invalidate(clubsProvider);
              },
              child: const Text('Oluştur'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLeaderboardTab(BuildContext context, AppUserProfile? me) {
    final ranked = List<AppUserProfile>.from(
      ref.watch(allProfilesProvider).value ?? const <AppUserProfile>[],
    )..sort((a, b) => b.eloRating.compareTo(a.eloRating));

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
      itemCount: ranked.length,
      itemBuilder: (context, index) {
        final p = ranked[index];
        final isMe = p.id == me?.id;
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: index < 3
                  ? const Color(0xFFC6F432)
                  : AppColors.surfaceVariant,
              child: Text(
                '${index + 1}',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            title: Text(
              '${p.fullName}${isMe ? " (Sen)" : ""}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              '${p.district ?? "İstanbul"} • ${p.winsCount}G / ${p.matchesPlayed}M • Güven ${p.reliabilityScore}',
              style: const TextStyle(fontSize: 12),
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${p.eloRating}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                const Text(
                  'ELO',
                  style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
