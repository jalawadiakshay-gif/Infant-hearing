import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/clinical/next_step.dart';
import '../../../core/clinical/result_level.dart';
import '../../../core/clinical/risk_flags.dart';
import '../../../core/constants/route_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/models/v2/followup.dart';
import '../../../data/models/v2/referral.dart';
import '../../../data/models/v2/screening.dart';
import '../../../data/services/v2/app_firestore_service.dart';
import '../../../shared/utils/contact_actions.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../asha/providers/asha_provider.dart';
import '../../care/providers/care_provider.dart';
import '../../care/services/referral_slip_service.dart';
import '../../care/widgets/care_sheets.dart';
import '../../parent/providers/parent_provider.dart';
import '../../records/screening_launcher.dart';
import '../../records/widgets/child_card.dart';
import '../../records/widgets/ehdi_timeline_card.dart';
import '../../records/widgets/next_step_card.dart';
import '../providers/baby_provider.dart';

/// Complete record of one child: status, next step, EHDI timeline,
/// follow-up visits, referrals and every screening.
class ChildDetailScreen extends StatefulWidget {
  final String? childId;
  const ChildDetailScreen({super.key, this.childId});

  @override
  State<ChildDetailScreen> createState() => _ChildDetailScreenState();
}

class _ChildDetailScreenState extends State<ChildDetailScreen> {
  final _date = DateFormat('d MMM yyyy');
  final _referralsKey = GlobalKey();

  String? _id;
  Stream<List<Screening>>? _screenings;
  Stream<List<Followup>>? _followups;
  Stream<List<Referral>>? _referrals;
  List<Screening> _lastScreenings = const [];

