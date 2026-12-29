import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:ssi_connect/l10n/app_strings.dart';
import 'package:ssi_connect/ssi/dive_site.dart';
import 'package:ssi_connect/ssi/dive_site_repository.dart';
import 'package:ssi_connect/ssi/dive_sites_controller.dart';
import 'package:ssi_connect/ui/dive_site_file_flow.dart';
import 'package:ssi_connect/ui/picked_file.dart';

/// Stands in for the real picker, which has no platform side in a test.
///
/// Extends [FilePickerPlatform] directly rather than mixing anything in:
/// its constructor passes the token the `instance` setter verifies, and
/// every method it does not override already has a default body.
class _FakePicker extends FilePickerPlatform {
  _FakePicker({this.pickResult, this.saveResult, this.throwOnPick = false});

  final PlatformFile? pickResult;
  final Uri? saveResult;
  final bool throwOnPick;

  int cleared = 0;
  Uint8List? savedBytes;
  String? savedName;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    if (throwOnPick) throw Exception('kaputt');
    return pickResult;
  }

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    savedName = fileName;
    savedBytes = bytes;
    return saveResult;
  }

  @override
  Future<void> clearTemporaryFiles() async => cleared++;
}

/// A picked file held in memory.
///
/// `PlatformFile` is an `abstract base class`, so it can be extended here
/// but not implemented - hence `final class` rather than a mock.
final class _FakeFile extends PlatformFile {
  _FakeFile(this.name, this._bytes, {this.reportedSize});

  @override
  final String name;

  final Uint8List? _bytes;

  /// What the platform said the file is, which is what the guard reads.
  /// Null stands for a platform that reported no size at all. Not private,
  /// because Dart has no private named parameters and the lint wants an
  /// initializing formal.
  final int? reportedSize;

  @override
  Uri get uri => Uri.parse('file:///tmp/$name');

  @override
  XFile get xFile => throw UnimplementedError();

  @override
  int? lengthSync() => reportedSize ?? _bytes?.length;

  @override
  Future<int> length() async => _bytes!.length;

  @override
  Future<Uint8List> readAsBytes() async {
    // Null stands for the read failing, which is its own case below.
    if (_bytes == null) throw Exception('nicht lesbar');
    return _bytes;
  }

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(_bytes!);
}

PlatformFile _file(String contents) => _FakeFile(
  'ssi-connect-divesites.txt',
  Uint8List.fromList(utf8.encode(contents)),
);

class _StoredSites extends DiveSiteRepository {
  _StoredSites(this.stored);

  List<DiveSite> stored;

  @override
  Future<List<DiveSite>> loadAll() async => stored;

  @override
  Future<void> saveAll(List<DiveSite> sites) async => stored = sites;
}

