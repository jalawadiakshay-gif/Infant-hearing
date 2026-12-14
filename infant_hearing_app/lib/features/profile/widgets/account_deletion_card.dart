import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/shared/widgets/clinical_widgets.dart';

/// Profile → "Your data" (parents): ask for the account and the babies'
/// records to be deleted, or — once asked — see the date and cancel.
/// The programme team carries out the deletion from the admin dashboard.
class AccountDeletionCard extends StatelessWidget {
  /// When the parent asked; null if they have not.
  final DateTime? requestedAt;
  final VoidCallback onRequest;
  final VoidCallback onCancel;

  const AccountDeletionCard({
    super.key,
    required this.requestedAt,
    required this.onRequest,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final at = requestedAt;
    if (at != null) {
      return NoticeBanner(
        level: NoticeLevel.warning,
        icon: Icons.delete_outline_rounded,
        title: l.tr('deleteRequestedTitle'),
        message: l.tr('deleteRequestedBody', {'date': DateFormat('d MMM yyyy').format(at)}),
        actionLabel: l.tr('deleteCancel'),
        onAction: onCancel,
      );
    }
    return ClinicalCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        leading: const Icon(Icons.delete_forever_outlined, color: AppColors.error),
        title: Text(l.tr('deleteAccount'), style: const TextStyle(color: AppColors.error)),
        subtitle: Text(l.tr('deleteAccountSub')),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onRequest,
      ),
    );
  }
}
