import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../config/relay_config.dart';
import '../config/veiled_bytes.dart';
import 'relay_agent.dart';

// ============================================================
// ATTRIBUTION PULSE — AppsFlyer install + deep-link collector
// ============================================================
// Collects three signals and folds them into the verdict body:
//   1. onInstallConversionData — install-attribution payload
//   2. onDeepLinking            — UDL / OneLink deep-link click
//   3. onAppOpenAttribution     — returning-user attribution
//
// [ORGANIC RESCUE]  AppsFlyer regularly reports
// `af_status: "Organic"` on the FIRST callback for genuinely paid
// installs — the attribution record is still settling server-side
// when the SDK answers. One re-query is not enough, so the GCD
// endpoint is polled up to `organicRescueAttempts` times, spaced by
// `organicRescueDelay` seconds, until an answer comes back
// non-organic. Whatever arrived last is what ships; if every look
// says Organic, the user lands in the game — that's the safe branch.
//
// [SHORT-CIRCUIT]  When no dev key is packed yet (fresh template),
// the SDK never boots and the futures complete immediately with an
// empty map. This lets QA smoke-test the game path without a
// working attribution stack.
// ============================================================

class AttributionPulse {
  AttributionPulse();

  AppsflyerSdk? _sdk;

  Map<String, dynamic>? _installPayload;
  Map<String, dynamic>? _deepLinkPayload;
  Map<String, dynamic>? _appOpenPayload;

  final Completer<Map<String, dynamic>> _installReady =
      Completer<Map<String, dynamic>>();
  final Completer<void> _deepLinkReady = Completer<void>();

  bool _started = false;
  final Stopwatch _clock = Stopwatch();

  Duration get _sinceStart => _clock.elapsed;

  /// Boot the SDK and wire the three callbacks. Idempotent.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    _clock.start();

    final String devKey = RelayConfig.attributionKey;
    if (devKey.isEmpty) {
      _resolveInstall(<String, dynamic>{});
      _resolveDeepLink();
      return;
    }

    final AppsFlyerOptions options = AppsFlyerOptions(
      afDevKey: devKey,
      appId: RelayConfig.storeNumericId,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
    );

    final AppsflyerSdk sdk = AppsflyerSdk(options);
    _sdk = sdk;

    sdk.onInstallConversionData((dynamic raw) async {
      // Publish what arrived straight away: even an Organic payload is
      // worth more than nothing if the rescue below runs long and the
      // boot pipeline stops waiting.
      _installPayload = _unpackMap(raw);
      if (_isOrganic(_installPayload!)) await _rescueOrganic();
      _resolveInstall(_installPayload ?? <String, dynamic>{});
    });

    sdk.onAppOpenAttribution((dynamic raw) {
      _appOpenPayload = _unpackMap(raw);
    });

    sdk.onDeepLinking((DeepLinkResult result) {
      final Map<String, dynamic>? click = result.deepLink?.clickEvent;
      if (click != null) {
        _deepLinkPayload = Map<String, dynamic>.from(click);
      }
      _resolveDeepLink();
    });

    try {
      await sdk.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (_) {
      _resolveInstall(<String, dynamic>{});
      _resolveDeepLink();
    }
  }

  /// Waits (with a cap) for the install-conversion callback AND the
  /// deep-link callback. Used by the boot pipeline right before the
  /// verdict request goes out.
  Future<void> awaitSignals({int? installSeconds}) async {
    final int seconds =
        installSeconds ?? RelayConfig.firstInstallAwaitSeconds;
    await Future.wait<void>(<Future<void>>[
      _installReady.future.timeout(
        Duration(seconds: seconds),
        onTimeout: () => <String, dynamic>{},
      ),
      _deepLinkReady.future.timeout(
        Duration(seconds: RelayConfig.deepLinkAwaitSeconds),
        onTimeout: () {},
      ),
    ]);
  }

  /// True once the install-conversion callback has actually delivered
  /// a payload (even an Organic one). False when the callback timed
  /// out — i.e. the attribution result is unknown, not "rejected".
  bool get hasInstallSignal => _installPayload != null;

