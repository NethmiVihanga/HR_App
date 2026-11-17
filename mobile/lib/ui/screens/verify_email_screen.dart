import '../../core/theme/app_icons.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../data/services/api_client.dart';
import '../../data/services/hr_api.dart';
import '../widgets/auth_header.dart';
import '../widgets/buttons.dart';
import '../widgets/kit.dart';
import '../widgets/otp_input.dart';

/// Step 2 of sign-up: enter the 6-digit code emailed to the new address.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key, required this.email, this.resendIn = 60});

  final String email;
  final int resendIn;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _code = TextEditingController();
  Timer? _timer;
  int _wait = 0;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _countdown(widget.resendIn);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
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

  Future<void> _verify() async {
    if (_busy) return;
    if (_code.text.length != 6) {
      return setState(() => _error = 'Enter the 6-digit code from the email.');
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await context.read<HrApi>().verifyEmail(
        widget.email,
        _code.text,
      );
      if (!mounted) return;
      TextInput.finishAutofillContext();
      await showSuccessDialog(
        context,
        title: 'Email verified!',
        message:
            'Welcome, ${user.firstName}! Your account is ready. '
            'Sign in to get started.',
        buttonLabel: 'Sign in now',
        extra: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.field,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(AppIcons.badge, color: AppColors.blue),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Your employee ID',
                    style: TextStyle(color: AppColors.muted, fontSize: 11.5),
                  ),
                  Text(
                    user.employeeCode,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      if (!mounted) return;
      _goToSignIn();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == _alreadyVerified) return _alreadyDone();
      setState(() => _error = e.message);
      _code.clear();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const _alreadyVerified = 'ALREADY_VERIFIED';

  void _goToSignIn() => Navigator.of(context).pushNamedAndRemoveUntil(
    AppRoutes.login,
    (r) => r.settings.name == AppRoutes.welcome,
  );

  /// An earlier attempt already went through (e.g. the reply was slow and the
  /// app stopped waiting), so there is nothing left to verify.
  Future<void> _alreadyDone() async {
    await showSuccessDialog(
      context,
      title: 'Already verified',
      message: 'This email is already verified and your account is ready.',
      buttonLabel: 'Sign in now',
    );
    if (mounted) _goToSignIn();
  }

  Future<void> _resend() async {
    setState(() => _error = null);
    try {
      final info = await context.read<HrApi>().resendVerification(widget.email);
      if (!mounted) return;
      _code.clear();
      _countdown(info.resendInSeconds);
      showSnack(context, 'A new code is on its way to your inbox');
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == _alreadyVerified) return _alreadyDone();
      if (e.retryAfterSeconds != null) _countdown(e.retryAfterSeconds!);
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        body: AuthBackground(
          child: SingleChildScrollView(
            child: Column(
              children: [
                AuthHeader(
                  title: 'Check your email',
                  subtitle:
                      'Enter the 6-digit code we sent to\n${Validators.maskEmail(widget.email)}',
                  onBack: () => Navigator.of(context).maybePop(),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: AuthCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          OtpInput(
                            controller: _code,
                            hasError: _error != null,
                            onCompleted: (_) => _verify(),
                          ),
                          const SizedBox(height: 24),
                          FormErrorBanner(message: _error),
                          GradientButton(
                            label: 'Verify email',
                            icon: AppIcons.verified,
                            loading: _busy,
                            onPressed: _verify,
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                "Didn't get it?",
                                style: text.bodyMedium?.copyWith(
                                  color: AppColors.body,
                                ),
                              ),
                              _wait > 0
                                  ? Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Text(
                                        'Resend in 0:${_wait.toString().padLeft(2, '0')}',
                                        style: text.bodyMedium?.copyWith(
                                          color: AppColors.muted,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    )
                                  : TextButton(
                                      onPressed: _resend,
                                      child: const Text('Resend code'),
                                    ),
                            ],
                          ),
                          Text(
                            'The code expires in 10 minutes. Check your spam folder if it is not in your inbox.',
                            textAlign: TextAlign.center,
                            style: text.bodySmall?.copyWith(
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.blue.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  AppIcons.security,
                                  color: AppColors.blue,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'We verify every email so only the real owner can use an account.',
                                    style: text.bodySmall?.copyWith(
                                      color: AppColors.body,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ].animate(interval: 50.ms).fadeIn(duration: 350.ms).slideY(begin: 0.15),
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
