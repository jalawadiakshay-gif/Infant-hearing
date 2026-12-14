import 'package:cloud_firestore/cloud_firestore.dart';

/// Unified model for a Followup visit.
/// Stored in a separate 'followups' collection to allow multiple followups per child.
class Followup {
  final String followupId;
  final String childId;
  final String ashaId;
  final String? screeningId; // The screening that triggered this followup (optional)
  final DateTime visitDate;
  final bool completed;
  final DateTime? completedAt;

  /// Who marked the visit done — the ASHA worker assigned to a baby can close
  /// a visit that the family's own screening scheduled. A visit closed
  /// automatically by a new screening is credited to whoever did that
  /// screening. Null on older records and on visits closed on the dashboard.
  final String? completedBy;
  final String? notes;

  /// Why the visit is needed — one of [FollowupPurpose] values
  /// ('repeat_q', 'boa', 'repeat_boa', 'audiology', 'general').
  final String? purpose;

  /// How a completed visit ended — one of [VisitOutcome] values.
  final String? outcome;
  final DateTime? createdAt;

  const Followup({
    required this.followupId,
    required this.childId,
    required this.ashaId,
    this.screeningId,
    required this.visitDate,
    this.completed = false,
    this.completedAt,
    this.completedBy,
    this.notes,
    this.purpose,
    this.outcome,
    this.createdAt,
  });

  factory Followup.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Followup(
      followupId: doc.id,
      childId: data['childId'] ?? '',
      ashaId: data['ashaId'] ?? '',
      screeningId: data['screeningId'],
      visitDate: (data['visitDate'] as Timestamp).toDate(),
      completed: data['completed'] ?? false,
      completedAt: (data['completedAt'] as Timestamp?)?.toDate(),
      completedBy: data['completedBy'] is String ? data['completedBy'] as String : null,
      notes: data['notes'],
      purpose: data['purpose'] as String?,
      outcome: data['outcome'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'childId': childId,
      'ashaId': ashaId,
      if (screeningId != null) 'screeningId': screeningId,
      'visitDate': Timestamp.fromDate(visitDate),
      'completed': completed,
      if (completedAt != null) 'completedAt': Timestamp.fromDate(completedAt!),
      if (notes != null) 'notes': notes,
      if (purpose != null) 'purpose': purpose,
      if (outcome != null) 'outcome': outcome,
      // Device time, so a record made offline has its date at once.
      'createdAt': Timestamp.fromDate(createdAt ?? DateTime.now()),
    };
  }

  Followup copyWith({
    String? ashaId,
    DateTime? visitDate,
    bool? completed,
    DateTime? completedAt,
    String? notes,
  }) {
    return Followup(
      followupId: followupId,
      childId: childId,
      ashaId: ashaId ?? this.ashaId,
      screeningId: screeningId,
      visitDate: visitDate ?? this.visitDate,
      completed: completed ?? this.completed,
      completedAt: completedAt ?? this.completedAt,
      completedBy: completedBy,
      notes: notes ?? this.notes,
      purpose: purpose,
      outcome: outcome,
      createdAt: createdAt,
    );
  }

  /// Credited to [uid] in the monthly report: [uid] closed it, or it is
  /// theirs and nobody else is recorded as having closed it.
  bool isWorkOf(String uid) => completedBy == null ? ashaId == uid : completedBy == uid;

  bool get isOverdue {
    if (completed) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return visitDate.isBefore(today);
  }

  bool get isDueToday {
    final now = DateTime.now();
    return !completed &&
        visitDate.year == now.year &&
        visitDate.month == now.month &&
        visitDate.day == now.day;
  }

  @override
  String toString() => 'Followup(id: $followupId, date: $visitDate, completed: $completed)';
}

/// Reasons a follow-up visit is scheduled (stored in `followups.purpose`).
abstract class FollowupPurpose {
  static const repeatQuestionnaire = 'repeat_q';
  static const boa = 'boa';
  static const repeatBoa = 'repeat_boa';
  static const audiology = 'audiology';
  static const general = 'general';
}

/// How a follow-up visit ended (stored in `followups.outcome`).
abstract class VisitOutcome {
  /// Visit done as planned.
  static const done = 'done';

  /// Family declined the screening / referral.
  static const refused = 'refused';

  /// Family moved out of the area.
  static const moved = 'moved';
}
