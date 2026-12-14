import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:infant_hearing_app/core/clinical/result_level.dart';
import 'package:infant_hearing_app/core/constants/route_constants.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/theme/app_spacing.dart';
import 'package:infant_hearing_app/data/models/v2/child.dart';
import 'package:infant_hearing_app/data/models/v2/followup.dart';
import 'package:infant_hearing_app/features/asha/providers/asha_provider.dart';
import 'package:infant_hearing_app/features/baby/providers/baby_provider.dart';
import 'package:infant_hearing_app/features/care/providers/care_provider.dart';
import 'package:infant_hearing_app/features/records/screening_launcher.dart';
import 'package:infant_hearing_app/features/records/widgets/child_card.dart';
import 'package:infant_hearing_app/shared/widgets/clinical_widgets.dart';

/// Records list: every child the user registered with their real current
/// status (the old screen showed "PASS" for every child regardless of the
/// result). Used as "Records" for parents and "Children" for ASHA workers.
class HistoryScreen extends StatefulWidget {
  final bool standalone;
  const HistoryScreen({super.key, this.standalone = false});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _search = TextEditingController();
  ResultLevel? _filter;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isAsha = context.select<AshaProvider, bool>((a) => a.isLoggedIn);
    final babies = context.watch<BabyProvider>();
    final care = context.watch<CareProvider>();

    final nextVisit = <String, Followup>{};
    for (final f in care.openFollowups) {
      nextVisit.putIfAbsent(f.childId, () => f);
    }

    final all = babies.babies;
    final counts = <ResultLevel, int>{};
    for (final c in all) {
      final lv = ResultLevel.of(c.lastScreeningResult ?? c.status);
      counts[lv] = (counts[lv] ?? 0) + 1;
    }

    final q = _search.text.trim().toLowerCase();
    final visible = all.where((c) {
      if (_filter != null && ResultLevel.of(c.lastScreeningResult ?? c.status) != _filter) return false;
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.parentName.toLowerCase().contains(q) ||
          (c.village ?? '').toLowerCase().contains(q) ||
          (c.childCode ?? '').toLowerCase().contains(q) ||
          (c.rchId ?? '').toLowerCase().contains(q) ||
          c.parentPhone.contains(q);
    }).toList()
      ..sort((a, b) {
        final pa = ResultLevel.of(a.lastScreeningResult ?? a.status).priority;
        final pb = ResultLevel.of(b.lastScreeningResult ?? b.status).priority;
        if (pa != pb) return pa.compareTo(pb);
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.standalone,
        title: Text(isAsha ? l.tr('childrenTitle') : l.tr('recordsTitle')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(RouteConstants.babyProfile),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text(l.tr('registerBaby')),
      ),
      body: !babies.isLoaded && !babies.loadTimedOut && all.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : all.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    child: EmptyState(
                      icon: Icons.child_care_rounded,
                      title: l.tr('noChildrenTitle'),
                      message: l.tr('noChildrenBody'),
                      actionLabel: l.tr('registerBaby'),
                      onAction: () => context.push(RouteConstants.babyProfile),
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, 96),
                  children: [
                    if (all.length > 3) ...[
                      TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: l.tr('searchChildrenHint'),
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: l.tr('clear'),
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () => setState(_search.clear),
                                ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.m),
                    ],
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _FilterChip(
                            label: '${l.tr('filterAll')} (${all.length})',
                            selected: _filter == null,
                            onTap: () => setState(() => _filter = null),
                          ),
                          for (final lv in [ResultLevel.refer, ResultLevel.monitor, ResultLevel.pending, ResultLevel.pass])
                            _FilterChip(
                              label: '${lv.label(l)} (${counts[lv] ?? 0})',
                              selected: _filter == lv,
                              color: lv.color,
                              onTap: () => setState(() => _filter = _filter == lv ? null : lv),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.m),
                    if (visible.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xxl),
                        child: EmptyState(
                          icon: Icons.search_off_rounded,
                          title: l.tr('noMatchesTitle'),
                          message: l.tr('noMatchesBody'),
                        ),
                      )
                    else
                      for (final Child c in visible) ...[
                        ChildCard(
                          child: c,
                          nextVisit: nextVisit[c.childId],
                          showParent: isAsha,
                          assignedToMe: isAsha && care.uid != null && c.isAssignedTo(care.uid!),
                          showAsha: !isAsha,
                          onTap: () => ScreeningLauncher.detail(context, c),
                        ),
                        const SizedBox(height: AppSpacing.s),
                      ],
                  ],
                ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color? color;
  final VoidCallback onTap;

  const _FilterChip({required this.label, required this.selected, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.s),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        avatar: color == null ? null : Icon(Icons.circle, size: 10, color: color),
        onSelected: (_) => onTap(),
      ),
    );
  }
}
