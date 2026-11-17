import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../app/router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/hr_api.dart';
import '../../../state/auth_controller.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/kit.dart';
import 'announcements_screen.dart';
import 'directory_screen.dart';
import 'holidays_screen.dart';
import 'profile_photo.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.asPage = false});

  /// True when pushed as its own route (admins), false inside the employee tabs.
  final bool asPage;

  static Future<void> signOut(BuildContext context) async {
    final ok = await confirmAction(
      context,
      title: 'Sign out?',
      message: 'You will need to sign in again to access your workspace.',
      confirmLabel: 'Sign out',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await context.read<AuthController>().logout();
    if (context.mounted) {
      Navigator.of(
        context,
      ).pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    if (user == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;

    void push(Widget page) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));

    final body = ListView(
      padding: EdgeInsets.zero,
      children: [
        BrandHeader(
          showBack: asPage,
          title: 'Profile',
          subtitle: user.isAdmin ? 'Administrator' : 'Employee',
          actions: const [LiveBadge()],
          bottom: Row(
            children: [
              EditableProfilePhoto(user: user),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullName,
                      style: text.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (user.headline.isNotEmpty)
                      Text(
                        user.headline,
                        style: text.bodySmall?.copyWith(color: Colors.white70),
                      ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        user.employeeCode,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        PageBody(
          children: [
            const SizedBox(height: 16),
            Panel(
              child: Column(
                children: [
                  InfoRow(
                    icon: AppIcons.email,
                    label: 'Work email',
                    value: user.email,
                  ),
                  InfoRow(
                    icon: AppIcons.phone,
                    label: 'Phone',
                    value: user.phone == null
                        ? 'Not added'
                        : Validators.displayPhone(user.phone!),
                    color: AppColors.green,
                  ),
                  InfoRow(
                    icon: AppIcons.department,
                    label: 'Department',
                    value: user.department ?? '—',
                    color: AppColors.magenta,
                  ),
                  InfoRow(
                    icon: AppIcons.date,
                    label: 'Joined',
                    value: user.joinDate == null
                        ? '—'
                        : Fmt.date(user.joinDate!),
                    color: AppColors.orange,
                  ),
                ],
              ),
            ),
            const SectionTitle('Account & company'),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  _Tile(
                    AppIcons.edit,
                    'Edit my details',
                    AppColors.blue,
                    () => _editDetails(context),
                  ),
                  _Tile(
                    AppIcons.resetPassword,
                    'Change password',
                    AppColors.magenta,
                    () => _changePassword(context),
                  ),
                  _Tile(
                    AppIcons.people,
                    'Team directory',
                    AppColors.green,
                    () => push(const DirectoryScreen()),
                  ),
                  _Tile(
                    AppIcons.holiday,
                    'Company holidays',
                    AppColors.cyan,
                    () => push(const HolidaysScreen()),
                  ),
                  _Tile(
                    AppIcons.announcement,
                    'Announcements',
                    AppColors.orange,
                    () => push(const AnnouncementsScreen()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: _Tile(
                AppIcons.signOut,
                'Sign out',
                AppColors.error,
                () => signOut(context),
                destructive: true,
              ),
            ),
          ].animate(interval: 40.ms).fadeIn(duration: 300.ms),
        ),
      ],
    );

    if (!asPage) return body;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(backgroundColor: AppColors.canvas, body: body),
    );
  }

  void _editDetails(BuildContext context) => showAppSheet<void>(
    context,
    title: 'Edit my details',
    builder: (_) => const _EditDetailsForm(),
  );

  void _changePassword(BuildContext context) => showAppSheet<void>(
    context,
    title: 'Change password',
    builder: (_) => const _ChangePasswordForm(),
  );
}

class _Tile extends StatelessWidget {
  const _Tile(
    this.icon,
    this.label,
    this.color,
    this.onTap, {
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    leading: Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: color, size: 20),
    ),
    title: Text(
      label,
      style: TextStyle(
        fontWeight: FontWeight.w600,
        color: destructive ? AppColors.error : AppColors.ink,
      ),
    ),
    trailing: destructive
        ? null
        : const Icon(AppIcons.chevronRight, color: AppColors.muted),
  );
}

class _EditDetailsForm extends StatefulWidget {
  const _EditDetailsForm();

  @override
  State<_EditDetailsForm> createState() => _EditDetailsFormState();
}

class _EditDetailsFormState extends State<_EditDetailsForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: context.read<AuthController>().user?.fullName,
  );
  late final _phone = TextEditingController(
    text: context.read<AuthController>().user?.phone,
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await context.read<HrApi>().updateProfile(
        fullName: _name.text.trim(),
        phone: _phone.text,
      );
      if (!mounted) return;
      context.read<AuthController>().setUser(user);
      Navigator.pop(context);
      showSnack(context, 'Details saved');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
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
        const SizedBox(height: 16),
        AppTextField(
          label: 'Phone number',
          optional: true,
          icon: AppIcons.phone,
          controller: _phone,
          keyboardType: TextInputType.phone,
          validator: Validators.phone,
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: 20),
        FormErrorBanner(message: _error),
        GradientButton(
          label: 'Save',
          icon: AppIcons.check,
          loading: _busy,
          onPressed: _save,
        ),
      ],
    ),
  );
}

class _ChangePasswordForm extends StatefulWidget {
  const _ChangePasswordForm();

  @override
  State<_ChangePasswordForm> createState() => _ChangePasswordFormState();
}

class _ChangePasswordFormState extends State<_ChangePasswordForm> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  int _strength = 0;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthController>().changePassword(
        _current.text,
        _next.text,
      );
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, 'Password changed');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PasswordField(
          controller: _current,
          label: 'Current password',
          textInputAction: TextInputAction.next,
          validator: Validators.loginPassword,
        ),
        const SizedBox(height: 16),
        PasswordField(
          controller: _next,
          label: 'New password',
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          validator: Validators.newPassword,
          onChanged: (v) =>
              setState(() => _strength = Validators.passwordStrength(v)),
        ),
        const SizedBox(height: 10),
        PasswordStrengthMeter(strength: _strength),
        const SizedBox(height: 16),
        PasswordField(
          controller: _confirm,
          label: 'Confirm new password',
          validator: (v) => v != _next.text ? 'Passwords do not match' : null,
        ),
        const SizedBox(height: 20),
        FormErrorBanner(message: _error),
        GradientButton(
          label: 'Update password',
          icon: AppIcons.lock,
          loading: _busy,
          onPressed: _save,
        ),
      ],
    ),
  );
}
