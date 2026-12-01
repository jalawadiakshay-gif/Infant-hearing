import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../providers/auth_provider.dart';

/// Shown while an account created without internet is not set up online yet.
/// Hidden otherwise.
class AccountSetupBanner extends StatelessWidget {
  const AccountSetupBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.needsAccountSetup) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);

    final Widget banner;
    if (auth.isSettingUp) {
      banner = NoticeBanner(message: l.tr('authSetupWorking'), icon: Icons.sync_rounded);
    } else if (auth.setupProblem != null) {
      banner = NoticeBanner(
        level: NoticeLevel.warning,
        message: problemText(auth, l)!,
        actionLabel: l.tr('authSetupAction'),
        onAction: () => _finish(context, askEmail: true),
      );
    } else if (!auth.isOnline) {
      banner = NoticeBanner(message: l.tr('authSetupOffline'), icon: Icons.cloud_off_rounded);
    } else {
      banner = NoticeBanner(
        message: l.tr('authSetupConfirm'),
        actionLabel: l.tr('authSetupAction'),
        onAction: () => _finish(context, askEmail: false),
      );
    }
    return Padding(padding: const EdgeInsets.only(bottom: AppSpacing.m), child: banner);
  }

  static String? problemText(AuthProvider auth, AppLocalizations l) => switch (auth.setupProblem) {
        AccountSetupProblem.emailInUse => l.tr('authSetupEmailInUse', {'email': auth.pendingSetupEmail}),
        AccountSetupProblem.invalidEmail || AccountSetupProblem.weakPassword => l.tr('authSetupInvalid'),
        null => null,
      };

  Future<void> _finish(BuildContext context, {required bool askEmail}) async {
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => _SetupDialog(askEmail: askEmail),
    );
    if (done == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).tr('authSetupDone'))),
      );
    }
  }
}

class _SetupDialog extends StatefulWidget {
  const _SetupDialog({required this.askEmail});
  final bool askEmail;

  @override
  State<_SetupDialog> createState() => _SetupDialogState();
}

class _SetupDialogState extends State<_SetupDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _email;
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: context.read<AuthProvider>().pendingSetupEmail ?? '');
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final l = AppLocalizations.of(context);
    final auth = context.read<AuthProvider>();
    setState(() {
      _busy = true;
      _error = null;
    });
    final done = await auth.finishAccountSetup(
      password: _password.text,
      email: widget.askEmail ? _email.text : null,
    );
    if (!mounted) return;
    if (done) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _busy = false;
      _error = AccountSetupBanner.problemText(auth, l) ?? auth.errorTextIn(l) ?? l.tr('authSetupFailed');
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.tr('authSetupAction')),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.askEmail) ...[
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(labelText: l.tr('emailAddress')),
                  validator: (v) => Validators.email(v) == null ? null : l.tr('valEmail'),
                ),
                const SizedBox(height: AppSpacing.m),
              ],
              TextFormField(
                controller: _password,
                obscureText: _hidden,
                decoration: InputDecoration(
                  labelText: l.tr('password'),
                  suffixIcon: IconButton(
                    icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  ),
                ),
                validator: (v) => (v ?? '').isEmpty ? l.tr('fieldRequired') : null,
                onFieldSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.m),
                Text(_error!, style: const TextStyle(color: AppColors.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: Text(l.cancel)),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(l.tr('authSetupAction')),
        ),
      ],
    );
  }
}
