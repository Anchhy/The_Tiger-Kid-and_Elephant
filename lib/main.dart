import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'features/level_updates/services/level_package_validator.dart';
import 'features/level_updates/services/level_update_service.dart';
import 'features/level_updates/services/remote_level_client.dart';
import 'features/level_updates/storage/local_level_cache.dart';
import 'l10n/khmer.dart';
import 'screens/home_screen.dart';
import 'services/game_audio.dart';
import 'services/level_progress.dart';
import 'ui/game_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  final localCache = await LocalLevelCache.openDeviceCache();
  final updateService = LevelUpdateService(
    remoteClient: SupabaseRemoteLevelClient(),
    localCache: localCache,
    validator: LevelPackageValidator(),
  );
  unawaited(updateService.checkForLevelUpdates());

  runApp(
    TigerKidElephantApp(
      progress: LevelProgress.local(),
      audio: GameAudio.local(),
      updateService: updateService,
    ),
  );
}

class TigerKidElephantApp extends StatefulWidget {
  const TigerKidElephantApp({
    super.key,
    required this.progress,
    this.audio,
    this.updateService,
  });

  final LevelProgress progress;
  final GameAudio? audio;
  final LevelUpdateService? updateService;

  @override
  State<TigerKidElephantApp> createState() => _TigerKidElephantAppState();
}

class _TigerKidElephantAppState extends State<TigerKidElephantApp> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.audio?.initialize());
  }

  @override
  void didUpdateWidget(TigerKidElephantApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audio != widget.audio) {
      oldWidget.audio?.dispose();
      unawaited(widget.audio?.initialize());
    }
  }

  @override
  void dispose() {
    widget.audio?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = MaterialApp(
      title: gameTitleKm,
      locale: khmerLocale,
      supportedLocales: const [khmerLocale],
      localizationsDelegates: khmerLocalizationDelegates,
      debugShowCheckedModeBanner: false,
      theme: gameTheme(),
      home: HomeScreen(
        progress: widget.progress,
        updateService: widget.updateService,
      ),
    );
    final audio = widget.audio;
    return audio == null ? app : AudioScope(audio: audio, child: app);
  }
}
