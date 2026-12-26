// Composes the launcher icon from `assets/icon/motif.png` and writes the
// three PNGs `flutter_launcher_icons` consumes.
//
//   flutter test tool/generate_launcher_icons.dart
//   dart run flutter_launcher_icons
//
// It is a test file only because drawing needs Flutter's canvas; it asserts
// nothing beyond the files being written.
//
// The art used to be drawn here in shapes. It no longer is: the motif is
// a drawing, and redrawing it from beziers produced something close but
// never it. What is kept here instead is everything the two platforms
// demand of it - the size, the position, the safe zone, the tint - so the
// drawing itself stays the only thing that has to be art.
//
// `motif.png` is that drawing with the page it came on removed: white art
// on transparency, trimmed to the ink, with the flat colour thresholded so
// no JPEG fringe survives along an edge.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Adaptive icons are authored on a 108x108 canvas of which only the
/// central circle of diameter 72 (66%) is guaranteed to survive whatever
/// mask a launcher applies.
const _canvas = 108.0;
const _safeDiameter = 72.0;

/// Rendered size. 1024 is what the iOS App Store asset needs; every
/// Android density is downscaled from it.
const _pixels = 1024;

/// The teal the drawing came with. Within a shade of the app's own deep
/// teal (`AppColors` darkens its accent to 0xFF00494B) and kept as drawn,
/// because the drawing is the reference.
const _background = Color(0xFF014B54);

/// How much of the 108 canvas the motif spans on the full-bleed icon.
///
/// iOS and pre-adaptive Android mask with a squircle that keeps almost
/// everything, so here the motif sits as the drawing has it.
const _fullBleedSpan = 70.0;

Future<ui.Image> _motif() async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(
    File('assets/icon/motif.png').readAsBytesSync(),
  );
  final codec = await ui.instantiateImageCodecWithSize(buffer);
  return (await codec.getNextFrame()).image;
}

/// Draws [motif] centred, [span] units wide on the 108 canvas, tinted.
void _paintArt(
  Canvas canvas,
  ui.Image motif, {
  required double span,
  required Color ink,
}) {
  final height = span * motif.height / motif.width;
  canvas.drawImageRect(
    motif,
    Rect.fromLTWH(0, 0, motif.width.toDouble(), motif.height.toDouble()),
    Rect.fromCenter(
      center: const Offset(_canvas / 2, _canvas / 2),
      width: span,
      height: height,
    ),
    Paint()
      ..filterQuality = FilterQuality.high
      // The motif is white; this is what makes the monochrome layer black
      // without a second drawing of it.
      ..colorFilter = ColorFilter.mode(ink, BlendMode.srcIn),
  );
}

Future<void> _write(
  String path,
  ui.Image motif, {
  required bool withBackground,
  required double span,
  required Color ink,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(_pixels / _canvas);
  if (withBackground) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, _canvas, _canvas),
      Paint()..color = _background,
    );
  }
  _paintArt(canvas, motif, span: span, ink: ink);

  final image = await recorder.endRecording().toImage(_pixels, _pixels);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('write launcher icon assets', (tester) async {
    await tester.runAsync(() async {
      final motif = await _motif();

      // What fits inside the guaranteed circle is not the motif's width
      // but its diagonal: its corners are where the three finder patterns
      // sit, and a round mask would take them off. Hence the shrink - the
      // price of keeping the whole drawing on every launcher.
      final diagonal = _diagonalSpan(
        motif.width.toDouble(),
        motif.height.toDouble(),
      );
      final safeSpan = _safeDiameter * 0.96 / diagonal;

      // Full bleed, for iOS and pre-adaptive Android. No rounded corners
      // of its own: both platforms apply their own mask, and a shape that
      // brings one along gets rounded twice, with dark slivers left in the
      // corners.
      await _write(
        'assets/icon/icon.png',
        motif,
        withBackground: true,
        span: _fullBleedSpan,
        ink: Colors.white,
      );
      // Adaptive foreground: art only, on the same 108 canvas, so it must
      // be configured with an inset of 0.
      await _write(
        'assets/icon/icon_foreground.png',
        motif,
        withBackground: false,
        span: safeSpan,
        ink: Colors.white,
      );
      // Themed icons (Android 13+): one flat shape the system tints.
      // Nothing is lost by flattening it - the drawing is one colour
      // anyway, and no two shapes touch.
      await _write(
        'assets/icon/icon_monochrome.png',
        motif,
        withBackground: false,
        span: safeSpan,
        ink: const Color(0xFF000000),
      );
    });
  });
}

/// The motif's diagonal, in units of its width - what has to fit inside
/// the circle for nothing to be clipped.
double _diagonalSpan(double width, double height) {
  final ratio = height / width;
  return math.sqrt(1 + ratio * ratio);
}
