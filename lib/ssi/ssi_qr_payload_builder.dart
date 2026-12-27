import '../l10n/app_strings.dart';
import '../models/dive.dart';
import '../models/dive_type.dart';
import 'dive_site.dart';
import 'ssi_buddy_code.dart';
import 'ssi_payload_fields.dart';

/// Builds the text payload the official SSI app (com.divessi.ssi) expects
/// when scanning a QR code to import a dive.
///
/// The format is not officially documented. It was first reconstructed from
/// independently-reported example payloads, then confirmed against several
/// real QR codes exported from the SSI app itself. One recreational dive
/// and one XR (extended range) dive from the same logbook:
/// `dive;noid;dive_type:0;divetime:54.0;datetime:202511071050;depth_m:28.0;
/// site:303948;var_watertype_id:5;var_divetype_id:24;var_divetype_id:24;
/// user_master_id:1000003;user_firstname:...;user_lastname:...;
/// user_leader_id:`
/// `dive;noid;dive_type:2;divetime:75.0;datetime:202511060853;depth_m:46.4;
/// site:202305;...` (same tail)
///
/// Key findings from those real examples:
/// - `depth_m` and `divetime` always carry one decimal place, even for
///   whole numbers (`44.0`, not `44`).
/// - `divetime` is dive duration in *minutes*, as a float (so fractional
///   minutes are possible), not whole seconds/minutes.
/// - Field order doesn't matter - one example has `divetime` before
///   `datetime`, the reverse of earlier reference payloads, so this is
///   evidently parsed as an order-independent key/value bag.
/// - Keys may even repeat: SSI's own export emits `var_divetype_id:24`
///   twice. So the parser tolerates duplicates, and nothing here needs to
///   guard against them.
/// - `dive_type` distinguishes recreational (`0`) from XR (`2`).
///
/// The code tables behind the `var_*` fields later turned up in an SSI
/// configuration file, which confirmed `var_watertype_id` (`4` fresh, `5`
/// salt - matching what had been derived by comparing a lake dive against
/// three sea dives) and corrected two `dive_type` values that had been
/// reasoned rather than observed. They are recorded here because knowing a
/// code is not the same as knowing the value:
/// - `deco` - `0` no, `1` yes. Knowing the table was in fact not enough
///   here: see below.
/// - `var_weather_id` - `1` cloudless, `2` cloudy, `3` rainy, `121` snow.
/// - `var_entry_id` - `21` shore, `22` boat, `35` other.
/// - `var_water_body_id` - `13` ocean, `14` river, `15` quarry, `16` lake,
///   `17` indoor, `54` open water.
/// - `var_current_id` - `6` none, `7` light, `8` strong, `9` ripping.
/// - `var_surface_id` - `10` calm, `11` moving, `12` stormy.
///
/// `deco` is the one field where the code table was actively misleading.
/// Every dive was arriving in SSI as a decompression dive. Four further
/// exports from the SSI app, captured to find out why, settle it - two
/// recreational dives from the same day, byte-identical except for the end:
/// `...;watertemp_c:30.0;deco:1` for the deco dive, and `...;watertemp_c:30.0`
/// for the one without. SSI does not write `deco:0`; it leaves the field
/// out. Together with the symptom, that says the importer keys on the
/// field being *there*, not on its value - `deco:0` was read as "yes".
/// So: `deco:1` on a deco dive, nothing at all otherwise. Absent is the
/// only way to say no, which also makes "Garmin didn't say" and "Garmin
/// said no" indistinguishable in the payload - unavoidable, and the safe
/// direction, since a no-stop dive filed as deco is the visible error.
///
/// The same four exports show `deco` sitting at the very end, after the
/// `user_*` fields, and `divetime` ahead of `datetime` - both differ from
/// the order emitted here. Left alone deliberately: dives do import, the
/// earlier reference payloads used the other order, and changing the layout
/// at the same time as the deco fix would make the fix untestable.
///
/// Emitted: `dive_type`, `datetime`, `divetime`, `depth_m`,
/// `var_divetype_id`, plus `watertemp_c` and `var_watertype_id` when the
/// source reported them, `deco:1` on a deco dive, plus the `user_*` fields
/// when an SSI identity has been scanned for the account.
///
/// `site` was in this list until the numbering was pinned down: it is an
/// SSI dive-site id, and Garmin only has coordinates. It is emitted now
/// when - and only when - the user has matched the dive's position to a
/// site number themselves. Never derived from the coordinates alone: no
/// open lookup exists, and a wrongly guessed site files the dive at the
/// wrong place with no feedback that it happened.
///
/// Still left out, now for a different reason - not because the code is
/// unknown, but because Garmin never reports the value:
/// - `var_weather_id`, `var_entry_id`, `var_water_body_id`,
///   `var_current_id`, `var_surface_id`, `vis_m` - conditions a dive
///   computer doesn't record. Fresh water narrows the water body to lake,
///   river, quarry or indoor, but not to one of them.
/// - `airtemp_c` - Garmin's `maxTemperature` is plausibly the air reading,
///   but that is a guess, and a wrong air temperature is worse than none.
/// - `user_leader_id` - empty in every captured export, so its content is
///   unknown. A divemaster's buddy code carries both a member id
///   (`1000001`) and a `leaderNr` (`900001`), and the field name argues
///   for either: "user id of the leader" reads like the former, "leader
///   number" like the latter. One SSI export of a dive that has a guide
///   recorded would show which - and the app has no way to pick a guide
///   yet anyway.
///
/// And one group is left out because SSI's own export does not carry it
/// either. A seventh capture settles that - a dive whose SSI entry has an
/// average depth, a cylinder size and start and end pressures filled in,
/// exported from the app as a QR code:
/// `dive;noid;dive_type:0;divetime:69.0;datetime:202611051123;depth_m:23.9;
/// site:760063;var_watertype_id:5;var_divetype_id:24;var_divetype_id:24;
/// user_master_id:...;user_firstname:...;user_lastname:...;
/// user_leader_id:;watertemp_c:21.0`
///
/// Thirteen fields, and not one of them holds any of those values. So the
/// export is a subset of what the logbook stores, and average depth,
/// cylinder and pressures cannot be transferred at all - there is nothing
/// to put them in. Garmin reports an average depth and the app shows it;
/// it stops here, not for want of a value.
///
/// That capture also puts `watertemp_c` at the very end, after the
/// `user_*` fields - a third observed ordering, which is further evidence
/// that order carries no meaning.
///
/// An omitted field simply isn't imported; a wrongly guessed one would be
/// silently wrong in the user's logbook, which is the worse failure.
class SsiQrPayloadBuilder {
  const SsiQrPayloadBuilder._();

