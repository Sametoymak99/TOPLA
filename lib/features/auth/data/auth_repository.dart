import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/supabase_service.dart';
import '../../events/data/mock_seed_data.dart';
import '../domain/app_user_profile.dart';

class AuthRepository {
  AuthRepository();

  final DemoBackendStore _demo = DemoBackendStore.instance;

  Future<AppUserProfile?> getCurrentProfile() async {
    if (!SupabaseService.isLive) {
      return _demo.currentUser;
    }

    final sessionUser = SupabaseService.client.auth.currentUser;
    if (sessionUser == null) return null;

    final data = await SupabaseService.client
        .from('profiles')
        .select()
        .eq('id', sessionUser.id)
        .maybeSingle();

    if (data == null) {
      return AppUserProfile(
        id: sessionUser.id,
        fullName: sessionUser.userMetadata?['full_name']?.toString() ??
            sessionUser.email?.split('@').first ??
            'Yeni Oyuncu',
        email: sessionUser.email,
        onboardingCompleted: false,
        createdAt: DateTime.now(),
      );
    }

    return AppUserProfile.fromJson({
      ...data,
      'email': sessionUser.email,
    });
  }

  Future<AppUserProfile> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (!SupabaseService.isLive) {
      return _demo.signInDemo(email: email);
    }

    final res = await SupabaseService.client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final user = res.user;
    if (user == null) {
      throw Exception('Giriş başarısız oldu.');
    }
    final profile = await getCurrentProfile();
    return profile!;
  }

  Future<AppUserProfile> signUpWithEmail({
    required String fullName,
    required String email,
    required String password,
  }) async {
    if (!SupabaseService.isLive) {
      return _demo.signInDemo(
        email: email,
        fullName: fullName,
        isNewSignup: true,
      );
    }

    final res = await SupabaseService.client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': fullName.trim()},
    );
    final user = res.user;
    if (user == null) {
      throw Exception('Kayıt oluşturulamadı.');
    }
    if (res.session == null) {
      throw Exception(
        'Kayıt oluşturuldu! E-posta kutunuza gelen doğrulama bağlantısına tıkladıktan sonra Giriş Yap sekmesinden giriş yapabilirsiniz.',
      );
    }

    final profile = await getCurrentProfile();
    if (profile != null) return profile;
    return AppUserProfile(
      id: user.id,
      fullName: fullName.trim(),
      email: user.email,
      onboardingCompleted: false,
      createdAt: DateTime.now(),
    );
  }

  Future<AppUserProfile?> signInWithOAuthProvider(OAuthProvider provider) async {
    if (!SupabaseService.isLive) {
      final providerEmail = provider == OAuthProvider.apple
          ? 'apple.oyuncu@toplanoyna.app'
          : 'google.oyuncu@toplanoyna.app';
      return _demo.signInDemo(
        email: providerEmail,
        fullName: provider == OAuthProvider.apple
            ? 'Apple Kullanıcısı'
            : 'Google Kullanıcısı',
      );
    }

    await SupabaseService.client.auth.signInWithOAuth(provider);
    return getCurrentProfile();
  }

  Future<AppUserProfile> completeOnboarding({
    required AppUserProfile current,
    required String city,
    required String district,
    required List<String> favoriteCategories,
    required Map<String, String> preferredPositions,
    String? bio,
  }) async {
    final updated = current.copyWith(
      city: city,
      district: district,
      favoriteCategories: favoriteCategories,
      preferredPositions: preferredPositions,
      bio: bio ?? current.bio,
      onboardingCompleted: true,
    );

    if (!SupabaseService.isLive) {
      return _demo.updateProfile(updated);
    }

    await SupabaseService.client
        .from('profiles')
        .update(updated.toSupabaseUpdate())
        .eq('id', updated.id);

    return updated;
  }

  Future<void> signOut() async {
    if (!SupabaseService.isLive) {
      _demo.signOutDemo();
      return;
    }
    await SupabaseService.client.auth.signOut();
  }

  Future<void> deleteAccount() async {
    if (!SupabaseService.isLive) {
      _demo.deleteCurrentAccount();
      return;
    }
    await SupabaseService.client.rpc('delete_my_account');
    await SupabaseService.client.auth.signOut();
  }

  Future<Set<String>> getBlockedUsers(String userId) async {
    if (!SupabaseService.isLive) {
      return _demo.getBlockedUsers(userId);
    }
    final rows = await SupabaseService.client
        .from('blocked_users')
        .select('blocked_id')
        .eq('blocker_id', userId);
    return (rows as List)
        .map((r) => (r as Map)['blocked_id'].toString())
        .toSet();
  }

  Future<bool> toggleBlockUser({
    required String blockerId,
    required String targetId,
  }) async {
    if (!SupabaseService.isLive) {
      return _demo.toggleBlockUser(blockerId: blockerId, targetId: targetId);
    }
    final existing = await SupabaseService.client
        .from('blocked_users')
        .select('blocked_id')
        .eq('blocker_id', blockerId)
        .eq('blocked_id', targetId)
        .maybeSingle();
    if (existing != null) {
      await SupabaseService.client
          .from('blocked_users')
          .delete()
          .eq('blocker_id', blockerId)
          .eq('blocked_id', targetId);
      return false;
    } else {
      await SupabaseService.client.from('blocked_users').insert({
        'blocker_id': blockerId,
        'blocked_id': targetId,
      });
      return true;
    }
  }

  AppUserProfile? switchDemoAccount(String userId) {
    if (SupabaseService.isLive) return null;
    _demo.switchDemoUser(userId);
    return _demo.currentUser;
  }
}
