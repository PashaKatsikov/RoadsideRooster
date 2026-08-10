// Synthesises the game's soundtrack and sound effects from scratch and writes
// them out as 16-bit mono PCM WAV files.
//
// Everything here is generated procedurally, so the audio is original to this
// project and there is nothing to license or attribute.
//
// Usage: dart run tool/bake_audio.dart

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const int kSampleRate = 22050;

void main() {
  Directory('assets/sounds').createSync(recursive: true);

  _write('assets/sounds/music.wav', _music());
  _write('assets/sounds/rooster_jump.wav', _roosterJump());
  _write('assets/sounds/rooster_dead.wav', _roosterDead());
  _write('assets/sounds/car_stop.wav', _carStop());
  _write('assets/sounds/car_pass_01.wav', _carPass(seed: 11, duration: 1.1));
  _write('assets/sounds/car_pass_02.wav', _carPass(seed: 29, duration: 1.5));

  stdout.writeln('done');
}

// --- Soundtrack ---------------------------------------------------------

/// A seamless 16 second chiptune loop in A minor at 120 BPM: square bass,
/// off-beat triangle chord stabs, a pentatonic pulse lead and a noise kit.
Float64List _music() {
  const bpm = 120.0;
  const beat = 60 / bpm; // 0.5s
  const step = beat / 2; // eighth note
  const steps = 64; // 8 bars
  final track = Float64List((steps * step * kSampleRate).round());

  // One chord per bar: Am F C G, twice.
  const chords = <List<int>>[
    [57, 60, 64], // Am
    [53, 57, 60], // F
    [48, 52, 55], // C
    [55, 59, 62], // G
    [57, 60, 64],
    [53, 57, 60],
    [48, 52, 55],
    [55, 59, 62],
  ];
  const roots = [45, 41, 36, 43, 45, 41, 36, 43];

  // -1 marks a rest. Four 16-step phrases over the 8 bars.
  const lead = <int>[
    69, -1, 72, 74, -1, 72, 69, -1, 76, -1, 74, 72, -1, 69, -1, -1, //
    72, -1, 74, 76, -1, 79, 76, -1, 74, -1, 72, 69, -1, 67, -1, -1, //
    81, -1, 79, 76, -1, 74, 76, -1, 79, -1, 81, 84, -1, 81, -1, -1, //
    79, -1, 76, 74, -1, 72, 69, -1, 67, -1, 69, 72, -1, 69, -1, -1, //
  ];

  void add(int startSample, Float64List voice, double gain) {
    for (var i = 0; i < voice.length; i++) {
      // Wrap so notes that ring past the end feed back into the loop start,
      // which keeps the seam inaudible.
      final j = (startSample + i) % track.length;
      track[j] += voice[i] * gain;
    }
  }

  for (var s = 0; s < steps; s++) {
    final at = (s * step * kSampleRate).round();
    final bar = s ~/ 8;
    final beatInBar = (s % 8) / 2; // 0, 0.5, 1, 1.5, 2 ...

    // Bass: eighth notes alternating root and octave.
    final bassNote = roots[bar] + (s.isEven ? 0 : 12);
    add(at, _pulse(_hz(bassNote), step * 0.95, duty: 0.5, decay: 5.5), 0.30);

    // Chord stabs on the off beats.
    if (s % 4 == 2) {
      for (final n in chords[bar]) {
        add(at, _triangle(_hz(n + 12), step * 1.6, decay: 3.0), 0.075);
      }
    }

    // Lead line.
    final note = lead[s % lead.length];
    if (note > 0) {
      add(at, _pulse(_hz(note), step * 1.5, duty: 0.25, decay: 4.0), 0.16);
    }

    // Kit.
    if (beatInBar == 0 || beatInBar == 2) add(at, _kick(), 0.55);
    if (beatInBar == 1 || beatInBar == 3) add(at, _snare(), 0.24);
    add(at, _hat(open: s % 4 == 3), s.isEven ? 0.10 : 0.06);
  }

  _lowpass(track, 4600);
  _softClip(track, 0.85);
  _normalize(track, 0.72);
  return track;
}

// --- Sound effects ------------------------------------------------------

