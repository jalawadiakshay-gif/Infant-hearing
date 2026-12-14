import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/clinical/result_level.dart';
import '../../../core/constants/route_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/models/v2/followup.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../baby/providers/baby_provider.dart';
import '../../care/providers/care_provider.dart';
import '../../records/screening_launcher.dart';
import '../../records/widgets/child_card.dart';

/// Infants registered in one village, most urgent first.
class AshaVillageScreen extends StatelessWidget {
  final String village;
  const AshaVillageScreen({super.key, required this.village});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final care = context.watch<CareProvider>();
    final infants = context
        .watch<BabyProvider>()
        .babies
        .where((c) => (c.village ?? '').trim().toLowerCase() == village.trim().toLowerCase())
        .toList()
      ..sort((a, b) => ResultLevel.of(a.lastScreeningResult ?? a.status)
          .priority
          .compareTo(ResultLevel.of(b.lastScreeningResult ?? b.status).priority));

    final nextVisit = <String, Followup>{};
    for (final f in care.openFollowups) {
      nextVisit.putIfAbsent(f.childId, () => f);
    }

    return Scaffold(
      appBar: AppBar(title: Text(village.isEmpty ? l.tr('village') : village)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(RouteConstants.ashaBatchRegistration),
        icon: const Icon(Icons.groups_rounded),
        label: Text(l.tr('campRegistration')),
      ),
      body: infants.isEmpty
          ? Center(
              child: EmptyState(
                icon: Icons.location_off_outlined,
                title: l.tr('noChildrenTitle'),
                message: l.tr('villageEmpty'),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, 96),
              itemCount: infants.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.s),
              itemBuilder: (context, i) => ChildCard(
                child: infants[i],
                nextVisit: nextVisit[infants[i].childId],
                showParent: true,
                assignedToMe: care.uid != null && infants[i].isAssignedTo(care.uid!),
                onTap: () => ScreeningLauncher.detail(context, infants[i]),
              ),
            ),
    );
  }
}
