// Bakes the raw generated artwork into game-ready assets.
//
// The source art is rendered on a flat magenta (#FF00FF) backdrop. This tool
// keys that backdrop out, suppresses the pink fringe it leaves behind, trims
// the sprite to its content and re-lays it out on a canvas with a predictable
// size and baseline, so the game can draw every pose in one fixed-size box.
//
// Usage: dart run tool/bake_images.dart <raw-art-dir>

import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

/// Pixels closer than this to the key colour are definitely backdrop.
const double _keyInner = 70;

/// Pixels further than this from the key colour are definitely sprite.
const double _keyOuter = 190;

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('usage: dart run tool/bake_images.dart <raw-art-dir>');
    exitCode = 64;
    return;
  }
  final rawDir = Directory(args.first);
  if (!rawDir.existsSync()) {
    stderr.writeln('raw art directory not found: ${rawDir.path}');
    exitCode = 66;
    return;
  }

  final images = Directory('assets/images');
  final loading = Directory('assets/loading');
  final icon = Directory('assets/icon');
  for (final d in [images, loading, icon]) {
    d.createSync(recursive: true);
  }

  // --- Rooster poses -----------------------------------------------------
  // All three poses share one 512x512 canvas so the game can swap between them
  // inside a single square box. `heightFactor` keeps the body sizes consistent
  // with each other and `baseline` puts the feet on the same ground line.
  // The raw art faces left; the game crosses the road to the right, so every
  // pose is mirrored.
  _sprite(rawDir, 'rooster_idle_raw.png', '${images.path}/rooster_idle.webp',
      canvas: 512, heightFactor: 0.95, baseline: 0.99, flipX: true);
  _sprite(rawDir, 'rooster_jump_raw.png', '${images.path}/rooster_jump.webp',
      canvas: 512, heightFactor: 0.95, baseline: 0.97, flipX: true);
  _sprite(rawDir, 'rooster_dead_raw.png', '${images.path}/rooster_dead.webp',
      canvas: 512, heightFactor: 0.58, baseline: 0.97, flipX: true);

  // Feather burst is a ring, so it keeps its own framing.
  _sprite(rawDir, 'feathers_raw.png', '${images.path}/feathers.webp',
      canvas: 512, heightFactor: 1.0, baseline: 1.0);

  // --- Vehicles ----------------------------------------------------------
  // The game draws cars in a box that is 1.6x taller than it is wide, so pad
  // each cropped car to exactly that aspect to avoid letterboxing.
  for (final name in ['taxi', 'police', 'fire', 'van']) {
    _sprite(rawDir, 'car_${name}_raw.png', '${images.path}/car_$name.webp',
        width: 256, aspect: 1 / 1.6);
  }

  // --- Props -------------------------------------------------------------
  // Barrier box is 0.52x as tall as it is wide.
  _sprite(rawDir, 'barrier_raw.png', '${images.path}/barrier.webp',
      width: 512, aspect: 1 / 0.52);
  _sprite(rawDir, 'hatch_gray_raw.png', '${images.path}/hatch_gray.webp',
      width: 384, aspect: 1);
  _sprite(rawDir, 'hatch_gold_raw.png', '${images.path}/hatch_gold.webp',
      width: 384, aspect: 1);
  // The HUD currency icon is the same rooster coin, just small.
  _sprite(rawDir, 'hatch_gold_raw.png', '${images.path}/coin.webp',
      width: 128, aspect: 1);
  // Logo keeps its natural proportions.
  _sprite(rawDir, 'game_name_raw.png', '${images.path}/game_name.webp',
      width: 1024);

  // --- Opaque artwork (no keying needed) ---------------------------------
  // Opaque backgrounds bake as PNG first; run tool/convert_to_webp.ps1
  // afterwards for lossy WebP that ships in the app.
  _opaque(rawDir, 'bg_start.png', '${images.path}/bg_start.webp', width: 512);
  _opaque(rawDir, 'bg_end.png', '${images.path}/bg_end.webp', width: 512);
  _opaque(rawDir, 'bg_full.png', '${images.path}/bg_full.webp', width: 1280);
  // The landscape loading art is drawn with surplus sky above the rooster;
  // trimming it to roughly a phone's landscape aspect means BoxFit.cover has
  // almost nothing left to crop, so the comb never gets cut off.
  _opaque(rawDir, 'loading_horizontal.png',
      '${loading.path}/loading_horizontal.webp',
      width: 1280, aspect: 1280 / 590);
  _opaque(rawDir, 'loading_vertical.png',
      '${loading.path}/loading_vertical.webp',
      width: 828);
  // The launcher icon is composed separately, see tool/bake_icon.dart.
  _opaque(rawDir, 'icon_bg_raw.png', '${icon.path}/icon_bg_raw.png',
      width: 1024);

  stdout.writeln('done');
}

