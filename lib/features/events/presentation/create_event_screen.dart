import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/category_config.dart';
import '../../../core/constants/location_constants.dart';
import '../../auth/presentation/auth_controller.dart';
import 'events_controller.dart';
import 'widgets/whatsapp_share_sheet.dart';

class CreateEventScreen extends ConsumerStatefulWidget {
  const CreateEventScreen({super.key});

  @override
  ConsumerState<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends ConsumerState<CreateEventScreen> {
  final _formKey = GlobalKey<FormState>();

  EventCategory _category = EventCategory.football;
  String _selectedCity = 'İstanbul';
  String _selectedDistrict = 'Kadıköy';
  bool _isOnlineEvent = false;
  bool _requiresApproval = false;
  bool _isRecurringWeekly = false;
  bool _hasTimedPaymentHold = false;
  bool _submitting = false;

  late String _selectedFormat;
  String _skillLevel = 'Orta';
  final Set<String> _neededPositions = {'GK', 'MID'};

  final _titleCtrl = TextEditingController();
  final _venueCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _gameNameCtrl = TextEditingController();
  final _rankRangeCtrl = TextEditingController(text: 'Gold - Diamond');
  final _maxParticipantsCtrl = TextEditingController(text: '14');
  final _durationCtrl = TextEditingController(text: '60');
  final _priceCtrl = TextEditingController(text: '220');
  final _paymentInfoCtrl = TextEditingController(
    text: 'TR44 0006 2000 1890 0006 2981 10 - Açıklamaya Ad Soyad yazın',
  );

  DateTime _startDateTime = DateTime.now().add(const Duration(days: 1, hours: 3));

  @override
  void initState() {
    super.initState();
    _selectedFormat = _category.availableFormats[2]; // '7v7'
    final user = ref.read(authControllerProvider).value;
    if (user?.city != null &&
        LocationConstants.citiesAndDistricts.containsKey(user!.city)) {
      _selectedCity = user.city!;
      final dists = LocationConstants.citiesAndDistricts[_selectedCity]!;
      _selectedDistrict =
          dists.contains(user.district) ? user.district! : dists.first;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _venueCtrl.dispose();
    _descriptionCtrl.dispose();
    _gameNameCtrl.dispose();
    _rankRangeCtrl.dispose();
    _maxParticipantsCtrl.dispose();
    _durationCtrl.dispose();
    _priceCtrl.dispose();
    _paymentInfoCtrl.dispose();
    super.dispose();
  }

  void _onCategoryChanged(EventCategory next) {
    setState(() {
      _category = next;
      _selectedFormat = next.availableFormats.first;
      _maxParticipantsCtrl.text =
          next.defaultMaxParticipants(_selectedFormat).toString();
      _neededPositions
        ..clear()
        ..add(next.availablePositions.first);
      _isOnlineEvent = next == EventCategory.esports;
      if (next == EventCategory.esports) {
        _priceCtrl.text = '0';
        _venueCtrl.text = 'Online - Discord Sunucusu';
      }
    });
  }

  Future<void> _pickDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _startDateTime,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_startDateTime),
    );
    if (pickedTime == null) return;

    setState(() {
      _startDateTime = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final isDigitalOrOnline =
        _category == EventCategory.esports || _isOnlineEvent;
    final parsedPrice =
        isDigitalOrOnline ? 0.0 : (double.tryParse(_priceCtrl.text) ?? 0.0);
    final currentUser = ref.read(authControllerProvider).value;
    if (parsedPrice > 0 && (currentUser?.reliabilityScore ?? 100) < 75) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Ücretli (IBAN/elden) etkinlik açabilmek için güven puanınızın en az 75 olması gerekir.',
          ),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final coords = _isOnlineEvent
          ? null
          : LocationConstants.coordinatesForDistrict(_selectedDistrict);

      final metadata = <String, dynamic>{
        'format': _selectedFormat,
        'skill_level': _skillLevel,
        'needed_positions': _neededPositions.toList(),
        if (_isRecurringWeekly) 'is_recurring_weekly': true,
        if (_hasTimedPaymentHold && parsedPrice > 0)
          'payment_hold_minutes': 120,
        if (_gameNameCtrl.text.trim().isNotEmpty)
          'game_name': _gameNameCtrl.text.trim(),
        if (_category == EventCategory.esports &&
            _rankRangeCtrl.text.trim().isNotEmpty)
          'rank_range': _rankRangeCtrl.text.trim(),
      };

      final created =
          await ref.read(eventsControllerProvider.notifier).createEvent(
                category: _category,
                title: _titleCtrl.text.trim(),
                description: _descriptionCtrl.text.trim().isEmpty
                    ? null
                    : _descriptionCtrl.text.trim(),
                venueName: _venueCtrl.text.trim(),
                latitude: coords?.latitude,
                longitude: coords?.longitude,
                city: _selectedCity,
                district: _isOnlineEvent ? null : _selectedDistrict,
                startTime: _startDateTime,
                durationMinutes: int.tryParse(_durationCtrl.text) ?? 60,
                maxParticipants: int.tryParse(_maxParticipantsCtrl.text) ?? 10,
                pricePerPerson: parsedPrice,
                paymentInfo: isDigitalOrOnline ||
                        _paymentInfoCtrl.text.trim().isEmpty
                    ? 'Ücretsiz Online Etkinlik'
                    : _paymentInfoCtrl.text.trim(),
                requiresApproval: _requiresApproval,
                metadata: metadata,
              );

      if (!mounted) return;

      // Immediately open WhatsApp summary & invite link sheet!
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => WhatsAppShareSheet(
          event: created,
          isNewlyCreated: true,
        ),
      );

