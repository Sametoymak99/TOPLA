enum TeamSide {
  a('A', 'A Takımı'),
  b('B', 'B Takımı'),
  none('NONE', 'Atanmadı');

  const TeamSide(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static TeamSide fromDb(String? v) => TeamSide.values.firstWhere(
        (e) => e.dbValue == v,
        orElse: () => TeamSide.none,
      );
}

enum JoinStatus {
  pending('PENDING', 'Kaptan Onayı Bekliyor'),
  confirmed('CONFIRMED', 'Kadroda'),
  waitlist('WAITLIST', 'Yedek Liste'),
  cancelled('CANCELLED', 'Ayrıldı');

  const JoinStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static JoinStatus fromDb(String? v) => JoinStatus.values.firstWhere(
        (e) => e.dbValue == v,
        orElse: () => JoinStatus.confirmed,
      );
}

enum PaymentStatus {
  unpaid('UNPAID', 'Bekliyor'),
  receiptUploaded('RECEIPT_UPLOADED', 'Dekont Yüklendi'),
  verified('VERIFIED', 'Ödedi (Onaylı)');

  const PaymentStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static PaymentStatus fromDb(String? v) => PaymentStatus.values.firstWhere(
        (e) => e.dbValue == v,
        orElse: () => PaymentStatus.unpaid,
      );
}

class ParticipantEntity {
  const ParticipantEntity({
    required this.id,
    required this.eventId,
    this.userId,
    this.guestName,
    this.addedByUserId,
    required this.displayName,
    this.reliabilityScore = 100,
    required this.roleOrPosition,
    this.slotIndex,
    this.teamSide = TeamSide.none,
    this.joinStatus = JoinStatus.confirmed,
    this.paymentStatus = PaymentStatus.unpaid,
    this.receiptUrl,
    this.attended,
    this.checkedInAt,
    required this.joinedAt,
  });

  final String id;
  final String eventId;
  final String? userId;
  final String? guestName;
  final String? addedByUserId;
  final String displayName;
  final int reliabilityScore;
  final String roleOrPosition;
  final int? slotIndex;
  final TeamSide teamSide;
  final JoinStatus joinStatus;
  final PaymentStatus paymentStatus;
  final String? receiptUrl;
  final bool? attended;
  final DateTime? checkedInAt;
  final DateTime joinedAt;

  bool get isGuest => userId == null && guestName != null;
  bool get isCheckedIn => checkedInAt != null;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  ParticipantEntity copyWith({
    String? roleOrPosition,
    int? slotIndex,
    TeamSide? teamSide,
    JoinStatus? joinStatus,
    PaymentStatus? paymentStatus,
    String? receiptUrl,
    bool? attended,
    DateTime? checkedInAt,
    int? reliabilityScore,
  }) {
    return ParticipantEntity(
      id: id,
      eventId: eventId,
      userId: userId,
      guestName: guestName,
      addedByUserId: addedByUserId,
      displayName: displayName,
      reliabilityScore: reliabilityScore ?? this.reliabilityScore,
      roleOrPosition: roleOrPosition ?? this.roleOrPosition,
      slotIndex: slotIndex ?? this.slotIndex,
      teamSide: teamSide ?? this.teamSide,
      joinStatus: joinStatus ?? this.joinStatus,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      receiptUrl: receiptUrl ?? this.receiptUrl,
      attended: attended ?? this.attended,
      checkedInAt: checkedInAt ?? this.checkedInAt,
      joinedAt: joinedAt,
    );
  }

  factory ParticipantEntity.fromSupabaseJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>?;
    final guest = json['guest_name'] as String?;
    final name = (profile?['full_name'] as String?) ?? guest ?? 'Misafir Oyuncu';

    return ParticipantEntity(
      id: json['id'] as String,
      eventId: json['event_id'] as String,
      userId: json['user_id'] as String?,
      guestName: guest,
      addedByUserId: json['added_by'] as String?,
      displayName: name,
      reliabilityScore:
          (profile?['reliability_score'] as num?)?.toInt() ?? 100,
      roleOrPosition: (json['role_or_position'] as String?) ?? 'Oyuncu',
      slotIndex: (json['slot_index'] as num?)?.toInt(),
      teamSide: TeamSide.fromDb(json['team_side'] as String?),
      joinStatus: JoinStatus.fromDb(json['join_status'] as String?),
      paymentStatus: PaymentStatus.fromDb(json['payment_status'] as String?),
      receiptUrl: json['receipt_url'] as String?,
      attended: json['attended'] as bool?,
      checkedInAt: json['checked_in_at'] != null
          ? DateTime.parse(json['checked_in_at'].toString()).toLocal()
          : null,
      joinedAt: json['joined_at'] != null
          ? DateTime.parse(json['joined_at'].toString()).toLocal()
          : DateTime.now(),
    );
  }
}