  @override
  void initState() {
    super.initState();
    final babies = context.read<BabyProvider>();
    _id = widget.childId ?? babies.baby?.childId;
    final id = _id;
    if (id != null) {
      final fs = context.read<AppFirestoreService>();
      _screenings = fs.getScreeningsForChild(id);
      _followups = fs.getFollowupsForChild(id);
      _referrals = fs.getReferralsForChild(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final id = _id;
    final child = id == null ? null : context.watch<BabyProvider>().childById(id);

    if (child == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.tr('childRecord'))),
        body: Center(
          child: EmptyState(
            icon: Icons.person_search_rounded,
            title: l.tr('childNotFoundTitle'),
            message: l.tr('childNotFoundBody'),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l.tr('childRecord')),
        actions: [
          IconButton(
            tooltip: l.tr('childReport'),
            icon: const Icon(Icons.description_outlined),
            onPressed: () => context.push(RouteConstants.ashaChildReport, extra: {'childId': child.childId}),
          ),
          IconButton(
            tooltip: l.tr('editDetails'),
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push(RouteConstants.babyProfile, extra: {'childId': child.childId}),
          ),
        ],
      ),
      body: StreamBuilder<List<Followup>>(
        stream: _followups,
        builder: (context, fuSnap) {
          final followups = fuSnap.data ?? const <Followup>[];
          final open = followups.where((f) => !f.completed).toList();
          final nextVisit = open.isEmpty ? null : open.first;
          return StreamBuilder<List<Referral>>(
            stream: _referrals,
            builder: (context, refSnap) {
              final referrals = refSnap.data ?? const <Referral>[];
              return ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xxxl),
                children: [
                  _Header(child: child),
                  const SizedBox(height: AppSpacing.m),
                  NextStepCard(
                    child: child,
                    nextVisit: nextVisit,
                    onAction: NextStep.forChild(child, openFollowup: nextVisit).kind == NextStepKind.seeAudiologist
                        ? () => _openReferralAction(child, referrals)
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.m),
                  _StartScreeningRow(child: child),
                  const SizedBox(height: AppSpacing.xl),
                  EhdiTimelineCard(child: child, referrals: referrals),
                  const SizedBox(height: AppSpacing.xl),
                  _visitsSection(l, child, followups),
                  const SizedBox(height: AppSpacing.xl),
                  KeyedSubtree(key: _referralsKey, child: _referralsSection(l, child, referrals)),
                  const SizedBox(height: AppSpacing.xl),
                  _historySection(l, child),
                  const SizedBox(height: AppSpacing.xl),
                  _BirthHistory(child: child),
                  const SizedBox(height: AppSpacing.xl),
                  const ScreeningDisclaimer(),
                ],
              );
            },
          );
        },
      ),
    );
  }

  void _openReferralAction(Child child, List<Referral> referrals) {
    final open = referrals.where((r) => r.status != 'resolved').toList();
    if (open.isEmpty) {
      showCreateReferralSheet(context, child);
    } else {
      final ctx = _referralsKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350));
      }
    }
  }

  // ── Follow-up visits ───────────────────────────────────────────────────────
  Widget _visitsSection(AppLocalizations l, Child child, List<Followup> followups) {
    final open = followups.where((f) => !f.completed).toList();
    final done = followups.where((f) => f.completed).toList()
      ..sort((a, b) => (b.completedAt ?? b.visitDate).compareTo(a.completedAt ?? a.visitDate));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: l.tr('visitsTitle'),
          actionLabel: l.tr('scheduleVisitShort'),
          onAction: () => showScheduleFollowupSheet(context, child),
        ),
        if (open.isEmpty)
          ClinicalCard(child: Text(l.tr('noOpenVisits'), style: AppTextStyles.bodyMedium))
        else
          for (final f in open) ...[
            _FollowupTile(followup: f, child: child),
            const SizedBox(height: AppSpacing.s),
          ],
        if (done.isNotEmpty)
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(l.tr('completedVisits', {'n': done.length}), style: AppTextStyles.bodyMedium),
              children: [
                for (final f in done)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.check_circle_rounded, color: AppColors.success),
                    title: Text(l.tr(followupPurposeKey(f.purpose))),
                    subtitle: Text([
                      _date.format(f.completedAt ?? f.visitDate),
                      if ((f.notes ?? '').isNotEmpty) f.notes!,
                    ].join(' · ')),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  // ── Referrals ──────────────────────────────────────────────────────────────
  Widget _referralsSection(AppLocalizations l, Child child, List<Referral> referrals) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: l.tr('referralsTitle'),
          actionLabel: l.tr('newReferralShort'),
          onAction: () => showCreateReferralSheet(context, child),
        ),
        if (referrals.isEmpty)
          ClinicalCard(child: Text(l.tr('noReferrals'), style: AppTextStyles.bodyMedium))
        else
          for (final r in referrals) ...[
            ClinicalCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.local_hospital_rounded, color: AppColors.error, size: 20),
                      const SizedBox(width: AppSpacing.s),
                      Expanded(
                        child: Text(
                          r.hospital.isEmpty ? l.tr('hospitalNotChosen') : r.hospital,
                          style: AppTextStyles.subheading1.copyWith(fontSize: 15),
                        ),
                      ),
                      ReferralStatusPill(status: r.status),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s),
                  Text(r.reason, style: AppTextStyles.bodyMedium),
                  const SizedBox(height: 4),
                  Text(l.tr('referredOn', {'date': _date.format(r.date)}), style: AppTextStyles.bodySmall),
                  if (r.outcome != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${l.tr('diagnosticResult')}: ${l.tr(referralOutcomeKey(r.outcome))}',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: r.outcome == ReferralOutcome.hearingLoss ? AppColors.error : AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.s),
                  Wrap(
                    spacing: AppSpacing.s,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                        onPressed: () => showReferralUpdateSheet(context, r),
                        icon: const Icon(Icons.update_rounded, size: 18),
                        label: Text(l.tr('updateStatus')),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                        onPressed: () => _shareSlip(child, r),
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                        label: Text(l.tr('referralSlip')),
                      ),
                      if (context.read<AshaProvider>().isLoggedIn &&
                          (r.status == 'pending' || r.status == 'scheduled') &&
                          ContactActions.canContact(child.parentPhone))
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                          onPressed: () => sendReferralReminderSms(context, r, child),
                          icon: const Icon(Icons.sms_outlined, size: 18),
                          label: Text(l.tr('smsReminder')),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s),
          ],
      ],
    );
  }

  Future<void> _shareSlip(Child child, Referral r) async {
    final l = AppLocalizations.of(context);
    final asha = context.read<AshaProvider>().asha;
    final parent = context.read<ParentProvider>().parent;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text(l.tr('preparingPdf'))));
    try {
      await ReferralSlipService().share(
        child: child,
        referral: r,
        l: l,
        latest: _lastScreenings.isEmpty ? null : _lastScreenings.first,
        referredByName: asha?.name ?? parent?.name,
        referredByPhone: asha?.phone ?? parent?.phone,
        referredByRole: asha != null ? 'ASHA worker${asha.ashaId != null ? ' (${asha.ashaId})' : ''}' : 'Parent / guardian',
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l.tr('pdfFailed')), backgroundColor: AppColors.error));
    }
  }

  // ── Screening history ─────────────────────────────────────────────────────
  Widget _historySection(AppLocalizations l, Child child) {
    return StreamBuilder<List<Screening>>(
      stream: _screenings,
      builder: (context, snap) {
        final list = snap.data ?? const <Screening>[];
        _lastScreenings = list;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title: l.tr('screeningHistory')),
            if (snap.connectionState == ConnectionState.waiting && list.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.l),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (snap.hasError)
              NoticeBanner(level: NoticeLevel.warning, message: l.tr('historyLoadError'))
            else if (list.isEmpty)
              ClinicalCard(child: Text(l.tr('noScreeningsYet'), style: AppTextStyles.bodyMedium))
            else
              ClinicalCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < list.length; i++) ...[
                      if (i > 0) const Divider(height: 1, indent: AppSpacing.l, endIndent: AppSpacing.l),
                      ListTile(
                        onTap: () => context.push(RouteConstants.screeningDetail,
                            extra: {'screening': list[i], 'child': child}),
                        leading: CircleAvatar(
                          backgroundColor: AppColors.primaryLight,
                          child: Icon(screeningTypeIcon(list[i].type), color: AppColors.primary, size: 20),
                        ),
                        title: Text(screeningTypeLabel(l, list[i].type)),
                        subtitle: Text(DateFormat('d MMM yyyy, h:mm a').format(list[i].date)),
                        trailing: StatusBadge(level: ResultLevel.of(list[i].result)),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  final Child child;
  const _Header({required this.child});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final level = ResultLevel.of(child.lastScreeningResult ?? child.status);
    final code = child.childCode;
    final isAsha = context.select<AshaProvider, bool>((a) => a.isLoggedIn);
    final myUid = context.select<CareProvider, String?>((c) => c.uid);
    final ashaName = child.assignedAshaName ?? '';
    final ashaPhone = child.assignedAshaPhone ?? '';
    return ClinicalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ChildAvatar(name: child.name, size: 56, level: level),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(child.name, style: AppTextStyles.h3),
                    Text(
                      '${ageLabel(l, child.dob)} · ${genderLabel(l, child.gender)}',
                      style: AppTextStyles.bodyMedium,
                    ),
                    if (isAsha && myUid != null && child.isAssignedTo(myUid)) ...[
                      const SizedBox(height: 4),
                      InfoChip(icon: Icons.assignment_ind_rounded, label: l.tr('assignedToYou')),
                    ],
                    // Registered by this worker, since given to another one.
                    if (isAsha && myUid != null && child.isGivenToAnotherWorker(myUid)) ...[
                      const SizedBox(height: 4),
                      InfoChip(
                        icon: Icons.swap_horiz_rounded,
                        label: l.tr('movedToAsha', {'name': ashaName.isEmpty ? l.tr('anotherAshaWorker') : ashaName}),
                      ),
                    ],
                  ],
                ),
              ),
              StatusBadge(level: level, large: true),
            ],
          ),
          const Divider(height: AppSpacing.xl),
          InfoRow(icon: Icons.cake_outlined, label: l.tr('dob'), value: DateFormat('d MMM yyyy').format(child.dob)),
          if (code != null)
            Row(
              children: [
                Expanded(child: InfoRow(icon: Icons.badge_outlined, label: l.tr('childId'), value: code)),
                IconButton(
                  tooltip: l.tr('copy'),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: code));
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.tr('copied'))));
                  },
                ),
              ],
            ),
          if ((child.rchId ?? '').isNotEmpty)
            InfoRow(icon: Icons.assignment_ind_outlined, label: l.tr('rchId'), value: child.rchId!),
          InfoRow(icon: Icons.family_restroom_rounded, label: l.tr('parentGuardian'), value: child.parentName),
          InfoRow(icon: Icons.phone_outlined, label: l.tr('phone'), value: child.parentPhone),
          if (context.select<AshaProvider, bool>((a) => a.isLoggedIn) && ContactActions.canContact(child.parentPhone))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                      onPressed: () => ContactActions.call(context, child.parentPhone),
                      icon: const Icon(Icons.call_rounded, size: 18),
                      label: Text(l.tr('callParent')),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                      onPressed: () => ContactActions.sms(context, child.parentPhone, ''),
                      icon: const Icon(Icons.sms_outlined, size: 18),
                      label: Text(l.tr('smsParent')),
                    ),
                  ),
                ],
              ),
            ),
          if ((child.village ?? '').isNotEmpty)
            InfoRow(icon: Icons.location_on_outlined, label: l.tr('village'), value: child.village!),
          // Parents: the ASHA worker the programme assigned to the baby.
          if (!isAsha && ashaName.isNotEmpty) ...[
            InfoRow(icon: Icons.health_and_safety_outlined, label: l.tr('yourAshaWorker'), value: ashaName),
            if (ContactActions.canContact(ashaPhone))
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.s),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 44)),
                  onPressed: () => ContactActions.call(context, ashaPhone),
                  icon: const Icon(Icons.call_rounded, size: 18),
                  label: Text(l.tr('callAsha')),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _StartScreeningRow extends StatelessWidget {
  final Child child;
  const _StartScreeningRow({required this.child});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
            onPressed: () => ScreeningLauncher.questionnaire(context, child),
            icon: const Icon(Icons.assignment_rounded),
            label: Text(l.tr('typeQuestionnaire')),
          ),
        ),
        const SizedBox(width: AppSpacing.s),
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
            onPressed: () => ScreeningLauncher.boa(context, child),
            icon: const Icon(Icons.graphic_eq_rounded),
            label: Text(l.tr('typeBoa')),
          ),
        ),
      ],
    );
  }
}

