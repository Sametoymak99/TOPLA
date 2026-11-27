import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_theme.dart';
import 'core/router/app_router.dart';
import 'core/services/supabase_service.dart';
import 'core/widgets/mobile_frame_wrapper.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseService.initializeIfConfigured();

  runApp(
    const ProviderScope(
      child: ToplanOynaApp(),
    ),
  );
}

class ToplanOynaApp extends ConsumerWidget {
  const ToplanOynaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Toplan & Oyna',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
      builder: (context, child) {
        return MobileFrameWrapper(
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
