import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/auth_repository.dart';
import '../domain/app_user_profile.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

class AuthController extends AsyncNotifier<AppUserProfile?> {
  @override
  Future<AppUserProfile?> build() async {
    return ref.read(authRepositoryProvider).getCurrentProfile();
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).signInWithEmail(
            email: email,
            password: password,
          ),
    );
  }

  Future<void> signUpWithEmail({
    required String fullName,
    required String email,
    required String password,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).signUpWithEmail(
            fullName: fullName,
            email: email,
            password: password,
          ),
    );
  }

  Future<void> signInWithOAuth(OAuthProvider provider) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).signInWithOAuthProvider(provider),
    );
  }

  Future<void> completeOnboarding({
    required String city,
    required String district,
    required List<String> favoriteCategories,
    required Map<String, String> preferredPositions,
    String? bio,
  }) async {
    final current = state.value;
    if (current == null) return;

    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(authRepositoryProvider).completeOnboarding(
            current: current,
            city: city,
            district: district,
            favoriteCategories: favoriteCategories,
            preferredPositions: preferredPositions,
            bio: bio,
          ),
    );
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    state = const AsyncData(null);
  }

  Future<void> deleteAccount() async {
    await ref.read(authRepositoryProvider).deleteAccount();
    state = const AsyncData(null);
  }

  Future<bool> toggleBlockUser(String targetUserId) async {
    final me = state.value;
    if (me == null) return false;
    final blocked = await ref.read(authRepositoryProvider).toggleBlockUser(
          blockerId: me.id,
          targetId: targetUserId,
        );
    ref.invalidate(blockedUsersProvider);
    return blocked;
  }

  void switchDemoAccount(String userId) {
    final profile = ref.read(authRepositoryProvider).switchDemoAccount(userId);
    if (profile != null) {
      state = AsyncData(profile);
    }
  }

  Future<void> refreshProfile() async {
    final latest = await ref.read(authRepositoryProvider).getCurrentProfile();
    state = AsyncData(latest);
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AppUserProfile?>(AuthController.new);

final blockedUsersProvider = FutureProvider<Set<String>>((ref) async {
  final user = ref.watch(authControllerProvider).value;
  if (user == null) return const <String>{};
  return ref.read(authRepositoryProvider).getBlockedUsers(user.id);
});
