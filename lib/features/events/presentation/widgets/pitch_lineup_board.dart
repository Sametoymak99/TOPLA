import 'package:material_ui/material_ui.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/category_config.dart';
import '../../domain/event_entity.dart';
import '../../domain/participant_entity.dart';

class PitchLineupBoard extends StatelessWidget {
  const PitchLineupBoard({
    super.key,
    required this.event,
    required this.participants,
    required this.isHost,
    required this.currentUserId,
    required this.onUpdateMember,
    required this.onAddGuest,
    required this.onRemoveMember,
  });

  final EventEntity event;
  final List<ParticipantEntity> participants;
  final bool isHost;
  final String? currentUserId;
  final Future<void> Function({
    required ParticipantEntity participant,
    TeamSide? teamSide,
    String? roleOrPosition,
  }) onUpdateMember;
  final Future<void> Function({
    required String guestName,
    required String roleOrPosition,
    required TeamSide teamSide,
  }) onAddGuest;
  final Future<void> Function(ParticipantEntity participant) onRemoveMember;

  @override
  Widget build(BuildContext context) {
    final confirmed = participants
        .where((p) => p.joinStatus == JoinStatus.confirmed)
        .toList();

    final teamA = <ParticipantEntity>[];
    final teamB = <ParticipantEntity>[];

    for (var i = 0; i < confirmed.length; i++) {
      final p = confirmed[i];
      if (p.teamSide == TeamSide.a) {
        teamA.add(p);
      } else if (p.teamSide == TeamSide.b) {
        teamB.add(p);
      } else {
        // Auto-balance unassigned confirmed players visually
        if (teamA.length <= teamB.length) {
          teamA.add(p);
        } else {
          teamB.add(p);
        }
      }
    }

    final perSideMax = (event.maxParticipants / 2).ceil();
    final isBasketball = event.category == EventCategory.basketball;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header + Add Guest Button
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isBasketball
                        ? '2D Parke Diziliş Tahtası'
                        : '2D Saha Diziliş Tahtası',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    isHost
                        ? 'Oyuncuya dokunarak takım (A/B) veya mevki değiştirebilirsiniz.'
                        : 'Takım dağılımı ve mevkiler anlık güncellenir.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (isHost && event.remainingSpots > 0)
              FilledButton.tonalIcon(
                onPressed: () => _showAddGuestDialog(context),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                label: const Text('Misafir Ekle'),
              ),
          ],
        ),
        const SizedBox(height: 12),

        // 2D Tactical Pitch / Court Container
        Container(
          height: 500,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: CustomPaint(
            painter: _PitchMarkingsPainter(isBasketball: isBasketball),
            child: Column(
              children: [
                // TEAM A HALF (Top -> Facing Downward)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                    child: Column(
                      children: [
                        _TeamHeaderBanner(
                          label: 'A TAKIMI',
                          count: teamA.length,
                          maxCount: perSideMax,
                          color: const Color(0xFF10B981),
                        ),
                        Expanded(
                          child: _TeamFormationRows(
                            category: event.category,
                            members: teamA,
                            perSideMax: perSideMax,
                            jerseyColor: const Color(0xFF059669),
                            reverseOrder: false,
                            onTapPlayer: (p) => _onPlayerTapped(context, p),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // TEAM B HALF (Bottom -> Facing Upward)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                    child: Column(
                      children: [
                        Expanded(
                          child: _TeamFormationRows(
                            category: event.category,
                            members: teamB,
                            perSideMax: perSideMax,
                            jerseyColor: const Color(0xFF2563EB),
                            reverseOrder: true,
                            onTapPlayer: (p) => _onPlayerTapped(context, p),
                          ),
                        ),
                        _TeamHeaderBanner(
                          label: 'B TAKIMI',
                          count: teamB.length,
                          maxCount: perSideMax,
                          color: const Color(0xFF2563EB),
                        ),
                      ],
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

  void _onPlayerTapped(BuildContext context, ParticipantEntity p) {
    final canEdit = isHost || (currentUserId != null && p.userId == currentUserId);
    if (!canEdit) return;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        var selectedTeam =
            p.teamSide == TeamSide.none ? TeamSide.a : p.teamSide;
        var selectedRole = p.roleOrPosition;
        final positions = event.category.availablePositions;
        if (!positions.contains(selectedRole)) {
          selectedRole = positions.first;
        }

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${p.displayName} • Diziliş Ayarı',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Takım Seçimi',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<TeamSide>(
                    segments: const [
                      ButtonSegment(
                        value: TeamSide.a,
                        label: Text('A Takımı'),
                        icon: Icon(Icons.shield_rounded),
                      ),
                      ButtonSegment(
                        value: TeamSide.b,
                        label: Text('B Takımı'),
                        icon: Icon(Icons.shield_outlined),
                      ),
                    ],
                    selected: {selectedTeam},
                    onSelectionChanged: (s) {
                      setSheetState(() => selectedTeam = s.first);
                    },
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Mevki / Pozisyon',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: positions.map((pos) {
                      final active = selectedRole == pos;
                      return ChoiceChip(
                        label: Text(positionDisplayLabel(pos)),
                        selected: active,
                        onSelected: (_) {
                          setSheetState(() => selectedRole = pos);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      if (isHost && p.isGuest) ...[
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger,
                          ),
                          onPressed: () async {
                            Navigator.of(ctx).pop();
                            await onRemoveMember(p);
                          },
                          icon: const Icon(Icons.person_remove_rounded, size: 18),
                          label: const Text('Çıkar'),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            Navigator.of(ctx).pop();
                            await onUpdateMember(
                              participant: p,
                              teamSide: selectedTeam,
                              roleOrPosition: selectedRole,
                            );
                          },
                          child: const Text('Kaydet'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showAddGuestDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    var selectedTeam = TeamSide.b;
    var selectedRole = event.category.availablePositions.first;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                18,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Misafir Oyuncu Ekle',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Uygulamayı henüz kullanmayan arkadaşınızı kadroya ve saha dizilişine ekleyin.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Arkadaşınızın Adı Soyadı',
                      prefixIcon: Icon(Icons.person_add_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<TeamSide>(
                    segments: const [
                      ButtonSegment(value: TeamSide.a, label: Text('A Takımı')),
                      ButtonSegment(value: TeamSide.b, label: Text('B Takımı')),
                    ],
                    selected: {selectedTeam},
                    onSelectionChanged: (s) {
                      setModalState(() => selectedTeam = s.first);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedRole,
                    decoration: const InputDecoration(labelText: 'Mevki'),
                    items: event.category.availablePositions
                        .map(
                          (pos) => DropdownMenuItem(
                            value: pos,
                            child: Text(positionDisplayLabel(pos)),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => selectedRole = v);
                    },
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: () async {
                      if (nameCtrl.text.trim().isEmpty) return;
                      Navigator.of(ctx).pop();
                      await onAddGuest(
                        guestName: nameCtrl.text.trim(),
                        roleOrPosition: selectedRole,
                        teamSide: selectedTeam,
                      );
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Kadroya Ekle'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _TeamHeaderBanner extends StatelessWidget {
  const _TeamHeaderBanner({
    required this.label,
    required this.count,
    required this.maxCount,
    required this.color,
  });

  final String label;
  final int count;
  final int maxCount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            '$label ($count/$maxCount)',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _TeamFormationRows extends StatelessWidget {
  const _TeamFormationRows({
    required this.category,
    required this.members,
    required this.perSideMax,
    required this.jerseyColor,
    required this.reverseOrder,
    required this.onTapPlayer,
  });

  final EventCategory category;
  final List<ParticipantEntity> members;
  final int perSideMax;
  final Color jerseyColor;
  final bool reverseOrder;
  final void Function(ParticipantEntity) onTapPlayer;

  @override
  Widget build(BuildContext context) {
    final missingSlots = (perSideMax - members.length).clamp(0, 6);

    List<List<Widget>> lines;
    if (category == EventCategory.football) {
      final gk = members.where((m) => m.roleOrPosition == 'GK').toList();
      final def = members.where((m) => m.roleOrPosition == 'DEF').toList();
      final mid = members
          .where((m) =>
              m.roleOrPosition == 'MID' ||
              !const ['GK', 'DEF', 'FWD'].contains(m.roleOrPosition))
          .toList();
      final fwd = members.where((m) => m.roleOrPosition == 'FWD').toList();

      lines = [
        gk.map((p) => _buildChip(p)).toList(),
        def.map((p) => _buildChip(p)).toList(),
        mid.map((p) => _buildChip(p)).toList(),
        [
          ...fwd.map((p) => _buildChip(p)),
          ...List.generate(missingSlots, (_) => const _EmptyPitchSlot()),
        ],
      ].where((row) => row.isNotEmpty).toList();
    } else {
      // Basketball (2 rows: Guards / Frontcourt)
      final guards = members
          .where((m) => m.roleOrPosition == 'PG' || m.roleOrPosition == 'SG')
          .toList();
      final forwards = members
          .where((m) => m.roleOrPosition != 'PG' && m.roleOrPosition != 'SG')
          .toList();

      lines = [
        guards.map((p) => _buildChip(p)).toList(),
        [
          ...forwards.map((p) => _buildChip(p)),
          ...List.generate(missingSlots, (_) => const _EmptyPitchSlot()),
        ],
      ].where((row) => row.isNotEmpty).toList();
    }

    if (lines.isEmpty) {
      lines = [
        List.generate(
          missingSlots.clamp(1, 5),
          (_) => const _EmptyPitchSlot(),
        ),
      ];
    }

    final ordered = reverseOrder ? lines.reversed.toList() : lines;

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: ordered
          .map(
            (row) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: row
                    .map(
                      (w) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: w,
                      ),
                    )
                    .toList(),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildChip(ParticipantEntity p) {
    return GestureDetector(
      onTap: () => onTapPlayer(p),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: jerseyColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  p.initials,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Positioned(
                right: -6,
                bottom: -3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    p.roleOrPosition.length > 4
                        ? p.roleOrPosition.substring(0, 3)
                        : p.roleOrPosition,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Container(
            constraints: const BoxConstraints(maxWidth: 72),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              p.displayName.split(' ').first,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyPitchSlot extends StatelessWidget {
  const _EmptyPitchSlot();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.65),
              width: 1.4,
            ),
          ),
          child: const Icon(Icons.add_rounded, size: 17, color: Colors.white),
        ),
        const SizedBox(height: 3),
        const Text(
          'Boş',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _PitchMarkingsPainter extends CustomPainter {
  const _PitchMarkingsPainter({required this.isBasketball});

  final bool isBasketball;

  @override
  void paint(Canvas canvas, Size size) {
    final baseColor = isBasketball
        ? AppColors.courtHardwoodDark
        : AppColors.pitchGrassDark;
    final stripeColor = isBasketball
        ? AppColors.courtHardwoodLight
        : AppColors.pitchGrassLight;

    canvas.drawRect(Offset.zero & size, Paint()..color = baseColor);

    // Alternating turf/hardwood stripes
    const stripeCount = 8;
    final stripeHeight = size.height / stripeCount;
    final stripePaint = Paint()..color = stripeColor.withValues(alpha: 0.45);
    for (var i = 0; i < stripeCount; i += 2) {
      canvas.drawRect(
        Rect.fromLTWH(0, i * stripeHeight, size.width, stripeHeight),
        stripePaint,
      );
    }

    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // Outer boundary
    final pad = 10.0;
    final outerRect = Rect.fromLTWH(
      pad,
      pad,
      size.width - pad * 2,
      size.height - pad * 2,
    );
    canvas.drawRect(outerRect, linePaint);

    // Halfway line & Center circle
    final midY = size.height / 2;
    canvas.drawLine(
      Offset(pad, midY),
      Offset(size.width - pad, midY),
      linePaint,
    );
    canvas.drawCircle(Offset(size.width / 2, midY), 38, linePaint);

    // Top & Bottom Penalty / Key Boxes
    final boxWidth = size.width * 0.48;
    final boxHeight = 56.0;
    final boxLeft = (size.width - boxWidth) / 2;

    canvas.drawRect(
      Rect.fromLTWH(boxLeft, pad, boxWidth, boxHeight),
      linePaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(boxLeft, size.height - pad - boxHeight, boxWidth, boxHeight),
      linePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _PitchMarkingsPainter oldDelegate) =>
      oldDelegate.isBasketball != isBasketball;
}