  /// `dive_type`, from SSI's own code table:
  /// `0` Scuba, `2` Extended Range, `4` Rebreather (self-contained),
  /// `6` Freediving, `8` Rebreather (closed circuit).
  ///
  /// Garmin's `multi_gas_diving` is extended range - a stage or deco
  /// cylinder alongside the back gas is what makes a dive technical - and
  /// `ccr_diving` is by name a closed-circuit rebreather, so it takes `8`.
  ///
  /// Both of those were guesses before the table turned up, and one of them
  /// was wrong: rebreather dives were being filed as extended range, and
  /// freedives as scuba.
  static int _diveTypeFor(DiveType type) => switch (type) {
    DiveType.multiGas => 2,
    DiveType.rebreather => 8,
    DiveType.apnea => 6,
    DiveType.singleGas || DiveType.scuba => 0,
  };

  /// `var_divetype_id`: what the dive was *for*. `23` Education,
  /// `24` Fun Dive, `138` Scientific, `139` Work.
  ///
  /// Garmin has no idea why someone got in the water, so this can't be
  /// derived. It is sent anyway because every captured SSI export of an
  /// ordinary dive carries `24` - that is SSI's own default, so emitting it
  /// reproduces what the app would have written itself rather than
  /// inventing something. A training dive has to be corrected in SSI.
  static const _diveSubTypeFunDive = 24;

