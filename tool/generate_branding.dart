// Draws the images the README shows and writes them to assets/branding.
//
//   flutter test tool/generate_branding.dart
//
// A test file only because drawing needs Flutter's canvas; it asserts
// nothing beyond the files being written. The same arrangement as
// tool/generate_launcher_icons.dart, and for the same reason: an image in
// the repo should be reproducible from something a diff can show, not
// pixels someone once exported.
//
// None of this ships in the app. The README is read on github.com, and
// `test/pubspec_assets_test.dart` keeps the folder out of `flutter:
// assets:` so it cannot quietly start travelling in every build.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The icon's own teal, so the README and the launcher agree.
///
/// Flat, not a gradient. A gradient was drawn first and looked a little
/// richer, but a smooth ramp across 1280x640 gives PNG nothing to repeat:
/// the same image weighed 290 KB against 55 KB flat, for a header that
/// loads on every visit to the repository page. Flat also matches the
/// icon exactly, which a gradient could only approximate.
const _teal = Color(0xFF014B54);

/// The app's accent, for the one thing on the flow strip that is this
/// app rather than someone else's.
const _accent = Color(0xFF00696B);

const _white = Color(0xFFFFFFFF);

/// Roboto, which is what the app itself renders in: Flutter's default on
/// both platforms. Taken from the SDK rather than committed, so it is the
/// version the app uses, on whichever machine runs this.
///
/// `flutter test` sets FLUTTER_ROOT; a bare `dart test` does not, and this
/// file needs the Flutter canvas anyway.
Future<void> _loadRoboto() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) {
    fail('FLUTTER_ROOT is not set - run this with `flutter test`.');
  }
  final fonts = Directory('$root/bin/cache/artifacts/material_fonts');
  if (!fonts.existsSync()) {
    fail('No Roboto under ${fonts.path} - is the SDK cache populated?');
  }
  for (final weight in const ['Regular', 'Medium', 'Bold']) {
    final loader = FontLoader('Roboto');
    loader.addFont(
      File(
        '${fonts.path}/Roboto-$weight.ttf',
      ).readAsBytes().then((bytes) => bytes.buffer.asByteData()),
    );
    await loader.load();
  }
}

Future<ui.Image> _motif() async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(
    File('assets/icon/motif.png').readAsBytesSync(),
  );
  final codec = await ui.instantiateImageCodecWithSize(buffer);
  return (await codec.getNextFrame()).image;
}

TextPainter _text(
  String value, {
  required double size,
  required Color color,
  FontWeight weight = FontWeight.w400,
  double spacing = 0,
  TextAlign align = TextAlign.left,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: value,
      style: TextStyle(
        fontFamily: 'Roboto',
        fontSize: size,
        height: 1.25,
        color: color,
        fontWeight: weight,
        letterSpacing: spacing,
      ),
    ),
    textAlign: align,
    textDirection: TextDirection.ltr,
  )..layout();
  // Centring applies within the painter's own width, and after a bare
  // layout() that is the longest line - so the shorter ones would stay
  // where they are. Laying out again at that width is what makes the
  // alignment do anything.
  if (align == TextAlign.center) painter.layout(minWidth: painter.width);
  return painter;
}

