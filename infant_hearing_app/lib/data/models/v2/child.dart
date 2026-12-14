import 'package:cloud_firestore/cloud_firestore.dart';

/// Unified model for an infant/child registered in the system.
/// Replaces legacy BabyModel and ChildModel.
class Child {
  final String childId;

  /// Human-readable unique code shown to caregivers and ASHA workers.
  /// Format: BSV-MH-YYMM-XXXXXX (e.g. BSV-MH-2608-K7Q2MZ); older records have 4 digits.
  final String? childCode;

  /// Government RCH-portal / MCP-card number recorded by the ASHA worker,
  /// so the record can be matched with the official child register.
  final String? rchId;

  final String name;
  final DateTime dob;
  final String gender; // 'M', 'F', 'O'
  final String parentName;
  final String parentPhone;
  final String? village;

  /// UID of whoever registered the baby (a parent or an ASHA worker).
  final String createdBy;

  /// The ASHA worker the programme assigned to this baby — usually for a baby
  /// the family registered themselves. Set only from the admin dashboard; that
  /// worker then sees the baby and can screen it, visit it and refer it.
  final String? assignedAsha;

  /// Name and mobile number of [assignedAsha], copied by the dashboard so the
  /// family can contact the worker (the app cannot read worker profiles).
  final String? assignedAshaName;
  final String? assignedAshaPhone;

  // Birth Details & Medical Information
  final double? birthWeight;
  final int? gestationalAge;
  final String? birthType;

  // Risk factors
  final bool riskNicu;
  final int? nicuDuration;

  // Hospital
  final String? hospitalName;
  final String? pediatricianName;

  // Screening status input
  final String? hearingScreeningStatus;

  // Denormalized data
  final DateTime? lastScreeningDate;
  final String? lastScreeningType; // 'q', 'boa'
  final String? lastScreeningResult; // 'pass', 'refer', 'monitor'
  final String? status; // 'new', 'pass', 'refer', 'monitor'

  // Embedded followup (max 1 active followup)
  final DateTime? followupDate;
  final String? followupNotes;
  final bool? followupDone;

  final DateTime? createdAt;

  const Child({
    required this.childId,
    this.childCode,
    this.rchId,
    required this.name,
    required this.dob,
    required this.gender,
    required this.parentName,
    required this.parentPhone,
    this.village,
    required this.createdBy,
    this.assignedAsha,
    this.assignedAshaName,
    this.assignedAshaPhone,
    this.birthWeight,
    this.gestationalAge,
    this.birthType,
    this.riskNicu = false,
    this.nicuDuration,
    this.hospitalName,
    this.pediatricianName,
    this.hearingScreeningStatus,
    this.lastScreeningDate,
    this.lastScreeningType,
    this.lastScreeningResult,
    this.status,
    this.followupDate,
    this.followupNotes,
    this.followupDone,
    this.createdAt,
  });

  factory Child.fromFirestore(DocumentSnapshot doc) =>
      Child.fromMap(doc.id, doc.data() as Map<String, dynamic>);