  /// Why [dive] cannot be turned into a payload, phrased for the user, or
  /// null when it can.
  ///
  /// The same question [build] answers by throwing, asked without having to
  /// catch anything - a list offering several dives for export needs to
  /// know which ones it may offer, before the user picks one. Both go
  /// through this method so the two can never disagree about what counts
  /// as exportable.
  static String? unexportableReason(Dive dive, {required AppStrings strings}) {
    final s = strings;
    if (dive.maxDepthMeters == null) return s.noMaxDepthNoQr;
    if (dive.duration == null) return s.noDurationNoQr;
    return null;
  }

  /// [diver] attributes the dive to an SSI member. Optional: without it
  /// the payload is exactly what it was before, and SSI attributes the
  /// scanned dive to whoever is logged in.
  ///
  /// Throws [ArgumentError] if [dive] is missing a field the payload can't
  /// be built without - see [unexportableReason].
  /// [site] is the dive site the user matched this dive to. Optional:
  /// without it the payload is exactly what it was before, and SSI leaves
  /// the dive without a site.
  static String build(
    Dive dive, {
    required AppStrings strings,
    SsiBuddyCode? diver,
    DiveSite? site,
  }) {
    final reason = unexportableReason(dive, strings: strings);
    if (reason != null) throw ArgumentError(reason);

    // Non-null past the check above; `build` and `unexportableReason` ask
    // about exactly these two.
    final maxDepth = dive.maxDepthMeters!;
    final duration = dive.duration!;

    final fields = <String>[
      'dive_type:${_diveTypeFor(dive.type)}',
      'datetime:${_formatDateTime(dive.dateTime)}',
      'divetime:${_formatFixed(duration.inSeconds / 60.0)}',
      'depth_m:${_formatFixed(maxDepth)}',
    ];

    // Where SSI's own export puts it - between the measurements and the
    // `var_*` codes. Order doesn't matter to the parser, but matching the
    // real thing keeps the two comparable by eye.
    //
    // Escaped like the names below, although every id reaching here is
    // digits already: `_idOf` in [SsiApiClient] and [DiveSite.parseSiteId]
    // both require `^\d+$`. That is two validators in two other files, and
    // nothing here would notice if a third source appeared without one -
    // sharing dive sites by QR, next on the list, is exactly such a source.
    // For digits the escape is a no-op, so it costs nothing to not depend
    // on them.
    if (site != null) fields.add('site:${ssiPayloadValue(site.siteId)}');

    fields.add('var_divetype_id:$_diveSubTypeFunDive');

    // Only ever `deco:1`, and only on an actual deco dive: SSI reads the
    // field's presence, not its value, so `deco:0` filed a no-stop dive as
    // a deco dive. Absent means no - see the class docs.
    if (dive.isDecoDive == true) fields.add('deco:1');

    final waterType = dive.waterType;
    if (waterType != null) {
      fields.add('var_watertype_id:${waterType.ssiVarId}');
    }

    final waterTemp = dive.waterTemperatureCelsius;
    if (waterTemp != null) {
      fields.add('watertemp_c:${_formatFixed(waterTemp)}');
    }

    if (diver != null) {
      // Names are echoed alongside the id exactly as SSI's own export
      // does; the id is what actually identifies the member.
      fields.add('user_master_id:${ssiPayloadValue(diver.memberId)}');
      final firstName = diver.firstName;
      final lastName = diver.lastName;
      if (firstName != null) {
        fields.add('user_firstname:${ssiPayloadValue(firstName)}');
      }
      if (lastName != null) {
        fields.add('user_lastname:${ssiPayloadValue(lastName)}');
      }
    }

    return 'dive;noid;${fields.join(';')}';
  }

  static String _formatDateTime(DateTime dateTime) {
    String pad(int n, [int width = 2]) => n.toString().padLeft(width, '0');
    return '${pad(dateTime.year, 4)}${pad(dateTime.month)}${pad(dateTime.day)}'
        '${pad(dateTime.hour)}${pad(dateTime.minute)}';
  }

  /// Always one decimal place, matching the real captured payload
  /// (`depth_m:44.0`, `divetime:92.0`) - unlike some earlier reference
  /// examples, whole numbers are NOT trimmed to integers here.
  static String _formatFixed(double value) => value.toStringAsFixed(1);
}
