import 'package:flutter/foundation.dart';
import 'supabase_service.dart';

/// Handles FCM token registration to `profiles.fcm_token` so Supabase Edge Functions
/// (`supabase/functions/push-notification/index.ts`) can deliver push alerts.
class NotificationService {
  const NotificationService();

  Future<void> syncDeviceToken({
    required String userId,
    String? fcmToken,
  }) async {
    if (fcmToken == null || fcmToken.isEmpty) return;
    if (!SupabaseService.isLive) {
      debugPrint('[Demo Bildirim Servisi] FCM token kaydedildi: $userId');
      return;
    }

    await SupabaseService.client
        .from('profiles')
        .update({'fcm_token': fcmToken})
        .eq('id', userId);
  }
}
