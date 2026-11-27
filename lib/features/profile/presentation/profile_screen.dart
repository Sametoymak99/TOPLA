import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/category_config.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/widgets/category_badge.dart';
import '../../../core/widgets/legal_terms_sheet.dart';
import '../../../core/widgets/reliability_badge.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../events/data/mock_seed_data.dart';
import '../../events/presentation/events_controller.dart';
import '../../events/presentation/widgets/event_card.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(authControllerProvider);
    final eventsAsync = ref.watch(eventsControllerProvider);
    final blockedSet = ref.watch(blockedUsersProvider).value ?? const <String>{};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profilim & Güven Skoru'),
        actions: [
          if (userAsync.value != null)
            IconButton(
              tooltip: 'Çıkış Yap (Misafir Modu)',
              onPressed: () =>
                  ref.read(authControllerProvider.notifier).signOut(),
              icon: const Icon(Icons.logout_rounded),
            ),
        ],
      ),
      body: userAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Hata: $err')),
        data: (user) {
          if (user == null) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.verified_user_outlined,
                          size: 46,
                          color: AppColors.primaryDark,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Misafir Keşfet Modu',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Yakındaki etkinlikleri üye olmadan inceleyebilirsiniz. Kadroya katılmak, etkinlik kurmak ve güven puanı biriktirmek için giriş yapın.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () => context.push('/login'),
                          icon: const Icon(Icons.login_rounded),
                          label: const Text('Giriş Yap / Kayıt Ol'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: const Text('KVKK & Kullanım Koşulları'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => LegalTermsSheet.show(context),
                  ),
                ),
              ],
            );
          }

          final myHostedEvents = (eventsAsync.value ?? const [])
              .where((e) => e.hostId == user.id)
              .toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
            children: [
              // User Identity & Reliability Score Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: AppColors.primaryLight,
                            child: Text(
                              user.initials,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.fullName,
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (user.username != null)
                                  Text(
                                    '@${user.username} • ${user.district ?? ""}/${user.city ?? ""}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                if (user.bio != null &&
                                    user.bio!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    user.bio!,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // Stats Strip: Reliability Score, Matches Played, No-Show
                      Row(
                        children: [
                          Expanded(
                            child: _StatTile(
                              label: 'Güven Skoru',
                              value: '${user.reliabilityScore}/100',
                              valueWidget: ReliabilityBadge(
                                score: user.reliabilityScore,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _StatTile(
                              label: 'Galibiyet / Maç',
                              value: '${user.winsCount}/${user.matchesPlayed}',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _StatTile(
                              label: 'Elo Puanı',
                              value: '${user.eloRating}',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Sportmenlik Etiketleri (Oyuncu Oyları)',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Chip(
                            label: Text(
                              'Dakik ×${user.endorsementCounts['punctual'] ?? 0}',
                            ),
                          ),
                          Chip(
                            label: Text(
                              'Sportmen ×${user.endorsementCounts['fair_play'] ?? 0}',
                            ),
                          ),
                          Chip(
                            label: Text(
                              'İyi İletişim ×${user.endorsementCounts['communicative'] ?? 0}',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Favorite Categories & Preferred Positions
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Favori Branşlar & Tercih Edilen Mevkiler',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: user.favoriteCategories
                            .map(
                              (c) => CategoryBadge(
                                category: EventCategory.fromDb(c),
                                compact: true,
                              ),
                            )
                            .toList(),
                      ),
                      if (user.preferredPositions.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: user.preferredPositions.entries.map((entry) {
                            final cat = EventCategory.fromDb(entry.key);
                            return Chip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                '${cat.label}: ${positionDisplayLabel(entry.value)}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Demo Persona Switcher Card
              if (!SupabaseService.isLive) ...[
                const SizedBox(height: 16),
                Card(
                  color: AppColors.primaryLight.withValues(alpha: 0.35),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Demo Modu • Hızlı Hesap Değiştir',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Farklı kullanıcı gözünden kadroya katılma, dekont yükleme, yeşil tik verme ve yoklama alma akışlarını deneyin:',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: DemoBackendStore.instance.profiles.values
                              .map((prof) {
                            final selected = prof.id == user.id;
                            return ChoiceChip(
                              selected: selected,
                              label: Text(
                                '${prof.fullName.split(" ").first} (${prof.reliabilityScore})',
                              ),
                              onSelected: (_) => ref
                                  .read(authControllerProvider.notifier)
                                  .switchDemoAccount(prof.id),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 20),
              Text(
                'Düzenlediğim Etkinlikler (${myHostedEvents.length})',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              if (myHostedEvents.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Henüz bir etkinlik düzenlemediniz. Sağ alttan yeni etkinlik kurabilirsiniz!',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else
                ...myHostedEvents.map(
                  (ev) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: EventCard(
                      event: ev,
                      currentUserId: user.id,
                      onTap: () => context.push('/events/${ev.id}'),
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              const Text(
                'Yasal, Gizlilik & Hesap Yönetimi',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.description_outlined),
                      title: const Text(
                        'KVKK Aydınlatma Metni & Kullanım Koşulları',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => LegalTermsSheet.show(context),
                    ),
                    const Divider(height: 1, color: AppColors.border),
                    ListTile(
                      leading: const Icon(Icons.block_rounded),
                      title: Text(
                        'Engellenen Kullanıcılar (${blockedSet.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          _showBlockedUsersDialog(context, ref, blockedSet),
                    ),
                    const Divider(height: 1, color: AppColors.border),
                    ListTile(
                      leading: const Icon(
                        Icons.delete_forever_rounded,
                        color: AppColors.danger,
                      ),
                      title: const Text(
                        'Hesabımı ve Verilerimi Kalıcı Sil',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: AppColors.danger,
                        ),
                      ),
                      subtitle: const Text(
                        'Profiliniz, katılımlarınız ve tüm kişisel verileriniz silinir.',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      onTap: () => _confirmDeleteAccount(context, ref),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showBlockedUsersDialog(
    BuildContext context,
    WidgetRef ref,
    Set<String> blockedIds,
  ) {
    final liveProfiles = ref.read(allProfilesProvider).value ?? const [];
    final liveNameMap = {for (final p in liveProfiles) p.id: p.fullName};
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Engellenen Kullanıcılar'),
        content: blockedIds.isEmpty
            ? const Text('Engellediğiniz bir kullanıcı bulunmuyor.')
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: blockedIds.map((uid) {
                  final name =
                      liveNameMap[uid] ??
                      DemoBackendStore.instance.profiles[uid]?.fullName ??
                      uid;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(name),
                    trailing: TextButton(
                      onPressed: () async {
                        await ref
                            .read(authControllerProvider.notifier)
                            .toggleBlockUser(uid);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      child: const Text('Engeli Kaldır'),
                    ),
                  );
                }).toList(),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteAccount(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hesabınızı Kalıcı Olarak Sil?'),
        content: const Text(
          'Bu işlem geri alınamaz. Profiliniz, katılımlarınız ve sohbet geçmişiniz kalıcı olarak silinir; düzenlediğiniz açık etkinlikler iptal edilir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(authControllerProvider.notifier).deleteAccount();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Hesabınız ve kişisel verileriniz silindi.'),
                  ),
                );
                context.go('/discover');
              }
            },
            child: const Text('Evet, Kalıcı Sil'),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    this.valueWidget,
  });

  final String label;
  final String value;
  final Widget? valueWidget;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          valueWidget ??
              Text(
                value,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                ),
              ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
