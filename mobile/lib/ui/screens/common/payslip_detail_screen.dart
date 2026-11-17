import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/hr_api.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_header.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/buttons.dart';
import '../../widgets/kit.dart';

/// Full payslip breakdown. Admins can adjust bonus / deductions on drafts.
class PayslipDetailScreen extends StatefulWidget {
  const PayslipDetailScreen({
    super.key,
    required this.payslip,
    this.canAdjust = false,
  });

  final Payslip payslip;
  final bool canAdjust;

  @override
  State<PayslipDetailScreen> createState() => _PayslipDetailScreenState();
}

class _PayslipDetailScreenState extends State<PayslipDetailScreen> {
  late Payslip _p = widget.payslip;

  String _m(num v) => Fmt.money(v, _p.currency);

  /// Change the employee's salary, then recalculate this month's payroll.
  Future<void> _editSalary() async {
    final updated = await showAppSheet<Payslip>(
      context,
      title: 'Edit ${_p.employeeName.split(' ').first}’s salary',
      builder: (_) => _SalaryForm(payslip: _p),
    );
    if (updated != null && mounted) {
      setState(() => _p = updated);
      showSnack(context, 'Salary saved and payslip recalculated');
    }
  }

  Future<void> _adjust() async {
    final updated = await showAppSheet<Payslip>(
      context,
      title: 'Adjust ${_p.employeeName.split(' ').first}’s payslip',
      builder: (_) => _AdjustForm(payslip: _p),
    );
    if (updated != null && mounted) {
      setState(() => _p = updated);
      showSnack(context, 'Payslip updated');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = _p;
    final otHours = p.input('overtimeMinutes') / 60;
    final unpaid = p.input('unpaidDays');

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
              title: widget.canAdjust ? p.employeeName : 'Payslip',
              subtitle: Fmt.month(p.month),
              bottom: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Net pay',
                            style: text.bodyMedium?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _m(p.netPay),
                              style: text.headlineMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        p.isDraft ? 'Draft' : 'Paid',
                        style: TextStyle(
                          color: p.isDraft
                              ? AppColors.amberDark
                              : AppColors.greenDark,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            PageBody(
              children: [
                const SizedBox(height: 16),
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const BrandMark(size: 30),
                          const SizedBox(width: 8),
                          const BrandWordmark(height: 18),
                          const Spacer(),
                          Text(
                            Fmt.monthShort(p.month),
                            style: text.labelLarge?.copyWith(
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 26, color: AppColors.line),
                      Text(
                        p.employeeName,
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        [
                          p.employeeCode,
                          p.designation,
                          p.department,
                        ].whereType<String>().join(' · '),
                        style: text.bodySmall?.copyWith(color: AppColors.body),
                      ),
                    ],
                  ),
                ),
                const SectionTitle('Attendance'),
                Panel(
                  child: Column(
                    children: [
                      AmountRow(
                        'Working days in month',
                        '${p.input('workingDays')}',
                      ),
                      AmountRow(
                        'Days present',
                        '${p.input('presentDays')}',
                        color: AppColors.greenDark,
                      ),
                      AmountRow(
                        'Paid leave days',
                        '${p.input('leaveDays') - p.input('unpaidLeaveDays')}',
                        color: AppColors.blue,
                      ),
                      AmountRow(
                        'Unpaid days',
                        '$unpaid',
                        color: unpaid > 0 ? AppColors.magenta : null,
                        caption: [
                          '${p.input('absentDays')} absent',
                          '${p.input('unpaidLeaveDays')} unpaid leave',
                          if (p.input('preJoinDays') > 0)
                            '${p.input('preJoinDays')} before joining',
                        ].join(' · '),
                      ),
                      AmountRow(
                        'Overtime',
                        Fmt.duration(p.input('overtimeMinutes')),
                      ),
                    ],
                  ),
                ),
                const SectionTitle('Earnings'),
                Panel(
                  child: Column(
                    children: [
                      AmountRow('Basic salary', _m(p.earning('basic'))),
                      AmountRow('Allowances', _m(p.earning('allowance'))),
                      AmountRow(
                        'Overtime pay',
                        _m(p.earning('overtime')),
                        caption:
                            '${otHours.toStringAsFixed(1)} h × ${_m(p.hourlyRate)} × ${p.rate('overtimeMultiplier')}',
                      ),
                      AmountRow(
                        'Bonus',
                        _m(p.earning('bonus')),
                        caption: p.adjustmentNote,
                      ),
                      const Divider(height: 18, color: AppColors.line),
                      AmountRow(
                        'Total earnings',
                        _m(p.earning('total')),
                        bold: true,
                      ),
                    ],
                  ),
                ),
                const SectionTitle('Deductions'),
                Panel(
                  child: Column(
                    children: [
                      AmountRow(
                        'No-pay',
                        _m(p.deduction('noPay')),
                        caption: '$unpaid day(s) × ${_m(p.dailyRate)}',
                      ),
                      AmountRow(
                        'EPF (employee ${_pct(p.rate('epfEmployeeRate'))})',
                        _m(p.deduction('epfEmployee')),
                      ),
                      AmountRow('Income tax (APIT)', _m(p.deduction('tax'))),
                      AmountRow('Other deductions', _m(p.deduction('other'))),
                      const Divider(height: 18, color: AppColors.line),
                      AmountRow(
                        'Total deductions',
                        _m(p.deduction('total')),
                        bold: true,
                        color: AppColors.magenta,
                      ),
                    ],
                  ),
                ),
                const SectionTitle('Employer contributions'),
                Panel(
                  child: Column(
                    children: [
                      AmountRow(
                        'EPF (employer ${_pct(p.rate('epfEmployerRate'))})',
                        _m(p.employerPart('epf')),
                      ),
                      AmountRow(
                        'ETF (${_pct(p.rate('etfRate'))})',
                        _m(p.employerPart('etf')),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Paid by the company on top of your salary — not deducted from your pay.',
                        style: text.labelSmall?.copyWith(
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: AppColors.wordmarkGradient,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      const Text(
                        'Net pay',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _m(p.netPay),
                        style: text.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.canAdjust && p.isDraft) ...[
                  const SizedBox(height: 20),
                  GradientButton(
                    label: 'Edit salary',
                    icon: AppIcons.salary,
                    onPressed: _editSalary,
                  ),
                  const SizedBox(height: 12),
                  OutlineBrandButton(
                    label: 'Adjust bonus & deductions',
                    onPressed: _adjust,
                  ),
                ],
              ].animate(interval: 35.ms).fadeIn(duration: 300.ms).slideY(begin: 0.05),
            ),
          ],
        ),
      ),
    );
  }

  String _pct(double v) => '${v % 1 == 0 ? v.toInt() : v}%';
}

class _AdjustForm extends StatefulWidget {
  const _AdjustForm({required this.payslip});

