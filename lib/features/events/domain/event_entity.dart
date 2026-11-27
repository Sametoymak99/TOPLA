import '../../../core/constants/category_config.dart';

enum EventStatus {
  open('OPEN', 'Açık'),
  full('FULL', 'Dolu'),
  completed('COMPLETED', 'Tamamlandı'),
  cancelled('CANCELLED', 'İptal Edildi');

  const EventStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static EventStatus fromDb(String? v) => EventStatus.values.firstWhere(
        (e) => e.dbValue == v,
        orElse: () => EventStatus.open,
      );
}

class EventEntity {
  const EventEntity({
    required this.id,
    required this.hostId,
    required this.hostName,
    required this.hostReliabilityScore,
    this.hostUsername,
    required this.category,
    required this.title,
    this.description,
    required this.venueName,
    this.latitude,
    this.longitude,
    this.city,
    this.district,
    required this.startTime,
    this.durationMinutes = 60,
    required this.maxParticipants,
    required this.currentParticipantsCount,
    this.pricePerPerson = 0,
    this.paymentInfo,
    this.requiresApproval = false,
    this.metadata = const {},
    this.status = EventStatus.open,
    this.attendanceCompleted = false,
    required this.inviteCode,
    required this.createdAt,
  });

  final String id;
  final String hostId;
  final String hostName;
  final int hostReliabilityScore;
  final String? hostUsername;
  final EventCategory category;
  final String title;
  final String? description;
  final String venueName;
  final double? latitude;
  final double? longitude;
  final String? city;
  final String? district;
  final DateTime startTime;
  final int durationMinutes;
  final int maxParticipants;
  final int currentParticipantsCount;
  final double pricePerPerson;
  final String? paymentInfo;
  final bool requiresApproval;
  final Map<String, dynamic> metadata;
  final EventStatus status;
  final bool attendanceCompleted;
  final String inviteCode;
  final DateTime createdAt;

  int get remainingSpots =>
      (maxParticipants - currentParticipantsCount).clamp(0, maxParticipants);

  bool get isUrgentSpots =>
      status == EventStatus.open && remainingSpots > 0 && remainingSpots <= 3;

  bool get isFree => pricePerPerson <= 0;

  bool get isPastStartTime => DateTime.now().isAfter(startTime);

  String? get format => metadata['format']?.toString();
  String? get skillLevel => metadata['skill_level']?.toString();
  String? get gameTitle => metadata['game_name']?.toString();
  String? get rankRange => metadata['rank_range']?.toString();

  List<String> get neededPositions {
    final raw = metadata['needed_positions'];
    if (raw is List) {
      return raw.map((e) => e.toString()).toList();
    }
    return const [];
  }

  /// Extracts pure IBAN if present inside paymentInfo text for 1-tap copy
  String? get extractedIban {
    final info = paymentInfo;
    if (info == null) return null;
    final regex = RegExp(r'TR\d{2}[\s\d]{18,30}', caseSensitive: false);
    final match = regex.firstMatch(info);
    return match?.group(0)?.trim();
  }

  String buildWhatsAppShareText() {
    final dateStr =
        '${startTime.day.toString().padLeft(2, '0')}.${startTime.month.toString().padLeft(2, '0')}.${startTime.year} '
        '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}';
    final priceStr = isFree
        ? 'Ücretsiz'
        : '${pricePerPerson.toStringAsFixed(0)} TL / kişi';
    final posStr = neededPositions.isNotEmpty
        ? '\n🎯 Aranan Mevki/Rol: ${neededPositions.join(", ")}'
        : '';

    return '🏆 *${category.label}: $title*\n'
        '📍 Mekan: $venueName (${district ?? city ?? "Online"})\n'
        '🗓 Tarih: $dateStr ($durationMinutes dk)\n'
        '👥 Kontenjan: $currentParticipantsCount/$maxParticipants ($remainingSpots kişilik yer kaldı!)$posStr\n'
        '💳 Ücret: $priceStr\n\n'
        '👉 Hemen kadroya katıl: https://toplanoyna.app/e/$inviteCode (Davet Kodu: *$inviteCode*)';
  }

