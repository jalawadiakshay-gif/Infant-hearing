import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/route_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/providers/app_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/v2/child.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../../asha/providers/asha_provider.dart';
import '../../parent/providers/parent_provider.dart';
import '../providers/baby_provider.dart';

/// Register a new baby, or edit an existing record ([editChildId]).
///
/// Editing updates the same record — previously every save created a new
/// child document, so records were duplicated.
class BabyProfileScreen extends StatefulWidget {
  final String? editChildId;
  const BabyProfileScreen({super.key, this.editChildId});

  @override
  State<BabyProfileScreen> createState() => _BabyProfileScreenState();
}

class _BabyProfileScreenState extends State<BabyProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _parentName = TextEditingController();
  final _parentPhone = TextEditingController();
  final _village = TextEditingController();
  final _rch = TextEditingController();
  final _weight = TextEditingController();
  final _gestation = TextEditingController();
  final _nicuDays = TextEditingController();
  final _hospital = TextEditingController();

  DateTime? _dob;
  String _gender = '';
  String? _delivery;
  bool _nicu = false;
  Child? _editing;

  bool get _isEdit => _editing != null;

  @override
  void initState() {
    super.initState();
    final id = widget.editChildId;
    if (id != null) _editing = context.read<BabyProvider>().childById(id);
    final c = _editing;
    if (c != null) {
      _name.text = c.name;
      _dob = c.dob;
      _gender = switch (c.gender.toLowerCase()) {
        'm' || 'male' => 'Male',
        'f' || 'female' => 'Female',
        '' => '',
        _ => 'Other',
      };
      _parentName.text = c.parentName;
      _parentPhone.text = c.parentPhone.replaceFirst('+91', '');
      _village.text = c.village ?? '';
      _rch.text = c.rchId ?? '';
      _weight.text = c.birthWeight?.toString() ?? '';
      _gestation.text = c.gestationalAge?.toString() ?? '';
      _delivery = c.birthType;
      _nicu = c.riskNicu;
      _nicuDays.text = c.nicuDuration?.toString() ?? '';
      _hospital.text = c.hospitalName ?? '';
    } else {
      final asha = context.read<AshaProvider>().asha;
      if (asha != null) _village.text = asha.village ?? '';
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _parentName, _parentPhone, _village, _rch, _weight, _gestation, _nicuDays, _hospital]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? now,
      firstDate: DateTime(now.year - 3, now.month, now.day),
      lastDate: now,
      helpText: AppLocalizations.of(context).tr('dobPickerHelp'),
    );
    if (picked != null && mounted) setState(() => _dob = picked);
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    FocusScope.of(context).unfocus();
    final valid = _formKey.currentState!.validate();
    if (_dob == null || _gender.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.tr(_dob == null ? 'dobRequired' : 'sexRequired'))),
      );
      return;
    }
    if (!valid) return;

    final babies = context.read<BabyProvider>();
    final isAsha = context.read<AshaProvider>().isLoggedIn;
    final parent = context.read<ParentProvider>().parent;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    final parentName = isAsha || _isEdit ? _parentName.text.trim() : (parent?.name ?? '');
    final parentPhone = isAsha || _isEdit ? _parentPhone.text.trim() : (parent?.phone ?? '');
    final weight = double.tryParse(_weight.text.trim());
    final gestation = int.tryParse(_gestation.text.trim());
    final nicuDays = _nicu ? int.tryParse(_nicuDays.text.trim()) : null;
    final village = _village.text.trim().isEmpty ? null : _village.text.trim();
    final hospital = _hospital.text.trim().isEmpty ? null : _hospital.text.trim();
    final rch = _rch.text.trim().isEmpty ? null : _rch.text.trim();

    if (_isEdit) {
      // withEditedDetails (not copyWith) so cleared fields are really cleared.
      final ok = await babies.updateChild(_editing!.withEditedDetails(
        name: _name.text.trim(),
        dob: _dob!,
        gender: _gender,
        parentName: parentName,
        parentPhone: parentPhone,
        village: village,
        rchId: rch,
        birthWeight: weight,
        gestationalAge: gestation,
        birthType: _delivery,
        riskNicu: _nicu,
        nicuDuration: nicuDays,
        hospitalName: hospital,
      ));
      if (!mounted) return;
      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.tr('childUpdated'))));
        context.pop();
      } else {
        _showError(babies.errorMessage);
      }
      return;
    }

    final id = await babies.registerChild(
      name: _name.text.trim(),
      dob: _dob!,
      gender: _gender,
      parentName: parentName,
      parentPhone: parentPhone,
      createdBy: uid,
      nicuAdmission: _nicu,
      village: village,
      rchId: rch,
      birthWeight: weight,
      gestationalAge: gestation,
      birthType: _delivery,
      nicuDuration: nicuDays,
      hospitalName: hospital,
    );
    if (!mounted) return;
    if (id == null) {
      _showError(babies.errorMessage);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.tr('childRegistered'))));
    if (isAsha) {
      // Straight to the new record so the screening can start right away.
      context.pushReplacement(RouteConstants.childDetail, extra: {'childId': id});
    } else {
      context.go(RouteConstants.mainLayout);
    }
  }

  void _showError(String? detail) {
    final l = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.error,
        content: Text(detail == null ? l.tr('saveFailed') : '${l.tr('saveFailed')} ($detail)'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isAsha = context.select<AshaProvider, bool>((a) => a.isLoggedIn);
    final babies = context.watch<BabyProvider>();
    final onboarding = !isAsha && !_isEdit && !babies.hasChildren;
    final askParent = isAsha || _isEdit;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !onboarding,
        leading: onboarding
            ? IconButton(
                tooltip: l.tr('signOut'),
                icon: const Icon(Icons.logout_rounded),
                onPressed: () => context.read<AppProvider>().signOut(),
              )
            : null,
        title: Text(_isEdit ? l.tr('editChildTitle') : l.tr('registerBaby')),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.s, AppSpacing.l, AppSpacing.m),
          child: ElevatedButton(
            onPressed: babies.isSaving ? null : _save,
            child: babies.isSaving
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : Text(_isEdit ? l.tr('saveChanges') : l.tr('saveAndContinue')),
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xxxl),
          children: [
            if (onboarding) ...[
              NoticeBanner(
                icon: Icons.child_friendly_rounded,
                title: l.tr('stepYourBaby'),
                message: l.tr('babyOnboardingHint'),
              ),
              const SizedBox(height: AppSpacing.l),
            ],
            SectionHeader(title: l.tr('babyDetails')),
            ClinicalCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: '${l.tr('babyName')} *',
                      helperText: l.tr('babyNameHelper'),
                      prefixIcon: const Icon(Icons.child_care_rounded),
                    ),
                    validator: (v) => (v ?? '').trim().isEmpty ? l.tr('fieldRequiredShort') : null,
                  ),
                  const SizedBox(height: AppSpacing.m),
                  _DobField(dob: _dob, onTap: _pickDob),
                  const SizedBox(height: AppSpacing.m),
                  Text('${l.tr('sex')} *', style: AppTextStyles.bodyMedium),
                  const SizedBox(height: 6),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(value: 'Male', label: Text(l.tr('genderMale')), icon: const Icon(Icons.male_rounded)),
                      ButtonSegment(value: 'Female', label: Text(l.tr('genderFemale')), icon: const Icon(Icons.female_rounded)),
                      ButtonSegment(value: 'Other', label: Text(l.tr('genderOther'))),
                    ],
                    emptySelectionAllowed: true,
                    selected: _gender.isEmpty ? <String>{} : {_gender},
                    onSelectionChanged: (s) => setState(() => _gender = s.isEmpty ? '' : s.first),
                  ),
                ],
              ),
            ),
            if (askParent) ...[
              const SizedBox(height: AppSpacing.l),
              SectionHeader(title: l.tr('parentGuardian')),
              ClinicalCard(
                child: Column(
                  children: [
                    TextFormField(
                      controller: _parentName,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: '${l.tr('parentGuardianName')} *',
                        prefixIcon: const Icon(Icons.family_restroom_rounded),
                      ),
                      validator: (v) => (v ?? '').trim().isEmpty ? l.tr('fieldRequiredShort') : null,
                    ),
                    const SizedBox(height: AppSpacing.m),
                    TextFormField(
                      controller: _parentPhone,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                      decoration: InputDecoration(
                        labelText: '${l.tr('parentPhone10')} *',
                        prefixText: '+91 ',
                        prefixIcon: const Icon(Icons.phone_outlined),
                        helperText: l.tr('phoneHelper'),
                      ),
                      validator: (v) => RegExp(r'^[6-9]\d{9}$').hasMatch((v ?? '').trim()) ? null : l.tr('invalidPhone10'),
                    ),
                    const SizedBox(height: AppSpacing.m),
                    TextFormField(
                      controller: _village,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: l.tr('villageArea'),
                        prefixIcon: const Icon(Icons.location_on_outlined),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.m),
                    TextFormField(
                      controller: _rch,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\-/]')),
                        LengthLimitingTextInputFormatter(20),
                      ],
                      decoration: InputDecoration(
                        labelText: l.tr('rchIdOptional'),
                        helperText: l.tr('rchIdHelper'),
                        prefixIcon: const Icon(Icons.assignment_ind_outlined),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.l),
            SectionHeader(title: l.tr('birthHistory')),
            ClinicalCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l.tr('birthHistoryHint'), style: AppTextStyles.bodySmall),
                  const SizedBox(height: AppSpacing.m),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _weight,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                          decoration: InputDecoration(labelText: l.tr('birthWeightLabel'), suffixText: 'kg'),
                          validator: (v) {
                            if ((v ?? '').trim().isEmpty) return null;
                            final w = double.tryParse(v!.trim());
                            return (w == null || w < 0.3 || w > 6.5) ? l.tr('weightRange') : null;
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.m),
                      Expanded(
                        child: TextFormField(
                          controller: _gestation,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                          decoration: InputDecoration(labelText: l.tr('gestationLabel'), suffixText: l.tr('weeksShort')),
                          validator: (v) {
                            if ((v ?? '').trim().isEmpty) return null;
                            final g = int.tryParse(v!.trim());
                            return (g == null || g < 22 || g > 44) ? l.tr('gestationRange') : null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.m),
                  DropdownButtonFormField<String>(
                    initialValue: const ['Normal Delivery', 'C-Section', 'Assisted Delivery'].contains(_delivery) ? _delivery : null,
                    decoration: InputDecoration(labelText: l.tr('deliveryLabel')),
                    items: [
                      DropdownMenuItem(value: 'Normal Delivery', child: Text(l.tr('deliveryNormal'))),
                      DropdownMenuItem(value: 'C-Section', child: Text(l.tr('deliveryCs'))),
                      DropdownMenuItem(value: 'Assisted Delivery', child: Text(l.tr('deliveryAssisted'))),
                    ],
                    onChanged: (v) => setState(() => _delivery = v),
                  ),
                  const SizedBox(height: AppSpacing.s),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _nicu,
                    onChanged: (v) => setState(() => _nicu = v),
                    title: Text(l.tr('nicuQuestion'), style: AppTextStyles.bodyLarge),
                    subtitle: Text(l.tr('nicuHint'), style: AppTextStyles.bodySmall),
                  ),
                  if (_nicu)
                    TextFormField(
                      controller: _nicuDays,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                      decoration: InputDecoration(labelText: l.tr('nicuDays'), suffixText: l.tr('daysShort')),
                    ),
                  const SizedBox(height: AppSpacing.m),
                  TextFormField(
                    controller: _hospital,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: l.tr('birthHospital'),
                      prefixIcon: const Icon(Icons.local_hospital_outlined),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.l),
            const ScreeningDisclaimer(),
          ],
        ),
      ),
    );
  }
}

class _DobField extends StatelessWidget {
  final DateTime? dob;
  final VoidCallback onTap;
  const _DobField({required this.dob, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusM),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: '${l.tr('dob')} *',
          prefixIcon: const Icon(Icons.cake_outlined),
          suffixIcon: const Icon(Icons.calendar_month_rounded),
        ),
        isEmpty: dob == null,
        child: Text(
          dob == null ? '' : DateFormat('d MMMM yyyy').format(dob!),
          style: AppTextStyles.bodyLarge,
        ),
      ),
    );
  }
}
