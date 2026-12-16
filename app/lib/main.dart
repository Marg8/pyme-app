import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/env.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/login_screen.dart';
import 'features/delivery/driver_screen.dart';
import 'features/home/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
  );
  runApp(const ProviderScope(child: DeliveryProfitApp()));
}

class DeliveryProfitApp extends ConsumerWidget {
  const DeliveryProfitApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themePreset = ref.watch(themeProvider);
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp(
      title: 'DeliveryProfit',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(themePreset),
      darkTheme: AppTheme.dark(themePreset),
      themeMode: themeMode,
      home: _driverToken() != null
          ? DriverScreen(token: _driverToken()!)
          : const _AuthGate(),
    );
  }

  /// Enlace del repartidor: ?driver=TOKEN. No requiere login.
  String? _driverToken() => Uri.base.queryParameters['driver'];
}

/// Muestra login o el shell principal según el estado de sesión.
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = snapshot.data?.session ??
            Supabase.instance.client.auth.currentSession;
        if (session == null) return const LoginScreen();
        return const HomeShell();
      },
    );
  }
}