class _FollowupTile extends StatelessWidget {
  final Followup followup;
  final Child child;
  const _FollowupTile({required this.followup, required this.child});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = followup;
    final color = f.isOverdue ? AppColors.error : (f.isDueToday ? AppColors.warning : AppColors.primary);
    return ClinicalCard(
      borderColor: color.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_note_rounded, color: color, size: 20),
              const SizedBox(width: AppSpacing.s),
              Expanded(child: Text(l.tr(followupPurposeKey(f.purpose)), style: AppTextStyles.subheading1.copyWith(fontSize: 15))),
              Text(
                f.isOverdue ? l.tr('overdue') : (f.isDueToday ? l.tr('today') : DateFormat('d MMM').format(f.visitDate)),
                style: AppTextStyles.caption.copyWith(color: color, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          if ((f.notes ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(f.notes!, style: AppTextStyles.bodySmall),
          ],
          const SizedBox(height: AppSpacing.s),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => showCompleteFollowupSheet(context, f),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(l.tr('markDone')),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () => rescheduleFollowup(context, f),
                  icon: const Icon(Icons.edit_calendar_rounded, size: 18),
                  label: Text(l.tr('reschedule')),
                ),
              ),
            ],
          ),
          if (context.select<AshaProvider, bool>((a) => a.isLoggedIn) && ContactActions.canContact(child.parentPhone))
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => sendVisitReminderSms(context, f, child),
                icon: const Icon(Icons.sms_outlined, size: 18),
                label: Text(l.tr('smsReminder')),
              ),
            ),
        ],
      ),
    );
  }
}

class _BirthHistory extends StatelessWidget {
  final Child child;
  const _BirthHistory({required this.child});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final risks = riskFlagKeys(child);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l.tr('birthHistory')),
        ClinicalCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InfoRow(label: l.tr('birthWeightLabel'), value: child.birthWeight != null ? '${child.birthWeight} kg' : '—'),
              InfoRow(label: l.tr('gestationLabel'), value: child.gestationalAge != null ? l.tr('weeksN', {'n': child.gestationalAge}) : '—'),
              InfoRow(label: l.tr('deliveryLabel'), value: child.birthType ?? '—'),
              InfoRow(
                label: l.tr('nicuLabel'),
                value: child.riskNicu
                    ? (child.nicuDuration != null ? l.tr('yesDays', {'n': child.nicuDuration}) : l.yes)
                    : l.no,
              ),
              if ((child.hospitalName ?? '').isNotEmpty)
                InfoRow(label: l.tr('birthHospital'), value: child.hospitalName!),
              const SizedBox(height: AppSpacing.s),
              if (risks.isEmpty)
                Text(l.tr('noRiskFactors'), style: AppTextStyles.bodySmall)
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: risks.map((k) => RiskChip(label: l.tr(k))).toList(),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
