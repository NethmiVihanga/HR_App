import '../../core/theme/app_icons.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../data/services/api_client.dart';
import '../../data/services/hr_api.dart';
import '../widgets/app_text_field.dart';
import '../widgets/auth_header.dart';
import '../widgets/buttons.dart';
import '../widgets/kit.dart';
import '../widgets/otp_input.dart';

/// Forgot password: email → 6-digit code → new password.
/// Pops with the email address so the login screen can prefill it.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailForm = GlobalKey<FormState>();
  final _resetForm = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  int _strength = 0;
  int _wait = 0;
  Timer? _timer;
  String? _error;

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [_email, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _countdown(int seconds) {
    _timer?.cancel();
    setState(() => _wait = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_wait <= 1) t.cancel();
      if (mounted) setState(() => _wait = (_wait - 1).clamp(0, 999));
    });
  }

  Future<void> _sendCode() async {
    FocusScope.of(context).unfocus();
    if (!_codeSent && !_emailForm.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final info = await context.read<HrApi>().forgotPassword(
        _email.text.trim(),
      );
      if (!mounted) return;
      _code.clear();
      setState(() => _codeSent = true);
      _countdown(info.resendInSeconds);
      showSnack(
        context,
        'If an account exists for this email, a code is on its way',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.retryAfterSeconds != null) _countdown(e.retryAfterSeconds!);
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (_code.text.length != 6) {
      return setState(() => _error = 'Enter the 6-digit code from the email.');
    }
    if (!_resetForm.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<HrApi>().resetPasswordWithCode(
        email: _email.text.trim(),
        code: _code.text,
        newPassword: _password.text,
      );
      if (!mounted) return;
      TextInput.finishAutofillContext();
      await showSuccessDialog(
        context,
        title: 'Password updated',
        message:
            'You can now sign in with your new password. For your security, '
            'you have been signed out on all other devices.',
        buttonLabel: 'Sign in',
      );
      if (mounted) Navigator.of(context).pop(_email.text.trim());
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      if (e.code == 'CODE_INVALID') _code.clear();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
                  key: ValueKey(_codeSent),
                  title: _codeSent ? 'Enter your code' : 'Forgot password?',
                  subtitle: _codeSent
                      ? 'We sent a 6-digit code to\n${Validators.maskEmail(_email.text.trim())}'
                      : "No worries. Enter your work email and\nwe'll send you a reset code.",
                  onBack: () => Navigator.of(context).maybePop(),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: AuthCard(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: _codeSent ? _resetStep(context) : _emailStep(),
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

  Widget _emailStep() => Form(
    key: _emailForm,
    child: Column(
      key: const ValueKey('email'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          hint: 'Email Address',
          label: 'Work email',
          icon: AppIcons.email,
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          validator: Validators.email,
          onFieldSubmitted: (_) => _sendCode(),
        ),
        const SizedBox(height: 24),
        FormErrorBanner(message: _error),
        GradientButton(
          label: 'Send code',
          icon: AppIcons.send,
          loading: _busy,
          onPressed: _sendCode,
        ),
        const SizedBox(height: 20),
        Text(
          'For your security we never say whether an email is registered. '
          "If you don't receive a code, check the address or ask HR.",
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.muted),
        ),
      ].animate(interval: 50.ms).fadeIn(duration: 300.ms).slideY(begin: 0.12),
    ),
  );

  Widget _resetStep(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AutofillGroup(
      child: Form(
        key: _resetForm,
        child: Column(
          key: const ValueKey('reset'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FieldLabel('Verification code'),
            const SizedBox(height: 10),
            OtpInput(
              controller: _code,
              hasError: _error != null && _error!.contains('code'),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _wait > 0
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Resend in 0:${_wait.toString().padLeft(2, '0')}',
                          style: text.bodySmall?.copyWith(
                            color: AppColors.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    : TextButton(
                        onPressed: _busy ? null : _sendCode,
                        child: const Text('Resend code'),
                      ),
              ],
            ),
            PasswordField(
              hint: 'New Password',
              controller: _password,
              label: 'New password',
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              validator: Validators.newPassword,
              onChanged: (v) =>
                  setState(() => _strength = Validators.passwordStrength(v)),
            ),
            const SizedBox(height: 10),
            PasswordStrengthMeter(strength: _strength),
            const SizedBox(height: 18),
            PasswordField(
              hint: 'Confirm New Password',
              controller: _confirm,
              label: 'Confirm new password',
              autofillHints: const [AutofillHints.newPassword],
              validator: (v) =>
                  v != _password.text ? 'Passwords do not match' : null,
              onFieldSubmitted: (_) => _reset(),
            ),
            const SizedBox(height: 24),
            FormErrorBanner(message: _error),
            GradientButton(
              label: 'Reset password',
              icon: AppIcons.resetPassword,
              loading: _busy,
              onPressed: _reset,
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => setState(() {
                _codeSent = false;
                _error = null;
              }),
              child: const Text('Use a different email'),
            ),
          ],
        ),
      ),
    );
  }
}
