import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards the one rule that decides what an asset costs: anything listed
/// under `flutter: assets:` is copied into every APK and IPA, whether the
/// app ever loads it or not.
///
/// The repo has two folders of images and neither belongs in a build.
/// `assets/branding/logo-hero.png` is the README's header, read by GitHub.
/// `assets/icon/` feeds `flutter_launcher_icons`, which writes what it
/// needs into `android/.../res` and `ios/.../Assets.xcassets` at generation
/// time. The hero image was listed all the same and shipped 54 KB in every
/// build from the day the README got it (commit a7b5ebd) until this test
/// was written.
void main() {
  group('pubspec assets', () {
    test('every declared asset is one the app actually loads', () {
      final declared = _declaredAssets(File('pubspec.yaml').readAsLinesSync());
      if (declared.isEmpty) return;

      final source = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .map((file) => file.readAsStringSync())
          .join('\n');

      for (final asset in declared) {
        expect(
          source,
          contains(asset),
          reason:
              'pubspec.yaml declares $asset, but no file under lib/ names '
              'it. An asset nothing loads is dead weight in every build - '
              'either load it or drop the line.',
        );
      }
    });

    test('nothing under assets/ is loaded without being declared', () {
      // The other direction, which fails at runtime rather than in the
      // build: `Image.asset` on a path no one declared throws only when
      // that screen is opened.
      final declared = _declaredAssets(File('pubspec.yaml').readAsLinesSync());

      final referenced = <String>{};
      for (final file in Directory('lib').listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        for (final match in RegExp(
          r'''['"](assets/[^'"]+)['"]''',
        ).allMatches(file.readAsStringSync())) {
          referenced.add(match.group(1)!);
        }
      }

      for (final asset in referenced) {
        final covered = declared.any(
          (entry) =>
              entry.endsWith('/') ? asset.startsWith(entry) : entry == asset,
        );
        expect(
          covered,
          isTrue,
          reason:
              'lib/ names $asset, but pubspec.yaml does not declare it. '
              'Loading it would throw the first time that screen opens.',
        );
      }
    });
  });
}

/// The entries under `flutter: assets:`, read without a YAML parser - the
/// block is a flat list of `    - path` lines and ends at the next key.
List<String> _declaredAssets(List<String> lines) {
  final assets = <String>[];
  var inside = false;
  for (final line in lines) {
    if (line.trimRight() == '  assets:') {
      inside = true;
      continue;
    }
    if (!inside) continue;
    final trimmed = line.trim();
    if (trimmed.startsWith('- ')) {
      assets.add(trimmed.substring(2).trim());
      continue;
    }
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    break;
  }
  return assets;
}
