import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_firestore_service.dart';

/// One screening whose video and/or PDF still has to reach Firebase Storage.
class PendingMediaUpload {
  final String screeningId;
  final String? videoPath;
  final String? pdfPath;
  final int attempts;

  const PendingMediaUpload({
    required this.screeningId,
    this.videoPath,
    this.pdfPath,
    this.attempts = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': screeningId,
        if (videoPath != null) 'video': videoPath,
        if (pdfPath != null) 'pdf': pdfPath,
        'n': attempts,
      };

  factory PendingMediaUpload.fromJson(Map<String, dynamic> j) => PendingMediaUpload(
        screeningId: j['id'] as String,
        videoPath: j['video'] as String?,
        pdfPath: j['pdf'] as String?,
        attempts: (j['n'] as num?)?.toInt() ?? 0,
      );

  PendingMediaUpload copyWith({String? videoPath, String? pdfPath, bool clearVideo = false,
      bool clearPdf = false, int? attempts}) =>
      PendingMediaUpload(
        screeningId: screeningId,
        videoPath: clearVideo ? null : (videoPath ?? this.videoPath),
        pdfPath: clearPdf ? null : (pdfPath ?? this.pdfPath),
        attempts: attempts ?? this.attempts,
      );

  bool get isEmpty => videoPath == null && pdfPath == null;
}

/// Durable queue for screening media that still has to be uploaded
/// (typically because an ASHA worker was offline in the field).
///
/// The screening document itself is saved through Firestore's offline
/// persistence; this queue makes sure the PDF report and the session VIDEO
/// follow as soon as the phone is online — on app start and on every
/// connectivity change. The small PDF always goes first so the doctor gets
/// the report without waiting for a large video.
class MediaUploadQueue {
  static const _prefsKey = 'pending_media_uploads_v1';

  final ScreeningMediaUploader _service;
  final Future<bool> Function() _isOnline;
  final Future<Directory> Function() _reportsDir;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  Future<void>? _inFlight;

  /// How many screenings still have a report or video to upload.
  final ValueNotifier<int> pendingCount = ValueNotifier(0);
  bool _rerun = false;
  Future<void> _lock = Future.value();

  MediaUploadQueue(
    this._service, {
    Future<bool> Function()? isOnline,
    Future<Directory> Function()? reportsDir,
  })  : _isOnline = isOnline ?? _connected,
        _reportsDir = reportsDir ?? _defaultReportsDir;

  static Future<bool> _connected() async =>
      (await Connectivity().checkConnectivity()).any((r) => r != ConnectivityResult.none);

  static Future<Directory> _defaultReportsDir() async {
    final dir = await getApplicationDocumentsDirectory();
    return Directory('${dir.path}/BaalshravyaReports');
  }

  /// Serialises read-modify-write of the stored list (enqueue vs. processing).
  Future<T> _locked<T>(Future<T> Function() fn) {
    final previous = _lock;
    final done = Completer<void>();
    _lock = done.future;
    return previous.then((_) => fn()).whenComplete(done.complete);
  }

