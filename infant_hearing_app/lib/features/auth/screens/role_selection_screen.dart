import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:infant_hearing_app/core/constants/route_constants.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/providers/app_provider.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/core/theme/app_spacing.dart';
import 'package:infant_hearing_app/core/theme/app_text_styles.dart';
import 'package:infant_hearing_app/shared/widgets/clinical_widgets.dart';
import 'package:infant_hearing_app/shared/widgets/language_switcher.dart';
import 'package:infant_hearing_app/features/auth/providers/auth_provider.dart';
import 'package:infant_hearing_app/features/auth/services/device_account_store.dart';

/// "Who is using the app?" — parent/caregiver or ASHA health worker.
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final auth = context.watch<AuthProvider>();
    final saved = auth.savedAccount;
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xxl, 0, AppSpacing.xxl, AppSpacing.xxl),
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusL),
                child: Image.asset('assets/images/app_logo.png', width: 72, height: 72),
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            // English by default; one tap switches to Hindi, Kannada or Marathi.
            const LanguageChips(),
            const SizedBox(height: AppSpacing.l),
            if (auth.noticeKey != null) ...[
              NoticeBanner(level: NoticeLevel.warning, message: l.tr(auth.noticeKey!)),
              const SizedBox(height: AppSpacing.l),
            ],
            if (saved != null) ...[
              _SavedAccountCard(account: saved),
              const SizedBox(height: AppSpacing.xl),
              Text(l.tr('authOtherAccount'), textAlign: TextAlign.center, style: AppTextStyles.subheading1),
              const SizedBox(height: AppSpacing.l),
            ] else ...[
              Text(l.chooseYourRole, textAlign: TextAlign.center, style: AppTextStyles.h1),
              const SizedBox(height: AppSpacing.s),
              Text(l.tr('roleSubtitle'), textAlign: TextAlign.center, style: AppTextStyles.bodyMedium),
              const SizedBox(height: AppSpacing.xxl),
            ],
            _RoleCard(
              icon: Icons.family_restroom_rounded,
              color: AppColors.primary,
              title: l.roleParent,
              description: l.roleParentDesc,
              bullets: [l.tr('roleParentB1'), l.tr('roleParentB2'), l.tr('roleParentB3')],
              onTap: () => context.go(RouteConstants.phoneLogin),
            ),
            const SizedBox(height: AppSpacing.l),
            _RoleCard(
              icon: Icons.health_and_safety_rounded,
              color: AppColors.secondary,
              title: l.roleAshaWorker,
              description: l.roleAshaWorkerDesc,
              bullets: [l.tr('roleAshaB1'), l.tr('roleAshaB2'), l.tr('roleAshaB3')],
              onTap: () => context.go(RouteConstants.ashaLogin),
            ),
            const SizedBox(height: AppSpacing.xxl),
            const ScreeningDisclaimer(),
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String description;
  final List<String> bullets;
  final VoidCallback onTap;

  const _RoleCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    required this.bullets,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
      child: ClinicalCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusM),
                  ),
                  child: Icon(icon, color: color, size: 30),
                ),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: AppTextStyles.h3),
                      Text(description, style: AppTextStyles.bodySmall),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_rounded, color: color),
              ],
            ),
            const SizedBox(height: AppSpacing.m),
            for (final b in bullets)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_rounded, size: 16, color: color),
                    const SizedBox(width: AppSpacing.s),
                    Expanded(child: Text(b, style: AppTextStyles.bodyMedium)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The account last used on this phone (signed out): sign in again with one
/// tap, also without internet.
class _SavedAccountCard extends StatefulWidget {
  const _SavedAccountCard({required this.account});
  final DeviceAccount account;

  @override
  State<_SavedAccountCard> createState() => _SavedAccountCardState();
}

class _SavedAccountCardState extends State<_SavedAccountCard> {
  bool _busy = false;

  Future<void> _continue() async {
    final a = widget.account;
    switch (a.method) {
      case SignInMethod.asha:
        context.go(RouteConstants.ashaLogin); // ID filled in; the PIN is checked on the phone
      case SignInMethod.email:
        context.go(RouteConstants.phoneLogin); // e-mail filled in
      case SignInMethod.phone:
      case SignInMethod.google:
        setState(() => _busy = true);
        final app = context.read<AppProvider>();
        if (await context.read<AuthProvider>().continueAsSaved()) await app.initializeApp();
        if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.tr('authRemoveQ')),
        content: Text(l.tr('authRemoveBody')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.tr('authRemove')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final auth = context.read<AuthProvider>();
    final removed = await context.read<AppProvider>().removeAccount();
    if (!removed && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(auth.errorTextIn(l) ?? '')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final a = widget.account;
    final isAsha = a.method == SignInMethod.asha;
    final color = isAsha ? AppColors.secondary : AppColors.primary;
    final name = a.name.isNotEmpty ? a.name : a.login;
    return ClinicalCard(
      padding: const EdgeInsets.all(AppSpacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusM),
                ),
                child: Icon(isAsha ? Icons.health_and_safety_rounded : Icons.family_restroom_rounded, color: color, size: 30),
              ),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.tr('authSavedTitle'), style: AppTextStyles.h3),
                    Text(
                      a.login == name ? name : '$name · ${a.login}',
                      style: AppTextStyles.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          Text(l.tr('authSavedBody', {'name': name}), style: AppTextStyles.bodyMedium),
          const SizedBox(height: AppSpacing.l),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: color),
            onPressed: _busy ? null : _continue,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : Text(a.usesSecret ? l.tr('signIn') : l.tr('authContinue', {'name': name}), textAlign: TextAlign.center),
          ),
          TextButton(
            onPressed: _busy ? null : _remove,
            child: Text(l.tr('authRemoveAccount'), style: const TextStyle(color: AppColors.textSecondary)),
          ),
        ],
      ),
    );
  }
}
