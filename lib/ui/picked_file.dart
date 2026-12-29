/// Picking a file, reading it, and clearing the copy the picker leaves
/// behind.
///
/// **Why the clearing matters here.** Every byte this app keeps is in the
/// encrypted keystore. The file picker does not know that: to hand Dart the
/// bytes it first writes the file into the app's own cache, in plain text,
/// and leaves it there.
///
/// Read off the plugins at `file_picker` 12.3.0, both directions:
///
/// - Picking copies into `cacheDir/file_picker/<millis>/<name>` on Android
///   (`FileUtils.kt`) and into `NSTemporaryDirectory()` on iOS.
/// - Saving on iOS writes the bytes to `NSTemporaryDirectory()/<name>` and
///   exports *that* through the document picker
///   (`IOSFilePickerHandler.swift`); `saveFile` never deletes it. Android
///   saves straight into the chosen SAF document, so nothing is left.
///
/// Both are inside the app's sandbox and neither is in a backup, so nobody
/// else reads them - but a plain-text copy of a dive site list, which says
/// where this person dives, has no business sitting around after the
/// transfer is done. `clearTemporaryFiles` is the plugin's own answer to
/// exactly this (it deletes `cacheDir/file_picker/` and the iOS temp
/// directory), it just has to be called.
library;

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';

/// Picks one file and returns its bytes, or null when the user backed out
/// or something failed - in which case the message is already on screen.
///
/// Both import paths in this app did this the same way, down to the two
/// error strings, so it lives here once.
Future<Uint8List?> pickFileBytes(
  BuildContext context, {
  FileType type = FileType.any,
  List<String>? allowedExtensions,
}) async {
  final s = AppStrings.of(context);

  final PlatformFile? picked;
  try {
    picked = await FilePicker.pickFile(
      type: type,
      allowedExtensions: allowedExtensions,
    );
  } catch (e) {
    if (context.mounted) showFileMessage(context, s.filePickFailed('$e'));
    return null;
  }
  if (picked == null) return null;

  try {
    return await picked.readAsBytes();
  } catch (e) {
    if (context.mounted) showFileMessage(context, s.fileReadFailed('$e'));
    return null;
  } finally {
    // In `finally`, because the copy exists as soon as the pick succeeded -
    // a failed read is exactly the case where it would otherwise stay.
    await clearPickerCopies();
  }
}

/// Deletes the plain-text copies the picker made.
///
/// Failing to clean up is not worth an error message: the bytes are already
/// where they belong, the leftover is in the app's own sandbox, and the
/// system clears both directories by itself eventually.
Future<void> clearPickerCopies() async {
  try {
    await FilePicker.clearTemporaryFiles();
  } catch (_) {
    // Deliberately swallowed - see above.
  }
}

void showFileMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
