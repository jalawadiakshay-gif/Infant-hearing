/// Age-banded hearing & early-speech milestones used by the parent
/// "Milestone check" (continuous surveillance after the first screening —
/// late-onset or progressive hearing loss is missed by a one-time test).
///
/// Content follows widely used parent checklists (ASHA / CDC / WHO
/// "Primary ear and hearing care"). Texts are localisation keys.
class MilestoneBand {
  /// Inclusive lower bound, in completed months.
  final int fromMonths;

  /// Exclusive upper bound, in completed months.
  final int toMonths;

  /// Localisation key of the band title, e.g. "Birth to 3 months".
  final String titleKey;

  /// Localisation keys of the milestone statements.
  final List<String> itemKeys;

  const MilestoneBand(this.fromMonths, this.toMonths, this.titleKey, this.itemKeys);

  bool contains(int months) => months >= fromMonths && months < toMonths;
}

class HearingMilestones {
  static const List<MilestoneBand> bands = [
    MilestoneBand(0, 4, 'msBand0to3', [
      'ms03Startle',
      'ms03Quiets',
      'ms03Voice',
      'ms03Coo',
    ]),
    MilestoneBand(4, 7, 'msBand4to6', [
      'ms46Eyes',
      'ms46Tone',
      'ms46Toys',
      'ms46Babble',
    ]),
    MilestoneBand(7, 13, 'msBand7to12', [
      'ms712Turns',
      'ms712Name',
      'ms712Words',
      'ms712Babble',
      'ms712First',
    ]),
    MilestoneBand(13, 25, 'msBand13to24', [
      'ms1324Point',
      'ms1324Follow',
      'ms1324Words',
    ]),
  ];

  /// The band for [ageMonths]; children older than 2 years use the last band.
  static MilestoneBand bandFor(int ageMonths) =>
      bands.firstWhere((b) => b.contains(ageMonths), orElse: () => bands.last);

  /// The band before [band], if any (shown so earlier skills are not missed).
  static MilestoneBand? previous(MilestoneBand band) {
    final i = bands.indexOf(band);
    return i > 0 ? bands[i - 1] : null;
  }
}
