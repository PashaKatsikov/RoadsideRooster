# Roadside Rooster

A social-casino style "cross the road" crash game. You place a bet, hop a rooster
across lane after lane of traffic, and cash out before a car flattens him. Every
lane you clear raises the multiplier; the crash point is drawn up front from a
provably-fair HMAC-SHA256 hash, so the outcome cannot change mid-round.

There is no real money in the app — coins and tokens are play-only balances.

- **App name:** Roadside Rooster
- **Bundle id / applicationId:** `com.roadsiderooster.roadsideroostergame`
- **Platforms:** Android, iOS

## Running

```bash
flutter pub get
flutter run
```

## Project layout

```
lib/
  core/      theme, asset/sound paths, audio + haptics services
  data/      difficulty math, persisted game state, rooms, skins, leaderboard
  state/     GameController (meta progression), RoundController (one round)
  screens/   loading, home, game, shop, leaderboard, in-app webview
  widgets/   rooster actor, HUD, coin/token icons, dialogs, fortune wheel
tool/        one-off scripts that bake raw art and audio into game assets
assets/
  images/    sprites, props, backgrounds, logo
  loading/   portrait/landscape loading art
  sounds/    music loop and sound effects (WAV)
  icon/      source image for the launcher icon and splash
```

## Assets

All art and audio is original to this project. Game artwork under
`assets/images/` and `assets/loading/` ships as WebP (lossy for opaque
backdrops, lossless for sprites with alpha). Launcher/icon PNG stays PNG
because Android and iOS icon tooling require it. Re-convert after baking with:

```bash
powershell -File tool/convert_to_webp.ps1
```

- **Sprites** are baked from the raw art by `tool/bake_images.dart`: it
  chroma-keys the magenta backdrop away, suppresses colour spill, crops to
  content and normalises every rooster pose onto one 512x512 canvas with a
  shared ground line, so the poses can be cross-faded without any visible jump.
- **Audio** is synthesised from scratch by `tool/bake_audio.dart` (oscillators,
  envelopes and filters written in Dart) and written out as 16-bit mono WAV.

Re-bake either one with:

```bash
dart run tool/bake_images.dart
dart run tool/bake_audio.dart
```

## Animation

The rooster is not a flip-book. `lib/widgets/rooster_actor.dart` blends three
still poses (idle, jump, dead) and drives them with procedural motion —
bobbing, squash-and-stretch, rotation and opacity cross-fades. That keeps the
bundle small while still giving continuous, frame-rate independent movement.
All three poses face right, the direction the rooster crosses in.

## Icons and splash

`tool/bake_icon.dart` composes the icon from the sunburst backdrop
(`assets/icon/icon_bg_raw.png`) and the in-game rooster sprite. It writes three
layers, because Android 8+ masks launcher icons to a circle or squircle and only
adaptive layers get masked full-bleed — a lone square icon is letterboxed onto a
white circle instead:

| File | Used for |
| --- | --- |
| `app_icon_background.png` | adaptive background, edge to edge |
| `app_icon_foreground.png` | adaptive foreground, rooster on transparency |
| `app_icon.png` | flat square icon for iOS and pre-Oreo launchers |

The rooster is deliberately smaller than in the game so it survives the mask
with a margin. Re-bake and regenerate with:

```bash
dart run tool/bake_icon.dart
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

## Release signing (Android)

Create `android/key.properties` (git-ignored) to sign release builds:

```properties
storeFile=C:/path/to/upload-keystore.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

Without that file the release build falls back to the debug keys.

## In-app pages

The Privacy Policy and Support links in Settings open inside the app through
`webview_flutter`:

- https://roadsideroosster.com/privacy-policy.html
- https://roadsideroosster.com/support.html
