import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/core/theme/app_spacing.dart';
import 'package:infant_hearing_app/core/theme/app_text_styles.dart';
import 'package:infant_hearing_app/features/auth/providers/auth_provider.dart';
import 'package:infant_hearing_app/core/providers/app_provider.dart';
import 'package:infant_hearing_app/core/constants/route_constants.dart';
import 'package:infant_hearing_app/core/utils/validators.dart';
import 'package:infant_hearing_app/shared/widgets/app_button.dart';
import 'package:infant_hearing_app/shared/widgets/app_text_field.dart';
import 'package:infant_hearing_app/shared/widgets/app_card.dart';
import 'package:infant_hearing_app/features/auth/widgets/password_field.dart';
import 'package:infant_hearing_app/features/auth/services/device_account_store.dart';

class PhoneLoginScreen extends StatelessWidget {
  const PhoneLoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _UnifiedLoginBody();
  }
}

class _UnifiedLoginBody extends StatefulWidget {
  const _UnifiedLoginBody();

  @override
  State<_UnifiedLoginBody> createState() => _UnifiedLoginBodyState();
}

class _UnifiedLoginBodyState extends State<_UnifiedLoginBody> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Phone OTP controllers
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  final _phoneFormKey = GlobalKey<FormState>();
  bool _otpSent = false;
  bool _isPhoneValid = false;

  // Email controllers
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFormKey = GlobalKey<FormState>();
  final _passwordFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // The account last used on this phone: fill it in (it signs in offline).
    final saved = context.read<AuthProvider>().savedAccount;
    _tabController = TabController(length: 2, vsync: this, initialIndex: saved?.method == SignInMethod.email ? 1 : 0);
    if (saved?.method == SignInMethod.email) _emailController.text = saved!.login;
    if (saved?.method == SignInMethod.phone) {
      final digits = saved!.login.replaceFirst(RegExp(r'^\+91'), '');
      if (RegExp(r'^\d{10}$').hasMatch(digits)) {
        _phoneController.text = digits;
        _isPhoneValid = true;
      }
    }
    _phoneController.addListener(_validatePhone);
  }

  void _validatePhone() {
    final text = _phoneController.text;
    final isValid = text.length == 10 && RegExp(r'^[0-9]+$').hasMatch(text);
    if (isValid != _isPhoneValid) {
      setState(() => _isPhoneValid = isValid);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _phoneController.removeListener(_validatePhone);
    _phoneController.dispose();
    _otpController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.error,
        action: message.toLowerCase().contains('register') || message.toLowerCase().contains('not found') || message.toLowerCase().contains('not registered')
            ? SnackBarAction(
                label: 'REGISTER',
                textColor: Colors.white,
                onPressed: () => context.push(RouteConstants.register),
              )
            : null,
      ),
    );
  }

  Future<void> _handleSendOtp(AppLocalizations l10n) async {
    if (_phoneFormKey.currentState?.validate() ?? false) {
      final authProvider = context.read<AuthProvider>();
      final success = await authProvider.sendOtp(_phoneController.text.trim());

      if (!mounted) return;

      if (success && authProvider.status != AuthStatus.error) {
        setState(() => _otpSent = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.otpSentSuccess)),
        );
      } else {
        _showError(authProvider.errorTextIn(l10n) ?? l10n.failedSendOtp);
      }
    }
  }

  /// The number was validated when the first code was sent; the form now
  /// holds the (possibly empty) code box, so don't validate it again.
  Future<void> _handleResendOtp(AppLocalizations l10n) async {
    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.sendOtp(_phoneController.text.trim());
    if (!mounted) return;
    if (success && authProvider.status != AuthStatus.error) {
      _otpController.clear();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.otpSentSuccess)));
    } else {
      _showError(authProvider.errorTextIn(l10n) ?? l10n.failedSendOtp);
    }
  }

  Future<void> _handleVerifyOtp(AppLocalizations l10n) async {
    if (_otpController.text.length == 6) {
      final authProvider = context.read<AuthProvider>();
      final appProvider = context.read<AppProvider>();

      final success = await authProvider.verifyOtp(_otpController.text.trim());

      if (!mounted) return;

      if (success && authProvider.status != AuthStatus.error) {
        await appProvider.initializeApp();
      } else {
        _showError(authProvider.errorTextIn(l10n) ?? l10n.tr('loginFailed'));
      }
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.enterSixDigitOtp)),
      );
    }
  }

  Future<void> _handleEmailLogin() async {
    if (!(_emailFormKey.currentState?.validate() ?? false)) return;

    final authProvider = context.read<AuthProvider>();
    final appProvider = context.read<AppProvider>();

    final success = await authProvider.login(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );

    if (!mounted) return;

    if (success && authProvider.status != AuthStatus.error) {
      await appProvider.initializeApp();
    } else {
      _showError(authProvider.errorTextIn(AppLocalizations.of(context)) ?? AppLocalizations.of(context).tr('loginFailed'));
    }
  }

  Future<void> _handleForgotPassword() async {
    final l10n = AppLocalizations.of(context);
    final email = _emailController.text.trim();
    if (Validators.email(email) != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.tr('enterEmailFirst'))));
      return;
    }
    final auth = context.read<AuthProvider>();
    final ok = await auth.sendPasswordReset(email);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok ? l10n.tr('resetLinkSent', {'email': email}) : (auth.errorMessage ?? l10n.tr('resetLinkFailed'))),
      backgroundColor: ok ? null : AppColors.error,
    ));
  }

  Future<void> _handleGoogleSignIn() async {
    final authProvider = context.read<AuthProvider>();
    final appProvider = context.read<AppProvider>();

    final success = await authProvider.signInWithGoogle();

    if (!mounted) return;

    if (success && authProvider.status != AuthStatus.error) {
      await appProvider.initializeApp();
    } else {
      if (authProvider.status != AuthStatus.idle) {
        _showError(authProvider.errorTextIn(AppLocalizations.of(context)) ?? AppLocalizations.of(context).tr('loginFailed'));
      }
    }
  }

  Future<void> _continueAsSaved() async {
    final app = context.read<AppProvider>();
    if (await context.read<AuthProvider>().continueAsSaved()) await app.initializeApp();
  }

  /// Back arrow and the phone's Back button: from the code step back to the
  /// number, otherwise back to choosing the role.
  void _back() {
    if (_otpSent) {
      setState(() => _otpSent = false);
    } else {
      context.go(RouteConstants.roleSelection);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = context.watch<AuthProvider>();
    final status = auth.status;
    final isLoading = status == AuthStatus.loading;
    final saved = auth.savedAccount;
    final savedName = saved == null ? '' : (saved.name.isNotEmpty ? saved.name : saved.login);

    return BackButtonListener(
      // The phone's Back button does what the back arrow does. (It closed the
      // app: sign-in is the first page, where go_router ignores PopScope.)
      onBackButtonPressed: () async {
        // A page or dialog opened on top (e.g. sign-up) handles its own Back.
        if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
        _back();
        return true;
      },
      child: Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.textPrimary),
            onPressed: _back,
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 4),
                      Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusL),
                          child: Image.asset('assets/images/app_logo.png', width: 64, height: 64),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.m),
                      Text(
                        l10n.tr('parentLoginTitle'),
                        style: AppTextStyles.h1,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        l10n.tr('parentLoginSubtitle'),
                        style: AppTextStyles.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      if (saved != null && !saved.usesSecret) ...[
                        AppCard(
                          color: AppColors.primary.withValues(alpha: 0.05),
                          padding: const EdgeInsets.all(AppSpacing.m),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(l10n.tr('authSavedBody', {'name': savedName}), style: AppTextStyles.bodyMedium),
                              const SizedBox(height: AppSpacing.m),
                              AppPrimaryButton(
                                label: l10n.tr('authContinue', {'name': savedName}),
                                onPressed: isLoading ? null : _continueAsSaved,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],

                      // Tab Bar
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.all(4),
                        child: TabBar(
                          controller: _tabController,
                          indicator: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 2)),
                            ],
                          ),
                          labelColor: AppColors.primary,
                          unselectedLabelColor: AppColors.textSecondary,
                          labelStyle: AppTextStyles.button.copyWith(fontSize: 14),
                          dividerColor: Colors.transparent,
                          tabs: [
                            Tab(text: l10n.tr('tabPhoneOtp'), icon: const Icon(Icons.phone_android_rounded, size: 18)),
                            Tab(text: l10n.tr('tabEmailGoogle'), icon: const Icon(Icons.mail_outline_rounded, size: 18)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Tab Views inside sizing builder
                      AnimatedBuilder(
                        animation: _tabController,
                        builder: (context, _) {
                          return _tabController.index == 0
                              ? _buildPhoneTab(l10n, isLoading)
                              : _buildEmailGoogleTab(l10n, isLoading);
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // Footer Navigation to Register
              Container(
                padding: const EdgeInsets.all(AppSpacing.l),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, -4)),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(l10n.tr('newUserQ'), style: AppTextStyles.bodyMedium),
                    TextButton(
                      onPressed: () => context.push(RouteConstants.register),
                      child: Text(l10n.tr('createAccount')),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhoneTab(AppLocalizations l10n, bool isLoading) {
    return Form(
      key: _phoneFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _otpSent ? l10n.enterVerificationCode.toUpperCase() : l10n.loginToProceed.toUpperCase(),
            style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w800, color: AppColors.textSecondary),
            textAlign: TextAlign.left,
          ),
          const SizedBox(height: AppSpacing.m),
          if (!_otpSent) ...[
            AppTextField(
              controller: _phoneController,
              label: l10n.tr('mobileNumber'),
              hint: l10n.enterPhoneHint,
              prefixIcon: Icons.phone_android_rounded,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return l10n.tr('fieldRequiredShort');
                }
                if (value.length != 10) {
                  return l10n.tr('invalidPhone10');
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.xxl),
            AppPrimaryButton(
              label: l10n.tr('sendOtp'),
              onPressed: (_isPhoneValid && !isLoading) ? () => _handleSendOtp(l10n) : null,
              isLoading: isLoading,
            ),
          ] else ...[
            AppTextField(
              controller: _otpController,
              label: l10n.verificationCode,
              hint: '000000',
              prefixIcon: Icons.lock_outline_rounded,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              validator: (val) => (val == null || val.length < 6) ? l10n.enterSixDigitOtp : null,
            ),
            const SizedBox(height: AppSpacing.xxl),
            AppPrimaryButton(
              label: l10n.tr('verifyAndSignIn'),
              onPressed: !isLoading ? () => _handleVerifyOtp(l10n) : null,
              isLoading: isLoading,
            ),
            const SizedBox(height: AppSpacing.m),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.s,
              children: [
                TextButton(
                  onPressed: isLoading ? null : () => setState(() => _otpSent = false),
                  child: Text(l10n.tr('changeNumber')),
                ),
                TextButton(
                  onPressed: isLoading ? null : () => _handleResendOtp(l10n),
                  child: Text(l10n.tr('resendCode')),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          AppCard(
            color: AppColors.primary.withValues(alpha: 0.05),
            padding: const EdgeInsets.all(AppSpacing.m),
            child: Row(
              children: [
                const Icon(Icons.security_rounded, color: AppColors.primary, size: 20),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Text(
                    l10n.tr('otpInfo'),
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.primaryDark),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailGoogleTab(AppLocalizations l10n, bool isLoading) {
    return Form(
      key: _emailFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.tr('emailSignInHeading').toUpperCase(),
            style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w800, color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.m),
          AppTextField(
            controller: _emailController,
            label: l10n.tr('emailAddress'),
            prefixIcon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            validator: Validators.email,
            onFieldSubmitted: (_) => FocusScope.of(context).requestFocus(_passwordFocus),
          ),
          const SizedBox(height: AppSpacing.m),
          PasswordField(
            controller: _passwordController,
            label: l10n.tr('password'),
            validator: Validators.password,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _handleEmailLogin(),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: isLoading ? null : _handleForgotPassword,
              child: Text(l10n.tr('forgotPassword')),
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          AppPrimaryButton(
            label: l10n.tr('signInEmail'),
            onPressed: !isLoading ? _handleEmailLogin : null,
            isLoading: isLoading,
          ),
          const SizedBox(height: AppSpacing.l),
          Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l),
                child: Text(l10n.or, style: AppTextStyles.caption),
              ),
              const Expanded(child: Divider()),
            ],
          ),
          const SizedBox(height: AppSpacing.l),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: isLoading ? null : _handleGoogleSignIn,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                side: const BorderSide(color: AppColors.border, width: 1.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                backgroundColor: Colors.white,
              ),
              icon: const Icon(Icons.g_mobiledata_rounded, size: 32, color: Colors.blue),
              label: Text(
                l10n.tr('signInGoogle'),
                style: AppTextStyles.button.copyWith(color: AppColors.textPrimary, fontSize: 16),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}
