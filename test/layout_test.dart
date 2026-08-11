import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:roadside_rooster/core/theme.dart';
import 'package:roadside_rooster/data/storage_repository.dart';
import 'package:roadside_rooster/screens/game_screen.dart';
import 'package:roadside_rooster/screens/home_screen.dart';
import 'package:roadside_rooster/screens/leaderboard_screen.dart';
import 'package:roadside_rooster/screens/shop_screen.dart';
import 'package:roadside_rooster/state/game_controller.dart';

/// Viewports the screens have to survive. A RenderFlex that overflows reports a
/// FlutterError, which fails the test, so these double as regression tests for
/// the portrait layouts.
const Map<String, Size> _viewports = {
  'landscape phone': Size(891, 411),
  'portrait phone': Size(411, 891),
  'narrow portrait phone': Size(360, 640),
  'short landscape phone': Size(740, 360),
};

void main() {
  setUpAll(() {
    // Otherwise the theme tries to fetch fonts over the network.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  for (final entry in _viewports.entries) {
    group(entry.key, () {
      for (final screen in _screens.entries) {
        testWidgets('${screen.key} lays out without overflow', (tester) async {
          tester.view.physicalSize = entry.value;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(await _app(screen.value()));
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull);
        });
      }
    });
  }
}

final Map<String, Widget Function()> _screens = {
  'home': () => const HomeScreen(),
  'game': () => const GameScreen(),
  'shop': () => const ShopScreen(),
  'leaderboard': () => const LeaderboardScreen(),
};

Future<Widget> _app(Widget home) async {
  final repo = await StorageRepository.create();
  return ChangeNotifierProvider(
    create: (_) => GameController(repo),
    child: MaterialApp(
      theme: AppTheme.dark,
      home: home,
    ),
  );
}
