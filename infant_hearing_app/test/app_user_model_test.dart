import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/core/app_info.dart';
import 'package:infant_hearing_app/data/models/v2/app_user.dart';

void main() {
  group('account deletion request', () {
    final asked = DateTime(2026, 12, 6, 10, 30);
    final stored = {
      'name': 'Parent',
      'phone': '9876543210',
      'role': 'parent',
      'relationshipToChild': 'Mother',
      'createdAt': Timestamp.fromDate(DateTime(2026, 11, 1)),
      'deletionRequestedAt': Timestamp.fromDate(asked),
    };

    test('is read from the stored profile', () {
      final user = AppUser.fromMap('u1', stored);
      expect(user.uid, 'u1');
      expect(user.deletionRequestedAt, asked);
      expect(AppUser.fromMap('u1', {...stored}..remove('deletionRequestedAt')).deletionRequestedAt, isNull);
    });

    test('a profile save never writes it (cannot cancel or invent a request)', () {
      final user = AppUser.fromMap('u1', stored);
      expect(user.toFirestore().containsKey('deletionRequestedAt'), isFalse);
      expect(user.withDeletionRequest(null).toFirestore().containsKey('deletionRequestedAt'), isFalse);
    });

    test('edits keep it; withDeletionRequest sets and clears it', () {
      final user = AppUser.fromMap('u1', stored);
      expect(user.copyWith(name: 'New name').deletionRequestedAt, asked);

      final cancelled = user.withDeletionRequest(null);
      expect(cancelled.deletionRequestedAt, isNull);
      expect(cancelled.name, 'Parent');
      expect(cancelled.relationshipToChild, 'Mother');
      expect(cancelled.createdAt, DateTime(2026, 11, 1));
      expect(cancelled.isProfileComplete, isTrue);

      final again = cancelled.withDeletionRequest(asked);
      expect(again.deletionRequestedAt, asked);
      expect(again.toFirestore(), user.toFirestore());
    });
  });

  group('app version label', () {
    test('version and build number', () {
      expect(AppInfo.format('1.0.2', '3'), '1.0.2 (3)');
      expect(AppInfo.format('1.0.2', ''), '1.0.2');
      expect(AppInfo.format('1.0.2', '0'), '1.0.2');
      expect(AppInfo.format('', '3'), '');
    });

    test('is empty, not an error, where the platform has no version (tests)', () async {
      expect(await AppInfo.versionLabel(), isA<String>());
    });
  });
}
