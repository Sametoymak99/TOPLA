import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/category_config.dart';
import '../../../core/constants/location_constants.dart';
import '../../../core/services/supabase_service.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/mock_seed_data.dart';
import '../domain/event_entity.dart';
import 'events_controller.dart';
import 'widgets/event_card.dart';

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  EventEntity? _selectedMapEvent;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).value;
    final filter = ref.watch(discoverFilterProvider);
    final filterNotifier = ref.read(discoverFilterProvider.notifier);
    final eventsAsync = ref.watch(filteredEventsProvider);

    final allDistricts = <String>[
      ...LocationConstants.citiesAndDistricts['İstanbul']!,
      ...LocationConstants.citiesAndDistricts['Ankara']!,
      ...LocationConstants.citiesAndDistricts['İzmir']!,
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/images/logo.png',
                width: 36,
                height: 36,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Toplan & Oyna'),
                  Text(
                    '${user?.city ?? "İstanbul"} / ${filter.district ?? "Tüm İlçeler"}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Quick Liste / Harita Toggle
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
              ),
              segments: const [
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.view_agenda_outlined, size: 17),
                  label: Text('Liste', style: TextStyle(fontSize: 12.5)),
                ),
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.map_outlined, size: 17),
                  label: Text('Harita', style: TextStyle(fontSize: 12.5)),
                ),
              ],
              selected: {filter.isMapView},
              onSelectionChanged: (s) => filterNotifier.toggleMapView(s.first),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Demo Persona Switcher Banner for easy testing
          if (!SupabaseService.isLive && user != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              color: AppColors.primaryLight.withValues(alpha: 0.55),
              child: Row(
                children: [
                  const Icon(
                    Icons.swap_horiz_rounded,
                    size: 16,
                    color: AppColors.primaryDark,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Demo Rolü: ${user.fullName} (Güven: ${user.reliabilityScore})',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      final nextId =
                          user.id == DemoBackendStore.demoCaptainId
                              ? DemoBackendStore.demoPlayerId
                              : DemoBackendStore.demoCaptainId;
                      ref
                          .read(authControllerProvider.notifier)
                          .switchDemoAccount(nextId);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryDark,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        user.id == DemoBackendStore.demoCaptainId
                            ? 'Oyuncu Hesabına Geç'
                            : 'Kaptan Hesabına Geç',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Filter Header (Search + Categories + District & Date Filters)
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              children: [
                TextField(
                  onChanged: filterNotifier.setSearchQuery,
                  decoration: InputDecoration(
                    hintText: 'Etkinlik, mekan veya davet kodu (örn: MODA77) ara...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    fillColor: AppColors.surfaceVariant,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Horizontal Selectable Photo Category Cards
                SizedBox(
                  height: 88,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _CategoryPhotoTile(
                        label: 'Tümü',
                        subtitle: 'Hepsi',
                        selected: filter.category == null,
                        onTap: () => filterNotifier.setCategory(null),
                      ),
                      ...EventCategory.values.map((cat) {
                        final selected = filter.category == cat;
                        return _CategoryPhotoTile(
                          label: cat.label,
                          subtitle: cat.subtitle,
                          imageAsset: cat.imageAsset,
                          selected: selected,
                          onTap: () => filterNotifier.setCategory(cat),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // District + Date Filter Row
                Row(
                  children: [
                    // District Dropdown Pill
                    Container(
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String?>(
                          value: filter.district,
                          hint: const Text(
                            'İlçe: Tümü',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Tüm İlçeler'),
                            ),
                            ...allDistricts.map(
                              (d) => DropdownMenuItem<String?>(
                                value: d,
                                child: Text(d),
                              ),
                            ),
                          ],
                          onChanged: filterNotifier.setDistrict,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 34,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: DateFilterOption.values.map((opt) {
                            final active = filter.dateOption == opt;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: FilterChip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  opt.label,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                selected: active,
                                onSelected: (_) =>
                                    filterNotifier.setDateOption(opt),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),

          // Main Content: List or Interactive Map
          Expanded(
            child: eventsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Hata: $err')),
              data: (events) {
                if (events.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.search_off_rounded,
                            size: 52,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Seçilen filtrelere uygun etkinlik bulunamadı.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: filterNotifier.resetFilters,
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Filtreleri Temizle'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                if (filter.isMapView) {
                  return _buildMapView(context, events, user?.id);
                }

                return RefreshIndicator(
                  onRefresh: () =>
                      ref.read(eventsControllerProvider.notifier).reload(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
                    itemCount: events.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final ev = events[index];
                      return EventCard(
                        event: ev,
                        currentUserId: user?.id,
                        onTap: () => context.push('/events/${ev.id}'),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapView(
    BuildContext context,
    List<EventEntity> events,
    String? currentUserId,
  ) {
    final mapEvents = events
        .where((e) => e.latitude != null && e.longitude != null)
        .toList();

    final center = mapEvents.isNotEmpty
        ? LatLng(mapEvents.first.latitude!, mapEvents.first.longitude!)
        : LocationConstants.defaultIstanbulCenter;

    final previewEvent = _selectedMapEvent != null &&
            mapEvents.any((e) => e.id == _selectedMapEvent!.id)
        ? _selectedMapEvent!
        : (mapEvents.isNotEmpty ? mapEvents.first : null);

    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: center,
            initialZoom: 12.2,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.toplanoyna.toplan_oyna',
            ),
            MarkerLayer(
              markers: mapEvents.map((ev) {
                final isSelected = previewEvent?.id == ev.id;
                return Marker(
                  point: LatLng(ev.latitude!, ev.longitude!),
                  width: 52,
                  height: 52,
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedMapEvent = ev),
                    child: AnimatedScale(
                      scale: isSelected ? 1.18 : 1.0,
                      duration: const Duration(milliseconds: 180),
                      child: Container(
                        decoration: BoxDecoration(
                          color: ev.category.color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: isSelected ? 3 : 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.28),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: Icon(
                          ev.category.icon,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
        if (previewEvent != null)
          Positioned(
            left: 14,
            right: 14,
            bottom: 84,
            child: EventCard(
              event: previewEvent,
              currentUserId: currentUserId,
              onTap: () => context.push('/events/${previewEvent.id}'),
            ),
          ),
      ],
    );
  }
}

class _CategoryPhotoTile extends StatelessWidget {
  const _CategoryPhotoTile({
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.imageAsset,
  });

  final String label;
  final String subtitle;
  final String? imageAsset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          width: 96,
          decoration: BoxDecoration(
            color: AppColors.textPrimary,
            borderRadius: BorderRadius.circular(16),
            border: selected
                ? Border.all(color: const Color(0xFFC6F432), width: 3)
                : null,
            image: imageAsset != null
                ? DecorationImage(
                    image: AssetImage(imageAsset!),
                    fit: BoxFit.cover,
                    colorFilter: ColorFilter.mode(
                      Colors.black.withValues(alpha: 0.38),
                      BlendMode.darken,
                    ),
                  )
                : null,
          ),
          padding: const EdgeInsets.all(9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Align(
                alignment: Alignment.topRight,
                child: selected
                    ? Container(
                        width: 20,
                        height: 20,
                        decoration: const BoxDecoration(
                          color: Color(0xFFC6F432),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: AppColors.textPrimary,
                        ),
                      )
                    : const SizedBox(height: 20),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