/// A short two-note upward cluck for the hop.
Float64List _roosterJump() {
  final out = _silence(0.30);
  // Bright chirp that bends up, plus a breathy transient.
  _mix(out, 0, _bend(880, 1500, 0.10, duty: 0.35, decay: 12), 0.34);
  _mix(out, (0.085 * kSampleRate).round(),
      _bend(1240, 2050, 0.13, duty: 0.28, decay: 9), 0.30);
  _mix(out, 0, _noiseBurst(0.05, decay: 40, seed: 5), 0.10);
  _lowpass(out, 6000);
  _normalize(out, 0.80);
  return out;
}

/// A startled squawk followed by a soft thud.
Float64List _roosterDead() {
  final out = _silence(0.85);
  // Descending squawk with a rough, buzzy timbre.
  _mix(out, 0, _bend(1500, 380, 0.34, duty: 0.18, decay: 3.2), 0.36);
  _mix(out, (0.02 * kSampleRate).round(),
      _bend(760, 190, 0.30, duty: 0.42, decay: 3.6), 0.22);
  // Feather-flutter noise.
  _mix(out, (0.05 * kSampleRate).round(),
      _bandNoise(0.35, fromHz: 2600, toHz: 700, q: 1.1, seed: 17), 0.24);
  // Body hitting the asphalt.
  final thudAt = (0.30 * kSampleRate).round();
  _mix(out, thudAt, _bend(150, 46, 0.34, duty: 0.5, decay: 9, sine: true), 0.55);
  _mix(out, thudAt, _noiseBurst(0.16, decay: 22, seed: 23), 0.20);
  _lowpass(out, 5200);
  _softClip(out, 0.9);
  _normalize(out, 0.86);
  return out;
}

/// Tyres skidding to a halt at the barrier.
Float64List _carStop() {
  final out = _silence(0.75);
  // Resonant screech that slides down as the car slows.
  _mix(out, 0, _bandNoise(0.55, fromHz: 2100, toHz: 900, q: 7.5, seed: 3), 0.60);
  _mix(out, 0, _bandNoise(0.55, fromHz: 3200, toHz: 1400, q: 9.0, seed: 8), 0.30);
  // Engine rumble underneath.
  _mix(out, 0, _bend(120, 78, 0.6, duty: 0.5, decay: 2.4, sine: true), 0.20);
  // Final settle.
  _mix(out, (0.52 * kSampleRate).round(), _noiseBurst(0.18, decay: 16, seed: 41),
      0.14);
  // Fade the screech in and out so it does not click.
  _fadeIn(out, 0.04);
  _fadeOut(out, 0.12);
  _lowpass(out, 7000);
  _normalize(out, 0.72);
  return out;
}

/// A car rushing past: band-limited noise sweeping through a doppler-ish bell.
Float64List _carPass({required int seed, required double duration}) {
  final out = _silence(duration);
  _mix(out, 0,
      _bandNoise(duration, fromHz: 520, toHz: 1500, q: 1.5, seed: seed), 0.55);
  _mix(out, 0,
      _bandNoise(duration, fromHz: 1600, toHz: 700, q: 2.2, seed: seed + 7),
      0.30);
  // Low engine tone that rises then falls away with the car.
  final n = out.length;
  final rng = math.Random(seed + 3);
  final base = 95 + rng.nextDouble() * 25;
  var phase = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / n;
    final f = base * (1 + 0.35 * math.sin(t * math.pi));
    phase += 2 * math.pi * f / kSampleRate;
    out[i] += 0.22 * math.sin(phase) * _bell(t);
  }
  // Amplitude bell: quiet, approaching, loudest at the middle, gone.
  for (var i = 0; i < n; i++) {
    out[i] *= _bell(i / n);
  }
  _lowpass(out, 5000);
  _normalize(out, 0.55);
  return out;
}

/// Smooth approach/recede curve, zero at both ends.
double _bell(double t) => math.pow(math.sin(t * math.pi), 1.7).toDouble();

// --- Oscillators & voices ----------------------------------------------

double _hz(int midi) => 440 * math.pow(2, (midi - 69) / 12).toDouble();

Float64List _silence(double seconds) =>
    Float64List((seconds * kSampleRate).round());