  Future<String?> deviceId() async {
    if (_sdk == null) return null;
    try {
      return await _sdk!.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Assemble the verdict request body. Order matters — see the
  /// backend contract in the docs.
  Future<Map<String, dynamic>> compose({
    required String locale,
    String? pushToken,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{};

    if (_installPayload != null) body.addAll(_installPayload!);
    _foldTouch(body, _deepLinkPayload);
    _foldTouch(body, _appOpenPayload);

    body['af_id'] = await deviceId() ?? '';
    body['bundle_id'] = RelayConfig.applicationId;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = RelayConfig.storeId;
    body['locale'] = locale;

    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
    }
    final String project = RelayConfig.messagingProjectId;
    if (project.isNotEmpty) {
      body['firebase_project_id'] = project;
    }

    assert(() {
      // ignore: avoid_print
      print('[RELAY.PULSE] compose ${jsonEncode(body)}');
      return true;
    }());
    return body;
  }

  /// Re-query GCD while the install still reads as Organic.
  ///
  /// A single look is not enough: the attribution record is often still
  /// settling server-side when the SDK fires its first callback, so a
  /// genuinely non-organic install can answer "Organic" for the first
  /// few seconds. Each answer that carries real data replaces what we
  /// hold, and the loop stops as soon as one of them is non-organic.
  ///
  /// The loop also stops once the boot pipeline's own await window is
  /// nearly spent — past that point nobody is listening any more, and
  /// the payload already published above is what ships.
  Future<void> _rescueOrganic() async {
    final int budget = RelayConfig.firstInstallAwaitSeconds - 3;
    for (int attempt = 0;
        attempt < RelayConfig.organicRescueAttempts;
        attempt++) {
      await Future<void>.delayed(
        Duration(seconds: RelayConfig.organicRescueDelay),
      );
      if (_sinceStart.inSeconds >= budget) return;

      final Map<String, dynamic>? rescued = await _gcdRescue();
      if (rescued == null || rescued.isEmpty) continue;
      _installPayload = rescued;
      assert(() {
        // ignore: avoid_print
        print('[RELAY.PULSE] organic rescue #${attempt + 1} '
            'af_status=${rescued['af_status']} '
            'media_source=${rescued['media_source']}');
        return true;
      }());
      if (!_isOrganic(rescued)) return;
    }
  }

  static bool _isOrganic(Map<String, dynamic> payload) =>
      payload['af_status']?.toString() == 'Organic';

  /// A click carries the raw link parameters; the conversion payload
  /// spells the same facts differently. Translate before merging so the
  /// backend always reads one vocabulary.
  static const Map<String, String> _clickAliases = <String, String>{
    'pid': 'media_source',
    'c': 'campaign',
    'af_c_id': 'campaign_id',
  };

  /// Fields that describe WHICH touch brought the user in. Device and
  /// install metadata is never taken from a click.
  static const Set<String> _touchKeys = <String>{
    'af_status',
    'media_source',
    'campaign',
    'campaign_id',
    'af_channel',
    'af_siteid',
    'af_ad',
    'af_adset',
    'af_ad_id',
    'af_adset_id',
    'af_prt',
    'agency',
    'is_retargeting',
    'af_sub1',
    'af_sub2',
    'af_sub3',
    'af_sub4',
    'af_sub5',
  };

  /// Fold a deep-link / app-open payload into the verdict body.
  ///
  /// Blank fields are always filled in. Beyond that, a touch that names
  /// a media source OVERRIDES an organic conversion payload. This
  /// matters on every launch that is not a fresh install: the SDK
  /// replays the CACHED install data, which keeps saying Organic long
  /// after a retargeting click re-attributed the device, while the real
  /// touch arrives through the deep-link and app-open callbacks. Merging
  /// the stale value first and refusing to overwrite it — the previous
  /// behaviour — threw the only truthful attribution away and the
  /// backend rejected the launch.
  static void _foldTouch(
    Map<String, dynamic> body,
    Map<String, dynamic>? raw,
  ) {
    if (raw == null || raw.isEmpty) return;

    final Map<String, dynamic> touch = <String, dynamic>{};
    raw.forEach((String k, dynamic v) => touch[_clickAliases[k] ?? k] = v);

    final String source = touch['media_source']?.toString() ?? '';
    final bool touchAttributed =
        source.isNotEmpty && source.toLowerCase() != 'organic';
    final bool bodyOrganic = _isOrganic(body) ||
        (body['media_source']?.toString() ?? '').isEmpty;

    touch.forEach((String k, dynamic v) {
      final Object? held = body[k];
      if (held == null || held.toString().isEmpty) {
        body[k] = v;
      } else if (touchAttributed && bodyOrganic && _touchKeys.contains(k)) {
        body[k] = v;
      }
    });

    if (touchAttributed && bodyOrganic) body['af_status'] = 'Non-organic';
  }

  Future<Map<String, dynamic>?> _gcdRescue() async {
    try {
      final String? deviceUid = await deviceId();
      if (deviceUid == null) return null;
      final String applicationRef = Platform.isIOS
          ? RelayConfig.storeNumericId
          : RelayConfig.applicationId;
      final String url = unlockGcdCallUrl(applicationRef, deviceUid);
      if (url.isEmpty) return null;

      final dynamic response = await relayAgent.get(
        Uri.parse(url),
        headers: <String, String>{
          'authorization': 'Bearer ${RelayConfig.attributionKey}',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  void _resolveInstall(Map<String, dynamic> data) {
    if (!_installReady.isCompleted) _installReady.complete(data);
  }

  void _resolveDeepLink() {
    if (!_deepLinkReady.isCompleted) _deepLinkReady.complete();
  }

  static Map<String, dynamic> _unpackMap(dynamic raw) {
    if (raw is! Map) return <String, dynamic>{};
    final dynamic inner = raw['payload'] ?? raw['data'] ?? raw;
    if (inner is Map) {
      return inner.map((dynamic k, dynamic v) =>
          MapEntry<String, dynamic>(k.toString(), v));
    }
    return <String, dynamic>{};
  }
}
