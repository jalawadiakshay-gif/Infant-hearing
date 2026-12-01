import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/models/v2/followup.dart';
import '../../../data/models/v2/referral.dart';
import '../../../data/models/v2/screening.dart';
import '../../../data/services/v2/app_firestore_service.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../asha/providers/asha_provider.dart';
import '../../baby/providers/baby_provider.dart';
import '../../parent/providers/parent_provider.dart';
import '../services/child_report_service.dart';

/// Printable / shareable record of one child (preview with print & share).
class ChildReportScreen extends StatelessWidget {
  final String? childId;
  const ChildReportScreen({super.key, this.childId});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final babies = context.watch<BabyProvider>();
    final child = childId != null ? babies.childById(childId!) : babies.baby;

    if (child == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.tr('childReport'))),
        body: Center(
          child: EmptyState(
            icon: Icons.person_search_rounded,
            title: l.tr('childNotFoundTitle'),
            message: l.tr('childNotFoundBody'),
          ),
        ),
      );
    }

    final fs = context.read<AppFirestoreService>();
    final asha = context.read<AshaProvider>().asha;
    final parent = context.read<ParentProvider>().parent;
    final preparedBy = asha != null
        ? '${asha.name} (ASHA${asha.ashaId != null ? ' ${asha.ashaId}' : ''})'
        : parent?.name;

    Future<T> firstOr<T>(Stream<T> s, T fallback) =>
        s.first.timeout(const Duration(seconds: 10), onTimeout: () => fallback).catchError((_) => fallback);

    return Scaffold(
      appBar: AppBar(title: Text(l.tr('childReport'))),
      body: PdfPreview(
        build: (_) async {
          final results = await Future.wait([
            firstOr<List<Screening>>(fs.getScreeningsForChild(child.childId), const []),
            firstOr<List<Followup>>(fs.getFollowupsForChild(child.childId), const []),
            firstOr<List<Referral>>(fs.getReferralsForChild(child.childId), const []),
          ]);
          return ChildReportService().build(
            child: child,
            screenings: results[0] as List<Screening>,
            followups: results[1] as List<Followup>,
            referrals: results[2] as List<Referral>,
            preparedBy: preparedBy,
          );
        },
        allowPrinting: true,
        allowSharing: true,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        pdfFileName: 'Hearing_record_${child.name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.pdf',
        loadingWidget: const Padding(
          padding: EdgeInsets.all(AppSpacing.xxl),
          child: CircularProgressIndicator(),
        ),
      ),
    );
  }
}