/// Band-limited-ish pulse wave with an exponential decay envelope.
Float64List _pulse(double hz, double seconds,
    {double duty = 0.5, double decay = 4}) {
  final out = _silence(seconds);
  for (var i = 0; i < out.length; i++) {
    final t = i / kSampleRate;
    final phase = (hz * t) % 1.0;
    // Soften the square edges a touch so it is not painfully harsh.
    final raw = phase < duty ? 1.0 : -1.0;
    out[i] = raw * math.exp(-decay * t);
  }
  _lowpass(out, math.min(7000.0, hz * 9));
  _fadeIn(out, 0.004);
  return out;
}

Float64List _triangle(double hz, double seconds, {double decay = 4}) {
  final out = _silence(seconds);
  for (var i = 0; i < out.length; i++) {
    final t = i / kSampleRate;
    final phase = (hz * t) % 1.0;
    out[i] = (4 * (phase < 0.5 ? phase : 1 - phase) - 1) * math.exp(-decay * t);
  }
  _fadeIn(out, 0.004);
  return out;
}

/// A pulse (or sine) whose pitch glides from [fromHz] to [toHz].
Float64List _bend(double fromHz, double toHz, double seconds,
    {double duty = 0.5, double decay = 4, bool sine = false}) {
  final out = _silence(seconds);
  var phase = 0.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / kSampleRate;
    final p = seconds == 0 ? 0.0 : t / seconds;
    final f = fromHz * math.pow(toHz / fromHz, p);
    phase += f / kSampleRate;
    final wrapped = phase % 1.0;
    final raw = sine
        ? math.sin(2 * math.pi * wrapped)
        : (wrapped < duty ? 1.0 : -1.0);
    out[i] = raw * math.exp(-decay * t);
  }
  _fadeIn(out, 0.004);
  _fadeOut(out, 0.01);
  return out;
}

Float64List _noiseBurst(double seconds, {double decay = 20, int seed = 1}) {
  final rng = math.Random(seed);
  final out = _silence(seconds);
  for (var i = 0; i < out.length; i++) {
    final t = i / kSampleRate;
    out[i] = (rng.nextDouble() * 2 - 1) * math.exp(-decay * t);
  }
  return out;
}

/// White noise pushed through a band-pass filter that sweeps between two
/// frequencies — the building block for screeches and whooshes.
Float64List _bandNoise(double seconds,
    {required double fromHz,
    required double toHz,
    double q = 4,
    int seed = 1}) {
  final rng = math.Random(seed);
  final out = _silence(seconds);
  final filter = _Biquad();
  for (var i = 0; i < out.length; i++) {
    final p = out.length <= 1 ? 0.0 : i / (out.length - 1);
    final f = fromHz * math.pow(toHz / fromHz, p);
    filter.bandPass(f.toDouble(), q);
    out[i] = filter.process(rng.nextDouble() * 2 - 1);
  }
  return out;
}

Float64List _kick() {
  final out = _bend(165, 44, 0.20, duty: 0.5, decay: 16, sine: true);
  _mix(out, 0, _noiseBurst(0.02, decay: 90, seed: 2), 0.25);
  return out;
}

Float64List _snare() {
  final out = _silence(0.16);
  _mix(out, 0, _bandNoise(0.16, fromHz: 2400, toHz: 1300, q: 1.0, seed: 13),
      1.0);
  for (var i = 0; i < out.length; i++) {
    out[i] *= math.exp(-26 * i / kSampleRate);
  }
  _mix(out, 0, _bend(320, 180, 0.07, duty: 0.5, decay: 30, sine: true), 0.35);
  return out;
}

Float64List _hat({bool open = false}) {
  final len = open ? 0.10 : 0.045;
  final out = _bandNoise(len, fromHz: 7800, toHz: 6200, q: 0.8, seed: 31);
  for (var i = 0; i < out.length; i++) {
    out[i] *= math.exp(-(open ? 34 : 70) * i / kSampleRate);
  }
  return out;
}

// --- DSP helpers -------------------------------------------------------

/// Direct-form biquad whose coefficients can be retuned every sample.
class _Biquad {
  double _b0 = 1, _b1 = 0, _b2 = 0, _a1 = 0, _a2 = 0;
  double _x1 = 0, _x2 = 0, _y1 = 0, _y2 = 0;

