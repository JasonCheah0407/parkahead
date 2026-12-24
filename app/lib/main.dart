import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/demo_provider.dart';
import 'providers/location_provider.dart';
import 'providers/notification_prefs_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/sessions_provider.dart';
import 'providers/vehicles_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/driver/driver_home.dart';
import 'screens/officer/officer_home.dart';
import 'core/app_theme.dart';
import 'core/push_service.dart';
import 'core/shortcut_service.dart';
import 'providers/notifications_provider.dart';
import 'providers/officer_provider.dart';
import 'providers/my_payments_provider.dart';
import 'providers/my_summons_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PushService.instance.init();
  await ShortcutService.instance
      .init(); // delivers the shortcut that launched the app, if any
  final settings = SettingsProvider();
  await settings
      .load(); // ready before the first screen, so there is no flicker
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider(create: (_) => NotificationPrefsProvider()),
        ChangeNotifierProvider(create: (_) => LocationProvider()),
        ChangeNotifierProvider(create: (_) => DemoProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()..tryAutoLogin()),
        ChangeNotifierProvider(create: (_) => VehiclesProvider()),
        ChangeNotifierProvider(create: (_) => SessionsProvider()),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
        ChangeNotifierProvider(create: (_) => OfficerProvider()),
        ChangeNotifierProvider(create: (_) => MySummonsProvider()),
        ChangeNotifierProvider(create: (_) => MyPaymentsProvider()),
      ],
      child: const ParkAheadApp(),
    ),
  );
}

class ParkAheadApp extends StatelessWidget {
  const ParkAheadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ParkAhead',
      debugShowCheckedModeBanner: false,
      // Drivers (and the login screen) get the cool background, officers the warm cream
      theme: buildAppTheme(
        palette: context.watch<AuthProvider>().user?.isOfficer == true
            ? AppPalette.warm
            : AppPalette.cool,
      ),
      home: const AuthGate(),
    );
  }
}

void _forgetEverything(BuildContext context) {
  if (!context.mounted) return;
  context.read<VehiclesProvider>().clear();
  context.read<SessionsProvider>().clear();
  context.read<NotificationsProvider>().clear();
  context.read<MySummonsProvider>().clear();
  context.read<MyPaymentsProvider>().clear();
  context.read<OfficerProvider>().clear();
  context.read<NotificationPrefsProvider>().clear();
  context.read<LocationProvider>().stop();
  context.read<DemoProvider>().clear();
  ShortcutService.instance.clear();
}

/// Decides which screen to show based on login state and role
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.initializing) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (auth.user == null) {
      // Covers a forced logout too (login no longer valid): wipe whatever the last user loaded
      WidgetsBinding.instance.addPostFrameCallback((_) => _forgetEverything(context));
      return const LoginScreen();
    }
    return auth.user!.isOfficer ? const OfficerHome() : const DriverHome();
  }
}
