import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:infant_hearing_app/core/app_info.dart';
import 'package:infant_hearing_app/core/update/update_widgets.dart';
import 'package:infant_hearing_app/core/clinical/result_level.dart';
import 'package:infant_hearing_app/core/constants/route_constants.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/providers/app_provider.dart';
import 'package:infant_hearing_app/core/providers/language_provider.dart';
import 'package:infant_hearing_app/features/profile/widgets/account_deletion_card.dart';
import 'package:infant_hearing_app/features/profile/widgets/notification_settings.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/core/theme/app_spacing.dart';
import 'package:infant_hearing_app/core/theme/app_text_styles.dart';
import 'package:infant_hearing_app/data/models/v2/app_user.dart';
import 'package:infant_hearing_app/data/services/v2/app_firestore_service.dart';
import 'package:infant_hearing_app/features/asha/providers/asha_provider.dart';
import 'package:infant_hearing_app/features/auth/providers/auth_provider.dart';
import 'package:infant_hearing_app/features/auth/widgets/account_setup_banner.dart';
import 'package:infant_hearing_app/features/baby/providers/baby_provider.dart';
import 'package:infant_hearing_app/features/parent/providers/parent_provider.dart';
import 'package:infant_hearing_app/features/records/screening_launcher.dart';
import 'package:infant_hearing_app/shared/widgets/clinical_widgets.dart';
import 'package:infant_hearing_app/shared/widgets/language_switcher.dart';
import 'package:infant_hearing_app/shared/widgets/sheet_controllers.dart';

