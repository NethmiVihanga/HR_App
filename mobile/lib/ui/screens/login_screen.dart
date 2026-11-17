import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/utils/validators.dart';
import '../../data/services/api_client.dart';
import '../../state/auth_controller.dart';
import '../widgets/app_text_field.dart';
import '../widgets/auth_header.dart';
import '../widgets/buttons.dart';
import '../widgets/kit.dart';
import 'forgot_password_screen.dart';
import 'verify_email_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _remember = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthController>();
    // The email box starts empty: each person types their own address.
    if (auth.consumeExpired()) {
      _error = 'Your session ended. Please sign in again.';
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      await context.read<AuthController>().login(
        email: _email.text,
        password: _password.text,
        remember: _remember,
      );
      if (!mounted) return;
      TextInput.finishAutofillContext();
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.homeFor(isAdmin: context.read<AuthController>().isAdmin),
        (_) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'EMAIL_NOT_VERIFIED') {
        // Their email was never confirmed: a fresh code has just been sent.
        showSnack(context, 'Please verify your email — we sent you a code');
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => VerifyEmailScreen(
              email: (e.details?['email'] as String?) ?? _email.text.trim(),
              resendIn: (e.details?['resendInSeconds'] as num?)?.toInt() ?? 60,
            ),
          ),
        );
        return;
      }
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showForgotPassword() async {
    final email = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ForgotPasswordScreen(initialEmail: _email.text.trim()),
      ),
    );
    if (email != null && mounted) {
      setState(() {
        _email.text = email;
        _password.clear();
        _error = null;
      });
    }
  }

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
                  title: 'Welcome back!',
                  subtitle:
                      'Sign in to continue to your\ni4MatrixHR workspace.',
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
                                      AppTextField(
                                        hint: 'Email Address',
                                        label: 'Work email',
                                        icon: AppIcons.email,
                                        controller: _email,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        autofillHints: const [
                                          AutofillHints.email,
                                          AutofillHints.username,
                                        ],
                                        validator: Validators.email,
                                      ),
                                      const SizedBox(height: 18),
                                      PasswordField(
                                        hint: 'Password',
                                        controller: _password,
                                        validator: Validators.loginPassword,
                                        onFieldSubmitted: (_) => _submit(),
                                      ),
                                      const SizedBox(height: 8),
                                      // One row: Remember me on the left,
                                      // Forgot password? on the right. Both
                                      // shrink to fit large system text.
                                      Row(
                                        children: [
                                          Expanded(
                                            child: _RememberMe(
                                              value: _remember,
                                              onChanged: (v) =>
                                                  setState(() => _remember = v),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: TextButton(
                                              onPressed: _showForgotPassword,
                                              style: TextButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 4,
                                                      vertical: 8,
                                                    ),
                                                minimumSize: const Size(0, 40),
                                                tapTargetSize:
                                                    MaterialTapTargetSize
                                                        .shrinkWrap,
                                              ),
                                              child: const Text(
                                                'Forgot password?',
                                                textAlign: TextAlign.right,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 16),
                                      FormErrorBanner(message: _error),
                                      GradientButton(
                                        label: 'Sign in',
                                        icon: AppIcons.forward,
                                        loading: _loading,
                                        onPressed: _submit,
                                      ),
                                      const SizedBox(height: 26),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const Icon(
                                            AppIcons.security,
                                            size: 16,
                                            color: AppColors.muted,
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              'Your session is stored securely on this device',
                                              textAlign: TextAlign.center,
                                              style: text.bodySmall?.copyWith(
                                                color: AppColors.muted,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 14),
                                      Wrap(
                                        alignment: WrapAlignment.center,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            'New to i4Matrix?',
                                            style: text.bodyMedium?.copyWith(
                                              color: AppColors.body,
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.of(
                                                  context,
                                                ).pushReplacementNamed(
                                                  AppRoutes.register,
                                                ),
                                            child: const Text('Create account'),
                                          ),
                                        ],
                                      ),
                                    ]
                                    .animate(interval: 55.ms)
                                    .fadeIn(duration: 420.ms, delay: 150.ms)
                                    .slideY(
                                      begin: 0.18,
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

class _RememberMe extends StatelessWidget {
  const _RememberMe({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 24,
              child: Checkbox(
                value: value,
                onChanged: (v) => onChanged(v ?? false),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Remember me',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: AppColors.body),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
