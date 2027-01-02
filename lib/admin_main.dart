import 'package:material_ui/material_ui.dart';

import 'features/admin/screens/admin_dashboard_screen.dart';
import 'l10n/khmer.dart';
import 'ui/game_theme.dart';

/// Dedicated Flutter Web / Desktop entrypoint for the Admin Level Studio:
///   flutter run -d chrome -t lib/admin_main.dart
///   flutter build web -t lib/admin_main.dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TigerKidElephantAdminApp());
}

class TigerKidElephantAdminApp extends StatelessWidget {
  const TigerKidElephantAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Admin Level Studio — The Tiger, Kid, and Elephant',
      debugShowCheckedModeBanner: false,
      theme: gameTheme(),
      supportedLocales: const [khmerLocale, Locale('en')],
      localizationsDelegates: khmerLocalizationDelegates,
      home: const AdminDashboardScreen(),
    );
  }
}