/// Keys out the magenta backdrop, trims to content and lays the result out on
/// a new canvas.
///
/// Pass [canvas] for a square result placed with [heightFactor] / [baseline],
/// or [width] (+ optional [aspect] as width/height) for a tightly cropped
/// result padded to that aspect ratio. Set [flipX] to mirror the source.
void _sprite(
  Directory rawDir,
  String source,
  String target, {
  int? canvas,
  double heightFactor = 1.0,
  double baseline = 1.0,
  int? width,
  double? aspect,
  bool flipX = false,
}) {
  final src = _read(rawDir, source);
  if (src == null) return;

  final keyed = _chromaKey(flipX ? img.flipHorizontal(src) : src);
  final box = _contentBounds(keyed);
  if (box == null) {
    stderr.writeln('$source: nothing left after keying, skipped');
    return;
  }
  final cropped = img.copyCrop(
    keyed,
    x: box.left,
    y: box.top,
    width: box.width,
    height: box.height,
  );

  img.Image out;
  if (canvas != null) {
    out = _layoutOnSquare(cropped, canvas, heightFactor, baseline);
  } else {
    final padded = aspect == null ? cropped : _padToAspect(cropped, aspect);
    final w = width ?? padded.width;
    out = w == padded.width
        ? padded
        : img.copyResize(padded, width: w, interpolation: img.Interpolation.cubic);
  }

  File(target).writeAsBytesSync(_encode(out, target));
  stdout.writeln('$target  ${out.width}x${out.height}');
}

/// Resizes and re-encodes artwork that already has an opaque background.
///
/// Pass [aspect] (width/height) to first crop the frame to that shape, taking
/// the excess off the top.
void _opaque(Directory rawDir, String source, String target,
    {required int width, double? aspect}) {
  var src = _read(rawDir, source);
  if (src == null) return;
  if (aspect != null) {
    final h = (src.width / aspect).round();
    if (h < src.height) {
      src = img.copyCrop(src,
          x: 0, y: src.height - h, width: src.width, height: h);
    }
  }
  final out = src.width == width
      ? src
      : img.copyResize(src, width: width, interpolation: img.Interpolation.cubic);
  File(target).writeAsBytesSync(_encode(out, target));
  stdout.writeln('$target  ${out.width}x${out.height}');
}

/// Lossless WebP for game assets; PNG only for the icon backdrop (launcher
/// tooling still wants PNG).
List<int> _encode(img.Image image, String target) {
  if (target.endsWith('.webp')) return img.encodeWebP(image);
  return img.encodePng(image, level: 9);
}

img.Image? _read(Directory rawDir, String name) {
  final file = File('${rawDir.path}/$name');
  if (!file.existsSync()) {
    stderr.writeln('missing source: ${file.path}');
    return null;
  }
  final decoded = img.decodeImage(file.readAsBytesSync());
  if (decoded == null) stderr.writeln('could not decode ${file.path}');
  return decoded?.convert(numChannels: 4);
}

