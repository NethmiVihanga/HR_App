import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/app_user.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/hr_api.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/kit.dart';
import '../common/holidays_screen.dart' show DateField;

/// Create a new employee account, or edit an existing one.
class EmployeeFormScreen extends StatefulWidget {
  const EmployeeFormScreen({super.key, this.existing});

  final AppUser? existing;

  @override
  State<EmployeeFormScreen> createState() => _EmployeeFormScreenState();
}

class _EmployeeFormScreenState extends State<EmployeeFormScreen> {
  final _form = GlobalKey<FormState>();
  late final AppUser? e = widget.existing;
  late final _name = TextEditingController(text: e?.fullName);
  late final _email = TextEditingController(text: e?.email);
  late final _phone = TextEditingController(text: e?.phone);
  late final _designation = TextEditingController(text: e?.designation);
  late final _basic = TextEditingController(text: _money(e?.basicSalary));
  late final _allowance = TextEditingController(text: _money(e?.allowance));
  final _password = TextEditingController();
  late String? _department = Departments.all.contains(e?.department)
      ? e?.department
      : null;
  late String _role = e?.role ?? 'employee';
  late String _employment = e?.employmentType ?? 'permanent';
  bool get _intern => _role == 'employee' && _employment == 'intern';
  late bool _active = e?.status != 'inactive';
  late DateTime? _joinDate = e?.joinDate == null
      ? DateTime.now()
      : DateTime.parse(e!.joinDate!);
  bool _busy = false;
  String? _error;

  bool get _isNew => e == null;

  static String _money(double? v) =>
      (v == null || v == 0) ? '' : v.toStringAsFixed(v % 1 == 0 ? 0 : 2);

