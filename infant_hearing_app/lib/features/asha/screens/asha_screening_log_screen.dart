import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/clinical/result_level.dart';
import '../../../core/constants/route_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/v2/screening.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../baby/providers/baby_provider.dart';
import '../../care/providers/care_provider.dart';

/// Every screening the worker has done, newest first, grouped by day —
/// her daily screening register.
class AshaScreeningLogScreen extends StatefulWidget {
  const AshaScreeningLogScreen({super.key});

  @override
  State<AshaScreeningLogScreen> createState() => _AshaScreeningLogScreenState();
}

class _AshaScreeningLogScreenState extends State<AshaScreeningLogScreen> {
  String? _type; // null = all, 'q', 'boa'

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final babies = context.watch<BabyProvider>();
    final all = context.watch<CareProvider>().myScreenings;
    final list = _type == null ? all : all.where((s) => s.type == _type).toList();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final thisMonth = all.where((s) => s.date.year == now.year && s.date.month == now.month).length;
    final todayCount = all.where((s) => !s.date.isBefore(today)).length;

    // Group by calendar day.
    final groups = <DateTime, List<Screening>>{};
    for (final s in list) {
      final day = DateTime(s.date.year, s.date.month, s.date.day);
      groups.putIfAbsent(day, () => []).add(s);
    }

    String dayLabel(DateTime d) {
      if (d == today) return l.tr('today');
      if (d == today.subtract(const Duration(days: 1))) return l.tr('yesterday');
      return DateFormat('EEE, d MMM yyyy').format(d);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.tr('myScreenings'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xxxl),
        children: [
          Row(
            children: [
              Expanded(child: MetricTile(label: l.tr('screenedToday'), value: '$todayCount', icon: Icons.today_rounded)),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: MetricTile(
                  label: l.tr('screenedThisMonth'),
                  value: '$thisMonth',
                  icon: Icons.calendar_month_rounded,
                  color: AppColors.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          Wrap(
            spacing: AppSpacing.s,
            children: [
              ChoiceChip(label: Text(l.tr('filterAll')), selected: _type == null, onSelected: (_) => setState(() => _type = null)),
              ChoiceChip(label: Text(l.tr('typeQuestionnaire')), selected: _type == 'q', onSelected: (_) => setState(() => _type = 'q')),
              ChoiceChip(label: Text(l.tr('typeBoa')), selected: _type == 'boa', onSelected: (_) => setState(() => _type = 'boa')),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          if (list.isEmpty)
            EmptyState(
              icon: Icons.assignment_outlined,
              title: l.tr('noScreeningsLogTitle'),
              message: l.tr('noScreeningsLogBody'),
            )
          else
            for (final e in groups.entries) ...[
              SectionHeader(title: '${dayLabel(e.key)} · ${e.value.length}'),
              ClinicalCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < e.value.length; i++) ...[
                      if (i > 0) const Divider(height: 1, indent: AppSpacing.l, endIndent: AppSpacing.l),
                      Builder(builder: (context) {
                        final s = e.value[i];
                        final child = babies.childById(s.childId);
                        return ListTile(
                          onTap: () => context.push(RouteConstants.screeningDetail, extra: {'screening': s, 'child': child}),
                          leading: CircleAvatar(
                            backgroundColor: AppColors.primaryLight,
                            child: Icon(screeningTypeIcon(s.type), color: AppColors.primary, size: 20),
                          ),
                          title: Text(child?.name ?? l.tr('unknownChild')),
                          subtitle: Text(
                            '${screeningTypeLabel(l, s.type)} · ${DateFormat('h:mm a').format(s.date)}'
                            '${(child?.village ?? '').isNotEmpty ? ' · ${child!.village}' : ''}',
                          ),
                          trailing: StatusBadge(level: ResultLevel.of(s.result)),
                        );
                      }),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.m),
            ],
          Text(l.tr('logFooter'), style: AppTextStyles.bodySmall),
        ],
      ),
    );
  }
}