/// Account, children, preferences, privacy and sign-out.
class ProfileScreen extends StatefulWidget {
  final bool standalone;
  const ProfileScreen({super.key, this.standalone = false});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final asha = context.watch<AshaProvider>().asha;
    final parent = context.watch<ParentProvider>().draft;
    final user = asha ?? parent;
    final babies = context.watch<BabyProvider>().babies;
    final lang = context.watch<LanguageProvider>().language;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.standalone,
        title: Text(l.tr('navProfile')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xxxl),
        children: [
          const AccountSetupBanner(),
          _AccountCard(user: user, isAsha: asha != null, onEdit: user == null ? null : () => _editProfile(user, asha != null)),
          if (asha == null) ...[
            const SizedBox(height: AppSpacing.xl),
            SectionHeader(
              title: l.tr('myChildren'),
              actionLabel: l.tr('addChildShort'),
              onAction: () => context.push(RouteConstants.babyProfile),
            ),
            if (babies.isEmpty)
              ClinicalCard(child: Text(l.tr('addChildBody'), style: AppTextStyles.bodyMedium))
            else
              ClinicalCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < babies.length; i++) ...[
                      if (i > 0) const Divider(height: 1, indent: AppSpacing.l, endIndent: AppSpacing.l),
                      ListTile(
                        onTap: () => ScreeningLauncher.detail(context, babies[i]),
                        leading: ChildAvatar(
                          name: babies[i].name,
                          size: 40,
                          level: ResultLevel.of(babies[i].lastScreeningResult ?? babies[i].status),
                        ),
                        title: Text(babies[i].name),
                        subtitle: Text('${ageLabel(l, babies[i].dob)} · ${babies[i].childCode ?? ''}'),
                        trailing: StatusBadge(level: ResultLevel.of(babies[i].lastScreeningResult ?? babies[i].status)),
                      ),
                    ],
                  ],
                ),
              ),
          ],
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(title: l.tr('preferences')),
          ClinicalCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.translate_rounded),
                  title: Text(l.tr('appLanguage')),
                  subtitle: Text(lang.nativeName),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _chooseLanguage,
                ),
                const Divider(height: 1, indent: AppSpacing.l, endIndent: AppSpacing.l),
                NotificationSettings(isAsha: asha != null),
                if (asha != null) ...[
                  const Divider(height: 1, indent: AppSpacing.l, endIndent: AppSpacing.l),
                  ListTile(
                    leading: const Icon(Icons.password_rounded),
                    title: Text(l.tr('changePin')),
                    subtitle: Text(l.tr('changePinSub')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _changePin,
                  ),
                  const Divider(height: 1, indent: AppSpacing.l, endIndent: AppSpacing.l),
                  Builder(builder: (context) {
                    final google = context.watch<AuthProvider>().linkedGoogleEmail;
                    return ListTile(
                      leading: const Icon(Icons.g_mobiledata_rounded, size: 30),
                      title: Text(l.tr(google == null ? 'googleLinkTitle' : 'googleLinkedTitle')),
                      subtitle: Text(google ?? l.tr('googleLinkSub')),
                      trailing: google == null
                          ? const Icon(Icons.chevron_right_rounded)
                          : const Icon(Icons.check_circle_rounded, color: AppColors.success),
                      onTap: google == null ? _linkGoogle : null,
                    );
                  }),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(title: l.tr('aboutHelp')),
          ClinicalCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: Text(l.tr('privacyData')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showInfo(l.tr('privacyData'), [
                    l.tr('privacy1'),
                    l.tr('privacy2'),
                    l.tr('privacy3'),
                    l.tr('privacyCrashReports'),
                    l.tr('privacy4'),
                  ]),
                ),
                const Divider(height: 1, indent: AppSpacing.l, endIndent: AppSpacing.l),
                ListTile(
                  leading: const Icon(Icons.medical_information_outlined),
                  title: Text(l.tr('aboutApp')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showInfo(l.tr('aboutApp'), [
                    l.tr('about1'),
                    l.tr('about2'),
                    l.tr('about3'),
                  ]),
                ),
                const Divider(height: 1, indent: AppSpacing.l, endIndent: AppSpacing.l),
                ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: Text(l.tr('toolLearn')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(RouteConstants.medicalInsights),
                ),
                const Divider(height: 1, indent: AppSpacing.l, endIndent: AppSpacing.l),
                ListTile(
                  leading: const Icon(Icons.support_agent_outlined),
                  title: Text(l.tr('toolAssistant')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(RouteConstants.chatbot),
                ),
              ],
            ),
          ),
          // Parents created their account in the app, so they can ask for it
          // and their babies' records to be deleted (Play Store rule, DPDP
          // Act). ASHA accounts belong to the programme and are managed in
          // the admin dashboard.
          if (asha == null && parent != null) ...[
            const SizedBox(height: AppSpacing.xl),
            SectionHeader(title: l.tr('yourData')),
            AccountDeletionCard(
              requestedAt: parent.deletionRequestedAt,
              onRequest: _confirmDeletionRequest,
              onCancel: () => _saveDeletionRequest(false),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
            ),
            onPressed: _confirmSignOut,
            icon: const Icon(Icons.logout_rounded),
            label: Text(l.tr('signOut')),
          ),
          const SizedBox(height: AppSpacing.s),
          TextButton(
            onPressed: _confirmRemoveAccount,
            child: Text(l.tr('authRemoveAccount'), style: const TextStyle(color: AppColors.textSecondary)),
          ),
          const SizedBox(height: AppSpacing.l),
          Center(
            child: FutureBuilder<String>(
              future: AppInfo.versionLabel(),
              builder: (context, snap) => Text(
                (snap.data ?? '').isEmpty ? 'Baalshravya' : 'Baalshravya · v${snap.data}',
                style: AppTextStyles.bodySmall,
              ),
            ),
          ),
          const Center(child: UpdateLink()),
        ],
      ),
    );
  }

  /// ASHA workers: link a Google account so they can sign in with Google
  /// next time (same account and records as the ASHA ID and PIN).
  Future<void> _linkGoogle() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final error = await context.read<AuthProvider>().linkGoogleAccount();
    if (!mounted || error == '') return; // cancelled
    messenger.showSnackBar(SnackBar(
      content: Text(l.tr(error ?? 'googleLinkDone')),
      backgroundColor: error == null ? AppColors.success : AppColors.error,
    ));
  }

  Future<void> _changePin() async {
    final l = AppLocalizations.of(context);
    // Disposed by SheetControllers once the sheet has closed.
    final current = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String? error;
    var busy = false;

    InputDecoration deco(String label) => InputDecoration(labelText: label, prefixIcon: const Icon(Icons.lock_outline_rounded));
    final pinFormatters = [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)];

    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SheetControllers(
        controllers: [current, next, confirm],
        child: StatefulBuilder(
          builder: (ctx, setSheet) => Padding(
            padding: EdgeInsets.fromLTRB(AppSpacing.l, 0, AppSpacing.l, MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.l),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l.tr('changePin'), style: AppTextStyles.h3),
                    const SizedBox(height: AppSpacing.l),
                    TextFormField(
                      controller: current,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: pinFormatters,
                      decoration: deco(l.tr('currentPin')),
                      validator: (v) => (v ?? '').length != 6 ? l.tr('pinRequired') : null,
                    ),
                    const SizedBox(height: AppSpacing.m),
                    TextFormField(
                      controller: next,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: pinFormatters,
                      decoration: deco(l.tr('newPin')),
                      validator: (v) {
                        if ((v ?? '').length != 6) return l.tr('pinRequired');
                        if (v == current.text) return l.tr('pinSameAsOld');
                        if (RegExp(r'^(\d)\1{5}$').hasMatch(v!) || '0123456789'.contains(v) || '9876543210'.contains(v)) {
                          return l.tr('pinTooSimple');
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.m),
                    TextFormField(
                      controller: confirm,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: pinFormatters,
                      decoration: deco(l.tr('confirmPin')),
                      validator: (v) => v != next.text ? l.tr('pinMismatch') : null,
                    ),
                    if (error != null) ...[
                      const SizedBox(height: AppSpacing.m),
                      NoticeBanner(level: NoticeLevel.error, message: l.tr(error!)),
                    ],
                    const SizedBox(height: AppSpacing.l),
                    ElevatedButton(
                      onPressed: busy
                          ? null
                          : () async {
                              if (!formKey.currentState!.validate()) return;
                              setSheet(() {
                                busy = true;
                                error = null;
                              });
                              final err = await context.read<AshaProvider>().changePin(
                                    currentPin: current.text,
                                    newPin: next.text,
                                  );
                              if (!ctx.mounted) return;
                              if (err == null) {
                                Navigator.pop(ctx, true);
                              } else {
                                setSheet(() {
                                  busy = false;
                                  error = err;
                                });
                              }
                            },
                      child: busy
                          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                          : Text(l.tr('changePin')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.tr('pinChanged'))));
    }
  }

  Future<void> _chooseLanguage() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (_) => const SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(bottom: AppSpacing.l),
          child: LanguageSelectorList(),
        ),
      ),
    );
  }

  Future<void> _showInfo(String title, List<String> paragraphs) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final p in paragraphs)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.m),
                  child: Text(p, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary)),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(ctx).tr('close')),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSignOut() async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.tr('signOutQ')),
        content: Text(l.tr('signOutBody')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.tr('signOut')),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await context.read<AppProvider>().signOut();
    }
  }

  /// Parents: ask the programme team to delete the account and records.
  Future<void> _confirmDeletionRequest() async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.tr('deleteAccountQ')),
        content: SingleChildScrollView(child: Text(l.tr('deleteAccountBody'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.tr('deleteAccountConfirm')),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _saveDeletionRequest(true);
  }

  Future<void> _saveDeletionRequest(bool request) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final saved = await context.read<ParentProvider>().setDeletionRequest(request);
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(
      content: Text(l.tr(!saved ? 'saveFailed' : (request ? 'deleteRequestSent' : 'deleteRequestCancelled'))),
      backgroundColor: saved ? null : AppColors.error,
    ));
  }

  /// Full sign-out for a shared phone: signing in again needs internet.
  Future<void> _confirmRemoveAccount() async {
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
    final messenger = ScaffoldMessenger.of(context);
    final removed = await context.read<AppProvider>().removeAccount();
    if (!removed) messenger.showSnackBar(SnackBar(content: Text(auth.errorTextIn(l) ?? '')));
  }

  Future<void> _editProfile(AppUser user, bool isAsha) async {
    final l = AppLocalizations.of(context);
    // Disposed by SheetControllers once the sheet has closed.
    final name = TextEditingController(text: user.name);
    final phone = TextEditingController(text: user.phone.replaceFirst('+91', ''));
    final email = TextEditingController(text: user.email ?? '');
    final emergency = TextEditingController(text: user.emergencyContact ?? '');
    final hospital = TextEditingController(text: user.preferredHospital ?? '');
    final formKey = GlobalKey<FormState>();

    final save = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SheetControllers(
        controllers: [name, phone, email, emergency, hospital],
        child: Padding(
          padding: EdgeInsets.fromLTRB(AppSpacing.l, 0, AppSpacing.l, MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.l),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l.tr('editProfileTitle'), style: AppTextStyles.h3),
                  const SizedBox(height: AppSpacing.l),
                  TextFormField(
                    controller: name,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: l.tr('fullName'), prefixIcon: const Icon(Icons.person_outline)),
                    validator: (v) => (v ?? '').trim().isEmpty ? l.tr('fieldRequiredShort') : null,
                  ),
                  const SizedBox(height: AppSpacing.m),
                  TextFormField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                    decoration: InputDecoration(
                      labelText: l.tr('mobileNumber'),
                      prefixText: '+91 ',
                      prefixIcon: const Icon(Icons.phone_outlined),
                    ),
                    validator: (v) => RegExp(r'^[6-9]\d{9}$').hasMatch((v ?? '').trim()) ? null : l.tr('invalidPhone10'),
                  ),
                  const SizedBox(height: AppSpacing.m),
                  TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(labelText: l.tr('emailOptionalLabel'), prefixIcon: const Icon(Icons.email_outlined)),
                  ),
                  if (!isAsha) ...[
                    const SizedBox(height: AppSpacing.m),
                    TextFormField(
                      controller: emergency,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                      decoration: InputDecoration(labelText: l.emergencyContact, prefixIcon: const Icon(Icons.contact_phone_outlined)),
                    ),
                    const SizedBox(height: AppSpacing.m),
                    TextFormField(
                      controller: hospital,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(labelText: l.preferredHospital, prefixIcon: const Icon(Icons.local_hospital_outlined)),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.l),
                  ElevatedButton(
                    onPressed: () {
                      if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
                    },
                    child: Text(l.tr('saveChanges')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (save == true && mounted) {
      final updated = user.copyWith(
        name: name.text.trim(),
        phone: phone.text.trim(),
        email: email.text.trim().isEmpty ? null : email.text.trim(),
        emergencyContact: isAsha ? null : emergency.text.trim(),
        preferredHospital: isAsha ? null : hospital.text.trim(),
      );
      if (isAsha) {
        await context.read<AppFirestoreService>().saveUser(updated);
        if (mounted) context.read<AshaProvider>().attach(updated);
      } else {
        await context.read<ParentProvider>().saveParent(updated);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.tr('profileSaved'))));
      }
    }
  }
}

