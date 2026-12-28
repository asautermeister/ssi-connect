import 'dart:math' as math;

import 'ssi_payload_fields.dart';

/// A dive site the user has matched to an SSI site number.
///
/// SSI's dive QR code carries `site:303948` - a number from SSI's own site
/// database. Garmin has no idea about it, so the pairing has to come from
/// somewhere else: the number is read off an SSI export, or looked up on
/// SSI's own MyDiveGuide or a site that mirrors the same numbering, and
/// entered once. From then on the position is what recognises the place
/// again.
///
/// That the numbering is real and externally resolvable was confirmed
/// against two of the user's own dives, whose `site:` values resolve to the
/// right places on a public dive-site directory.
class DiveSite {
  const DiveSite({
    required this.siteId,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.region,
  });

  /// SSI's number for the site - what ends up in the QR code.
  final String siteId;

  /// What the user calls it. Free text: this is a label for the list, not
  /// something SSI ever sees.
  final String name;

  /// Where it is. Taken from the dive it was first matched to, so it is
  /// the entry point of an actual dive rather than a map centre.
  final double latitude;
  final double longitude;

  /// What SSI files the site under - "Gozo", "Zakynthos". Null for a site
  /// entered by hand, because only SSI's logbook carries this.
  ///
  /// A region is not a place with an outline, it is whatever SSI's database
  /// says, so it is only ever used to group the list - never to decide
  /// which site a dive belongs to. That stays the position's job.
  final String? region;

  /// The position as one line - `36.0166 N, 14.2798 E`.
  ///
  /// Dots for the decimal point in both languages: a German decimal comma
  /// would collide with the comma between the two values, and everything
  /// that reads coordinates expects dots. Four places is what SSI sends,
  /// and it is about 11 m - finer would be invented precision.
  ///
  /// The hemisphere carries the sign, so the numbers themselves are always
  /// positive. N/E/S/W stay untranslated - German would want O for Ost, but
  /// this is what dive computers, charts and map search fields show, and a
  /// lone "O" among them reads as a typo.
  String get coordinatesLabel {
    final northSouth = latitude < 0 ? 'S' : 'N';
    final eastWest = longitude < 0 ? 'W' : 'E';
    return '${latitude.abs().toStringAsFixed(4)} $northSouth, '
        '${longitude.abs().toStringAsFixed(4)} $eastWest';
  }

  /// How far [latitude]/[longitude] are from a position, in metres.
  ///
  /// Equirectangular approximation rather than haversine: over the few
  /// kilometres that matter here the difference is centimetres, and the
  /// simpler formula has no edge cases to get wrong.
  double distanceMetresTo(double lat, double lon) {
    const metresPerDegree = 111320.0;
    final meanLatRadians = (latitude + lat) / 2 * math.pi / 180;
    final dx = (lon - longitude) * metresPerDegree * math.cos(meanLatRadians);
    final dy = (lat - latitude) * metresPerDegree;
    return math.sqrt(dx * dx + dy * dy);
  }

  Map<String, dynamic> toJson() => {
    'siteId': siteId,
    'name': name,
    'latitude': latitude,
    'longitude': longitude,
    // Left out rather than written as null: entries stored before this
    // field existed read back the same way, and there is no difference
    // between "no region" and "never had one".
    if (region != null) 'region': region,
  };

  factory DiveSite.fromJson(Map<String, dynamic> json) => DiveSite(
    siteId: json['siteId'] as String,
    name: json['name'] as String,
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
    region: json['region'] as String?,
  );

