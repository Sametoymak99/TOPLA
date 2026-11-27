class AppUserProfile {
  const AppUserProfile({
    required this.id,
    required this.fullName,
    this.username,
    this.email,
    this.avatarUrl,
    this.bio,
    this.city,
    this.district,
    this.favoriteCategories = const [],
    this.preferredPositions = const {},
    this.reliabilityScore = 100,
    this.matchesPlayed = 0,
    this.noShowCount = 0,
    this.eloRating = 1200,
    this.winsCount = 0,
    this.endorsementCounts = const {
      'punctual': 0,
      'fair_play': 0,
      'communicative': 0,
    },
    this.onboardingCompleted = false,
    required this.createdAt,
  });

  final String id;
  final String fullName;
  final String? username;
  final String? email;
  final String? avatarUrl;
  final String? bio;
  final String? city;
  final String? district;
  final List<String> favoriteCategories;
  final Map<String, String> preferredPositions;
  final int reliabilityScore;
  final int matchesPlayed;
  final int noShowCount;
  final int eloRating;
  final int winsCount;
  final Map<String, int> endorsementCounts;
  final bool onboardingCompleted;
  final DateTime createdAt;

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'OY';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  AppUserProfile copyWith({
    String? fullName,
    String? username,
    String? email,
    String? avatarUrl,
    String? bio,
    String? city,
    String? district,
    List<String>? favoriteCategories,
    Map<String, String>? preferredPositions,
    int? reliabilityScore,
    int? matchesPlayed,
    int? noShowCount,
    int? eloRating,
    int? winsCount,
    Map<String, int>? endorsementCounts,
    bool? onboardingCompleted,
  }) {
    return AppUserProfile(
      id: id,
      fullName: fullName ?? this.fullName,
      username: username ?? this.username,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      bio: bio ?? this.bio,
      city: city ?? this.city,
      district: district ?? this.district,
      favoriteCategories: favoriteCategories ?? this.favoriteCategories,
      preferredPositions: preferredPositions ?? this.preferredPositions,
      reliabilityScore: reliabilityScore ?? this.reliabilityScore,
      matchesPlayed: matchesPlayed ?? this.matchesPlayed,
      noShowCount: noShowCount ?? this.noShowCount,
      eloRating: eloRating ?? this.eloRating,
      winsCount: winsCount ?? this.winsCount,
      endorsementCounts: endorsementCounts ?? this.endorsementCounts,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      createdAt: createdAt,
    );
  }

  factory AppUserProfile.fromJson(Map<String, dynamic> json) {
    final rawFavs = json['favorite_categories'];
    final favs = rawFavs is List
        ? rawFavs.map((e) => e.toString()).toList()
        : <String>[];

    final rawPositions = json['preferred_positions'];
    final positions = <String, String>{};
    if (rawPositions is Map) {
      rawPositions.forEach((k, v) {
        if (v != null) positions[k.toString()] = v.toString();
      });
    }

    final rawEndorsements = json['endorsement_counts'];
    final endorsements = <String, int>{
      'punctual': 0,
      'fair_play': 0,
      'communicative': 0,
    };
    if (rawEndorsements is Map) {
      rawEndorsements.forEach((k, v) {
        if (v is num) endorsements[k.toString()] = v.toInt();
      });
    }

    return AppUserProfile(
      id: json['id'] as String,
      fullName: (json['full_name'] as String?) ?? 'Oyuncu',
      username: json['username'] as String?,
      email: json['email'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      bio: json['bio'] as String?,
      city: json['city'] as String?,
      district: json['district'] as String?,
      favoriteCategories: favs,
      preferredPositions: positions,
      reliabilityScore: (json['reliability_score'] as num?)?.toInt() ?? 100,
      matchesPlayed: (json['matches_played'] as num?)?.toInt() ?? 0,
      noShowCount: (json['no_show_count'] as num?)?.toInt() ?? 0,
      eloRating: (json['elo_rating'] as num?)?.toInt() ?? 1200,
      winsCount: (json['wins_count'] as num?)?.toInt() ?? 0,
      endorsementCounts: endorsements,
      onboardingCompleted: (json['onboarding_completed'] as bool?) ??
          (json['city'] != null && favs.isNotEmpty),
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'].toString())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toSupabaseUpdate() {
    return {
      'full_name': fullName,
      'username': username,
      'bio': bio,
      'city': city,
      'district': district,
      'favorite_categories': favoriteCategories,
      'preferred_positions': preferredPositions,
      'onboarding_completed': onboardingCompleted,
    };
  }
}