  final Payslip payslip;

  @override
  State<_AdjustForm> createState() => _AdjustFormState();
}

class _AdjustFormState extends State<_AdjustForm> {
  late final _bonus = TextEditingController(text: _fmt(widget.payslip.bonus));
  late final _other = TextEditingController(
    text: _fmt(widget.payslip.otherDeduction),
  );
  late final _note = TextEditingController(
    text: widget.payslip.adjustmentNote ?? '',
  );
  bool _busy = false;
  String? _error;

  static String _fmt(double v) => v == 0 ? '' : v.toStringAsFixed(2);

  @override
  void dispose() {
    _bonus.dispose();
    _other.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final bonus = double.tryParse(
      _bonus.text.trim().isEmpty ? '0' : _bonus.text.trim(),
    );
    final other = double.tryParse(
      _other.text.trim().isEmpty ? '0' : _other.text.trim(),
    );
    if (bonus == null || other == null) {
      return setState(() => _error = 'Enter valid amounts.');
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final p = await context.read<HrApi>().adjustPayslip(
        widget.payslip.month,
        widget.payslip.userId,
        bonus: bonus,
        otherDeduction: other,
        note: _note.text,
      );
      if (mounted) Navigator.pop(context, p);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final money = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: 'Bonus (${widget.payslip.currency})',
          icon: AppIcons.bonus,
          controller: _bonus,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: money,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Other deductions (${widget.payslip.currency})',
          icon: AppIcons.deduction,
          controller: _other,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: money,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Note',
          optional: true,
          icon: AppIcons.note,
          controller: _note,
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: 20),
        FormErrorBanner(message: _error),
        GradientButton(
          label: 'Save & recalculate',
          icon: AppIcons.calculate,
          loading: _busy,
          onPressed: _save,
        ),
      ],
    );
  }
}

class _SalaryForm extends StatefulWidget {
  const _SalaryForm({required this.payslip});

  final Payslip payslip;

  @override
  State<_SalaryForm> createState() => _SalaryFormState();
}

class _SalaryFormState extends State<_SalaryForm> {
  late final _basic = TextEditingController(
    text: widget.payslip.input('basicSalary').toString(),
  );
  late final _allowance = TextEditingController(
    text: widget.payslip.input('allowance').toString(),
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _basic.dispose();
    _allowance.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final basic = double.tryParse(_basic.text.trim());
    final allowance = double.tryParse(
      _allowance.text.trim().isEmpty ? '0' : _allowance.text.trim(),
    );
    if (basic == null || basic < 0 || allowance == null || allowance < 0) {
      return setState(() => _error = 'Enter valid amounts.');
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final api = context.read<HrApi>();
    final p = widget.payslip;
    try {
      await api.updateEmployee(p.userId, {
        'basicSalary': basic,
        'allowance': allowance,
      });
      // Recalculate the month so the new salary flows into this payslip
      // (bonuses and deductions already entered are kept).
      final run = await api.generatePayroll(p.month);
      final fresh = run.payslips.where((s) => s.userId == p.userId);
      if (mounted) Navigator.pop(context, fresh.isEmpty ? p : fresh.first);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final money = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    final c = widget.payslip.currency;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Pay is worked out from this salary and the month\'s attendance: '
          'a day\'s pay is taken off for each absent or unpaid day, and '
          'overtime is added.',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.body, height: 1.5),
        ),
        const SizedBox(height: 18),
        AppTextField(
          label: 'Basic monthly salary ($c)',
          icon: AppIcons.salary,
          controller: _basic,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: money,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Fixed allowances ($c)',
          icon: AppIcons.allowance,
          controller: _allowance,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: money,
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: 20),
        FormErrorBanner(message: _error),
        GradientButton(
          label: 'Save & recalculate',
          icon: AppIcons.calculate,
          loading: _busy,
          onPressed: _save,
        ),
      ],
    );
  }
}
