import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/category_config.dart';
import '../../../core/constants/location_constants.dart';
import 'auth_controller.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  String _selectedCity = 'İstanbul';
  String _selectedDistrict = 'Kadıköy';
  final Set<EventCategory> _selectedCategories = {
    EventCategory.football,
    EventCategory.boardGame,
  };
  final Map<String, String> _preferredPositions = {
    'football': 'MID',
    'basketball': 'PG',
  };
  final _bioCtrl = TextEditingController();

  @override
  void dispose() {
    _bioCtrl.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    if (_selectedCategories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('En az 1 favori kategori seçmelisiniz.')),
      );
      return;
    }

    await ref.read(authControllerProvider.notifier).completeOnboarding(
          city: _selectedCity,
          district: _selectedDistrict,
          favoriteCategories:
              _selectedCategories.map((c) => c.dbValue).toList(),
          preferredPositions: _preferredPositions,
          bio: _bioCtrl.text.trim().isEmpty ? null : _bioCtrl.text.trim(),
        );
  }

  @override
  Widget build(BuildContext context) {
    final districts =
        LocationConstants.citiesAndDistricts[_selectedCity] ?? const ['Merkez'];
    final authState = ref.watch(authControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profilini Tamamla'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Sana en yakın maçları ve etkinlikleri öne çıkaralım 🎯',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Şehir/ilçe ve favori kategorilerini seçerek hemen kadrolara katılabilirsin.',
                style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),

              // City & District Selection
              const Text(
                '1. Konumun (Şehir & İlçe)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedCity,
                      decoration: const InputDecoration(labelText: 'Şehir'),
                      items: LocationConstants.citiesAndDistricts.keys
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (val) {
                        if (val == null) return;
                        setState(() {
                          _selectedCity = val;
                          _selectedDistrict = LocationConstants
                              .citiesAndDistricts[val]!.first;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey(_selectedCity),
                      initialValue: _selectedDistrict,
                      decoration: const InputDecoration(labelText: 'İlçe'),
                      items: districts
                          .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedDistrict = val);
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Favorite Categories
              const Text(
                '2. İlgilendiğin Kategoriler',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: EventCategory.values.map((cat) {
                  final isSelected = _selectedCategories.contains(cat);
                  return FilterChip(
                    selected: isSelected,
                    avatar: Icon(
                      cat.icon,
                      size: 18,
                      color: isSelected ? cat.color : AppColors.textSecondary,
                    ),
                    label: Text(cat.label),
                    selectedColor: cat.color.withValues(alpha: 0.18),
                    checkmarkColor: cat.color,
                    onSelected: (v) {
                      setState(() {
                        if (v) {
                          _selectedCategories.add(cat);
                        } else {
                          _selectedCategories.remove(cat);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),

              // Preferred Positions for Team Sports
              if (_selectedCategories.contains(EventCategory.football) ||
                  _selectedCategories.contains(EventCategory.basketball)) ...[
                const Text(
                  '3. Tercih Ettiğin Mevkiler',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                ),
                const SizedBox(height: 10),
                if (_selectedCategories.contains(EventCategory.football)) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _preferredPositions['football'] ?? 'MID',
                    decoration: const InputDecoration(
                      labelText: 'Futbol Mevkin',
                      prefixIcon: Icon(Icons.sports_soccer),
                    ),
                    items: EventCategory.football.availablePositions
                        .map(
                          (pos) => DropdownMenuItem(
                            value: pos,
                            child: Text(positionDisplayLabel(pos)),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _preferredPositions['football'] = v);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                if (_selectedCategories.contains(EventCategory.basketball)) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _preferredPositions['basketball'] ?? 'PG',
                    decoration: const InputDecoration(
                      labelText: 'Basketbol Pozisyonun',
                      prefixIcon: Icon(Icons.sports_basketball),
                    ),
                    items: EventCategory.basketball.availablePositions
                        .map(
                          (pos) => DropdownMenuItem(
                            value: pos,
                            child: Text(positionDisplayLabel(pos)),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _preferredPositions['basketball'] = v);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ],

              TextFormField(
                controller: _bioCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Kısa Biyografi (İsteğe bağlı)',
                  hintText: 'Örn: Hafta içi akşamları Kadıköy halı saha & masa oyunları',
                ),
              ),
              const SizedBox(height: 28),

              ElevatedButton.icon(
                onPressed: authState.isLoading ? null : _finishOnboarding,
                icon: const Icon(Icons.rocket_launch_rounded),
                label: const Text('Keşfetmeye Başla'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
