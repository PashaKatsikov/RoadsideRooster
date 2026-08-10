import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roadside_rooster/core/theme.dart';
import 'package:roadside_rooster/data/difficulty.dart';

void main() {
  test('lane multipliers grow monotonically on every difficulty', () {
    for (final d in Difficulty.values) {
      final cfg = DifficultyConfig.of(d);
      final ms = cfg.laneMultipliers;
      expect(ms.length, cfg.lanes);
      expect(ms.first > 1.0, isTrue);
      for (var i = 1; i < ms.length; i++) {
        expect(ms[i] > ms[i - 1], isTrue, reason: '${d.name} lane $i');
      }
    }
  });

  test('crash point respects the house edge floor', () {
    // An all-ff digest maps to r ~ 1, i.e. the lowest possible crash point.
    expect(crashPointFromHash('f' * 64), 1.0);
    expect(crashPointFromHash('0' * 63 + '1') > 1000, isTrue);
  });

  testWidgets('theme builds', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark, home: const SizedBox.shrink()),
    );
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
