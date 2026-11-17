import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/hr_api.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/hr_widgets.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';
import '../employee/my_attendance.dart' show AttendanceSummaryPanel;
import 'admin_attendance.dart' show showEditAttendanceSheet;
import 'employee_form.dart';

typedef _Detail = ({
  AppUser user,
  MonthAttendance? attendance,
  String currency,
});

class EmployeeDetailScreen extends StatefulWidget {
  const EmployeeDetailScreen({super.key, required this.employeeId});

  final String employeeId;

  @override
  State<EmployeeDetailScreen> createState() => _EmployeeDetailScreenState();
}

class _EmployeeDetailScreenState extends State<EmployeeDetailScreen> {
  String _month = Fmt.ym(DateTime.now());

  Future<_Detail> _load() async {
    final api = context.read<HrApi>();
    final results = await Future.wait([
      api.employee(widget.employeeId),
      api.settings(),
    ]);
    final user = results[0] as AppUser;
    final tracked = user.role == 'employee' && user.isActive;
    return (
      user: user,
      attendance: tracked
          ? await api.employeeAttendance(user.id, _month)
          : null,
      currency: (results[1] as CompanySettings).currency,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        body: LiveLoader<_Detail>(
          key: ValueKey(_month),
          load: _load,
          topics: const {'employee', 'attendance', 'leave', 'holiday'},
          header: const BrandHeader(showBack: true, title: 'Employee'),
          builder: (context, d, reload) {
            final u = d.user;
            String m(num v) => Fmt.money(v, d.currency);
            return ListView(
              padding: EdgeInsets.zero,
              children: [
                BrandHeader(
                  showBack: true,
                  title: u.fullName,
                  subtitle: u.headline.isEmpty ? u.email : u.headline,
                  actions: [
                    GlassIconButton(
                      icon: AppIcons.edit,
                      tooltip: 'Edit',
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<bool>(
                            builder: (_) => EmployeeFormScreen(existing: u),
                          ),
                        );
                        await reload();
                      },
                    ),
                  ],
                  bottom: Row(
                    children: [
                      Avatar(u.initials, size: 56, seed: u.id, userId: u.id),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _Pill(u.employeeCode),
                            _Pill(u.isAdmin ? 'HR admin' : 'Employee'),
                            _Pill(StatusStyle.of(u.status).label),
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
                            value: u.email,
                          ),
                          InfoRow(
                            icon: AppIcons.phone,
                            label: 'Phone',
                            value: u.phone == null
                                ? '—'
                                : Validators.displayPhone(u.phone!),
                            color: AppColors.green,
                          ),
                          InfoRow(
                            icon: AppIcons.department,
                            label: 'Department',
                            value: u.department ?? '—',
                            color: AppColors.magenta,
                          ),
                          InfoRow(
                            icon: AppIcons.date,
                            label: 'Joined',
                            value: u.joinDate == null
                                ? '—'
                                : Fmt.date(u.joinDate!),
                            color: AppColors.orange,
                          ),
                          if (!u.isAdmin)
                            InfoRow(
                              icon: AppIcons.badge,
                              label: 'Employment',
                              value: !u.isIntern
                                  ? 'Permanent'
                                  : u.internshipEnd == null
                                  ? 'Intern (unpaid, 6 months)'
                                  : (u.internshipDaysLeft ?? 0) >= 0
                                  ? 'Intern until ${Fmt.date(u.internshipEnd!)} (${u.internshipDaysLeft} days left)'
                                  : 'Intern, ended ${Fmt.date(u.internshipEnd!)}',
                              color: AppColors.amber,
                            ),
                          InfoRow(
                            icon: AppIcons.history,
                            label: 'Last sign-in',
                            value: u.lastLoginAt == null
                                ? 'Never'
                                : Fmt.ago(u.lastLoginAt!.toLocal()),
                            color: AppColors.cyan,
                          ),
                        ],
                      ),
                    ),
                    if (!u.isAdmin && !u.isIntern) ...[
                      const SectionTitle('Monthly pay'),
                      Panel(
                        child: Column(
                          children: [
                            AmountRow('Basic salary', m(u.basicSalary)),
                            AmountRow('Fixed allowances', m(u.allowance)),
                            const Divider(height: 16, color: AppColors.line),
                            AmountRow(
                              'Gross (before deductions)',
                              m(u.basicSalary + u.allowance),
                              bold: true,
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (d.attendance != null) ...[
                      SectionTitle(
                        'Attendance',
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: () => setState(
                                () => _month = Fmt.shiftMonth(_month, -1),
                              ),
                              icon: const Icon(AppIcons.chevronLeft),
                            ),
                            Text(
                              Fmt.monthShort(_month),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            IconButton(
                              onPressed: () => setState(
                                () => _month = Fmt.shiftMonth(_month, 1),
                              ),
                              icon: const Icon(AppIcons.chevronRight),
                            ),
                          ],
                        ),
                      ),
                      AttendanceSummaryPanel(summary: d.attendance!.summary),
                      const SizedBox(height: 12),
                      Panel(
                        child: Column(
                          children: [
                            AttendanceCalendar(
                              days: d.attendance!.days,
                              today: d.attendance!.today,
                              onDayTap: (day) {
                                if (day.date.compareTo(d.attendance!.today) >
                                        0 ||
                                    day.status == 'not_employed') {
                                  return showDayDetails(context, day);
                                }
                                showEditAttendanceSheet(
                                  context,
                                  userId: u.id,
                                  name: u.fullName,
                                  day: day,
                                );
                              },
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Tap a day to correct attendance',
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    ...[
                      const SectionTitle('Account actions'),
                      Panel(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(
                                AppIcons.resetPassword,
                                color: AppColors.blue,
                              ),
                              title: const Text(
                                'Reset password',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: const Text(
                                'Set a new password and share it with them',
                              ),
                              onTap: () => showAppSheet<void>(
                                context,
                                title: 'Reset password',
                                builder: (_) => _ResetPasswordForm(user: u),
                              ),
                            ),
                            ListTile(
                              leading: Icon(
                                u.isActive
                                    ? AppIcons.inactive
                                    : AppIcons.activate,
                                color: u.isActive
                                    ? AppColors.error
                                    : AppColors.green,
                              ),
                              title: Text(
                                u.isActive
                                    ? 'Deactivate account'
                                    : 'Reactivate account',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                u.isActive
                                    ? 'Blocks sign-in and removes them from payroll'
                                    : 'Allow sign-in again',
                              ),
                              onTap: () => _toggleActive(u, reload),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ].animate(interval: 35.ms).fadeIn(duration: 300.ms),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _toggleActive(AppUser u, Future<void> Function() reload) async {
    final ok = await confirmAction(
      context,
      title: u.isActive
          ? 'Deactivate ${u.firstName}?'
          : 'Reactivate ${u.firstName}?',
      message: u.isActive
          ? 'They will be signed out and excluded from attendance and payroll until reactivated.'
          : 'They will be able to sign in again.',
      confirmLabel: u.isActive ? 'Deactivate' : 'Reactivate',
      destructive: u.isActive,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<HrApi>().updateEmployee(u.id, {
        'status': u.isActive ? 'inactive' : 'active',
      });
      await reload();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
    ),
  );
}

class _ResetPasswordForm extends StatefulWidget {
  const _ResetPasswordForm({required this.user});

  final AppUser user;

  @override
  State<_ResetPasswordForm> createState() => _ResetPasswordFormState();
}

class _ResetPasswordFormState extends State<_ResetPasswordForm> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<HrApi>().resetPassword(widget.user.id, _password.text);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, 'Password reset for ${widget.user.firstName}');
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
          controller: _password,
          label: 'New password for ${widget.user.firstName}',
          validator: Validators.newPassword,
          autofillHints: const [AutofillHints.newPassword],
        ),
        const SizedBox(height: 20),
        FormErrorBanner(message: _error),
        GradientButton(
          label: 'Reset password',
          icon: AppIcons.resetPassword,
          loading: _busy,
          onPressed: _save,
        ),
      ],
    ),
  );
}
