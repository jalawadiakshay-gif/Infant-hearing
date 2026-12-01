import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/data/models/v2/child.dart';

void main() {
  final original = Child(
    childId: 'c1',
    childCode: 'BSV-MH-2606-ABC123',
    rchId: '123456789012',
    name: 'Baby',
    dob: DateTime(2026, 5, 1),
    gender: 'F',
    parentName: 'Parent',
    parentPhone: '9876543210',
    village: 'Kakati',
    createdBy: 'asha1',
    birthWeight: 2.1,
    gestationalAge: 35,
    birthType: 'C-Section',
    riskNicu: true,
    nicuDuration: 9,
    hospitalName: 'District Hospital',
    lastScreeningDate: DateTime(2026, 5, 20),
    lastScreeningType: 'q',
    lastScreeningResult: 'monitor',
    status: 'monitor',
  );

  test('editing can clear optional details', () {
    final edited = original.withEditedDetails(
      name: 'Baby',
      dob: original.dob,
      gender: 'F',
      parentName: 'Parent',
      parentPhone: '9876543210',
      village: null,
      rchId: null,
      birthWeight: null,
      gestationalAge: null,
      birthType: null,
      riskNicu: false,
      nicuDuration: 9,
      hospitalName: null,
    );
    expect(edited.village, isNull);
    expect(edited.rchId, isNull);
    expect(edited.birthWeight, isNull);
    expect(edited.gestationalAge, isNull);
    expect(edited.birthType, isNull);
    expect(edited.hospitalName, isNull);
    expect(edited.riskNicu, isFalse);
    expect(edited.nicuDuration, isNull, reason: 'NICU days are dropped when NICU is unticked');
  });

  test('editing keeps identity and screening history', () {
    final edited = original.withEditedDetails(
      name: 'Baby Renamed',
      dob: original.dob,
      gender: 'F',
      parentName: 'Parent',
      parentPhone: '9876543210',
      village: 'Kakati',
      rchId: '123456789012',
      birthWeight: 2.3,
      gestationalAge: 36,
      birthType: 'C-Section',
      riskNicu: true,
      nicuDuration: 7,
      hospitalName: 'District Hospital',
    );
    expect(edited.name, 'Baby Renamed');
    expect(edited.birthWeight, 2.3);
    expect(edited.nicuDuration, 7);
    expect(edited.childId, 'c1');
    expect(edited.childCode, 'BSV-MH-2606-ABC123');
    expect(edited.createdBy, 'asha1');
    expect(edited.status, 'monitor');
    expect(edited.lastScreeningResult, 'monitor');
    expect(edited.lastScreeningDate, DateTime(2026, 5, 20));
  });
}