/// A screen whose single button runs [onPressed], so the flows can be
/// driven with a real `BuildContext` that has the controller above it.
Future<DiveSitesController> _pump(
  WidgetTester tester,
  List<DiveSite> sites,
  Future<void> Function(BuildContext) onPressed,
) async {
  final controller = DiveSitesController(repository: _StoredSites(sites));
  await controller.loadFromStorage();

  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: controller,
      child: MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: const [
          AppStrings.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppStrings.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => onPressed(context),
              child: const Text('los'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

const _site = DiveSite(
  siteId: '303948',
  name: 'Blue Hole',
  latitude: 36.0166,
  longitude: 14.2798,
  region: 'Gozo',
);

void main() {
  late FilePickerPlatform original;

  setUp(() => original = FilePickerPlatform.instance);
  tearDown(() => FilePickerPlatform.instance = original);

  group('the picker leaves no plain-text copy behind', () {
    testWidgets('after an import', (tester) async {
      // Picking copies the file into the app's cache in plain text. The
      // list says where this person dives, and everything else this app
      // keeps is in the encrypted keystore - so the copy goes.
      final picker = _FakePicker(
        pickResult: _file(
          'ssi-connect divesites v1\n'
          'divesite;303948;name:Blue Hole;lat:36.0166;lon:14.2798\n',
        ),
      );
      FilePickerPlatform.instance = picker;

      final controller = await _pump(tester, const [], importDiveSites);
      await tester.tap(find.text('los'));
      await tester.pumpAndSettle();

      expect(controller.sites.single.siteId, '303948');
      expect(picker.cleared, 1);
    });

    testWidgets('after an export', (tester) async {
      // iOS writes the bytes to a temp file and exports *that*; `saveFile`
      // itself never deletes it.
      final picker = _FakePicker(saveResult: Uri.parse('file:///x.txt'));
      FilePickerPlatform.instance = picker;

      await _pump(tester, const [_site], exportDiveSites);
      await tester.tap(find.text('los'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Speichern'));
      await tester.pumpAndSettle();

      expect(picker.savedName, 'ssi-connect-divesites.txt');
      expect(
        utf8.decode(picker.savedBytes!),
        'ssi-connect divesites v1\n'
        'divesite;303948;name:Blue Hole;lat:36.0166;lon:14.2798;region:Gozo\n',
      );
      expect(picker.cleared, 1);
    });

    testWidgets('even when reading the picked file fails', (tester) async {
      // The copy exists as soon as the pick succeeded, so a failed read is
      // exactly the case where it would otherwise stay.
      final picker = _FakePicker(pickResult: _FakeFile('x.txt', null));
      FilePickerPlatform.instance = picker;

      await _pump(tester, const [], importDiveSites);
      await tester.tap(find.text('los'));
      await tester.pumpAndSettle();

      expect(picker.cleared, 1);
    });
  });

  group('the import says which way it failed', () {
    testWidgets('a file that is not ours', (tester) async {
      FilePickerPlatform.instance = _FakePicker(
        pickResult: _file('{"sites": []}'),
      );

      await _pump(tester, const [], importDiveSites);
      await tester.tap(find.text('los'));
      await tester.pumpAndSettle();

      // "Wrong file" and "damaged file" read differently on purpose: one is
      // fixed by picking another file, the other means the list came back
      // short.
      expect(
        find.text('Das ist keine Tauchplatz-Datei dieser App.'),
        findsOneWidget,
      );
    });

    testWidgets('a damaged line is counted, not fatal', (tester) async {
      FilePickerPlatform.instance = _FakePicker(
        pickResult: _file(
          'ssi-connect divesites v1\n'
          'divesite;303948;name:Blue Hole;lat:36.0166;lon:14.2798\n'
          'divesite;;name:kaputt\n',
        ),
      );

      final controller = await _pump(tester, const [], importDiveSites);
      await tester.tap(find.text('los'));
      await tester.pumpAndSettle();

      expect(controller.sites, hasLength(1));
      expect(find.textContaining('1 Zeile(n)'), findsOneWidget);
    });

    testWidgets('a site the device already knows keeps its local name', (
      tester,
    ) async {
      FilePickerPlatform.instance = _FakePicker(
        pickResult: _file(
          'ssi-connect divesites v1\n'
          'divesite;303948;name:Blue Hole;lat:36.0166;lon:14.2798\n',
        ),
      );

      final controller = await _pump(tester, const [
        DiveSite(
          siteId: '303948',
          name: 'Hausriff',
          latitude: 36.0,
          longitude: 14.0,
        ),
      ], importDiveSites);
      await tester.tap(find.text('los'));
      await tester.pumpAndSettle();

      expect(controller.sites.single.name, 'Hausriff');
      expect(find.textContaining('waren schon bekannt'), findsOneWidget);
    });

    testWidgets('the picker itself failing is reported', (tester) async {
      FilePickerPlatform.instance = _FakePicker(throwOnPick: true);

      await _pump(tester, const [], importDiveSites);
      await tester.tap(find.text('los'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Dateiauswahl fehlgeschlagen'),
        findsOneWidget,
      );
    });
  });

  testWidgets('backing out of the save dialog says nothing', (tester) async {
    // Null from `saveFile` is the user closing the system dialog, which
    // needs no message of its own.
    FilePickerPlatform.instance = _FakePicker();

    await _pump(tester, const [_site], exportDiveSites);
    await tester.tap(find.text('los'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
  });

  group('a file too large to read is refused, not read', () {
    testWidgets('and says so instead of crashing', (tester) async {
      // The dive site import has to offer `FileType.any`, so the wrong tap
      // hands this app a video. `readAsBytes` would pull all of it into
      // memory in one chunk.
      final picker = _FakePicker(
        pickResult: _FakeFile(
          'urlaub.mp4',
          Uint8List(0),
          reportedSize: maxPickedFileBytes + 1,
        ),
      );
      FilePickerPlatform.instance = picker;

      final controller = await _pump(tester, const [], importDiveSites);
      await tester.tap(find.text('los'));
      await tester.pumpAndSettle();

      expect(find.textContaining('zu groß'), findsOneWidget);
      expect(controller.sites, isEmpty);
      // The picker already made its copy, so it still has to go.
      expect(picker.cleared, 1);
    });

    testWidgets('a file right at the limit is still read', (tester) async {
      // The guard is a crash guard, not a format check - it must not start
      // refusing files anybody could legitimately pick.
      FilePickerPlatform.instance = _FakePicker(
        pickResult: _FakeFile(
          'ssi-connect-divesites.txt',
          Uint8List.fromList(
            utf8.encode(
              'ssi-connect divesites v1\n'
              'divesite;303948;name:Blue Hole;lat:36.0166;lon:14.2798\n',
            ),
          ),
          reportedSize: maxPickedFileBytes,
        ),
      );

      final controller = await _pump(tester, const [], importDiveSites);
      await tester.tap(find.text('los'));
      await tester.pumpAndSettle();

      expect(controller.sites.single.siteId, '303948');
    });

    testWidgets('a platform that reports no size is not punished for it', (
      tester,
    ) async {
      // Refusing a file because its size is unknown would be worse than the
      // case this guards against.
      FilePickerPlatform.instance = _FakePicker(
        pickResult: _FakeFile(
          'ssi-connect-divesites.txt',
          Uint8List.fromList(
            utf8.encode(
              'ssi-connect divesites v1\n'
              'divesite;303948;name:Blue Hole;lat:36.0166;lon:14.2798\n',
            ),
          ),
          reportedSize: null,
        ),
      );

      final controller = await _pump(tester, const [], importDiveSites);
      await tester.tap(find.text('los'));
      await tester.pumpAndSettle();

      expect(controller.sites.single.siteId, '303948');
    });
  });
}
