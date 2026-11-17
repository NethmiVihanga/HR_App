import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../data/services/api_client.dart';
import '../../state/auth_controller.dart';
import '../widgets/app_text_field.dart';
import '../widgets/auth_header.dart';
import '../widgets/buttons.dart';
import '../widgets/kit.dart';
import 'common/holidays_screen.dart' show DateField;
import 'verify_email_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.initialRole = 'employee'});

  /// 'employee' or 'admin' (admin needs the company admin code).
  final String initialRole;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _adminCode = TextEditingController();
  late String _role = widget.initialRole == 'admin' ? 'admin' : 'employee';
  String _employment = 'permanent';
  DateTime? _joined;
  String? _department;
  bool _agreed = false;
  bool _loading = false;
  int _strength = 0;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _confirm, _adminCode]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    if (!_isAdmin && _joined == null) {
      setState(() => _error = 'Choose the date you joined i4Matrix.');
      return;
    }
    if (!_agreed) {
      setState(
        () => _error =
            'Please accept the Terms of Service and Privacy Policy to continue.',
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final result = await context.read<AuthController>().register({
        'fullName': _name.text.trim(),
        'email': _email.text.trim(),
        'password': _password.text,
        'phone': Validators.normalizePhone(_phone.text),
        'department': ?_department,
        'role': _role,
        if (_isAdmin) 'adminCode': _adminCode.text.trim(),
        if (!_isAdmin) 'employmentType': _employment,
        if (!_isAdmin && _joined != null) 'joinDate': Fmt.ymd(_joined!),
      });
      if (!mounted) return;
      // Step 2: prove the email belongs to them.
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => VerifyEmailScreen(
            email: result.user.email,
            resendIn: result.verification.resendInSeconds,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _isAdmin => _role == 'admin';

  void _setRole(String role) => setState(() {
    _role = role;
    _error = null;
    if (role == 'admin' && _department == null) {
      _department = 'Human Resources';
    }
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final canPop = Navigator.of(context).canPop();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        body: AuthBackground(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              children: [
                AuthHeader(
                  title: _isAdmin
                      ? 'Create an admin account'
                      : 'Create your account',
                  subtitle: _isAdmin
                      ? 'Manage people, attendance\nand payroll for i4Matrix.'
                      : 'Join your team on i4MatrixHR\nin less than a minute.',
                  height: 240,
                  onBack: canPop
                      ? () => Navigator.of(context).maybePop()
                      : null,
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: AuthCard(
                      child: AutofillGroup(
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children:
                                [
                                      const _SectionLabel(
                                        'Account type',
                                        color: AppColors.magenta,
                                      ),
                                      const SizedBox(height: 14),
                                      ChoiceSegment<String>(
                                        value: _role,
                                        onChanged: _setRole,
                                        options: const [
                                          ChoiceOption(
                                            'employee',
                                            'Employee',
                                            subtitle: 'Staff member',
                                            icon: AppIcons.person,
                                          ),
                                          ChoiceOption(
                                            'admin',
                                            'Admin',
                                            subtitle: 'HR / management',
                                            icon: AppIcons.admin,
                                          ),
                                        ],
                                      ),
                                      AnimatedSize(
                                        duration: const Duration(
                                          milliseconds: 250,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        child: _isAdmin
                                            ? const SizedBox(
                                                width: double.infinity,
                                              )
                                            : Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 18,
                                                ),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .stretch,
                                                  children: [
                                                    const FieldLabel(
                                                      'Employment type',
                                                    ),
                                                    const SizedBox(height: 8),
                                                    ChoiceSegment<String>(
                                                      value: _employment,
                                                      onChanged: (v) =>
                                                          setState(
                                                            () =>
                                                                _employment = v,
                                                          ),
                                                      options: const [
                                                        ChoiceOption(
                                                          'permanent',
                                                          'Permanent',
                                                          subtitle:
                                                              'Paid monthly',
                                                          icon: AppIcons.salary,
                                                        ),
                                                        ChoiceOption(
                                                          'intern',
                                                          'Intern',
                                                          subtitle:
                                                              'Unpaid, 6 months',
                                                          icon: AppIcons.badge,
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 18),
                                                    DateField(
                                                      label:
                                                          'Date you joined i4Matrix',
                                                      value: _joined,
                                                      first: DateTime(2010),
                                                      last: DateTime.now(),
                                                      onPick: (d) => setState(
                                                        () => _joined = d,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      _employment == 'intern'
                                                          ? 'Your 6-month internship is counted from this date.'
                                                          : 'Your first working day, even if it was before this app.',
                                                      style: text.bodySmall
                                                          ?.copyWith(
                                                            color:
                                                                AppColors.muted,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                      ),
                                      AnimatedSize(
                                        duration: const Duration(
                                          milliseconds: 250,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        child: !_isAdmin
                                            ? const SizedBox(
                                                width: double.infinity,
                                              )
                                            : Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 18,
                                                ),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .stretch,
                                                  children: [
                                                    AppTextField(
                                                      hint: 'Admin Code',
                                                      label:
                                                          'Company admin code',
                                                      icon: AppIcons
                                                          .resetPassword,
                                                      controller: _adminCode,
                                                      textCapitalization:
                                                          TextCapitalization
                                                              .characters,
                                                      validator: (v) =>
                                                          (v ?? '')
                                                              .trim()
                                                              .isEmpty
                                                          ? 'Enter the admin code from HR'
                                                          : null,
                                                    ),
                                                    const SizedBox(height: 8),
                                                    Text(
                                                      'Only HR has this code. It keeps salaries and payroll safe.',
                                                      style: text.bodySmall
                                                          ?.copyWith(
                                                            color:
                                                                AppColors.muted,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                      ),
                                      const SizedBox(height: 28),
                                      const _SectionLabel(
                                        'Personal details',
                                        color: AppColors.blue,
                                      ),
                                      const SizedBox(height: 14),
                                      AppTextField(
                                        hint: 'Full Name',
                                        label: 'Full name',
                                        icon: AppIcons.person,
                                        controller: _name,
                                        textCapitalization:
                                            TextCapitalization.words,
                                        autofillHints: const [
                                          AutofillHints.name,
                                        ],
                                        validator: Validators.fullName,
                                      ),
                                      const SizedBox(height: 18),
                                      AppTextField(
                                        hint: 'Email Address',
                                        label: 'Work email',
                                        icon: AppIcons.email,
                                        controller: _email,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        autofillHints: const [
                                          AutofillHints.email,
                                        ],
                                        validator: Validators.email,
                                      ),
                                      const SizedBox(height: 18),
                                      AppTextField(
                                        hint: 'Phone Number',
                                        label: 'Mobile number',
                                        icon: AppIcons.phone,
                                        controller: _phone,
                                        keyboardType: TextInputType.phone,
                                        autofillHints: const [
                                          AutofillHints.telephoneNumber,
                                        ],
                                        validator: Validators.mobile,
                                        inputFormatters: [
                                          FilteringTextInputFormatter.allow(
                                            RegExp(r'[0-9+\-\s()]'),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 18),
                                      const FieldLabel('Department'),
                                      const SizedBox(height: 8),
                                      DropdownButtonFormField<String>(
                                        initialValue: _department,
                                        hint: const Text(
                                          'Select Department',
                                          style: TextStyle(
                                            color: AppColors.muted,
                                          ),
                                        ),
                                        isExpanded: true,
                                        borderRadius: BorderRadius.circular(16),
                                        dropdownColor: Colors.white,
                                        icon: const Icon(AppIcons.dropdown),
                                        style: text.bodyLarge?.copyWith(
                                          fontWeight: FontWeight.w500,
                                        ),
                                        decoration: const InputDecoration(
                                          prefixIcon: Icon(
                                            AppIcons.department,
                                            size: 21,
                                          ),
                                        ),
                                        items: [
                                          for (final d in Departments.all)
                                            DropdownMenuItem(
                                              value: d,
                                              child: Text(d),
                                            ),
                                        ],
                                        onChanged: (v) =>
                                            setState(() => _department = v),
                                        validator: (v) => v == null
                                            ? 'Please select your department'
                                            : null,
                                        autovalidateMode:
                                            AutovalidateMode.onUserInteraction,
                                      ),
                                      const SizedBox(height: 28),
                                      const _SectionLabel(
                                        'Security',
                                        color: AppColors.green,
                                      ),
                                      const SizedBox(height: 14),
                                      PasswordField(
                                        hint: 'Password',
                                        controller: _password,
                                        textInputAction: TextInputAction.next,
                                        autofillHints: const [
                                          AutofillHints.newPassword,
                                        ],
                                        validator: Validators.newPassword,
                                        onChanged: (v) => setState(
                                          () => _strength =
                                              Validators.passwordStrength(v),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      PasswordStrengthMeter(
                                        strength: _strength,
                                      ),
                                      const SizedBox(height: 18),
                                      PasswordField(
                                        hint: 'Confirm Password',
                                        controller: _confirm,
                                        label: 'Confirm password',
                                        autofillHints: const [
                                          AutofillHints.newPassword,
                                        ],
                                        validator: (v) {
                                          if ((v ?? '').isEmpty) {
                                            return 'Please confirm your password';
                                          }
                                          if (v != _password.text) {
                                            return 'Passwords do not match';
                                          }
                                          return null;
                                        },
                                        onFieldSubmitted: (_) => _submit(),
                                      ),
                                      const SizedBox(height: 16),
                                      _TermsCheckbox(
                                        value: _agreed,
                                        onChanged: (v) => setState(() {
                                          _agreed = v;
                                          if (v) _error = null;
                                        }),
                                      ),
                                      const SizedBox(height: 20),
                                      FormErrorBanner(message: _error),
                                      GradientButton(
                                        label: _isAdmin
                                            ? 'Create admin account'
                                            : 'Create account',
                                        icon: AppIcons.forward,
                                        loading: _loading,
                                        onPressed: _submit,
                                      ),
                                      const SizedBox(height: 18),
                                      Wrap(
                                        alignment: WrapAlignment.center,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            'Already have an account?',
                                            style: text.bodyMedium?.copyWith(
                                              color: AppColors.body,
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.of(
                                                  context,
                                                ).pushReplacementNamed(
                                                  AppRoutes.login,
                                                ),
                                            child: const Text('Sign in'),
                                          ),
                                        ],
                                      ),
                                    ]
                                    .animate(interval: 40.ms)
                                    .fadeIn(duration: 400.ms, delay: 150.ms)
                                    .slideY(
                                      begin: 0.15,
                                      curve: Curves.easeOutCubic,
                                    ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            text,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _TermsCheckbox extends StatelessWidget {
  const _TermsCheckbox({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: AppColors.body, height: 1.45);
    final link = style?.copyWith(
      color: AppColors.blue,
      fontWeight: FontWeight.w600,
    );
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => onChanged(!value),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox.square(
            dimension: 24,
            child: Checkbox(
              value: value,
              onChanged: (v) => onChanged(v ?? false),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: 'I agree to the ',
                children: [
                  TextSpan(text: 'Terms of Service', style: link),
                  const TextSpan(text: ' and '),
                  TextSpan(text: 'Privacy Policy', style: link),
                ],
              ),
              style: style,
            ),
          ),
        ],
      ),
    );
  }
}
