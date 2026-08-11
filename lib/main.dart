import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'boot/boot_screen.dart';
import 'core/audio_service.dart';
import 'core/haptics_service.dart';
import 'core/theme.dart';
import 'data/storage_repository.dart';
import 'relay/relay_coordinator.dart';
import 'relay/wire/alert_channel.dart';
import 'relay/wire/attribution_pulse.dart';
import 'relay/wire/beacon_keystore.dart';
import 'relay/wire/device_signature.dart';
import 'relay/wire/pulse_probe.dart';
import 'relay/wire/verdict_call.dart';
import 'state/game_controller.dart';

// ============================================================
// main.dart — relay bootstrap wiring
// ============================================================
// The relay flow owns startup. The boot screen shows the loading
// art while the coordinator resolves the routing decision; the
// white game (GameController + its screens) is only constructed on
// the GameLanding branch — the provider below is lazy, so the gray
// path never touches game state or starts the music track.
// ============================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Keep more decoded images resident so the game scene doesn't pop in.
  PaintingBinding.instance.imageCache.maximumSize = 600;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 256 << 20;

  try {
    await Firebase.initializeApp();
  } catch (_) {}
  // App Check activation must NEVER block the first frame. On a debug
  // build the AndroidDebugProvider performs a network handshake to
  // register the debug token; with no connection that call hangs
  // indefinitely, so awaiting it here would stop `runApp` from ever
  // running and the loading screen would never appear. Fire it in the
  // background — the App Check token is fetched lazily on first use,
  // long after boot.
  unawaited(_activateAppCheck());

  // Every screen — loading, gray flow and game alike — lays itself out for
  // both orientations, so the player keeps whichever way they are holding
  // the phone.
  await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  // Must run before the HTTP client / WebView is built.
  await DeviceSignature.prime();

  // Audio is NOT initialised here — the SoLoud engine and the music
  // track only spin up on the white-game branch (BootScreen._buildGameLanding).
  final StorageRepository repo = await StorageRepository.create();

  final BeaconKeystore keystore = BeaconKeystore();
  await keystore.prime();

  final PulseProbe probe = PulseProbe();
  final AttributionPulse pulse = AttributionPulse();
  final VerdictCall verdict = VerdictCall(keystore);
  final AlertChannel alerts = AlertChannel(keystore);

  final RelayCoordinator coordinator = RelayCoordinator(
    keystore: keystore,
    probe: probe,
    pulse: pulse,
    verdict: verdict,
    alerts: alerts,
  );

  runApp(RoadsideRoosterApp(
    repo: repo,
    coordinator: coordinator,
    keystore: keystore,
    alerts: alerts,
  ));
}

Future<void> _activateAppCheck() async {
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
    );
  } catch (_) {}
}

class RoadsideRoosterApp extends StatefulWidget {
  const RoadsideRoosterApp({
    super.key,
    required this.repo,
    required this.coordinator,
    required this.keystore,
    required this.alerts,
  });

  final StorageRepository repo;
  final RelayCoordinator coordinator;
  final BeaconKeystore keystore;
  final AlertChannel alerts;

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
    // Lazy: the GameController (and its music) is only created when the
    // GameLanding path first reads it. The gray flow never touches it.
    return ChangeNotifierProvider<GameController>(
      create: (_) {
        final GameController game = GameController(widget.repo);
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
        home: BootScreen(
          coordinator: widget.coordinator,
          keystore: widget.keystore,
          alerts: widget.alerts,
        ),
      ),
    );
  }
}
