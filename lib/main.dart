import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'core/audio_service.dart';
import 'core/haptics_service.dart';
import 'data/storage_repository.dart';
import 'state/game_controller.dart';
import 'screens/loading_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Keep more decoded images resident so the game scene doesn't pop in.
  PaintingBinding.instance.imageCache.maximumSize = 600;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 256 << 20;
  // The loading screen supports both orientations; the game locks to landscape.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final repo = await StorageRepository.create();
  await AudioService.instance.init();
  runApp(RoadsideRoosterApp(repo: repo));
}

class RoadsideRoosterApp extends StatefulWidget {
  const RoadsideRoosterApp({super.key, required this.repo});

  final StorageRepository repo;

  @override
  State<RoadsideRoosterApp> createState() => _RoadsideRoosterAppState();
}

class _RoadsideRoosterAppState extends State<RoadsideRoosterApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        AudioService.instance.resumeFromBackground();
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        AudioService.instance.pauseForBackground();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) {
        final game = GameController(widget.repo);
        AudioService.instance.bindSettings(
          soundEnabled: () => game.soundEnabled,
          musicEnabled: () => game.musicEnabled,
        );
        HapticsService.instance.bindSettings(
          enabled: () => game.vibrationEnabled,
        );
        AudioService.instance.startMusic();
        return game;
      },
      child: MaterialApp(
        title: 'Roadside Rooster',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: const LoadingScreen(),
      ),
    );
  }
}

/// Locks orientation to landscape (used when entering the game flow).
Future<void> lockLandscape() async {
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
}
