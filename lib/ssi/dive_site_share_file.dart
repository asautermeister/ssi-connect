/// Reads and writes the file a whole dive site list is exported to.
///
/// The format is deliberately not JSON, although [DiveSite.toJson] sits
/// right there. JSON would be a *third* way to write the same model: one
/// for the keystore, one for the QR code, one for the file - three that can
/// drift apart, and two of them invisible when the third is changed. So the
/// file is simply the lines [DiveSite.sharePayload] already produces, one
/// per site:
///
/// ```
/// ssi-connect divesites v1
/// divesite;303948;name:Blue Hole;lat:36.0166;lon:14.2798;region:Gozo
/// divesite;214234;name:Ras il-Hobz;lat:36.0441;lon:14.2219;region:Gozo
/// ```
///
/// Scanning a code and importing a file therefore go through the same
/// parser, and a change to the format cannot reach one and miss the other.
///
/// **What the header is for.** The import has to tell this file apart from
/// any other text file the user happens to pick - on Android the system
/// picker cannot filter by an extension it has no MIME type for, so the
/// file itself has to say what it is. The version number is there so a
/// later format can refuse politely instead of reading nonsense.
library;

import 'dive_site.dart';

/// The first line of every exported file.
const diveSiteFileHeader = 'ssi-connect divesites v1';

/// What a file turned into: the sites that could be read, and how many
/// lines could not.
///
/// Unreadable lines are counted rather than fatal. This export is a
/// person's backup of their own list; getting 40 sites of 41 back after a
/// reinstall beats getting none because one line was mangled by whatever
/// carried the file. The count is shown, so a silently shortened list is
/// not possible either.
class DiveSiteFile {
  const DiveSiteFile({required this.sites, required this.skipped});

  final List<DiveSite> sites;
  final int skipped;
}

/// The list as the text of an export file.
String encodeDiveSiteFile(Iterable<DiveSite> sites) {
  // A trailing newline: a text file that ends without one is the kind of
  // thing that makes an editor or a transfer add one, which would then
  // look like a change.
  return '$diveSiteFileHeader\n'
      '${sites.map((site) => site.sharePayload()).join('\n')}\n';
}

/// Reads an exported file, or returns null when [text] is not one.
///
/// Null means "wrong file", which is a different answer from "this file is
/// damaged" - the caller says so differently, because the remedy is
/// different: pick another file, versus the list came back incomplete.
DiveSiteFile? parseDiveSiteFile(String text) {
  final lines = text.split(RegExp(r'\r?\n'));
  if (lines.isEmpty) return null;
  // Tolerant about case and surrounding space, strict about the words: the
  // header may have travelled through a mail client or an editor.
  if (lines.first.trim().toLowerCase() != diveSiteFileHeader) return null;

  final sites = <DiveSite>[];
  var skipped = 0;
  for (final line in lines.skip(1)) {
    if (line.trim().isEmpty) continue;
    final site = DiveSite.tryParsePayload(line);
    if (site == null) {
      skipped++;
      continue;
    }
    sites.add(site);
  }
  return DiveSiteFile(sites: sites, skipped: skipped);
}
