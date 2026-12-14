import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/v2/child.dart';
import '../../../data/models/v2/followup.dart';
import '../../../data/models/v2/referral.dart';
import '../../../shared/utils/contact_actions.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../../shared/widgets/sheet_controllers.dart';
import '../../asha/providers/asha_provider.dart';
import '../../parent/providers/parent_provider.dart';
import '../providers/care_provider.dart';

final _date = DateFormat('d MMM yyyy');

Future<DateTime?> pickVisitDate(BuildContext context, {DateTime? initial}) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return showDatePicker(
    context: context,
    initialDate: initial != null && !initial.isBefore(today) ? initial : today.add(const Duration(days: 7)),
    firstDate: today,
    lastDate: today.add(const Duration(days: 365)),
    helpText: AppLocalizations.of(context).tr('pickVisitDate'),
  );
}

void _toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

/// Schedule a follow-up visit for [child].
Future<void> showScheduleFollowupSheet(BuildContext context, Child child) async {
  final l = AppLocalizations.of(context);
  final care = context.read<CareProvider>();
  // Disposed by SheetControllers once the sheet has closed.
  final notes = TextEditingController();
  var purpose = FollowupPurpose.general;
  DateTime visit = DateTime.now().add(const Duration(days: 7));

  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SheetControllers(
      controllers: [notes],
      child: StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              AppSpacing.l, 0, AppSpacing.l, MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.tr('scheduleVisitTitle'), style: AppTextStyles.h3),
              Text(child.name, style: AppTextStyles.bodyMedium),
              const SizedBox(height: AppSpacing.l),
              DropdownButtonFormField<String>(
                initialValue: purpose,
                decoration: InputDecoration(labelText: l.tr('visitPurpose')),
                items: [
                  for (final p in [
                    FollowupPurpose.general,
                    FollowupPurpose.repeatQuestionnaire,
                    FollowupPurpose.boa,
                    FollowupPurpose.repeatBoa,
                    FollowupPurpose.audiology,
                  ])
                    DropdownMenuItem(value: p, child: Text(l.tr(followupPurposeKey(p)))),
                ],
                onChanged: (v) => setSheet(() => purpose = v ?? purpose),
              ),
              const SizedBox(height: AppSpacing.m),
              OutlinedButton.icon(
                onPressed: () async {
                  final d = await pickVisitDate(ctx, initial: visit);
                  if (d != null) setSheet(() => visit = d);
                },
                icon: const Icon(Icons.event_rounded),
                label: Text(l.tr('visitOn', {'date': _date.format(visit)})),
              ),
              const SizedBox(height: AppSpacing.m),
              TextField(
                controller: notes,
                maxLines: 2,
                decoration: InputDecoration(labelText: l.tr('notesOptional')),
              ),
              const SizedBox(height: AppSpacing.l),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l.tr('scheduleVisitAction')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (saved == true) {
    await care.addFollowup(
      childId: child.childId,
      visitDate: visit,
      purpose: purpose,
      notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
    );
    if (context.mounted) _toast(context, l.tr('visitScheduled'));
  }
}

