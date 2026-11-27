import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  SupabaseService._();

  static const String _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool _isInitialized = false;

  /// True when valid SUPABASE_URL & SUPABASE_ANON_KEY were passed via --dart-define
  /// and Supabase.initialize succeeded. Otherwise the app runs in interactive Demo Mode.
  static bool get isLive => _isInitialized;

  static SupabaseClient get client {
    if (!_isInitialized) {
      throw StateError(
        'Supabase başlatılmadı (Uygulama şu an Demo modunda çalışıyor).',
      );
    }
    return Supabase.instance.client;
  }

  static Future<void> initializeIfConfigured() async {
    if (_supabaseUrl.isEmpty ||
        _supabaseAnonKey.isEmpty ||
        _supabaseUrl.contains('your-project-id')) {
      debugPrint(
        '[Toplan & Oyna] SUPABASE_URL tanımlanmadı -> İnteraktif Demo Modu aktif.',
      );
      _isInitialized = false;
      return;
    }

    try {
      await Supabase.initialize(
        url: _supabaseUrl,
        publishableKey: _supabaseAnonKey,
      );
      _isInitialized = true;
      debugPrint('[Toplan & Oyna] Supabase bağlantısı başarıyla kuruldu.');
    } catch (e) {
      debugPrint('[Toplan & Oyna] Supabase başlatma hatası, Demo Moduna geçiliyor: $e');
      _isInitialized = false;
    }
  }
}
