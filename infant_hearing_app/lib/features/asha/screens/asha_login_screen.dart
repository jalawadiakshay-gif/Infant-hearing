import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/route_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/providers/app_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../providers/asha_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/services/device_account_store.dart';

/// Sign-in for ASHA workers with the ASHA ID and 6-digit PIN issued by the
/// programme administrator (admin dashboard → ASHA workers → Add).
class AshaLoginScreen extends StatefulWidget {
  const AshaLoginScreen({super.key});

  @override
  State<AshaLoginScreen> createState() => _AshaLoginScreenState();
}

class _AshaLoginScreenState extends State<AshaLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _ashaIdController = TextEditingController();
  final _pinController = TextEditingController();
  bool _pinVisible = false;

  @override
  void initState() {
    super.initState();
    final saved = context.read<AuthProvider>().savedAccount;
    if (saved?.method == SignInMethod.asha) _ashaIdController.text = saved!.login;
  }

  @override
  void dispose() {
    _ashaIdController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<AshaProvider>();
    final app = context.read<AppProvider>();
    final ok = await provider.login(
      ashaId: _ashaIdController.text.trim(),
      pin: _pinController.text.trim(),
    );
    if (ok) await app.initializeApp(); // router opens the dashboard
  }

  /// For workers who linked their Google account in Profile.
  Future<void> _handleGoogle() async {
    FocusScope.of(context).unfocus();
    final provider = context.read<AshaProvider>();
    final app = context.read<AppProvider>();
    final ok = await provider.loginWithGoogle();
    if (ok) await app.initializeApp(); // router opens the dashboard
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final provider = context.watch<AshaProvider>();
    final loading = provider.status == AshaStatus.loading;

    return BackButtonListener(
      // The phone's Back button does what the back arrow does. (It closed the
      // app: sign-in is the first page, where go_router ignores PopScope.)
      onBackButtonPressed: () async {
        // A dialog opened on top handles its own Back.
        if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
        context.go(RouteConstants.roleSelection);
        return true;
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: () => context.go(RouteConstants.roleSelection)),
          actions: const [LanguagePopupButton(), SizedBox(width: AppSpacing.s)],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.xxl, AppSpacing.s, AppSpacing.xxl, AppSpacing.xxl),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.secondaryLight,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusL),
                    ),
                    child: const Icon(Icons.health_and_safety_rounded, size: 34, color: AppColors.secondary),
                  ),
                  const SizedBox(height: AppSpacing.l),
                  Text(l.tr('ashaLoginTitle'), style: AppTextStyles.h1),
                  const SizedBox(height: AppSpacing.xs),
                  Text(l.tr('ashaLoginSubtitle'), style: AppTextStyles.bodyMedium),
                  const SizedBox(height: AppSpacing.xxl),
                  TextFormField(
                    controller: _ashaIdController,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.username],
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\-_]'))],
                    decoration: InputDecoration(
                      labelText: l.tr('ashaIdLabel'),
                      hintText: l.tr('ashaIdHint'),
                      prefixIcon: const Icon(Icons.badge_outlined),
                    ),
                    validator: (v) => (v ?? '').trim().length < 3 ? l.tr('ashaIdRequired') : null,
                  ),
                  const SizedBox(height: AppSpacing.l),
                  TextFormField(
                    controller: _pinController,
                    obscureText: !_pinVisible,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                    onFieldSubmitted: (_) => _handleLogin(),
                    decoration: InputDecoration(
                      labelText: l.tr('pinLabel'),
                      hintText: '••••••',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        tooltip: _pinVisible ? l.tr('hidePin') : l.tr('showPin'),
                        icon: Icon(_pinVisible ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                        onPressed: () => setState(() => _pinVisible = !_pinVisible),
                      ),
                    ),
                    validator: (v) => (v ?? '').length != 6 ? l.tr('pinRequired') : null,
                  ),
                  if (provider.errorKey != null) ...[
                    const SizedBox(height: AppSpacing.l),
                    NoticeBanner(level: NoticeLevel.error, message: l.tr(provider.errorKey!)),
                  ],
                  const SizedBox(height: AppSpacing.xxl),
                  ElevatedButton(
                    onPressed: loading ? null : _handleLogin,
                    child: loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                          )
                        : Text(l.tr('signIn')),
                  ),
                  const SizedBox(height: AppSpacing.l),
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l),
                        child: Text(l.or, style: AppTextStyles.caption),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.l),
                  OutlinedButton.icon(
                    onPressed: loading ? null : _handleGoogle,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: const BorderSide(color: AppColors.border, width: 1.5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      backgroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.g_mobiledata_rounded, size: 32, color: Colors.blue),
                    label: Text(
                      l.tr('signInGoogle'),
                      style: AppTextStyles.button.copyWith(color: AppColors.textPrimary, fontSize: 16),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s),
                  Text(l.tr('ashaGoogleHint'), style: AppTextStyles.bodySmall, textAlign: TextAlign.center),
                  const SizedBox(height: AppSpacing.xl),
                  NoticeBanner(
                    icon: Icons.help_outline_rounded,
                    message: l.tr('ashaLoginHelp'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