class _AccountCard extends StatelessWidget {
  final AppUser? user;
  final bool isAsha;
  final VoidCallback? onEdit;

  const _AccountCard({required this.user, required this.isAsha, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final u = user;
    return ClinicalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ChildAvatar(name: u?.name ?? '?', size: 56),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(u?.name.isNotEmpty == true ? u!.name : '—', style: AppTextStyles.h3),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: isAsha ? AppColors.secondaryLight : AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusS),
                      ),
                      child: Text(
                        isAsha ? l.tr('roleAshaShort') : l.tr('roleParentShort'),
                        style: AppTextStyles.caption.copyWith(color: isAsha ? AppColors.secondaryDark : AppColors.primaryDark),
                      ),
                    ),
                  ],
                ),
              ),
              if (onEdit != null)
                IconButton(
                  tooltip: l.tr('editDetails'),
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: onEdit,
                ),
            ],
          ),
          const Divider(height: AppSpacing.xl),
          if (isAsha && (u?.ashaId ?? '').isNotEmpty)
            InfoRow(icon: Icons.badge_outlined, label: l.tr('ashaIdLabel'), value: u!.ashaId!),
          InfoRow(icon: Icons.phone_outlined, label: l.tr('phone'), value: (u?.phone ?? '').isEmpty ? '—' : u!.phone),
          if ((u?.email ?? '').isNotEmpty) InfoRow(icon: Icons.email_outlined, label: l.tr('email'), value: u!.email!),
          if (isAsha && (u?.phc ?? '').isNotEmpty) InfoRow(icon: Icons.local_hospital_outlined, label: l.tr('phcLabel'), value: u!.phc!),
          if (isAsha && (u?.village ?? '').isNotEmpty) InfoRow(icon: Icons.location_on_outlined, label: l.tr('village'), value: u!.village!),
          if (!isAsha && (u?.preferredHospital ?? '').isNotEmpty)
            InfoRow(icon: Icons.local_hospital_outlined, label: l.preferredHospital, value: u!.preferredHospital!),
        ],
      ),
    );
  }
}