Future<void> _write(String path, ui.Picture picture, int w, int h) async {
  final image = await picture.toImage(w, h);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

/// The README's header.
///
/// 1280x640 because GitHub also uses this ratio for the link preview, so
/// one image does both jobs. The motif sits left at the size it survives
/// at - the README is read on a phone as often as not.
Future<void> _hero(ui.Image motif) async {
  const w = 1280.0;
  const h = 640.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);

  canvas.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..color = _teal);

  const motifSpan = 300.0;
  final motifHeight = motifSpan * motif.height / motif.width;
  canvas.drawImageRect(
    motif,
    Rect.fromLTWH(0, 0, motif.width.toDouble(), motif.height.toDouble()),
    Rect.fromLTWH(104, (h - motifHeight) / 2, motifSpan, motifHeight),
    Paint()
      ..filterQuality = FilterQuality.high
      ..colorFilter = const ColorFilter.mode(_white, BlendMode.srcIn),
  );

  const textLeft = 480.0;
  final title = _text(
    'SSI Connect',
    size: 92,
    color: _white,
    weight: FontWeight.w700,
    spacing: -1.5,
  );
  final claim = _text(
    'Tauchgänge von der Garmin-Uhr\nins SSI-Logbuch',
    size: 38,
    color: _white.withValues(alpha: 0.92),
  );
  final foot = _text(
    'Flutter · Android & iOS · für Tablets gedacht',
    size: 25,
    color: _white.withValues(alpha: 0.62),
  );

  final block = title.height + 28 + claim.height + 36 + foot.height;
  var y = (h - block) / 2;
  title.paint(canvas, Offset(textLeft, y));
  y += title.height + 28;
  claim.paint(canvas, Offset(textLeft, y));
  y += claim.height + 36;
  // A rule rather than more words: the line below is the technical
  // footnote, not part of the claim above it.
  canvas.drawRect(
    Rect.fromLTWH(textLeft, y - 20, 72, 3),
    Paint()..color = _white.withValues(alpha: 0.35),
  );
  foot.paint(canvas, Offset(textLeft, y));

  await _write(
    'assets/branding/logo-hero.png',
    recorder.endRecording(),
    1280,
    640,
  );
}

/// The four stations a dive passes, which the opening paragraphs describe
/// in prose and nothing showed.
///
/// Only the middle one is this app; the other three belong to Garmin and
/// SSI. That is the whole point of the picture, so it is the only one
/// drawn in the accent colour.
Future<void> _flow() async {
  const w = 1280.0;
  const h = 300.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()..color = const Color(0xFFF2F7F7),
  );

  const stations = [
    ('Garmin-Uhr', 'zeichnet den\nTauchgang auf'),
    ('Garmin Connect', 'oder eine\nFIT-Datei'),
    ('SSI Connect', 'prüfen, Tauchplatz\nzuordnen, QR zeigen'),
    ('SSI-App', 'scannt den Code\nins Logbuch'),
  ];

  const cardWidth = 260.0;
  const cardHeight = 150.0;
  const gap = (w - 2 * 48 - 4 * cardWidth) / 3;
  final top = (h - cardHeight) / 2 - 8;

  for (var i = 0; i < stations.length; i++) {
    final left = 48 + i * (cardWidth + gap);
    final mine = stations[i].$1 == 'SSI Connect';
    final rect = Rect.fromLTWH(left, top, cardWidth, cardHeight);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(18)),
      Paint()..color = mine ? _accent : _white,
    );
    if (!mine) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(18)),
        Paint()
          ..color = const Color(0xFFCBDEDE)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    final name = _text(
      stations[i].$1,
      size: 27,
      color: mine ? _white : const Color(0xFF123935),
      weight: FontWeight.w500,
    );
    final what = _text(
      stations[i].$2,
      size: 19,
      color: mine
          ? _white.withValues(alpha: 0.85)
          : const Color(0xFF123935).withValues(alpha: 0.65),
      align: TextAlign.center,
    );
    final block = name.height + 12 + what.height;
    var y = top + (cardHeight - block) / 2;
    name.paint(canvas, Offset(left + (cardWidth - name.width) / 2, y));
    y += name.height + 12;
    what.paint(canvas, Offset(left + (cardWidth - what.width) / 2, y));

    if (i < stations.length - 1) {
      final x = left + cardWidth + gap / 2;
      final arrow = Paint()
        ..color = const Color(0xFF9FBFBF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final mid = top + cardHeight / 2;
      canvas.drawLine(Offset(x - 13, mid), Offset(x + 11, mid), arrow);
      canvas.drawPath(
        Path()
          ..moveTo(x + 3, mid - 8)
          ..lineTo(x + 12, mid)
          ..lineTo(x + 3, mid + 8),
        arrow,
      );
    }
  }

  await _write('assets/branding/flow.png', recorder.endRecording(), 1280, 300);
}

void main() {
  testWidgets('write branding assets', (tester) async {
    await tester.runAsync(() async {
      await _loadRoboto();
      final motif = await _motif();
      await _hero(motif);
      await _flow();
    });
  });
}
