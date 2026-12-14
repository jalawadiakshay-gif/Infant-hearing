import 'package:cloud_firestore/cloud_firestore.dart';

/// Unified model for all humans in the system (ASHA, Parent, Clinician, Admin).
/// Replaces legacy UserModel, AshaWorkerModel, AshaModel.
class AppUser {
  final String uid;
  final String name;
  final String phone;
  final String role; // 'asha', 'parent', 'clinician', 'admin'
  final String lang; // 'en', 'hi', 'kn', 'mr'
  final String? district;
  final String? village;
  final String? fcmToken;
  final String? email;
  final String? relationshipToChild;
  final String? emergencyContact;
  final String? preferredHospital;
  final String? detailedAddress;
  final String? city;
  final String? state;
  /// Government ASHA identifier (ASHA workers only).
  final String? ashaId;
  /// Primary Health Centre / sub-centre the ASHA worker reports to.
  final String? phc;
  final DateTime? createdAt;

  /// When this person asked for the account and its records to be deleted
  /// (Profile → Delete my account); null if they have not. The programme team
  /// carries it out from the admin dashboard. Written only by
  /// [AppFirestoreService.setDeletionRequest], never by [toFirestore], so a
  /// profile save cannot cancel or invent a request.
  final DateTime? deletionRequestedAt;

  const AppUser({
    required this.uid,
    required this.name,
    required this.phone,
    required this.role,
    this.lang = 'en',
    this.district,
    this.village,
    this.fcmToken,
    this.email,
    this.relationshipToChild,
    this.emergencyContact,
    this.preferredHospital,
    this.detailedAddress,
    this.city,
    this.state,
    this.ashaId,
    this.phc,
    this.createdAt,
    this.deletionRequestedAt,
  });

  factory AppUser.fromFirestore(DocumentSnapshot doc) =>
      AppUser.fromMap(doc.id, doc.data() as Map<String, dynamic>);

  factory AppUser.fromMap(String uid, Map<String, dynamic> data) {
    return AppUser(
      uid: uid,
      name: data['name'] ?? '',
      phone: data['phone'] ?? '',
      role: data['role'] ?? 'parent',
      lang: data['lang'] ?? 'en',
      district: data['district'],
      village: data['village'],
      fcmToken: data['fcmToken'],
      email: data['email'],
      relationshipToChild: data['relationshipToChild'],
      emergencyContact: data['emergencyContact'],
      preferredHospital: data['preferredHospital'],
      detailedAddress: data['detailedAddress'],
      city: data['city'],
      state: data['state'],
      ashaId: data['ashaId'] as String?,
      phc: data['phc'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      deletionRequestedAt: (data['deletionRequestedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'phone': phone,
      'role': role,
      'lang': lang,
      'district': district,
      'village': village,
      'fcmToken': fcmToken,
      'email': email,
      'relationshipToChild': relationshipToChild,
      'emergencyContact': emergencyContact,
      'preferredHospital': preferredHospital,
      'detailedAddress': detailedAddress,
      'city': city,
      'state': state,
      if (ashaId != null) 'ashaId': ashaId,
      if (phc != null) 'phc': phc,
      // Only when known: profiles are saved with merge, so writing a new
      // time here on every save would overwrite the real creation date.
      if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
    };
  }

  AppUser copyWith({
    String? name,
    String? phone,
    String? role,
    String? lang,
    String? district,
    String? village,
    String? fcmToken,
    String? email,
    String? relationshipToChild,
    String? emergencyContact,
    String? preferredHospital,
    String? detailedAddress,
    String? city,
    String? state,
    String? ashaId,
    String? phc,
  }) {
    return AppUser(
      uid: uid,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      lang: lang ?? this.lang,
      district: district ?? this.district,
      village: village ?? this.village,
      fcmToken: fcmToken ?? this.fcmToken,
      email: email ?? this.email,
      relationshipToChild: relationshipToChild ?? this.relationshipToChild,
      emergencyContact: emergencyContact ?? this.emergencyContact,
      preferredHospital: preferredHospital ?? this.preferredHospital,
      detailedAddress: detailedAddress ?? this.detailedAddress,
      city: city ?? this.city,
      state: state ?? this.state,
      ashaId: ashaId ?? this.ashaId,
      phc: phc ?? this.phc,
      createdAt: createdAt,
      deletionRequestedAt: deletionRequestedAt,
    );
  }

  /// This profile with a deletion request made at [at] (null: withdrawn).
  AppUser withDeletionRequest(DateTime? at) => AppUser(
        uid: uid,
        name: name,
        phone: phone,
        role: role,
        lang: lang,
        district: district,
        village: village,
        fcmToken: fcmToken,
        email: email,
        relationshipToChild: relationshipToChild,
        emergencyContact: emergencyContact,
        preferredHospital: preferredHospital,
        detailedAddress: detailedAddress,
        city: city,
        state: state,
        ashaId: ashaId,
        phc: phc,
        createdAt: createdAt,
        deletionRequestedAt: at,
      );

  bool get isAsha => role == 'asha';
  bool get isAdmin => role == 'admin';
  bool get isClinician => role == 'clinician';
  bool get isParent => role == 'parent';

  /// A parent profile is complete once the guardian form has been saved
  /// (the auto-created login profile only has name/phone).
  bool get isProfileComplete =>
      name.trim().isNotEmpty &&
      (relationshipToChild?.trim().isNotEmpty ?? false);

  String get userId => uid; // Alias for backward compatibility

  @override
  String toString() => 'AppUser(uid: $uid, name: $name, role: $role)';
}