/// Record how a follow-up visit went.
///
/// "Not at home" does not close the visit — it moves it to a new date so
/// the child is not lost to follow-up.
Future<void> showCompleteFollowupSheet(BuildContext context, Followup f) async {
  final l = AppLocalizations.of(context);
  final care = context.read<CareProvider>();
  // Disposed by SheetControllers once the sheet has closed.
  final notes = TextEditingController(text: '');
  var choice = VisitOutcome.done;
  const notHome = 'not_home';
  DateTime newDate = DateTime.now().add(const Duration(days: 3));

  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SheetControllers(
      controllers: [notes],
      child: StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              AppSpacing.l, 0, AppSpacing.l, MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.l),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.tr('visitHowWent'), style: AppTextStyles.h3),
                const SizedBox(height: 4),
                Text(l.tr(followupPurposeKey(f.purpose)), style: AppTextStyles.bodyMedium),
                const SizedBox(height: AppSpacing.m),
                RadioGroup<String>(
                  groupValue: choice,
                  onChanged: (v) => setSheet(() => choice = v ?? choice),
                  child: Column(
                    children: [
                      for (final o in [VisitOutcome.done, notHome, VisitOutcome.refused, VisitOutcome.moved])
                        RadioListTile<String>(
                          value: o,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(l.tr(o == notHome ? 'outcomeNotHome' : visitOutcomeKey(o))),
                          subtitle: Text(
                            l.tr(o == notHome ? 'outcomeNotHomeHint' : '${visitOutcomeKey(o)}Hint'),
                            style: AppTextStyles.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
                if (choice == notHome) ...[
                  const SizedBox(height: AppSpacing.s),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final d = await pickVisitDate(ctx, initial: newDate);
                      if (d != null) setSheet(() => newDate = d);
                    },
                    icon: const Icon(Icons.event_rounded),
                    label: Text(l.tr('visitOn', {'date': _date.format(newDate)})),
                  ),
                ],
                const SizedBox(height: AppSpacing.m),
                TextField(
                  controller: notes,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: l.tr('visitOutcomeNotes'),
                    hintText: l.tr('visitOutcomeHint'),
                  ),
                ),
                const SizedBox(height: AppSpacing.l),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pop(ctx, true),
                  icon: Icon(choice == notHome ? Icons.edit_calendar_rounded : Icons.check_rounded),
                  label: Text(choice == notHome ? l.tr('reschedule') : l.tr('saveVisit')),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  if (done == true) {
    final text = notes.text.trim();
    final today = _date.format(DateTime.now());
    if (choice == notHome) {
      final note = [
        if ((f.notes ?? '').isNotEmpty) f.notes!,
        '$today: family not at home${text.isEmpty ? '' : ' - $text'}',
      ].join('\n');
      await care.reschedule(f.followupId, newDate, notes: note);
      if (context.mounted) _toast(context, l.tr('visitRescheduled', {'date': _date.format(newDate)}));
    } else {
      await care.completeFollowup(
        f.followupId,
        outcome: choice,
        notes: [if ((f.notes ?? '').isNotEmpty) f.notes!, if (text.isNotEmpty) '$today: $text'].join('\n'),
      );
      if (context.mounted) _toast(context, l.tr('visitCompleted'));
    }
  }
}

Future<void> rescheduleFollowup(BuildContext context, Followup f) async {
  final l = AppLocalizations.of(context);
  final care = context.read<CareProvider>();
  final d = await pickVisitDate(context, initial: f.visitDate);
  if (d == null) return;
  await care.reschedule(f.followupId, d);
  if (context.mounted) _toast(context, l.tr('visitRescheduled', {'date': _date.format(d)}));
}

/// Create a referral to an audiology / ENT centre.
Future<void> showCreateReferralSheet(BuildContext context, Child child, {String screeningId = ''}) async {
  final l = AppLocalizations.of(context);
  final care = context.read<CareProvider>();
  final preferred = context.read<ParentProvider>().draft?.preferredHospital;
  // Disposed by SheetControllers once the sheet has closed.
  final hospital = TextEditingController(text: preferred ?? child.hospitalName ?? '');
  final reason = TextEditingController(text: l.tr('referralDefaultReason'));
  final notes = TextEditingController();

  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SheetControllers(
      controllers: [hospital, reason, notes],
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            AppSpacing.l, 0, AppSpacing.l, MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.l),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.tr('createReferralTitle'), style: AppTextStyles.h3),
              Text(child.name, style: AppTextStyles.bodyMedium),
              const SizedBox(height: AppSpacing.l),
              TextField(
                controller: hospital,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: l.tr('referralHospital'),
                  hintText: l.tr('referralHospitalHint'),
                  prefixIcon: const Icon(Icons.local_hospital_outlined),
                ),
              ),
              const SizedBox(height: AppSpacing.m),
              TextField(
                controller: reason,
                maxLines: 2,
                decoration: InputDecoration(labelText: l.tr('referralReason')),
              ),
              const SizedBox(height: AppSpacing.m),
              TextField(
                controller: notes,
                maxLines: 2,
                decoration: InputDecoration(labelText: l.tr('notesOptional')),
              ),
              const SizedBox(height: AppSpacing.l),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.send_rounded),
                label: Text(l.tr('createReferralAction')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (ok == true) {
    await care.createReferral(
      childId: child.childId,
      reason: reason.text.trim().isEmpty ? l.tr('referralDefaultReason') : reason.text.trim(),
      hospital: hospital.text.trim(),
      notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
      screeningId: screeningId,
    );
    if (context.mounted) _toast(context, l.tr('referralCreated'));
  }
}