  /// Starts automatic processing (app start + whenever connectivity returns).
  void start() {
    unawaited(pending().then((items) => pendingCount.value = items.length));
    unawaited(processPending());
    _connSub ??= Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((r) => r != ConnectivityResult.none)) {
        unawaited(processPending());
      }
    });
  }

  Future<void> dispose() async {
    await _connSub?.cancel();
    _connSub = null;
  }

  Future<List<PendingMediaUpload>> pending() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => PendingMediaUpload.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('[UploadQueue] corrupt queue, resetting: $e');
      return [];
    }
  }

  Future<void> _save(List<PendingMediaUpload> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(items.map((e) => e.toJson()).toList()));
    pendingCount.value = items.length;
  }

  /// Forgets every pending upload and deletes its files (report PDFs and
  /// session videos). Used when the account was deleted on the server:
  /// nothing of it can be uploaded any more.
  Future<void> clearAll() => _locked(() async {
        for (final item in await pending()) {
          for (final path in [item.pdfPath, item.videoPath]) {
            if (path == null) continue;
            try {
              final file = File(path);
              if (await file.exists()) await file.delete();
            } catch (e) {
              debugPrint('[UploadQueue] could not delete a queued file: $e');
            }
          }
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_prefsKey);
        pendingCount.value = 0;
        final folder = await _reportsDir();
        if (await folder.exists()) await folder.delete(recursive: true);
      });

  /// Adds a screening's media to the queue. PDF bytes are written to a file
  /// so they survive app restarts. Media already queued for the same
  /// screening is kept — queuing the report never drops a pending video.
  Future<void> enqueue({
    required String screeningId,
    String? videoPath,
    Uint8List? pdfBytes,
  }) async {
    String? pdfPath;
    if (pdfBytes != null && pdfBytes.isNotEmpty) {
      final folder = await _reportsDir();
      if (!folder.existsSync()) folder.createSync(recursive: true);
      pdfPath = '${folder.path}/$screeningId.pdf';
      await File(pdfPath).writeAsBytes(pdfBytes, flush: true);
    }
    if (videoPath == null && pdfPath == null) return;
    await _locked(() async {
      final items = await pending();
      final i = items.indexWhere((e) => e.screeningId == screeningId);
      final merged = PendingMediaUpload(
        screeningId: screeningId,
        videoPath: videoPath ?? (i >= 0 ? items[i].videoPath : null),
        pdfPath: pdfPath ?? (i >= 0 ? items[i].pdfPath : null),
      );
      if (i >= 0) {
        items[i] = merged;
      } else {
        items.add(merged);
      }
      await _save(items);
    });
    debugPrint('[UploadQueue] queued media for $screeningId');
  }

  /// Uploads everything that is pending. Safe to call repeatedly: while a run
  /// is in progress, the call returns a future that completes once that run —
  /// and the follow-up run it triggers for newly queued media — has finished.
  Future<void> processPending() {
    final running = _inFlight;
    if (running != null) {
      _rerun = true; // new work arrived while a run is in progress
      return running;
    }
    final run = _runUntilIdle();
    _inFlight = run;
    return run;
  }

  Future<void> _runUntilIdle() async {
    try {
      do {
        _rerun = false;
        await _processOnce();
      } while (_rerun);
    } finally {
      _inFlight = null;
    }
  }

  Future<void> _processOnce() async {
    try {
      final items = await pending();
      if (items.isEmpty) return;
      if (!await _isOnline()) return;

      // What is left of each processed screening (null = nothing left).
      final left = <String, PendingMediaUpload?>{};
      for (var item in items) {
        if (item.videoPath != null && !File(item.videoPath!).existsSync()) {
          item = item.copyWith(clearVideo: true); // file deleted — nothing to send
        }
        if (item.pdfPath != null && !File(item.pdfPath!).existsSync()) {
          item = item.copyWith(clearPdf: true);
        }
        if (item.isEmpty) {
          left[item.screeningId] = null;
          continue;
        }
        var next = item.copyWith(attempts: item.attempts + 1);
        try {
          // 1. The small PDF report first.
          if (item.pdfPath != null) {
            final bytes = await File(item.pdfPath!).readAsBytes();
            final r = await _service.uploadScreeningMedia(item.screeningId, pdfBytes: bytes);
            if (r.pdfUrl != null) {
              await _service.attachScreeningMedia(item.screeningId, pdfUrl: r.pdfUrl);
              try {
                await File(item.pdfPath!).delete();
              } catch (_) {}
              next = next.copyWith(clearPdf: true);
            }
          }

          // 2. The session video.
          if (item.videoPath != null) {
            final r = await _service.uploadScreeningMedia(item.screeningId, videoPath: item.videoPath);
            if (r.videoUrl != null) {
              await _service.attachScreeningMedia(item.screeningId, videoUrl: r.videoUrl);
              next = next.copyWith(clearVideo: true);
            }
          }
        } catch (e) {
          // One screening's problem (e.g. its link could not be saved) must
          // not hold up the screenings queued after it: keep what is left of
          // it for the next try and go on.
          debugPrint('[UploadQueue] ${item.screeningId} not finished: $e');
        }
        left[item.screeningId] = next.isEmpty ? null : next;
      }

      // Save the result, keeping everything that was queued while this run
      // was uploading — including media added to a screening being processed.
      await _locked(() async {
        final out = <PendingMediaUpload>[];
        for (final current in await pending()) {
          if (!left.containsKey(current.screeningId)) {
            out.add(current); // queued during this run
            continue;
          }
          final processed = items.firstWhere((p) => p.screeningId == current.screeningId);
          final rest = left[current.screeningId];
          final addedVideo =
              current.videoPath != null && current.videoPath != processed.videoPath ? current.videoPath : null;
          final addedPdf = current.pdfPath != null && processed.pdfPath == null ? current.pdfPath : null;
          final videoPath = addedVideo ?? rest?.videoPath;
          final pdfPath = addedPdf ?? rest?.pdfPath;
          if (videoPath != null || pdfPath != null) {
            out.add(PendingMediaUpload(
              screeningId: current.screeningId,
              videoPath: videoPath,
              pdfPath: pdfPath,
              attempts: rest?.attempts ?? 0,
            ));
          }
        }
        await _save(out);
        debugPrint('[UploadQueue] processed; ${out.length} item(s) still pending');
      });
    } catch (e) {
      debugPrint('[UploadQueue] processing error: $e');
    }
  }
}