  void bandPass(double hz, double q) {
    final w0 = 2 * math.pi * hz.clamp(20.0, kSampleRate / 2 - 100) / kSampleRate;
    final alpha = math.sin(w0) / (2 * q);
    final a0 = 1 + alpha;
    _b0 = q * alpha / a0;
    _b1 = 0;
    _b2 = -q * alpha / a0;
    _a1 = -2 * math.cos(w0) / a0;
    _a2 = (1 - alpha) / a0;
  }

  double process(double x) {
    final y = _b0 * x + _b1 * _x1 + _b2 * _x2 - _a1 * _y1 - _a2 * _y2;
    _x2 = _x1;
    _x1 = x;
    _y2 = _y1;
    _y1 = y;
    return y;
  }
}

void _mix(Float64List dst, int at, Float64List src, double gain) {
  for (var i = 0; i < src.length; i++) {
    final j = at + i;
    if (j < 0 || j >= dst.length) continue;
    dst[j] += src[i] * gain;
  }
}

/// One-pole low-pass, applied in place.
void _lowpass(Float64List buf, double cutoffHz) {
  final rc = 1 / (2 * math.pi * cutoffHz);
  final dt = 1 / kSampleRate;
  final a = dt / (rc + dt);
  var y = 0.0;
  for (var i = 0; i < buf.length; i++) {
    y += a * (buf[i] - y);
    buf[i] = y;
  }
}

void _softClip(Float64List buf, double drive) {
  for (var i = 0; i < buf.length; i++) {
    buf[i] = _tanh(buf[i] * drive) / _tanh(drive);
  }
}

double _tanh(double x) {
  if (x > 12) return 1;
  if (x < -12) return -1;
  final e = math.exp(2 * x);
  return (e - 1) / (e + 1);
}

void _fadeIn(Float64List buf, double seconds) {
  final n = math.min(buf.length, (seconds * kSampleRate).round());
  for (var i = 0; i < n; i++) {
    buf[i] *= i / n;
  }
}

void _fadeOut(Float64List buf, double seconds) {
  final n = math.min(buf.length, (seconds * kSampleRate).round());
  for (var i = 0; i < n; i++) {
    buf[buf.length - 1 - i] *= i / n;
  }
}

void _normalize(Float64List buf, double peak) {
  var max = 0.0;
  for (final v in buf) {
    final a = v.abs();
    if (a > max) max = a;
  }
  if (max == 0) return;
  final g = peak / max;
  for (var i = 0; i < buf.length; i++) {
    buf[i] *= g;
  }
}

// --- WAV output --------------------------------------------------------

void _write(String path, Float64List samples) {
  const channels = 1;
  const bitsPerSample = 16;
  final dataBytes = samples.length * 2;
  final out = BytesBuilder();

  void ascii(String s) => out.add(s.codeUnits);
  void u32(int v) => out.add(Uint8List(4)..buffer.asByteData().setUint32(0, v, Endian.little));
  void u16(int v) => out.add(Uint8List(2)..buffer.asByteData().setUint16(0, v, Endian.little));

  ascii('RIFF');
  u32(36 + dataBytes);
  ascii('WAVE');
  ascii('fmt ');
  u32(16);
  u16(1); // PCM
  u16(channels);
  u32(kSampleRate);
  u32(kSampleRate * channels * bitsPerSample ~/ 8); // byte rate
  u16(channels * bitsPerSample ~/ 8); // block align
  u16(bitsPerSample);
  ascii('data');
  u32(dataBytes);

  final pcm = Uint8List(dataBytes);
  final view = pcm.buffer.asByteData();
  for (var i = 0; i < samples.length; i++) {
    final v = (samples[i].clamp(-1.0, 1.0) * 32767).round();
    view.setInt16(i * 2, v, Endian.little);
  }
  out.add(pcm);

  File(path).writeAsBytesSync(out.takeBytes());
  final kb = (dataBytes / 1024).round();
  stdout.writeln('$path  ${(samples.length / kSampleRate).toStringAsFixed(2)}s  ${kb}KB');
}
