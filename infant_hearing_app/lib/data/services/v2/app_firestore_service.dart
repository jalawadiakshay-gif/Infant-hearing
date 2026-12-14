import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';
import 'package:video_compress/video_compress.dart';
import 'package:infant_hearing_app/data/models/v2/app_user.dart';
import 'package:infant_hearing_app/data/models/v2/child.dart';
import 'package:infant_hearing_app/data/models/v2/screening.dart';
import 'package:infant_hearing_app/data/models/v2/referral.dart';
import 'package:infant_hearing_app/data/models/v2/followup.dart';
import 'package:infant_hearing_app/core/utils/combine_latest.dart';
import 'package:infant_hearing_app/data/services/v2/child_lists.dart';

export 'package:infant_hearing_app/data/services/v2/child_lists.dart' show ChildrenSnapshot;

// ── Video size limits ──────────────────────────────────────────────────────
/// Target after compression (used when re-encoding is needed).
const int _kMaxVideoBytes = 5 * 1024 * 1024; // 5 MB
/// Session videos at or below this size are uploaded AS RECORDED (the app's
/// own encoder already targets ~1 Mbit/s). Must stay under the 50 MB limit
/// in storage.rules.
const int _kUploadAsIsBytes = 45 * 1024 * 1024; // 45 MB

/// Result returned from [AppFirestoreService.uploadScreeningMedia].
/// Distinguishes success from partial/total failure so the UI can react.
class UploadResult {
  final String? videoUrl;
  final String? pdfUrl;
  final String? videoError; // Non-null if video upload failed or was skipped
  final String? pdfError;   // Non-null if PDF upload failed

  const UploadResult({
    this.videoUrl,
    this.pdfUrl,
    this.videoError,
    this.pdfError,
  });

  bool get videoUploaded => videoUrl != null;
  bool get pdfUploaded   => pdfUrl != null;

  /// True when at least one media item failed.
  bool get hasError => videoError != null || pdfError != null;
}

/// What the media upload queue needs from the backend (tests use a fake).
abstract interface class ScreeningMediaUploader {
  Future<UploadResult> uploadScreeningMedia(String screeningId, {String? videoPath, Uint8List? pdfBytes});
  Future<void> attachScreeningMedia(String screeningId, {String? videoUrl, String? pdfUrl});
}

/// Unified Firestore service for the Baalshravya app.
/// Replaces FirestoreService, AshaFirestoreService, and all ApiServices.
/// Uses native Firestore offline capabilities (no custom sync queue).
class AppFirestoreService implements ScreeningMediaUploader {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final Uuid _uuid = const Uuid();

  // ─── Users ─────────────────────────────────────────────────────────────────

  /// Whether the admin dashboard recorded the account [uid] as deleted
  /// (`deletedAccounts/{uid}`, which holds only the time). Asks the server,
  /// never the local copy; throws when it cannot be asked (e.g. offline).
  Future<bool> isAccountDeleted(String uid) async {
    final doc = await _db.collection('deletedAccounts').doc(uid).get(const GetOptions(source: Source.server));
    return doc.exists;
  }

