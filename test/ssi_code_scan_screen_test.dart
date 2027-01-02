import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssi_connect/l10n/app_strings.dart';
import 'package:ssi_connect/ssi/dive_site.dart';
import 'package:ssi_connect/ssi/ssi_buddy_code.dart';
import 'package:ssi_connect/ssi/ssi_center_code.dart';
import 'package:ssi_connect/ui/ssi_scan_screen.dart';

/// The scanner's `parse`, pulled out of the built widget.
///
/// Reading the function rather than driving the camera: a widget test has no
/// camera, and what is worth nailing down here is the three-way decision,
/// not the plugin.
Future<Object? Function(String)> _parseOf(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(
      locale: Locale('de'),
      localizationsDelegates: [
        AppStrings.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppStrings.supportedLocales,
      home: SsiCodeScanScreen(),
    ),
  );
  await tester.pumpAndSettle();
  return tester
      .widget<QrScanScreen<Object>>(find.byType(QrScanScreen<Object>))
      .parse;
}

void main() {
  group('SsiCodeScanScreen', () {
    testWidgets('tells the three kinds of code apart', (tester) async {
      final parse = await _parseOf(tester);

      expect(
        parse('buddy;1000003;firstName:Antonia;lastName:Mustermeister'),
        isA<SsiBuddyCode>(),
      );
      expect(
        parse('center;221179;name:Nero-Sport Diving Center, Zakynthos'),
        isA<SsiCenterCode>(),
      );
      expect(
        parse('divesite;303948;name:Blue Hole;lat:36.0166;lon:14.2798'),
        isA<DiveSite>(),
      );
    });

    testWidgets('keeps scanning when it sees something else', (tester) async {
      final parse = await _parseOf(tester);

      // Null means "keep looking": the camera sees a stream of frames, and
      // most of what is held in front of it is not one of these codes.
      expect(parse('https://example.org'), isNull);
      expect(parse('dive;noid;depth_m:28.0'), isNull);
      expect(parse(''), isNull);
    });

    testWidgets('the hint names all three', (tester) async {
      await _parseOf(tester);
      final screen = tester.widget<QrScanScreen<Object>>(
        find.byType(QrScanScreen<Object>),
      );
      expect(screen.hint, contains('Buddys'));
      expect(screen.hint, contains('Tauchbasis'));
      expect(screen.hint, contains('Tauchplatzes'));
    });
  });
}