  @override
  void dispose() {
    for (final c in [
      _name,
      _email,
      _phone,
      _designation,
      _basic,
      _allowance,
      _password,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    if (_joinDate == null) {
      return setState(() => _error = 'Choose a join date.');
    }

    final body = <String, dynamic>{
      'fullName': _name.text.trim(),
      'phone': _phone.text.trim().isEmpty
          ? null
          : Validators.normalizePhone(_phone.text),
      'department': _department,
      'designation': _designation.text.trim().isEmpty
          ? null
          : _designation.text.trim(),
      'role': _role,
      'employmentType': _role == 'admin' ? 'permanent' : _employment,
      'joinDate': Fmt.ymd(_joinDate!),
      // Interns work unpaid.
      'basicSalary': _intern ? 0 : double.tryParse(_basic.text.trim()) ?? 0,
      'allowance': _intern ? 0 : double.tryParse(_allowance.text.trim()) ?? 0,
      if (_isNew) 'email': _email.text.trim(),
      if (_isNew) 'password': _password.text,
      if (!_isNew && !e!.isPending) 'status': _active ? 'active' : 'inactive',
    };

    setState(() => _busy = true);
    try {
      final api = context.read<HrApi>();
      if (_isNew) {
        await api.createEmployee(body);
      } else {
        await api.updateEmployee(e!.id, body);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
      showSnack(
        context,
        _isNew ? '${_name.text.trim()} added' : 'Changes saved',
      );
    } on ApiException catch (ex) {
      if (mounted) setState(() => _error = ex.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _moneyValidator(String? v) {
    if ((v ?? '').trim().isEmpty) return null;
    final n = double.tryParse(v!.trim());
    return n == null || n < 0 ? 'Enter a valid amount' : null;
  }

  @override
  Widget build(BuildContext context) {
    final moneyInput = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            BrandHeader(
              showBack: true,
              title: _isNew ? 'Add employee' : 'Edit employee',
              subtitle: _isNew
                  ? 'They can sign in straight away'
                  : e!.employeeCode,
            ),
            PageBody(
              children: [
                const SizedBox(height: 16),
                Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AppTextField(
                              label: 'Full name',
                              icon: AppIcons.person,
                              controller: _name,
                              validator: Validators.fullName,
                              textCapitalization: TextCapitalization.words,
                            ),
                            if (_isNew) ...[
                              const SizedBox(height: 16),
                              AppTextField(
                                label: 'Work email',
                                icon: AppIcons.email,
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                validator: Validators.email,
                              ),
                            ],
                            const SizedBox(height: 16),
                            AppTextField(
                              label: 'Phone number',
                              optional: true,
                              icon: AppIcons.phone,
                              controller: _phone,
                              keyboardType: TextInputType.phone,
                              validator: Validators.phone,
                            ),
                          ],
                        ),
                      ),
                      const SectionTitle('Job'),
                      Panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const FieldLabel('Department'),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              initialValue: _department,
                              isExpanded: true,
                              borderRadius: BorderRadius.circular(16),
                              dropdownColor: Colors.white,
                              icon: const Icon(AppIcons.dropdown),
                              decoration: const InputDecoration(
                                prefixIcon: Icon(AppIcons.department, size: 21),
                              ),
                              items: [
                                for (final d in Departments.all)
                                  DropdownMenuItem(value: d, child: Text(d)),
                              ],
                              onChanged: (v) => setState(() => _department = v),
                              validator: (v) =>
                                  v == null ? 'Select a department' : null,
                            ),
                            const SizedBox(height: 16),
                            AppTextField(
                              label: 'Designation',
                              optional: true,
                              icon: AppIcons.badge,
                              controller: _designation,
                              textCapitalization: TextCapitalization.words,
                            ),
                            const SizedBox(height: 16),
                            DateField(
                              label: 'Join date',
                              value: _joinDate,
                              onPick: (d) => setState(() => _joinDate = d),
                              first: DateTime(2000),
                              last: DateTime(DateTime.now().year + 1, 12, 31),
                            ),
                            const SizedBox(height: 16),
                            const FieldLabel('Access'),
                            const SizedBox(height: 8),
                            SegmentedButton<String>(
                              segments: const [
                                ButtonSegment(
                                  value: 'employee',
                                  label: Text('Employee'),
                                  icon: Icon(AppIcons.person),
                                ),
                                ButtonSegment(
                                  value: 'admin',
                                  label: Text('HR admin'),
                                  icon: Icon(AppIcons.admin),
                                ),
                              ],
                              selected: {_role},
                              onSelectionChanged: (s) =>
                                  setState(() => _role = s.first),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _role == 'admin'
                                  ? 'Admins manage the company. Attendance and payroll are not tracked for them.'
                                  : 'Employees check in, request leave and receive payslips.',
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 12,
                              ),
                            ),
                            if (_role == 'employee') ...[
                              const SizedBox(height: 16),
                              const FieldLabel('Employment type'),
                              const SizedBox(height: 8),
                              SegmentedButton<String>(
                                segments: const [
                                  ButtonSegment(
                                    value: 'permanent',
                                    label: Text('Permanent'),
                                    icon: Icon(AppIcons.salary),
                                  ),
                                  ButtonSegment(
                                    value: 'intern',
                                    label: Text('Intern'),
                                    icon: Icon(AppIcons.badge),
                                  ),
                                ],
                                selected: {_employment},
                                onSelectionChanged: (s) =>
                                    setState(() => _employment = s.first),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _intern
                                    ? 'Interns work unpaid for 6 months from their join date. They get no payslips.'
                                    : 'Permanent staff are paid monthly from their salary and attendance.',
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (!_intern) const SectionTitle('Monthly pay'),
                      if (!_intern)
                        Panel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AppTextField(
                                label: 'Basic salary',
                                icon: AppIcons.salary,
                                controller: _basic,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                inputFormatters: moneyInput,
                                validator: _moneyValidator,
                              ),
                              const SizedBox(height: 16),
                              AppTextField(
                                label: 'Fixed allowances',
                                optional: true,
                                icon: AppIcons.allowance,
                                controller: _allowance,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                inputFormatters: moneyInput,
                                validator: _moneyValidator,
                              ),
                            ],
                          ),
                        ),
                      if (_isNew) ...[
                        const SectionTitle('Sign-in'),
                        Panel(
                          child: PasswordField(
                            controller: _password,
                            label: 'Initial password',
                            validator: Validators.newPassword,
                            autofillHints: const [AutofillHints.newPassword],
                          ),
                        ),
                      ] else if (!e!.isPending) ...[
                        const SectionTitle('Account'),
                        Panel(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: SwitchListTile(
                            value: _active,
                            onChanged: (v) => setState(() => _active = v),
                            title: const Text(
                              'Active',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              _active
                                  ? 'Can sign in and is tracked'
                                  : 'Cannot sign in; excluded from payroll',
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      FormErrorBanner(message: _error),
                      GradientButton(
                        label: _isNew ? 'Create account' : 'Save changes',
                        icon: AppIcons.check,
                        loading: _busy,
                        onPressed: _save,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
