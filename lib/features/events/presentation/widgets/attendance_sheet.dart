import 'package:material_ui/material_ui.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/reliability_badge.dart';
import '../../domain/participant_entity.dart';

class AttendanceSheet extends StatefulWidget {
  const AttendanceSheet({
    super.key,
    required this.participants,
    required this.onSubmit,
  });

  final List<ParticipantEntity> participants;
  final Future<void> Function(Map<String, bool> records) onSubmit;

  @override
  State<AttendanceSheet> createState() => _AttendanceSheetState();
}

class _AttendanceSheetState extends State<AttendanceSheet> {
  late final Map<String, bool> _attendanceMap;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _attendanceMap = {
      for (final p in widget.participants) p.id: p.attended ?? true,
    };
  }

  Future<void> _save() async {
    setState(() => _submitting = true);
    try {
      await widget.onSubmit(_attendanceMap);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Etkinlik Sonu Yoklama & Güven Puanı',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.shield_outlined, color: AppColors.warning, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Maça habersiz gelmeyen ("Gelmedi / No-Show") oyuncuların Güven Skoru otomatik olarak 15 puan düşürülür.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textPrimary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 340),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: widget.participants.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final p = widget.participants[index];
                final attended = _attendanceMap[p.id] ?? true;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.displayName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                ReliabilityBadge(
                                  score: p.reliabilityScore,
                                  compact: true,
                                ),
                                if (!attended && !p.isGuest) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    '→ ${(p.reliabilityScore - 15).clamp(0, 100)} (-15 Puan)',
                                    style: const TextStyle(
                                      color: AppColors.danger,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment<bool>(
                            value: true,
                            label: Text('Geldi'),
                            icon: Icon(Icons.check_rounded, size: 16),
                          ),
                          ButtonSegment<bool>(
                            value: false,
                            label: Text('Gelmedi'),
                            icon: Icon(Icons.close_rounded, size: 16),
                          ),
                        ],
                        selected: {attended},
                        onSelectionChanged: (selection) {
                          setState(() {
                            _attendanceMap[p.id] = selection.first;
                          });
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _submitting ? null : _save,
            icon: const Icon(Icons.task_alt_rounded),
            label: Text(
              _submitting
                  ? 'Kaydediliyor...'
                  : 'Yoklamayı Tamamla ve Puanları Güncelle',
            ),
          ),
        ],
      ),
    );
  }
}