  factory Child.fromMap(String id, Map<String, dynamic> data) {
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

    // Parse nested risk map
    final risk = data['risk'] as Map<String, dynamic>? ?? {};

    // Parse nested lastScreening map
    final last = data['lastScreening'] as Map<String, dynamic>?;

    // Parse nested followup map
    final fu = data['followup'] as Map<String, dynamic>?;

    return Child(
      childId: id,
      childCode: data['childCode'] as String?,
      rchId: data['rchId'] as String?,
      name: data['name'] ?? '',
      dob: (data['dob'] as Timestamp).toDate(),
      gender: data['gender'] ?? '',
      parentName: data['parentName'] ?? '',
      parentPhone: data['parentPhone'] ?? '',
      village: data['village'],
      createdBy: data['createdBy'] ?? '',
      assignedAsha: text(data['assignedAsha']),
      assignedAshaName: text(data['assignedAshaName']),
      assignedAshaPhone: text(data['assignedAshaPhone']),
      birthWeight: (data['birthWeight'] as num?)?.toDouble(),
      gestationalAge: data['gestationalAge'] as int?,
      birthType: data['birthType'] as String?,
      riskNicu: risk['nicu'] ?? false,
      nicuDuration: risk['nicuDuration'] as int?,
      hospitalName: data['hospitalName'] as String?,
      pediatricianName: data['pediatricianName'] as String?,
      hearingScreeningStatus: data['hearingScreeningStatus'] as String?,
      lastScreeningDate: (last?['date'] as Timestamp?)?.toDate(),
      lastScreeningType: last?['type'],
      lastScreeningResult: last?['result'],
      status: data['status'],
      followupDate: (fu?['date'] as Timestamp?)?.toDate(),
      followupNotes: fu?['notes'],
      followupDone: fu?['done'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  /// The fields the app writes. The ASHA assignment is never written here:
  /// only the dashboard sets it (the security rules refuse it from the app).
  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'dob': Timestamp.fromDate(dob),
      'gender': gender,
      'parentName': parentName,
      'parentPhone': parentPhone,
      'village': village,
      'createdBy': createdBy,
      if (childCode != null) 'childCode': childCode,
      if (rchId != null && rchId!.isNotEmpty) 'rchId': rchId,
      'birthWeight': birthWeight,
      'gestationalAge': gestationalAge,
      'birthType': birthType,
      'hospitalName': hospitalName,
      'pediatricianName': pediatricianName,
      'hearingScreeningStatus': hearingScreeningStatus,
      'risk': {
        'nicu': riskNicu,
        'nicuDuration': nicuDuration,
      },
      if (lastScreeningDate != null) 'lastScreening': {
        'date': Timestamp.fromDate(lastScreeningDate!),
        'type': lastScreeningType,
        'result': lastScreeningResult,
      },
      if (status != null) 'status': status,
      if (followupDate != null) 'followup': {
        'date': Timestamp.fromDate(followupDate!),
        'notes': followupNotes,
        'done': followupDone ?? false,
      },
      // Device time, so a record made offline has its date at once.
      'createdAt': Timestamp.fromDate(createdAt ?? DateTime.now()),
    };
  }

  /// Applies the values from the edit form. Unlike [copyWith], a null here
  /// *clears* the stored value — e.g. a birth weight or RCH number entered by
  /// mistake can be removed. NICU days are dropped when NICU is unticked.
  Child withEditedDetails({
    required String name,
    required DateTime dob,
    required String gender,
    required String parentName,
    required String parentPhone,
    required String? village,
    required String? rchId,
    required double? birthWeight,
    required int? gestationalAge,
    required String? birthType,
    required bool riskNicu,
    required int? nicuDuration,
    required String? hospitalName,
  }) {
    return Child(
      childId: childId,
      childCode: childCode,
      rchId: rchId,
      name: name,
      dob: dob,
      gender: gender,
      parentName: parentName,
      parentPhone: parentPhone,
      village: village,
      createdBy: createdBy,
      assignedAsha: assignedAsha,
      assignedAshaName: assignedAshaName,
      assignedAshaPhone: assignedAshaPhone,
      birthWeight: birthWeight,
      gestationalAge: gestationalAge,
      birthType: birthType,
      riskNicu: riskNicu,
      nicuDuration: riskNicu ? nicuDuration : null,
      hospitalName: hospitalName,
      pediatricianName: pediatricianName,
      hearingScreeningStatus: hearingScreeningStatus,
      lastScreeningDate: lastScreeningDate,
      lastScreeningType: lastScreeningType,
      lastScreeningResult: lastScreeningResult,
      status: status,
      followupDate: followupDate,
      followupNotes: followupNotes,
      followupDone: followupDone,
      createdAt: createdAt,
    );
  }

  Child copyWith({
    String? childId,
    String? childCode,
    String? rchId,
    String? name,
    DateTime? dob,
    String? gender,
    String? parentName,
    String? parentPhone,
    String? village,
    double? birthWeight,
    int? gestationalAge,
    String? birthType,
    bool? riskNicu,
    int? nicuDuration,
    String? hospitalName,
    String? pediatricianName,
    String? hearingScreeningStatus,
    DateTime? lastScreeningDate,
    String? lastScreeningType,
    String? lastScreeningResult,
    String? status,
    DateTime? followupDate,
    String? followupNotes,
    bool? followupDone,
  }) {
    return Child(
      childId: childId ?? this.childId,
      childCode: childCode ?? this.childCode,
      rchId: rchId ?? this.rchId,
      name: name ?? this.name,
      dob: dob ?? this.dob,
      gender: gender ?? this.gender,
      parentName: parentName ?? this.parentName,
      parentPhone: parentPhone ?? this.parentPhone,
      village: village ?? this.village,
      createdBy: createdBy,
      assignedAsha: assignedAsha,
      assignedAshaName: assignedAshaName,
      assignedAshaPhone: assignedAshaPhone,
      birthWeight: birthWeight ?? this.birthWeight,
      gestationalAge: gestationalAge ?? this.gestationalAge,
      birthType: birthType ?? this.birthType,
      riskNicu: riskNicu ?? this.riskNicu,
      nicuDuration: nicuDuration ?? this.nicuDuration,
      hospitalName: hospitalName ?? this.hospitalName,
      pediatricianName: pediatricianName ?? this.pediatricianName,
      hearingScreeningStatus: hearingScreeningStatus ?? this.hearingScreeningStatus,
      lastScreeningDate: lastScreeningDate ?? this.lastScreeningDate,
      lastScreeningType: lastScreeningType ?? this.lastScreeningType,
      lastScreeningResult: lastScreeningResult ?? this.lastScreeningResult,
      status: status ?? this.status,
      followupDate: followupDate ?? this.followupDate,
      followupNotes: followupNotes ?? this.followupNotes,
      followupDone: followupDone ?? this.followupDone,
      createdAt: createdAt,
    );
  }

  /// An ASHA worker has been assigned to this baby.
  bool get hasAssignedAsha => assignedAsha != null;

  /// [uid] is the ASHA worker assigned to this baby but did not register it:
  /// a baby the family registered, or one the dashboard moved to [uid] from
  /// the worker who registered it.
  bool isAssignedTo(String uid) => assignedAsha == uid && createdBy != uid;

  /// For an ASHA worker [ashaUid] (never ask it for a parent): she registered
  /// the baby, but the programme has since assigned it to another ASHA worker
  /// on the dashboard. It is that worker's baby now, so it is no longer part
  /// of her work (lists, alerts, reminders). A parent's baby with an assigned
  /// worker is still the parent's: BabyProvider applies this to workers only.
  bool isGivenToAnotherWorker(String ashaUid) =>
      createdBy == ashaUid && assignedAsha != null && assignedAsha != ashaUid;

  int get ageMonths {
    final now = DateTime.now();
    int months = (now.year - dob.year) * 12 + now.month - dob.month;
    if (now.day < dob.day) months--;
    return months < 0 ? 0 : months;
  }

  @override
  String toString() => 'Child(id: $childId, code: $childCode, name: $name)';
}
