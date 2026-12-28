import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../fit/fit_dive_importer.dart';
import '../fit/fit_import_exception.dart';
import 'imported_dive_list_screen.dart';
import 'picked_file.dart';

/// Lets the user pick a .fit file (exported from Garmin Connect) and, on
/// success, opens the resulting dive list. Used both as the primary "no
/// Garmin login needed" entry point and as a fallback when a login attempt
/// fails.
Future<void> pickAndImportFitFile(BuildContext context) async {
  final bytes = await pickFileBytes(
    context,
    type: FileType.custom,
    allowedExtensions: ['fit'],
  );
  if (bytes == null || !context.mounted) return;

  try {
    final dives = FitDiveImporter.parse(bytes);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ImportedDiveListScreen(dives: dives)),
    );
  } on FitImportException catch (e) {
    if (!context.mounted) return;
    showFileMessage(context, e.message);
  }
}
