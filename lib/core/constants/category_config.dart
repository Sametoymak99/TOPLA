import 'package:material_ui/material_ui.dart';
import 'app_colors.dart';

enum EventCategory {
  football('football', 'Futbol', Icons.sports_soccer, AppColors.football),
  basketball('basketball', 'Basketbol', Icons.sports_basketball, AppColors.basketball),
  tennis('tennis', 'Tenis', Icons.sports_tennis, AppColors.tennis),
  boardGame('board_game', 'Kutu Oyunu', Icons.extension, AppColors.boardGame),
  esports('esports', 'E-Spor', Icons.sports_esports, AppColors.esports),
  social('social', 'Sosyal', Icons.groups_rounded, AppColors.social);

  const EventCategory(this.dbValue, this.label, this.icon, this.color);

  final String dbValue;
  final String label;
  final IconData icon;
  final Color color;

  bool get hasLineupBoard =>
      this == EventCategory.football || this == EventCategory.basketball;

  bool get isOnlineCapable =>
      this == EventCategory.esports || this == EventCategory.social;

  String get imageAsset => 'assets/images/categories/$dbValue.jpg';

  String get subtitle {
    switch (this) {
      case EventCategory.football:
        return 'Halı saha';
      case EventCategory.basketball:
        return 'Sokak & salon';
      case EventCategory.tennis:
        return 'Tekler & çiftler';
      case EventCategory.boardGame:
        return 'Kafe buluşmaları';
      case EventCategory.esports:
        return 'Online & LAN';
      case EventCategory.social:
        return 'Koşu & buluşma';
    }
  }

  static EventCategory fromDb(String value) {
    // Also map 'board_games' alias from onboarding arrays gracefully
    if (value == 'board_games') return EventCategory.boardGame;
    return EventCategory.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => EventCategory.social,
    );
  }

  List<String> get availablePositions {
    switch (this) {
      case EventCategory.football:
        return const ['GK', 'DEF', 'MID', 'FWD'];
      case EventCategory.basketball:
        return const ['PG', 'SG', 'SF', 'PF', 'C'];
      case EventCategory.tennis:
        return const ['Tekler Rakip', 'Çiftler Partner'];
      case EventCategory.boardGame:
        return const ['Masa Oyuncusu', 'Game Master (Anlatıcı)'];
      case EventCategory.esports:
        return const ['Duelist / Carry', 'Controller / Support', 'IGL', 'Flex'];
      case EventCategory.social:
        return const ['Katılımcı'];
    }
  }

  List<String> get availableFormats {
    switch (this) {
      case EventCategory.football:
        return const ['5v5', '6v6', '7v7', '8v8', '11v11'];
      case EventCategory.basketball:
        return const ['3x3 Yarı Saha', '4v4', '5v5 Tam Saha'];
      case EventCategory.tennis:
        return const ['Tekler (1v1)', 'Çiftler (2v2)'];
      case EventCategory.boardGame:
        return const ['Strateji', 'Parti Oyunu', 'FRP / D&D', 'Kart Oyunu'];
      case EventCategory.esports:
        return const ['5v5 Rekabetçi', 'Turnuva', '2v2 Wingman', 'Battle Royale'];
      case EventCategory.social:
        return const ['Kahve & Sohbet', 'Koşu Kulübü', 'Doğa Yürüyüşü', 'Quiz Night'];
    }
  }

  int defaultMaxParticipants(String format) {
    switch (this) {
      case EventCategory.football:
        if (format.startsWith('5v5')) return 10;
        if (format.startsWith('6v6')) return 12;
        if (format.startsWith('8v8')) return 16;
        if (format.startsWith('11v11')) return 22;
        return 14; // 7v7
      case EventCategory.basketball:
        if (format.startsWith('3x3')) return 6;
        if (format.startsWith('4v4')) return 8;
        return 10; // 5v5
      case EventCategory.tennis:
        return format.contains('2v2') ? 4 : 2;
      case EventCategory.boardGame:
        return 6;
      case EventCategory.esports:
        return 10;
      case EventCategory.social:
        return 12;
    }
  }
}

String positionDisplayLabel(String code) {
  switch (code) {
    case 'GK':
      return 'Kaleci (GK)';
    case 'DEF':
      return 'Defans (DEF)';
    case 'MID':
      return 'Orta Saha (MID)';
    case 'FWD':
      return 'Forvet (FWD)';
    case 'PG':
      return 'Oyun Kurucu (PG)';
    case 'SG':
      return 'Şutör Guard (SG)';
    case 'SF':
      return 'Kısa Forvet (SF)';
    case 'PF':
      return 'Uzun Forvet (PF)';
    case 'C':
      return 'Pivot (C)';
    default:
      return code;
  }
}
