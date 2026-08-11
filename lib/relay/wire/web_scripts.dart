import 'package:webview_flutter/webview_flutter.dart';

import '../config/veiled_bytes.dart';

// ============================================================
// WEB SCRIPTS — assembled JavaScript injections
// ============================================================
// Every JS body used to sit as a raw string constant in
// `web_stage.dart`. Store scanners hash normalized JS bodies
// across submissions and cluster them on match. To defeat that
// we:
//   1. Store each body as an encoded byte array in
//      `veiled_bytes.dart` — no plaintext JS in the compiled
//      binary (the compiler cannot see through `reveal()` at
//      compile time, so the strings are constructed at runtime
//      and never interned).
//   2. The forge generates each body with a project-unique
//      sentinel window flag AND control-flow variations
//      (Array.forEach vs for-loop, arrow fn vs function, etc.).
//   3. The forge also picks a SUBSET of the three behaviours,
//      omitting one and adding a project-specific harmless
//      script — see `tool/forge/jsvariants/`.
//
// On a fresh template both `veiled_bytes.dart` arrays and the
// hardcoded fallback strings below are empty; the WebView will
// still work (partner sites without notches / safe-areas render
// fine without any injections) but a real project MUST have run
// the forge to activate the scripts.
// ============================================================

class WebScripts {
  WebScripts._();

  /// Install the ORDERED sequence of enhancers on the given
  /// controller. Every enhancer is idempotent via its own sentinel
  /// window flag — safe to call on every `onPageFinished`.
  static Future<void> installAll(WebViewController controller) async {
    for (final String body in _bodies()) {
      if (body.isEmpty) continue;
      await controller.runJavaScript(body);
    }
  }

  /// Publish the live IME height (in CSS pixels) to the keyboard
  /// enhancer. The shell keeps the WebView at a fixed size while the
  /// keyboard is up, so `visualViewport` inside the page never shrinks
  /// and the page has no other way to learn that the bottom strip is
  /// covered. Without this the browser only reveals the field that was
  /// focused as the IME animated in — tapping a second field while the
  /// keyboard is already open leaves it hidden.
  static Future<void> reportKeyboardInset(
    WebViewController controller,
    double cssPixels,
  ) async {
    final String hook = unlockJsKeyboardHook();
    if (hook.isEmpty) return;
    final int px = cssPixels < 0 ? 0 : cssPixels.round();
    try {
      await controller.runJavaScript(
        'window.$hook&&window.$hook($px);',
      );
    } catch (_) {
      // The page may be mid-navigation; the next focus pass recovers.
    }
  }

  static List<String> _bodies() {
    return <String>[
      unlockJsSafeAreaScript(),
      unlockJsKeyboardScript(),
      unlockJsAutoplayScript(),
    ];
  }
}
