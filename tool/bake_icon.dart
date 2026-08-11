// Composes the launcher icon from the sunburst backdrop and the in-game rooster.
//
// Android 8+ masks launcher icons to a circle/squircle, so the icon is baked in
// three pieces: a full-bleed background, a transparent foreground holding only
// the rooster, and a flattened square icon for iOS and pre-Oreo launchers. The
// rooster is scaled to sit well inside the mask's safe zone, which is why it
// looks smaller here than it does in the game.
//
// Usage: dart run tool/bake_icon.dart

import 'dart:io';

import 'package:image/image.dart' as img;

/// Output edge length of every baked icon layer.
const int _size = 1024;

/// Box the rooster is fitted into, as a fraction of the canvas.
///
/// An adaptive layer is 108dp wide and only its central 72dp (67%) is guaranteed
/// to survive the launcher's mask. pubspec pins `adaptive_icon_foreground_inset`
/// to 0 so this file is the only thing deciding the size: the rooster's box is
/// kept well inside that 67% and, because the silhouette leaves its corners
/// empty, it clears even a circular mask. The flat square icon needs its own,
/// smaller box: it is never masked, so the artwork has to look framed.
const double _foregroundBox = 0.54;
const double _flatBoxWidth = 0.80;
const double _flatBoxHeight = 0.72;

/// Where the rooster's body sits vertically, as a fraction of the canvas. The
/// foreground is centred (the mask is), the flat icon sits a little high so the
/// road painted along the bottom of the artwork stays visible under the feet.
const double _foregroundCenterY = 0.50;
const double _flatCenterY = 0.46;

void main() {
  final bgFile = File('assets/icon/icon_bg_raw.png');
  final poseFile = File('assets/images/rooster_jump.webp');
  for (final f in [bgFile, poseFile]) {
    if (!f.existsSync()) {
      stderr.writeln('missing source: ${f.path}');
      exitCode = 66;
      return;
    }
  }

  final background = img.copyResize(
    _read(bgFile),
    width: _size,
    height: _size,
    interpolation: img.Interpolation.cubic,
  );
  final rooster = _trim(_read(poseFile));

  // Adaptive background: the artwork alone, edge to edge.
  _write('assets/icon/app_icon_background.png', background);

  // Adaptive foreground: rooster only, on transparency.
  final foreground = img.Image(width: _size, height: _size, numChannels: 4);
  _placeRooster(foreground, rooster, _foregroundBox, _foregroundBox,
      _foregroundCenterY);
  _write('assets/icon/app_icon_foreground.png', foreground);

  // Flat square icon: both layers, used by iOS and legacy Android launchers.
  final flat = background.clone();
  _placeRooster(flat, rooster, _flatBoxWidth, _flatBoxHeight, _flatCenterY);
  _write('assets/icon/app_icon.png', flat);

  // The native splash shows the icon at a third of the screen, so a half-size
  // copy keeps it sharp without shipping density variants of a 1024px source.
  _write(
    'assets/icon/splash.png',
    img.copyResize(flat,
        width: 512, height: 512, interpolation: img.Interpolation.cubic),
  );
}

/// Fits [rooster] inside a [boxWidth] x [boxHeight] fraction of the canvas and
/// drops it in horizontally centred around [centerY], behind a soft shadow that
/// lifts it off the bright backdrop.
void _placeRooster(
  img.Image canvas,
  img.Image rooster,
  double boxWidth,
  double boxHeight,
  double centerY,
) {
  var h = (_size * boxHeight).round();
  var w = (rooster.width * h / rooster.height).round();
  final maxW = (_size * boxWidth).round();
  if (w > maxW) {
    w = maxW;
    h = (rooster.height * w / rooster.width).round();
  }
  final scaled = img.copyResize(rooster,
      width: w, height: h, interpolation: img.Interpolation.cubic);

  final dstX = ((_size - w) / 2).round();
  final dstY = (_size * centerY).round() - (h / 2).round();

  // The sprite is trimmed to its content, so the shadow needs room around it —
  // blurring inside the sprite's own bounds would clip to a visible rectangle.
  final radius = (w * 0.045).round();
  final pad = radius * 3;
  final shadow = img.gaussianBlur(_silhouette(scaled, pad), radius: radius);
  img.compositeImage(canvas, shadow,
      dstX: dstX - pad, dstY: dstY - pad + (_size * 0.012).round());
  img.compositeImage(canvas, scaled, dstX: dstX, dstY: dstY);
}

/// A black copy of [src] at reduced opacity on a canvas grown by [pad] on every
/// side, ready to be blurred into a shadow.
img.Image _silhouette(img.Image src, int pad) {
  final out = img.Image(
    width: src.width + pad * 2,
    height: src.height + pad * 2,
    numChannels: 4,
  );
  for (var y = 0; y < src.height; y++) {
    for (var x = 0; x < src.width; x++) {
      final a = src.getPixel(x, y).a;
      if (a > 0) out.setPixelRgba(x + pad, y + pad, 0, 0, 0, (a * 0.34).round());
    }
  }
  return out;
}

/// Crops away the transparent padding around a sprite.
img.Image _trim(img.Image src, {int alphaThreshold = 10}) {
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
  if (maxX < 0) return src;
  return img.copyCrop(src,
      x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1);
}

img.Image _read(File file) =>
    img.decodeImage(file.readAsBytesSync())!.convert(numChannels: 4);

void _write(String path, img.Image image) {
  File(path).writeAsBytesSync(img.encodePng(image, level: 9));
  stdout.writeln('$path  ${image.width}x${image.height}');
}
