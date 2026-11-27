import '../../../core/constants/category_config.dart';

class ClubEntity {
  const ClubEntity({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.description,
    required this.category,
    required this.district,
    required this.memberIds,
  });

  final String id;
  final String ownerId;
  final String name;
  final String description;
  final EventCategory category;
  final String district;
  final List<String> memberIds;

  bool isMember(String? userId) => userId != null && memberIds.contains(userId);

  ClubEntity copyWith({List<String>? memberIds}) {
    return ClubEntity(
      id: id,
      ownerId: ownerId,
      name: name,
      description: description,
      category: category,
      district: district,
      memberIds: memberIds ?? this.memberIds,
    );
  }
}