/// Replaces the flat magenta backdrop with transparency.
///
/// The removed region grows out from the image border and from any pixel that
/// is unmistakably the key colour (which catches backdrop trapped inside the
/// silhouette, e.g. between a wing and a tail). Merely magenta-*ish* colours
/// that are only reachable through the sprite survive. Pixels in the soft
/// transition band get a partial alpha plus spill suppression, which kills the
/// pink halo that a plain threshold would leave along the edges.
img.Image _chromaKey(img.Image src) {
  final w = src.width;
  final h = src.height;
  final dist = List<double>.filled(w * h, 0);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = src.getPixel(x, y);
      final dr = p.r - 255.0;
      final dg = p.g - 0.0;
      final db = p.b - 255.0;
      dist[y * w + x] = math.sqrt(dr * dr + dg * dg + db * db);
    }
  }

  // Flood fill the backdrop inwards from the image border.
  final isBackdrop = List<bool>.filled(w * h, false);
  final stack = <int>[];
  void seed(int x, int y) {
    final i = y * w + x;
    if (!isBackdrop[i] && dist[i] < _keyOuter) {
      isBackdrop[i] = true;
      stack.add(i);
    }
  }

  for (var x = 0; x < w; x++) {
    seed(x, 0);
    seed(x, h - 1);
  }
  for (var y = 0; y < h; y++) {
    seed(0, y);
    seed(w - 1, y);
  }
  for (var i = 0; i < dist.length; i++) {
    if (dist[i] < _keyInner) seed(i % w, i ~/ w);
  }
  while (stack.isNotEmpty) {
    final i = stack.removeLast();
    final x = i % w;
    final y = i ~/ w;
    if (x > 0) seed(x - 1, y);
    if (x < w - 1) seed(x + 1, y);
    if (y > 0) seed(x, y - 1);
    if (y < h - 1) seed(x, y + 1);
  }

  final out = img.Image(width: w, height: h, numChannels: 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      final p = src.getPixel(x, y);
      if (!isBackdrop[i]) {
        out.setPixelRgba(x, y, p.r, p.g, p.b, 255);
        continue;
      }
      final d = dist[i];
      if (d <= _keyInner) {
        out.setPixelRgba(x, y, 0, 0, 0, 0);
        continue;
      }
      // Soft edge: ramp alpha and pull the magenta cast out of the colour.
      final t = ((d - _keyInner) / (_keyOuter - _keyInner)).clamp(0.0, 1.0);
      var r = p.r.toDouble();
      var g = p.g.toDouble();
      var b = p.b.toDouble();
      final spill = math.min(r - g, b - g);
      if (spill > 0) {
        r -= spill * (1 - t);
        b -= spill * (1 - t);
      }
      out.setPixelRgba(
        x,
        y,
        r.clamp(0, 255).round(),
        g.clamp(0, 255).round(),
        b.clamp(0, 255).round(),
        (t * 255).round(),
      );
    }
  }
  return out;
}

class _Bounds {
  const _Bounds(this.left, this.top, this.width, this.height);
  final int left;
  final int top;
  final int width;
  final int height;
}

_Bounds? _contentBounds(img.Image src, {int alphaThreshold = 10}) {
  var minX = src.width, minY = src.height, maxX = -1, maxY = -1;
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      if (src.getPixel(x, y).a <= alphaThreshold) continue;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
  }
  if (maxX < 0) return null;
  return _Bounds(minX, minY, maxX - minX + 1, maxY - minY + 1);
}

/// Scales [content] to [heightFactor] of a [size]x[size] canvas and drops it in
/// horizontally centred with its bottom edge at [baseline].
img.Image _layoutOnSquare(
    img.Image content, int size, double heightFactor, double baseline) {
  var targetH = (size * heightFactor).round();
  var targetW = (content.width * targetH / content.height).round();
  final maxW = (size * 0.99).round();
  if (targetW > maxW) {
    targetW = maxW;
    targetH = (content.height * targetW / content.width).round();
  }
  final scaled = img.copyResize(
    content,
    width: targetW,
    height: targetH,
    interpolation: img.Interpolation.cubic,
  );
  final out = img.Image(width: size, height: size, numChannels: 4);
  // Transparent canvas — Image() starts zeroed, which is what we want.
  final dstX = ((size - targetW) / 2).round();
  final dstY = (size * baseline).round() - targetH;
  img.compositeImage(out, scaled, dstX: dstX, dstY: math.max(0, dstY));
  return out;
}

/// Pads [content] with transparency until it matches [aspect] (width/height).
img.Image _padToAspect(img.Image content, double aspect) {
  var w = content.width;
  var h = content.height;
  if (w / h > aspect) {
    h = (w / aspect).round();
  } else {
    w = (h * aspect).round();
  }
  final out = img.Image(width: w, height: h, numChannels: 4);
  img.compositeImage(
    out,
    content,
    dstX: ((w - content.width) / 2).round(),
    dstY: ((h - content.height) / 2).round(),
  );
  return out;
}
