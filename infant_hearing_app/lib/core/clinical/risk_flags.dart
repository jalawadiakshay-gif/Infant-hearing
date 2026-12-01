import '../../data/models/v2/child.dart';

/// Birth-history risk indicators for hearing loss that the app records at
/// registration (subset of the JCIH 2019 risk-indicator list).
/// Returns localisation keys.
List<String> riskFlagKeys(Child c) {
  return [
    if (c.riskNicu) (c.nicuDuration != null && c.nicuDuration! > 5) ? 'riskNicu5' : 'riskNicu',
    if (c.gestationalAge != null && c.gestationalAge! > 0 && c.gestationalAge! < 37) 'riskPreterm',
    if (c.birthWeight != null && c.birthWeight! > 0 && c.birthWeight! < 1.5) 'riskVlbw'
    else if (c.birthWeight != null && c.birthWeight! > 0 && c.birthWeight! < 2.5) 'riskLbw',
  ];
}