  /// Get the current user's profile
  Future<AppUser?> getCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    final doc = await _db.collection('users').doc(user.uid).get();
    if (!doc.exists) return null;
    return AppUser.fromFirestore(doc);
  }

  /// Waits for a Firestore write, but never longer than [timeout].
  ///
  /// With offline persistence a write future only completes when the SERVER
  /// acknowledges it — offline that can take hours and would leave the UI
  /// spinning. After [timeout] the write stays safely queued in the local
  /// cache and syncs automatically. Returns true if acknowledged.
  Future<bool> _commit(Future<void> write, {Duration timeout = const Duration(seconds: 10)}) async {
    // Offline: the write is already in the local cache — don't make the
    // health worker wait for a server that cannot be reached.
    if (!await isOnline()) {
      unawaited(write.catchError((Object e) {
        debugPrint('[AppFirestoreService] queued write failed: $e');
      }));
      return false;
    }
    try {
      await write.timeout(timeout);
      return true;
    } on TimeoutException {
      unawaited(write.catchError((Object e) {
        debugPrint('[AppFirestoreService] queued write failed: $e');
      }));
      return false;
    }
  }

  /// True when the phone reports any network connection.
  Future<bool> isOnline() async {
    try {
      final r = await Connectivity().checkConnectivity();
      return r.any((c) => c != ConnectivityResult.none);
    } catch (_) {
      return true; // unknown — behave as before (wait with a timeout)
    }
  }

  /// Waits until every locally saved change has reached the server.
  /// Returns false if that did not happen within [timeout].
  Future<bool> waitForSync({Duration timeout = const Duration(seconds: 20)}) async {
    try {
      await _db.waitForPendingWrites().timeout(timeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Create or update user profile
  Future<void> saveUser(AppUser user) async {
    await _commit(_db.collection('users').doc(user.uid).set(
          user.toFirestore(),
          SetOptions(merge: true),
        ));
  }

  /// Records (or, with [at] null, withdraws) the user's request to delete
  /// the account and its records. The app cannot delete records itself (the
  /// security rules forbid it); the programme team does it from the admin
  /// dashboard, which lists every profile with `deletionRequestedAt`.
  /// Device time, not a server timestamp: the app reads it back, also offline.
  Future<void> setDeletionRequest(String uid, DateTime? at) async {
    await _commit(_db.collection('users').doc(uid).set(
          {'deletionRequestedAt': at == null ? FieldValue.delete() : Timestamp.fromDate(at)},
          SetOptions(merge: true),
        ));
  }

  // ─── Children ──────────────────────────────────────────────────────────────

  /// The babies [uid] registered, with whether the answer came only from the
  /// phone's cache (used to avoid treating "not loaded yet" as "none"). For
  /// an ASHA worker ([includeAssigned]) also the babies the programme
  /// assigned to them — usually babies their families registered.
  ///
  /// Sorted on the device (newest first) so the list never depends on a
  /// composite index being deployed.
  Stream<ChildrenSnapshot> watchChildren(String uid, {bool includeAssigned = false}) {
    Stream<ChildrenSnapshot> where(String field) => _db
        .collection('children')
        .where(field, isEqualTo: uid)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) => (
              children: snapshot.docs.map((doc) => Child.fromFirestore(doc)).toList(),
              fromCache: snapshot.metadata.isFromCache,
            ));

    final own = where('createdBy').map((s) => (children: sortNewestFirst(s.children), fromCache: s.fromCache));
    if (!includeAssigned) return own;
    // A failing second list (e.g. security rules older than this app) must
    // never hide the worker's own babies: it then counts as "none assigned".
    final assigned = where('assignedAsha').transform(
      StreamTransformer<ChildrenSnapshot, ChildrenSnapshot>.fromHandlers(
        handleError: (Object e, StackTrace _, EventSink<ChildrenSnapshot> sink) {
          debugPrint('[AppFirestoreService] assigned babies not available: $e');
          sink.add((children: const <Child>[], fromCache: false));
        },
      ),
    );
    return combineLatest2(own, assigned, mergeOwnAndAssigned);
  }

  /// Profile of the signed-in user, answered from the device cache when
  /// possible (fast and offline-safe), otherwise from the server.
  Future<AppUser?> getCurrentUserCachedFirst({Duration timeout = const Duration(seconds: 8)}) async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final ref = _db.collection('users').doc(user.uid);
    try {
      final cached = await ref.get(const GetOptions(source: Source.cache));
      if (cached.exists) {
        // Refresh the cache in the background for next time.
        unawaited(ref.get().then((_) {}, onError: (_) {}));
        return AppUser.fromFirestore(cached);
      }
    } catch (_) {
      // Not in cache — fall through to the server.
    }
    final doc = await ref.get().timeout(timeout);
    return doc.exists ? AppUser.fromFirestore(doc) : null;
  }

  /// Register a new child
  Future<String> registerChild(Child child) async {
    // Generate UUID if not provided (idempotency for offline retries)
    final docId = child.childId.isEmpty ? _uuid.v4() : child.childId;

    // Generate a human-readable child code if not already set
    // Format: BSV-MH-YYMM-XXXXXX (see _generateChildCode)
    final code = child.childCode?.isNotEmpty == true
        ? child.childCode!
        : _generateChildCode();

    final newChild = child.copyWith(childId: docId, childCode: code);

    await _commit(_db.collection('children').doc(docId).set(newChild.toFirestore()));
    return docId;
  }

  /// Registers several children in one atomic batch (camp registration).
  /// Returns the new ids. Offline, the batch is queued and syncs later.
  Future<List<String>> registerChildren(List<Child> children) async {
    final batch = _db.batch();
    final ids = <String>[];
    for (final child in children) {
      final docId = child.childId.isEmpty ? _uuid.v4() : child.childId;
      final code = child.childCode?.isNotEmpty == true ? child.childCode! : _generateChildCode();
      batch.set(_db.collection('children').doc(docId), child.copyWith(childId: docId, childCode: code).toFirestore());
      ids.add(docId);
    }
    await _commit(batch.commit(), timeout: const Duration(seconds: 15));
    return ids;
  }

  /// Updates a child's registration details (never the screening status,
  /// which is owned by [updateChildScreeningStatus]).
  Future<void> updateChild(Child child) async {
    await _commit(_db.collection('children').doc(child.childId).set({
      'name': child.name,
      'dob': Timestamp.fromDate(child.dob),
      'gender': child.gender,
      'parentName': child.parentName,
      'parentPhone': child.parentPhone,
      'village': child.village,
      'rchId': (child.rchId ?? '').isEmpty ? null : child.rchId,
      'birthWeight': child.birthWeight,
      'gestationalAge': child.gestationalAge,
      'birthType': child.birthType,
      'hospitalName': child.hospitalName,
      'pediatricianName': child.pediatricianName,
      'risk': {
        'nicu': child.riskNicu,
        'nicuDuration': child.nicuDuration,
      },
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)));
  }

  /// Generates a human-readable child code.
  /// Format: BSV-MH-YYMM-XXXXXX
  ///   BSV    = Baalshravya
  ///   MH     = state prefix
  ///   YYMM   = 2-digit year + 2-digit month (e.g. 2608 for Aug 2026)
  ///   XXXXXX = 6 characters from a secure random generator, using an
  ///            alphabet without look-alike characters (no 0/O, 1/I/L, U).
  ///
  /// The previous 4-digit suffix came from the clock's microseconds: with
  /// ~100 registrations a month two babies would very likely share a code,
  /// and camp registration generated several codes within microseconds.
  static final Random _codeRandom = Random.secure();
  static const String _codeAlphabet = 'ABCDEFGHJKMNPQRSTVWXYZ23456789';

  String _generateChildCode() {
    final now = DateTime.now();
    final yy = now.year.toString().substring(2); // "26"
    final mm = now.month.toString().padLeft(2, '0'); // "08"
    final rand = List.generate(
      6,
      (_) => _codeAlphabet[_codeRandom.nextInt(_codeAlphabet.length)],
    ).join();
    return 'BSV-MH-$yy$mm-$rand';
  }

  /// Update child status/last screening after a screening.
  ///
  /// The date is the screening's own (device) time, not a server timestamp:
  /// a pending server timestamp reads as empty until the server answers, so
  /// offline the baby would still look "not screened" everywhere.
  Future<void> updateChildScreeningStatus(
    String childId, {
    required String result,
    required String type,
    DateTime? date,
  }) async {
    await _db.collection('children').doc(childId).set({
      'status': result,
      'lastScreening': {
        'date': Timestamp.fromDate(date ?? DateTime.now()),
        'type': type,
        'result': result,
      }
    }, SetOptions(merge: true));
  }

  // ─── Screenings ────────────────────────────────────────────────────────────

  /// Get screening history for a child
  /// Sorted on the device (newest first) — no composite index needed.
  Stream<List<Screening>> getScreeningsForChild(String childId) {
    return _db
        .collection('screenings')
        .where('childId', isEqualTo: childId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Screening.fromFirestore(doc))
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date)));
  }

  /// Most recent screenings conducted by a user (parent or ASHA worker).
  Stream<List<Screening>> getScreeningsByUser(String uid) {
    return _db
        .collection('screenings')
        .where('conductedBy', isEqualTo: uid)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Screening.fromFirestore(doc))
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date)));
  }

  /// Submit a new screening (BOA or Questionnaire). Never blocks for long
  /// when offline — see [submitScreeningWithStatus].
  Future<String> submitScreening(Screening screening) async {
    return (await submitScreeningWithStatus(screening)).id;
  }

  /// Writes the screening and the child's status.
  ///
  /// With offline persistence, a Firestore write future only completes once
  /// the SERVER acknowledges it — offline that can take hours. We therefore
  /// wait at most [ackTimeout]; after that the write stays safely queued in
  /// the local cache and syncs automatically ([acknowledged] = false).
  Future<({String id, bool acknowledged})> submitScreeningWithStatus(
    Screening screening, {
    Duration ackTimeout = const Duration(seconds: 12),
  }) async {
    final docId = screening.screeningId.isEmpty ? _uuid.v4() : screening.screeningId;

    final newScreening = screening.screeningId.isEmpty
        ? Screening(
            screeningId: docId,
            childId: screening.childId,
            conductedBy: screening.conductedBy,
            type: screening.type,
            result: screening.result,
            date: screening.date,
            isOffline: screening.isOffline,
            clipPath: screening.clipPath,
            createdAt: screening.createdAt,
            qAnswers: screening.qAnswers,
            qScore: screening.qScore,
            qRiskPct: screening.qRiskPct,
            qAgeMonths: screening.qAgeMonths,
            boaOutcome: screening.boaOutcome,
            boaNoiseDb: screening.boaNoiseDb,
            boaTrials: screening.boaTrials,
            videoUrl: screening.videoUrl,
            pdfUrl: screening.pdfUrl,
            boaVideoDurationMs: screening.boaVideoDurationMs,
            boaAiAgreement: screening.boaAiAgreement,
            boaAiModel: screening.boaAiModel,
            boaReliability: screening.boaReliability,
            boaVideoConsent: screening.boaVideoConsent,
          )
        : screening;

    final write = Future.wait([
      _db.collection('screenings').doc(docId).set(newScreening.toFirestore()),
      // Auto-update child status
      updateChildScreeningStatus(
        screening.childId,
        result: screening.result,
        type: screening.type,
        date: screening.date,
      ),
    ]);
    // Next clinical step (follow-up / referral) — runs in the background and
    // is offline-safe; never delays showing the result.
    unawaited(applyCarePlan(newScreening).catchError((Object e) {
      debugPrint('[AppFirestoreService] care plan failed: $e');
    }));
    if (!await isOnline()) {
      unawaited(write.then((_) {
        debugPrint('[AppFirestoreService] Screening $docId synced.');
      }).catchError((Object e) {
        debugPrint('[AppFirestoreService] Screening $docId sync failed: $e');
      }));
      return (id: docId, acknowledged: false);
    }
    try {
      await write.timeout(ackTimeout);
      return (id: docId, acknowledged: true);
    } on TimeoutException {
      debugPrint('[AppFirestoreService] Screening $docId queued offline; will sync later.');
      unawaited(write.then((_) {
        debugPrint('[AppFirestoreService] Screening $docId synced.');
      }).catchError((Object e) {
        debugPrint('[AppFirestoreService] Screening $docId sync failed: $e');
      }));
      return (id: docId, acknowledged: false);
    }
  }

  /// Adds Storage URLs to an existing screening (used by the upload queue).
  @override
  Future<void> attachScreeningMedia(String screeningId, {String? videoUrl, String? pdfUrl}) async {
    final data = <String, dynamic>{
      if (videoUrl != null) 'videoUrl': videoUrl,
      if (pdfUrl != null) 'pdfUrl': pdfUrl,
    };
    if (data.isEmpty) return;
    try {
      await _db
          .collection('screenings')
          .doc(screeningId)
          .set(data, SetOptions(merge: true))
          .timeout(const Duration(seconds: 12));
    } on TimeoutException {
      // Stays queued in the offline cache.
    }
  }

  /// Update clip path for a screening
  Future<void> updateScreeningClipPath(String screeningId, String clipPath) async {
    await _db.collection('screenings').doc(screeningId).update({
      'clipPath': clipPath,
    });
  }

  // ─── Video Compression ────────────────────────────────────────────────────

  /// Compresses [videoPath] to MediumQuality (targets ~4–5 MB for a 30-60s clip).
  ///
  /// Falls back to LowQuality if the file is still over [_kMaxVideoBytes].
  /// Audio track is stripped — BOA stimuli are played through the device speaker,
  /// not recorded, so the audio channel is always silent and wasted bytes.
  ///
  /// Returns the compressed file path. The original is preserved for local ML
  /// training. The returned temp file MUST be deleted by the caller after upload.
  Future<String> _compressVideo(String videoPath) async {
    debugPrint('[AppFirestoreService] Compressing video: $videoPath');

    final MediaInfo? info = await VideoCompress.compressVideo(
      videoPath,
      quality: VideoQuality.MediumQuality,
      deleteOrigin: false,  // preserve original for local ML training copies
      includeAudio: false,  // BOA recordings carry no useful audio
    );

    if (info == null || info.path == null) {
      throw Exception('[AppFirestoreService] video_compress returned null — compression failed.');
    }

    final sizeBytes = File(info.path!).lengthSync();
    debugPrint('[AppFirestoreService] MediumQuality → ${(sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB');

    // If still >5 MB, re-compress at LowQuality
    if (sizeBytes > _kMaxVideoBytes) {
      debugPrint('[AppFirestoreService] Still >5 MB — re-compressing at LowQuality…');
      final MediaInfo? info2 = await VideoCompress.compressVideo(
        info.path!,
        quality: VideoQuality.LowQuality,
        deleteOrigin: false,
        includeAudio: false,
      );
      if (info2 == null || info2.path == null) {
        throw Exception('[AppFirestoreService] LowQuality re-compression failed.');
      }
      final size2 = File(info2.path!).lengthSync();
      debugPrint('[AppFirestoreService] LowQuality → ${(size2 / (1024 * 1024)).toStringAsFixed(2)} MB');
      return info2.path!;
    }

    return info.path!;
  }

  // ─── Media Upload ──────────────────────────────────────────────────────────

  /// Uploads compressed screening media (video and PDF) to Firebase Storage.
  ///
  /// **Video is compressed to <5 MB before upload.**
  /// Returns an [UploadResult]. Callers MUST check [UploadResult.hasError] to
  /// surface failures in the UI or schedule a background retry.
  ///
  /// This method NEVER silently swallows errors — each error is captured in
  /// [UploadResult.videoError] / [UploadResult.pdfError] so the Firestore
  /// screening document is still saved even when media upload fails.
  @override
  Future<UploadResult> uploadScreeningMedia(
    String screeningId, {
    String? videoPath,
    Uint8List? pdfBytes,
  }) async {
    String? videoUrl;
    String? pdfUrl;
    String? videoError;
    String? pdfError;
    String? compressedPath; // tracked for cleanup in finally block

    final hasVideo = videoPath != null && videoPath.isNotEmpty;
    final hasPdf = pdfBytes != null && pdfBytes.isNotEmpty;
    // Don't start (and hang on) uploads when there is no network at all.
    if (hasVideo || hasPdf) {
      try {
        final online = (await Connectivity().checkConnectivity())
            .any((r) => r != ConnectivityResult.none);
        if (!online) {
          return UploadResult(
            videoError: hasVideo ? 'Offline — will upload when online' : null,
            pdfError: hasPdf ? 'Offline — will upload when online' : null,
          );
        }
      } catch (_) {
        // Connectivity check unavailable — just try.
      }
      // Storage takes a screening's files only once the screening itself is
      // in Firestore (storage.rules checks who did the test), so a screening
      // saved offline goes up first. If that takes too long, try anyway: a
      // refused upload stays in the queue for the next try.
      await waitForSync(timeout: const Duration(seconds: 15));
    }

    // ── 1. VIDEO ───────────────────────────────────────────────────────────
    if (videoPath != null && videoPath.isNotEmpty) {
      final sourceFile = File(videoPath);
      if (!sourceFile.existsSync()) {
        videoError = 'Video file not found on device: $videoPath';
        debugPrint('[AppFirestoreService] ⚠ $videoError');
      } else {
        try {
          // Keep the full-quality session video when it is already small
          // enough; only re-encode oversized (e.g. iOS plugin) recordings.
          compressedPath = sourceFile.lengthSync() <= _kUploadAsIsBytes
              ? videoPath
              : await _compressVideo(videoPath);
          final ref = _storage.ref().child('screenings/$screeningId/video.mp4');
          final upload = ref.putFile(
            File(compressedPath),
            SettableMetadata(contentType: 'video/mp4'),
          );
          final task = await upload.timeout(const Duration(minutes: 6), onTimeout: () async {
            await upload.cancel();
            throw TimeoutException('Video upload timed out (slow connection)');
          });
          videoUrl = await task.ref.getDownloadURL();
          debugPrint('[AppFirestoreService] ✓ Video uploaded: $videoUrl');
        } catch (e, st) {
          videoError = 'Video upload failed: $e';
          debugPrint('[AppFirestoreService] ✗ $videoError\n$st');
        } finally {
          // Always delete the temp compressed file — original is kept intact
          if (compressedPath != null && compressedPath != videoPath) {
            try {
              final tmp = File(compressedPath);
              if (tmp.existsSync()) tmp.deleteSync();
              debugPrint('[AppFirestoreService] Temp compressed file cleaned up.');
            } catch (_) {}
          }
          VideoCompress.cancelCompression();
        }
      }
    }

    // ── 2. PDF ─────────────────────────────────────────────────────────────
    if (pdfBytes != null && pdfBytes.isNotEmpty) {
      try {
        final ref = _storage.ref().child('screenings/$screeningId/report.pdf');
        final upload = ref.putData(
          pdfBytes,
          SettableMetadata(contentType: 'application/pdf'),
        );
        final task = await upload.timeout(const Duration(seconds: 90), onTimeout: () async {
          await upload.cancel();
          throw TimeoutException('PDF upload timed out (slow connection)');
        });
        pdfUrl = await task.ref.getDownloadURL();
        debugPrint('[AppFirestoreService] ✓ PDF uploaded: $pdfUrl');
      } catch (e, st) {
        pdfError = 'PDF upload failed: $e';
        debugPrint('[AppFirestoreService] ✗ $pdfError\n$st');
      }
    }

    return UploadResult(
      videoUrl: videoUrl,
      pdfUrl: pdfUrl,
      videoError: videoError,
      pdfError: pdfError,
    );
  }

  // ─── Referrals ─────────────────────────────────────────────────────────────

  /// Get all referrals for a child (newest first). Sorted on the device so
  /// no composite index is required.
  Stream<List<Referral>> getReferralsForChild(String childId) {
    return _db
        .collection('referrals')
        .where('childId', isEqualTo: childId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Referral.fromFirestore(doc))
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date)));
  }

  /// All referrals raised by a user (any status), newest first.
  Stream<List<Referral>> getReferralsByUser(String uid) {
    return _db
        .collection('referrals')
        .where('ashaId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Referral.fromFirestore(doc))
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date)));
  }

  /// Create a new referral
  Future<String> createReferral(Referral referral) async {
    final docId = referral.referralId.isEmpty ? _uuid.v4() : referral.referralId;

    final data = referral.toFirestore();
    await _commit(_db.collection('referrals').doc(docId).set(data));
    return docId;
  }

  /// Updates the hospital / notes of a referral.
  Future<void> updateReferralDetails(String referralId,
      {String? hospital, String? notes, String? outcome}) async {
    await _commit(_db.collection('referrals').doc(referralId).set({
      if (hospital != null) 'hospital': hospital,
      if (notes != null) 'notes': notes,
      if (outcome != null) 'outcome': outcome,
      'updatedAt': Timestamp.now(), // device time: readable offline (monthly report)
    }, SetOptions(merge: true)));
  }

  /// Update referral status
  Future<void> updateReferralStatus(String referralId, String status,
      {String? notes, String? outcome}) async {
    final updates = <String, dynamic>{
      'status': status,
      'updatedAt': Timestamp.now(), // device time: readable offline (monthly report)
    };
    if (notes != null) updates['notes'] = notes;
    if (outcome != null) updates['outcome'] = outcome;

    await _commit(_db.collection('referrals').doc(referralId).update(updates));
  }

  // ─── Followups ─────────────────────────────────────────────────────────────

  /// Every follow-up owned by a user (open and completed), soonest first.
  /// Single-field query — no composite index needed.
  Stream<List<Followup>> getFollowupsByUser(String uid) {
    return _db
        .collection('followups')
        .where('ashaId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Followup.fromFirestore(doc))
            .toList()
          ..sort((a, b) => a.visitDate.compareTo(b.visitDate)));
  }

  /// Follow-ups for one child (open and completed), soonest first.
  Stream<List<Followup>> getFollowupsForChild(String childId) {
    return _db
        .collection('followups')
        .where('childId', isEqualTo: childId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Followup.fromFirestore(doc))
            .toList()
          ..sort((a, b) => a.visitDate.compareTo(b.visitDate)));
  }

  /// Schedule a new followup
  Future<String> scheduleFollowup(Followup followup) async {
    final docId = followup.followupId.isEmpty ? _uuid.v4() : followup.followupId;
    final data = followup.toFirestore();
    await _commit(_db.collection('followups').doc(docId).set(data));
    return docId;
  }

  /// Moves a follow-up visit to a new date.
  Future<void> rescheduleFollowup(String followupId, DateTime visitDate, {String? notes}) async {
    await _commit(_db.collection('followups').doc(followupId).update({
      'visitDate': Timestamp.fromDate(visitDate),
      if (notes != null) 'notes': notes,
    }));
  }

  /// Marks a visit done. [completedBy] credits the visit to whoever did it
  /// (the assigned ASHA worker may close a visit the family's screening made).
  Future<void> completeFollowup(String followupId, {String? notes, String? outcome, String? completedBy}) async {
    final updates = <String, dynamic>{
      'completed': true,
      'completedAt': Timestamp.now(), // device time: counted offline (monthly report)
      if (completedBy != null) 'completedBy': completedBy,
    };
    if (notes != null) updates['notes'] = notes;
    if (outcome != null) updates['outcome'] = outcome;

    await _commit(_db.collection('followups').doc(followupId).update(updates));
  }

  // ─── Care plan ─────────────────────────────────────────────────────────────

  /// Turns a screening result into the next clinical step, following the
  /// app's two-phase protocol and the EHDI 1-3-6 goals:
  ///
  /// | Screening      | Result  | Next step                                  |
  /// |----------------|---------|--------------------------------------------|
  /// | Questionnaire  | monitor | repeat questionnaire in 30 days            |
  /// | Questionnaire  | refer   | BOA test (phase 2) within 7 days           |
  /// | BOA            | monitor | repeat BOA test in 30 days                 |
  /// | BOA            | refer   | audiology referral + check visit in 14 days|
  ///
  /// Earlier open follow-ups for the child are closed as superseded (except
  /// audiology visits — a diagnostic referral is never auto-cancelled).
  Future<void> applyCarePlan(Screening s) async {
    if (s.childId.isEmpty || s.conductedBy.isEmpty) return;
    final isBoa = s.type == 'boa';
    String? purpose;
    int days = 0;
    String note = '';
    switch (s.result) {
      case 'monitor':
        purpose = isBoa ? FollowupPurpose.repeatBoa : FollowupPurpose.repeatQuestionnaire;
        days = 30;
        note = isBoa
            ? 'Repeat BOA test (previous result: monitor).'
            : 'Repeat the hearing questionnaire (previous result: monitor).';
        break;
      case 'refer':
        purpose = isBoa ? FollowupPurpose.audiology : FollowupPurpose.boa;
        days = isBoa ? 14 : 7;
        note = isBoa
            ? 'Confirm the audiology (OAE/ABR) visit took place.'
            : 'Do the BOA hearing test (questionnaire result: refer).';
        break;
      default:
        purpose = null; // pass - no follow-up needed
    }

    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);

    // Close superseded open follow-ups.
    try {
      final open = await _db
          .collection('followups')
          .where('childId', isEqualTo: s.childId)
          .where('completed', isEqualTo: false)
          .get()
          .timeout(const Duration(seconds: 8));
      for (final doc in open.docs) {
        final f = Followup.fromFirestore(doc);
        if (f.purpose == FollowupPurpose.audiology) continue;
        await _commit(doc.reference.update({
          'completed': true,
          'completedAt': Timestamp.now(),
          // The person whose screening replaced the visit (monthly report).
          'completedBy': s.conductedBy,
          'notes': '${f.notes ?? ''} [Closed automatically: new screening recorded]'.trim(),
        }), timeout: const Duration(seconds: 4));
      }
    } catch (e) {
      debugPrint('[AppFirestoreService] could not close old follow-ups: $e');
    }

    if (purpose != null) {
      await scheduleFollowup(Followup(
        followupId: '',
        childId: s.childId,
        ashaId: s.conductedBy,
        screeningId: s.screeningId,
        visitDate: day.add(Duration(days: days)),
        purpose: purpose,
        notes: note,
      ));
    }

    if (isBoa && s.result == 'refer') {
      try {
        final existing = await _db
            .collection('referrals')
            .where('childId', isEqualTo: s.childId)
            .get()
            .timeout(const Duration(seconds: 8));
        final hasOpen = existing.docs
            .map(Referral.fromFirestore)
            .any((r) => r.status != 'resolved');
        if (hasOpen) return;
      } catch (_) {
        // Offline and nothing cached - creating a duplicate is better than
        // missing a referral.
      }
      await createReferral(Referral(
        referralId: '',
        childId: s.childId,
        ashaId: s.conductedBy,
        screeningId: s.screeningId,
        reason: 'BOA screening: suspected hearing loss (no reliable response at 90 dB). '
            'Needs diagnostic audiology (OAE/ABR).',
        hospital: '',
        status: 'pending',
        date: today,
      ));
    }
  }
}