  bool get isRecurringWeekly => metadata['is_recurring_weekly'] == true;
  bool get sosActive => metadata['sos_active'] == true;
  String? get sosMessage => metadata['sos_message']?.toString();
  int? get paymentHoldMinutes => (metadata['payment_hold_minutes'] as num?)?.toInt();
  String get qrToken => (metadata['checkin_qr_token']?.toString()) ?? 'QR-$inviteCode';
  int? get scoreTeamA => (metadata['score_team_a'] as num?)?.toInt();
  int? get scoreTeamB => (metadata['score_team_b'] as num?)?.toInt();
  String? get scoreSummary => metadata['score_summary']?.toString();
  bool get hasRecordedScore => scoreTeamA != null && scoreTeamB != null;

  EventEntity copyWith({
    int? hostReliabilityScore,
    String? title,
    String? description,
    int? currentParticipantsCount,
    double? pricePerPerson,
    String? paymentInfo,
    EventStatus? status,
    bool? attendanceCompleted,
    Map<String, dynamic>? metadata,
  }) {
    return EventEntity(
      id: id,
      hostId: hostId,
      hostName: hostName,
      hostReliabilityScore: hostReliabilityScore ?? this.hostReliabilityScore,
      hostUsername: hostUsername,
      category: category,
      title: title ?? this.title,
      description: description ?? this.description,
      venueName: venueName,
      latitude: latitude,
      longitude: longitude,
      city: city,
      district: district,
      startTime: startTime,
      durationMinutes: durationMinutes,
      maxParticipants: maxParticipants,
      currentParticipantsCount:
          currentParticipantsCount ?? this.currentParticipantsCount,
      pricePerPerson: pricePerPerson ?? this.pricePerPerson,
      paymentInfo: paymentInfo ?? this.paymentInfo,
      requiresApproval: requiresApproval,
      metadata: metadata ?? this.metadata,
      status: status ?? this.status,
      attendanceCompleted: attendanceCompleted ?? this.attendanceCompleted,
      inviteCode: inviteCode,
      createdAt: createdAt,
    );
  }

  factory EventEntity.fromSupabaseJson(Map<String, dynamic> json) {
    final hostMap = json['profiles'] as Map<String, dynamic>?;
    final rawMeta = json['metadata'];
    final meta = rawMeta is Map
        ? Map<String, dynamic>.from(rawMeta)
        : <String, dynamic>{};
    if (json['is_recurring_weekly'] != null) {
      meta['is_recurring_weekly'] = json['is_recurring_weekly'];
    }
    if (json['sos_active'] != null) meta['sos_active'] = json['sos_active'];
    if (json['sos_message'] != null) meta['sos_message'] = json['sos_message'];
    if (json['payment_hold_minutes'] != null) {
      meta['payment_hold_minutes'] = json['payment_hold_minutes'];
    }
    if (json['checkin_qr_token'] != null) {
      meta['checkin_qr_token'] = json['checkin_qr_token'];
    }
    if (json['score_team_a'] != null) meta['score_team_a'] = json['score_team_a'];
    if (json['score_team_b'] != null) meta['score_team_b'] = json['score_team_b'];
    if (json['score_summary'] != null) {
      meta['score_summary'] = json['score_summary'];
    }

    return EventEntity(
      id: json['id'] as String,
      hostId: json['host_id'] as String,
      hostName: (hostMap?['full_name'] as String?) ?? 'Organizatör',
      hostReliabilityScore:
          (hostMap?['reliability_score'] as num?)?.toInt() ?? 100,
      hostUsername: hostMap?['username'] as String?,
      category: EventCategory.fromDb((json['category'] as String?) ?? 'social'),
      title: (json['title'] as String?) ?? '',
      description: json['description'] as String?,
      venueName: (json['venue_name'] as String?) ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      city: json['city'] as String?,
      district: json['district'] as String?,
      startTime: DateTime.parse(json['start_time'].toString()).toLocal(),
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 60,
      maxParticipants: (json['max_participants'] as num?)?.toInt() ?? 10,
      currentParticipantsCount:
          (json['current_participants_count'] as num?)?.toInt() ?? 1,
      pricePerPerson: (json['price_per_person'] as num?)?.toDouble() ?? 0,
      paymentInfo: json['payment_info'] as String?,
      requiresApproval: (json['requires_approval'] as bool?) ?? false,
      metadata: meta,
      status: EventStatus.fromDb(json['status'] as String?),
      attendanceCompleted: (json['attendance_completed'] as bool?) ?? false,
      inviteCode: (json['invite_code'] as String?) ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'].toString()).toLocal()
          : DateTime.now(),
    );
  }
}