      if (mounted) {
        context.pushReplacement('/events/${created.id}');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final districts =
        LocationConstants.citiesAndDistricts[_selectedCity] ?? const ['Merkez'];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dinamik Etkinlik Oluştur'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 36),
          children: [
            // 1. Photo-Based Selectable Category Grid
            const Text(
              '1. Etkinlik Kategorisi Seçin',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.55,
              children: EventCategory.values.map((cat) {
                final selected = _category == cat;
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _onCategoryChanged(cat),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: selected
                          ? Border.all(
                              color: const Color(0xFFC6F432),
                              width: 3.5,
                            )
                          : null,
                      image: DecorationImage(
                        image: AssetImage(cat.imageAsset),
                        fit: BoxFit.cover,
                        colorFilter: ColorFilter.mode(
                          Colors.black.withValues(alpha: selected ? 0.28 : 0.5),
                          BlendMode.darken,
                        ),
                      ),
                    ),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Align(
                          alignment: Alignment.topRight,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: selected
                                  ? const Color(0xFFC6F432)
                                  : Colors.black38,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white70),
                            ),
                            child: selected
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: AppColors.textPrimary,
                                  )
                                : null,
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cat.label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              cat.subtitle,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),

            // 2. Dynamic Category-Specific Fields
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: _category.color.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _category.color.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(_category.icon, size: 19, color: _category.color),
                      const SizedBox(width: 8),
                      Text(
                        '${_category.label} Özel Detayları',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: _category.color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Format + Skill Level
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('fmt_${_category.dbValue}'),
                          initialValue: _selectedFormat,
                          decoration: const InputDecoration(
                            labelText: 'Format / Tür',
                          ),
                          items: _category.availableFormats
                              .map(
                                (f) => DropdownMenuItem(
                                  value: f,
                                  child: Text(f),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() {
                              _selectedFormat = val;
                              _maxParticipantsCtrl.text = _category
                                  .defaultMaxParticipants(val)
                                  .toString();
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _skillLevel,
                          decoration: const InputDecoration(
                            labelText: 'Seviye',
                          ),
                          items: const [
                            'Başlangıç',
                            'Orta',
                            'Orta - İyi',
                            'Rekabetçi / İleri',
                          ]
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(s),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _skillLevel = v);
                          },
                        ),
                      ),
                    ],
                  ),

                  // Board Game OR Esports specific game title
                  if (_category == EventCategory.boardGame ||
                      _category == EventCategory.esports) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _gameNameCtrl,
                      decoration: InputDecoration(
                        labelText: _category == EventCategory.boardGame
                            ? 'Oynanacak Kutu Oyunu Adı'
                            : 'Oyun Adı (Valorant, CS2, LoL, EA FC vb.)',
                        hintText: _category == EventCategory.boardGame
                            ? 'Örn: Catan, Terraforming Mars, Secret Hitler'
                            : 'Örn: Valorant Premier 5v5',
                        prefixIcon: Icon(_category.icon),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Lütfen oyun adını girin'
                          : null,
                    ),
                  ],

                  // Esports Rank Range
                  if (_category == EventCategory.esports) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _rankRangeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Aranan Rank Aralığı',
                        hintText: 'Örn: Platinum - Ascendant / Faceit Lvl 6-9',
                        prefixIcon: Icon(Icons.military_tech_outlined),
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),
                  const Text(
                    'Aranan Eksik Mevki / Roller',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _category.availablePositions.map((pos) {
                      final active = _neededPositions.contains(pos);
                      return FilterChip(
                        label: Text(positionDisplayLabel(pos)),
                        selected: active,
                        onSelected: (v) {
                          setState(() {
                            if (v) {
                              _neededPositions.add(pos);
                            } else {
                              _neededPositions.remove(pos);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // 3. Title & Description
            const Text(
              '2. Etkinlik Başlığı & Konum',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Etkinlik Başlığı',
                hintText: 'Örn: Kadıköy Moda Halı Saha 7v7 - 2 Orta Saha Lazım',
              ),
              validator: (v) => (v == null || v.trim().length < 5)
                  ? 'En az 5 karakterlik bir başlık girin'
                  : null,
            ),
            const SizedBox(height: 12),

            if (_category.isOnlineCapable)
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Online Etkinlik (Discord / Oyun Lobisi)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                value: _isOnlineEvent,
                onChanged: (v) => setState(() => _isOnlineEvent = v),
              ),

            if (!_isOnlineEvent) ...[
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedCity,
                      decoration: const InputDecoration(labelText: 'Şehir'),
                      items: LocationConstants.citiesAndDistricts.keys
                          .map(
                            (c) => DropdownMenuItem(value: c, child: Text(c)),
                          )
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
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('city_$_selectedCity'),
                      initialValue: _selectedDistrict,
                      decoration: const InputDecoration(labelText: 'İlçe'),
                      items: districts
                          .map(
                            (d) => DropdownMenuItem(value: d, child: Text(d)),
                          )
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
              const SizedBox(height: 12),
            ],

            TextFormField(
              controller: _venueCtrl,
              decoration: InputDecoration(
                labelText: _isOnlineEvent
                    ? 'Discord / Lobi Bilgisi'
                    : 'Saha / Mekan Adı',
                hintText: _isOnlineEvent
                    ? 'Örn: discord.gg/toplanoyna'
                    : 'Örn: Moda Spor Kompleksi Halı Saha',
                prefixIcon: Icon(
                  _isOnlineEvent
                      ? Icons.headset_mic_outlined
                      : Icons.location_on_outlined,
                ),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Mekan veya platform bilgisini girin'
                  : null,
            ),
            const SizedBox(height: 12),

            // Date & Time Picker + Duration + Quota
            InkWell(
              onTap: _pickDateTime,
              borderRadius: BorderRadius.circular(14),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Başlangıç Tarihi ve Saati',
                  prefixIcon: Icon(Icons.calendar_month_rounded),
                ),
                child: Text(
                  DateFormat('dd.MM.yyyy • HH:mm').format(_startDateTime),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _maxParticipantsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Toplam Kontenjan',
                      prefixIcon: Icon(Icons.people_outline_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _durationCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Süre (Dakika)',
                      prefixIcon: Icon(Icons.timer_outlined),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            // 4. Payment (IBAN / Cash) & Approval Rules
            const Text(
              '3. Ortak Masraf Paylaşımı & Katılım Kuralı',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 10),
            if (_category == EventCategory.esports || _isOnlineEvent)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.verified_user_outlined, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Online & E-Spor etkinlikleri ücretsizdir. App Store ve Google Play dijital etkinlik kuralları gereği online odalarda IBAN/ücret talep edilemez.',
                        style: TextStyle(fontSize: 12.5, height: 1.35),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              TextFormField(
                controller: _priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText:
                      'Kişi Başı Ortak Saha/Mekan Payı (₺) - Ücretsizse 0',
                  prefixIcon: Icon(Icons.payments_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _paymentInfoCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'IBAN veya Elden Ödeme Açıklaması (Sadece kadrodakilere görünür)',
                  hintText:
                      'TR12 0006... - Açıklamaya isim yazın veya Sahada elden',
                ),
              ),
            ],
            const SizedBox(height: 10),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Kaptan Onaylı Katılım',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: const Text(
                'Açık olursa katılımcılar kadroya girmek için onayınızı bekler.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              value: _requiresApproval,
              onChanged: (v) => setState(() => _requiresApproval = v),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Haftalık Sabit Seri (Her Hafta Tekrarla)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: const Text(
                'Maç bitince sonraki haftanın etkinliğini tek dokunuşla açar.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              value: _isRecurringWeekly,
              onChanged: (v) => setState(() => _isRecurringWeekly = v),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                '2 Saat Süreli Ödeme Kontenjanı',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: const Text(
                'Süresi içinde dekont yüklemeyen oyuncunun yeri yedek listeye devredilir.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              value: _hasTimedPaymentHold,
              onChanged: (v) => setState(() => _hasTimedPaymentHold = v),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _descriptionCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Ek Notlar (İsteğe Bağlı)',
                hintText: 'Örn: Maçtan 15 dk önce tesiste olalım, yelek mevcut.',
              ),
            ),
            const SizedBox(height: 24),

            ElevatedButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: Text(
                _submitting
                    ? 'Oluşturuluyor...'
                    : 'Etkinliği Yayınla & WhatsApp Linki Üret',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