  /// This site as one payload line, for a QR code or a line in an exported
  /// file.
  ///
  /// ```
  /// divesite;303948;name:Blue Hole;lat:36.0166;lon:14.2798;region:Gozo
  /// ```
  ///
  /// **This is this app's own format. SSI will never read it.** The buddy
  /// and centre codes are SSI's, read off real SSI screens; this one was
  /// invented here, because SSI has no code for a dive site. Anyone
  /// debugging it later should look no further than this file.
  ///
  /// The marker is `divesite` rather than `site`, on purpose. `buddy`,
  /// `center` and `dive` are SSI's markers, and `site:` is already a
  /// *field* inside the dive payload - a separate word keeps the two apart
  /// even if SSI ever starts handing out site codes of its own.
  ///
  /// Every field travels, each for a reason:
  ///
  /// - [siteId] is the only part SSI ever cares about.
  /// - [name] is what the list is labelled with.
  /// - [latitude]/[longitude] are what make the site useful on the other
  ///   device at all. Recognising a site by position is the whole point of
  ///   knowing one; a number without a position is never found again by
  ///   itself.
  /// - [region] so the site lands in the same group as on the first device.
  ///
  /// Four decimal places, as in [coordinatesLabel] and for the same reason:
  /// that is about 11 m, far inside the radius a site is matched at, and
  /// more places would be invented precision. A site therefore comes back
  /// from its own payload up to about 5 m away from where it went in.
  ///
  /// Every value goes through [ssiPayloadValue]: a name can carry a `;`,
  /// and names arrive from other people's logbooks.
  String sharePayload() {
    final fields = <String>[
      'name:${ssiPayloadValue(name)}',
      'lat:${latitude.toStringAsFixed(4)}',
      'lon:${longitude.toStringAsFixed(4)}',
      if (region != null && region!.isNotEmpty)
        'region:${ssiPayloadValue(region!)}',
    ];
    return ['divesite', ssiPayloadValue(siteId), ...fields].join(';');
  }

  /// Reads a line written by [sharePayload], or returns null when it isn't
  /// one.
  ///
  /// Null rather than an exception for the same reason `SsiBuddyCode.tryParse`
  /// does it: the camera hands over whatever it happens to see, and most of
  /// that is simply not this format.
  ///
  /// What is rejected, and why each one matters:
  ///
  /// - A site number that is not digits. Every other source of a number
  ///   insists on `^\d+$` - `_idOf` in `SsiApiClient`, [parseSiteId] here -
  ///   and this is the third source the dive payload's `site:` field would
  ///   otherwise have to trust. It is the one that takes text from a
  ///   stranger's screen.
  /// - A position that is missing or outside the globe. Without one the
  ///   site cannot do the only thing it is good for.
  /// - Exactly 0/0, which is the Atlantic off Ghana and in practice means
  ///   "no position" - the same rule the logbook import applies.
  ///
  /// A missing name is not rejected: the site falls back to being called by
  /// its number, as a site from SSI without a name does.
  static DiveSite? tryParsePayload(String raw) {
    final parsed = SsiPayloadFields.parse(raw);
    if (parsed.marker.toLowerCase() != 'divesite') return null;
    if (parsed.positional.length != 1) return null;

    final siteId = parsed.positional.first;
    if (!RegExp(r'^\d+$').hasMatch(siteId)) return null;

    final latitude = double.tryParse(parsed.fields['lat'] ?? '');
    final longitude = double.tryParse(parsed.fields['lon'] ?? '');
    if (latitude == null || longitude == null) return null;
    if (latitude.abs() > 90 || longitude.abs() > 180) return null;
    if (latitude == 0 && longitude == 0) return null;

    final name = parsed.fields['name']?.trim() ?? '';
    final region = parsed.fields['region']?.trim();

    return DiveSite(
      siteId: siteId,
      name: name.isEmpty ? 'site:$siteId' : name,
      latitude: latitude,
      longitude: longitude,
      region: region == null || region.isEmpty ? null : region,
    );
  }

  /// The same site with [region] filled in - used to backfill entries that
  /// were stored before SSI's region was kept.
  DiveSite withRegion(String? region) => DiveSite(
    siteId: siteId,
    name: name,
    latitude: latitude,
    longitude: longitude,
    region: region,
  );

  /// Two entries are the same site when the number matches - the name is
  /// what the user called it, not what it is.
  @override
  bool operator ==(Object other) => other is DiveSite && other.siteId == siteId;

  @override
  int get hashCode => siteId.hashCode;

  /// Pulls an SSI site number out of whatever the user pasted or typed.
  ///
  /// Accepts a bare number, or a URL from a dive-site directory that
  /// carries the number in its path - SSI's own MyDiveGuide writes
  /// `.../divesite/divespot-portugal-283479`, others `.../location-214234`.
  /// Both end in the number, which is the only part that matters.
  ///
  /// Returns null when there is no number to be found, rather than
  /// guessing: a wrong site number files the dive at the wrong place, and
  /// SSI gives no feedback that it happened.
  static String? parseSiteId(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    // A plain number, as typed off a card or a screen.
    if (RegExp(r'^\d+$').hasMatch(trimmed)) return trimmed;

    // Otherwise the last run of digits in the text, which is where every
    // observed URL puts it. Anchored to the end so a country code or a
    // year earlier in the path can't win.
    final match = RegExp(r'(\d+)(?!.*\d)').firstMatch(trimmed);
    return match?.group(1);
  }
}
