import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../ssi/dive_site_share_file.dart';
import '../ssi/dive_sites_controller.dart';
import 'picked_file.dart';

/// Writing the whole dive site list to a file, and reading one back.
///
/// The QR code moves one site to the tablet standing next to this one. This
/// is the other case the list has: a reinstall, after which a site that was
/// typed in by hand is gone for good - it never was in anybody's logbook,
/// so nothing can fetch it again.
///
/// No new dependency for either direction. `file_picker` is already here
/// for the FIT import, and its `saveFile` hands the bytes to the system's
/// own save dialog: Android writes through SAF, iOS through the document
/// picker. So this app still never touches a path itself, and still needs
/// no storage permission - the user's pick is the permission. Counted on
/// the plugin's own manifest, not assumed: `android_file_picker` 1.1.1
/// declares a `<queries>` entry for `GET_CONTENT` and no permission at all,
/// so nothing new reaches the merged manifest either.
///
/// Both directions clear the picker's plain-text copies afterwards - see
/// [pickFileBytes] for what those are and why.

/// Offers the list as a file, after saying what is in it.
Future<void> exportDiveSites(BuildContext context) async {
  final sites = context.read<DiveSitesController>().sites;
  final s = AppStrings.of(context);

  if (sites.isEmpty) {
    showFileMessage(context, s.siteExportEmpty);
    return;
  }

  // A deliberate step, not a silent menu tap. A QR code is gone when the
  // screen turns off; a file lands in Downloads, is carried into a cloud
  // backup, and says with its coordinates where this person dives. The
  // dialog names that rather than leaving it to be discovered.
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(s.siteExportTitle),
      content: Text(s.siteExportWarning(sites.length)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(s.siteExportConfirm),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  final bytes = Uint8List.fromList(utf8.encode(encodeDiveSiteFile(sites)));
  final Uri? saved;
  try {
    saved = await FilePicker.saveFile(
      // Not translated, and the same words as the header line inside: the
      // file may be carried to a device whose app language is the other
      // one, and a name that matches the format is what makes it
      // recognisable there.
      fileName: 'ssi-connect-divesites.txt',
      bytes: bytes,
      mimeType: 'text/plain',
    );
  } catch (e) {
    if (!context.mounted) return;
    showFileMessage(context, s.fileSaveFailed('$e'));
    return;
  }
  if (!context.mounted) return;
  // Null is the user backing out of the system dialog, which needs no
  // message of its own.
  if (saved == null) return;
  // iOS exported a temp file it wrote itself; this is what removes it.
  await clearPickerCopies();
  if (!context.mounted) return;
  showFileMessage(context, s.siteExportDone(sites.length));
}

/// Reads a file written by [exportDiveSites] and merges it into the list.
Future<void> importDiveSites(BuildContext context) async {
  final controller = context.read<DiveSitesController>();
  final s = AppStrings.of(context);

  // Any file, not a filtered one: the export carries a name of this app's
  // own, and Android's picker filters by MIME type, which has no entry for
  // it. The header line inside is what decides instead.
  final bytes = await pickFileBytes(context);
  if (bytes == null || !context.mounted) return;

  // `allowMalformed`, because a file that travelled through a mail client
  // may come back with a broken byte; the header check below still decides
  // whether this is one of ours.
  final text = utf8.decode(bytes, allowMalformed: true);

  final file = parseDiveSiteFile(text);
  if (file == null) {
    if (!context.mounted) return;
    // "Wrong file" and "damaged file" get different words on purpose: one
    // is fixed by picking another file, the other means the list came back
    // short and the user has to know which sites to re-enter.
    showFileMessage(context, s.siteImportNotOurFile);
    return;
  }

  final added = await controller.addAllNew(file.sites);
  if (!context.mounted) return;
  showFileMessage(
    context,
    file.skipped > 0
        ? s.siteImportDoneWithSkipped(added, file.sites.length, file.skipped)
        : s.siteImportDone(added, file.sites.length),
  );
}
