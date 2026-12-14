import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/v2/child.dart';
import '../../../shared/widgets/clinical_widgets.dart';
import '../providers/asha_provider.dart';

/// Registers several infants at once (village camp / anganwadi day).
///
/// Every infant gets a real date of birth and a parent contact — follow-up
/// visits are impossible without them (the previous version stored
/// "Unknown" parents and an estimated birth date).
class BatchRegistrationScreen extends StatefulWidget {
  const BatchRegistrationScreen({super.key});

  @override
  State<BatchRegistrationScreen> createState() => _BatchRegistrationScreenState();
}

class _InfantDraft {
  final name = TextEditingController();
  final parent = TextEditingController();
  final phone = TextEditingController();
  DateTime? dob;
  String gender = '';

  void dispose() {
    name.dispose();
    parent.dispose();
    phone.dispose();
  }
}

class _BatchRegistrationScreenState extends State<BatchRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _village = TextEditingController();
  final List<_InfantDraft> _infants = [_InfantDraft()];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _village.text = context.read<AshaProvider>().asha?.village ?? '';
  }

  @override
  void dispose() {
    _village.dispose();
    for (final i in _infants) {
      i.dispose();
    }
    super.dispose();
  }

  /// Its fields leave the screen in the next frame: dispose the
  /// controllers after that frame, not while they are still shown.
  void _removeInfant(_InfantDraft d) {
    if (!_infants.contains(d)) return; // a second tap before the rebuild
    setState(() => _infants.remove(d));
    WidgetsBinding.instance.addPostFrameCallback((_) => d.dispose());
  }

  Future<void> _pickDob(_InfantDraft d) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: d.dob ?? now,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
    );
    if (picked != null && mounted) setState(() => d.dob = picked);
  }

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);
    if (!_formKey.currentState!.validate()) return;
    final missing = _infants.indexWhere((d) => d.dob == null || d.gender.isEmpty);
    if (missing >= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.tr('campMissingDobSex', {'n': missing + 1}))),
      );
      return;
    }
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final village = _village.text.trim();
    final infants = [
      for (final d in _infants)
        Child(
          childId: '',
          name: d.name.text.trim(),
          dob: d.dob!,
          gender: d.gender,
          parentName: d.parent.text.trim(),
          parentPhone: d.phone.text.trim(),
          village: village.isEmpty ? null : village,
          createdBy: uid,
          status: 'new',
        ),
    ];
    setState(() => _saving = true);
    final int saved;
    try {
      saved = await context.read<AshaProvider>().registerInfants(infants);
    } catch (e) {
      debugPrint('[Camp] registration failed: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.tr('saveFailed')), backgroundColor: AppColors.error),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l.tr('campSaved', {'n': saved}))),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.tr('campRegistration'))),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.s, AppSpacing.l, AppSpacing.m),
          child: ElevatedButton.icon(
            onPressed: _saving ? null : _submit,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.save_rounded),
            label: Text(l.tr('campSaveAll', {'n': _infants.length})),
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.l, AppSpacing.m, AppSpacing.l, AppSpacing.xxxl),
          children: [
            NoticeBanner(message: l.tr('campIntro')),
            const SizedBox(height: AppSpacing.l),
            TextFormField(
              controller: _village,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: l.tr('villageCamp'),
                prefixIcon: const Icon(Icons.location_on_outlined),
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? l.tr('fieldRequiredShort') : null,
            ),
            const SizedBox(height: AppSpacing.l),
            for (var i = 0; i < _infants.length; i++) ...[
              _infantCard(l, i),
              const SizedBox(height: AppSpacing.m),
            ],
            OutlinedButton.icon(
              onPressed: () => setState(() => _infants.add(_InfantDraft())),
              icon: const Icon(Icons.add_rounded),
              label: Text(l.tr('campAddAnother')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infantCard(AppLocalizations l, int i) {
    final d = _infants[i];
    return ClinicalCard(
      key: ObjectKey(d),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(l.tr('campInfantN', {'n': i + 1}), style: AppTextStyles.subheading1),
              const Spacer(),
              if (_infants.length > 1)
                IconButton(
                  tooltip: l.tr('remove'),
                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                  onPressed: () => _removeInfant(d),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          TextFormField(
            controller: d.name,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: l.tr('babyName')),
            validator: (v) => (v ?? '').trim().isEmpty ? l.tr('fieldRequiredShort') : null,
          ),
          const SizedBox(height: AppSpacing.m),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    foregroundColor: d.dob == null ? AppColors.textSecondary : AppColors.primary,
                    side: BorderSide(color: d.dob == null ? AppColors.border : AppColors.primary),
                  ),
                  onPressed: () => _pickDob(d),
                  icon: const Icon(Icons.cake_outlined, size: 18),
                  label: Text(d.dob == null ? l.tr('dob') : DateFormat('d MMM yyyy').format(d.dob!)),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'Male', label: Text(l.tr('genderMale'))),
              ButtonSegment(value: 'Female', label: Text(l.tr('genderFemale'))),
              ButtonSegment(value: 'Other', label: Text(l.tr('genderOther'))),
            ],
            emptySelectionAllowed: true,
            selected: d.gender.isEmpty ? <String>{} : {d.gender},
            onSelectionChanged: (s) => setState(() => d.gender = s.isEmpty ? '' : s.first),
          ),
          const SizedBox(height: AppSpacing.m),
          TextFormField(
            controller: d.parent,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: l.tr('parentGuardianName')),
            validator: (v) => (v ?? '').trim().isEmpty ? l.tr('fieldRequiredShort') : null,
          ),
          const SizedBox(height: AppSpacing.m),
          TextFormField(
            controller: d.phone,
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
            decoration: InputDecoration(labelText: l.tr('parentPhone10'), prefixText: '+91 '),
            validator: (v) => RegExp(r'^[6-9]\d{9}$').hasMatch(v ?? '') ? null : l.tr('invalidPhone10'),
          ),
        ],
      ),
    );
  }
}