/// Move a referral along its workflow (pending → … → resolved) and record
/// the diagnostic result once the hospital has tested the child.
Future<void> showReferralUpdateSheet(BuildContext context, Referral r) async {
  final l = AppLocalizations.of(context);
  final care = context.read<CareProvider>();
  var status = r.status;
  String? outcome = r.outcome;
  // Disposed by SheetControllers once the sheet has closed.
  final hospital = TextEditingController(text: r.hospital);
  final notes = TextEditingController(text: r.notes ?? '');

  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SheetControllers(
      controllers: [hospital, notes],
      child: StatefulBuilder(
        builder: (ctx, setSheet) {
          final showOutcome = status == 'tested' || status == 'resolved';
          return Padding(
            padding: EdgeInsets.fromLTRB(
                AppSpacing.l, 0, AppSpacing.l, MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.l),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l.tr('updateReferralTitle'), style: AppTextStyles.h3),
                  const SizedBox(height: AppSpacing.m),
                  Text(l.tr('referralStatus'), style: AppTextStyles.subheading2),
                  const SizedBox(height: AppSpacing.s),
                  RadioGroup<String>(
                    groupValue: status,
                    onChanged: (v) => setSheet(() => status = v ?? status),
                    child: Column(
                      children: [
                        for (final st in referralStatuses)
                          RadioListTile<String>(
                            value: st,
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(l.tr(referralStatusKey(st))),
                            subtitle: Text(l.tr('${referralStatusKey(st)}Hint'), style: AppTextStyles.bodySmall),
                          ),
                      ],
                    ),
                  ),
                  if (showOutcome) ...[
                    const SizedBox(height: AppSpacing.s),
                    Text(l.tr('diagnosticResult'), style: AppTextStyles.subheading2),
                    const SizedBox(height: AppSpacing.s),
                    Wrap(
                      spacing: AppSpacing.s,
                      runSpacing: AppSpacing.s,
                      children: [
                        for (final o in ReferralOutcome.values)
                          ChoiceChip(
                            label: Text(l.tr(referralOutcomeKey(o))),
                            selected: outcome == o,
                            onSelected: (sel) => setSheet(() => outcome = sel ? o : null),
                          ),
                      ],
                    ),
                    if (outcome == ReferralOutcome.hearingLoss) ...[
                      const SizedBox(height: AppSpacing.s),
                      NoticeBanner(level: NoticeLevel.warning, message: l.tr('hearingLossNextSteps')),
                    ],
                  ],
                  const SizedBox(height: AppSpacing.m),
                  TextField(
                    controller: hospital,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: l.tr('referralHospital'),
                      prefixIcon: const Icon(Icons.local_hospital_outlined),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.m),
                  TextField(
                    controller: notes,
                    maxLines: 3,
                    decoration: InputDecoration(labelText: l.tr('notesOptional')),
                  ),
                  const SizedBox(height: AppSpacing.l),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(l.tr('saveChanges')),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
  if (ok == true) {
    final keepOutcome = status == 'tested' || status == 'resolved';
    await care.updateReferral(
      r.referralId,
      status: status != r.status ? status : null,
      hospital: hospital.text.trim() != r.hospital ? hospital.text.trim() : null,
      notes: notes.text.trim() != (r.notes ?? '') ? notes.text.trim() : null,
      outcome: keepOutcome && outcome != r.outcome ? outcome : null,
    );
    if (context.mounted) _toast(context, l.tr('referralUpdated'));
  }
}

/// Opens the SMS app with a visit reminder for the parent (the worker
/// reviews and sends it herself).
Future<void> sendVisitReminderSms(BuildContext context, Followup f, Child c) {
  final l = AppLocalizations.of(context);
  final sender = context.read<AshaProvider>().asha?.name ?? '';
  final body = l.tr('smsVisitReminder', {
    'parent': c.parentName,
    'child': c.name,
    'date': _date.format(f.visitDate),
    'purpose': l.tr(followupPurposeKey(f.purpose)),
    'asha': sender,
  });
  return ContactActions.sms(context, c.parentPhone, body);
}

/// Opens the SMS app with a reminder to take the child to the referral
/// hospital.
Future<void> sendReferralReminderSms(BuildContext context, Referral r, Child c) {
  final l = AppLocalizations.of(context);
  final sender = context.read<AshaProvider>().asha?.name ?? '';
  final body = l.tr('smsReferralReminder', {
    'parent': c.parentName,
    'child': c.name,
    'hospital': r.hospital.isEmpty ? l.tr('nearestHospital') : r.hospital,
    'asha': sender,
  });
  return ContactActions.sms(context, c.parentPhone, body);
}

/// Compact status pill for a referral.
class ReferralStatusPill extends StatelessWidget {
  final String status;
  const ReferralStatusPill({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final color = switch (status) {
      'resolved' => AppColors.success,
      'tested' || 'visited' => AppColors.secondary,
      'scheduled' => AppColors.primary,
      _ => AppColors.error,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppSpacing.radiusS),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        l.tr(referralStatusKey(status)),
        style: AppTextStyles.caption.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
