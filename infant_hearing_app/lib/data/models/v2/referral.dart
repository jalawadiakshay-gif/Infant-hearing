import 'package:cloud_firestore/cloud_firestore.dart';

/// Unified model for a Referral.
/// Stored in a separate 'referrals' collection to track workflow lifecycle.
class Referral {
  final String referralId;
  final String childId;
  final String ashaId;
  final String screeningId; // The screening that triggered this referral
  final String reason;
  final String hospital;
  final String status; // 'pending', 'scheduled', 'visited', 'tested', 'resolved'
  final DateTime date;
  final String? notes;

  /// Result of the diagnostic test at the hospital — one of
  /// [ReferralOutcome] values, or null while unknown.
  final String? outcome;
  final DateTime? updatedAt;
  final DateTime? createdAt;

  const Referral({
    required this.referralId,
    required this.childId,
    required this.ashaId,
    required this.screeningId,
    required this.reason,
    required this.hospital,
    required this.status,
    required this.date,
    this.notes,
    this.outcome,
    this.updatedAt,
    this.createdAt,
  });

  factory Referral.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Referral(
      referralId: doc.id,
      childId: data['childId'] ?? '',
      ashaId: data['ashaId'] ?? '',
      screeningId: data['screeningId'] ?? '',
      reason: data['reason'] ?? '',
      hospital: data['hospital'] ?? '',
      status: data['status'] ?? 'pending',
      date: (data['date'] as Timestamp).toDate(),
      notes: data['notes'],
      outcome: data['outcome'] as String?,
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'childId': childId,
      'ashaId': ashaId,
      'screeningId': screeningId,
      'reason': reason,
      'hospital': hospital,
      'status': status,
      'date': Timestamp.fromDate(date),
      if (notes != null) 'notes': notes,
      if (outcome != null) 'outcome': outcome,
      // Device time, so a referral made offline has its dates at once.
      'updatedAt': Timestamp.fromDate(updatedAt ?? DateTime.now()),
      'createdAt': Timestamp.fromDate(createdAt ?? DateTime.now()),
    };
  }

  Referral copyWith({
    String? ashaId,
    String? reason,
    String? hospital,
    String? status,
    String? notes,
  }) {
    return Referral(
      referralId: referralId,
      childId: childId,
      ashaId: ashaId ?? this.ashaId,
      screeningId: screeningId,
      reason: reason ?? this.reason,
      hospital: hospital ?? this.hospital,
      status: status ?? this.status,
      date: date,
      notes: notes ?? this.notes,
      outcome: outcome,
      updatedAt: DateTime.now(),
      createdAt: createdAt,
    );
  }

  bool get isPending => status == 'pending';
  bool get isResolved => status == 'resolved';

  @override
  String toString() => 'Referral(id: $referralId, status: $status)';
}

/// Diagnostic result recorded on a referral (stored in `referrals.outcome`).
abstract class ReferralOutcome {
  /// Diagnostic test (OAE/ABR) showed normal hearing.
  static const normal = 'normal';

  /// Hearing loss confirmed — needs early intervention by 6 months.
  static const hearingLoss = 'hearing_loss';

  /// Inconclusive — the hospital asked for a repeat test.
  static const repeat = 'repeat';

  static const values = [normal, hearingLoss, repeat];
}
