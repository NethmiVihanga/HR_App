import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/hr_api.dart';
import '../../widgets/buttons.dart';
import '../../widgets/hr_widgets.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';
import '../common/payslip_detail_screen.dart';

/// Monthly payroll: generate from attendance → review/adjust → publish.
class AdminPayrollTab extends StatefulWidget {
  const AdminPayrollTab({super.key});

  @override
  State<AdminPayrollTab> createState() => _AdminPayrollTabState();
}

class _AdminPayrollTabState extends State<AdminPayrollTab> {
  final String _current = Fmt.ym(DateTime.now());
  late String _month = _current;
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showSnack(context, done);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _generate(PayrollRun run) async {
    final ok = await confirmAction(
      context,
      title: run.status == 'none'
          ? 'Run payroll for ${Fmt.month(_month)}?'
          : 'Recalculate payroll?',
      message:
          'Payslips are calculated from each employee’s salary, attendance, absences, leave and overtime. '
          '${run.status == 'draft' ? 'Bonuses and deductions you entered are kept.' : ''}',
      confirmLabel: run.status == 'none' ? 'Generate' : 'Recalculate',
    );
    if (!ok || !mounted) return;
    final api = context.read<HrApi>();
    await _run(() => api.generatePayroll(_month), 'Payslips calculated');
  }

  Future<void> _publish(PayrollRun run) async {
    final ok = await confirmAction(
      context,
      title: 'Publish ${run.totals.count} payslips?',
      message:
          'Employees will see their payslips immediately. Published payslips can no longer be changed.',
      confirmLabel: 'Publish',
    );
    if (!ok || !mounted) return;
    final api = context.read<HrApi>();
    await _run(
      () => api.publishPayroll(_month),
      'Payslips published to employees',
    );
  }

  @override
  Widget build(BuildContext context) {
    final header = BrandHeader(
      title: 'Payroll',
      subtitle: 'Salaries, EPF/ETF & tax',
      actions: const [LiveBadge()],
      bottom: PeriodSwitcher(
        label: Fmt.month(_month),
        onPrev: () => setState(() => _month = Fmt.shiftMonth(_month, -1)),
        onNext: _month.compareTo(_current) < 0
            ? () => setState(() => _month = Fmt.shiftMonth(_month, 1))
            : null,
      ),
    );

    return LiveLoader<PayrollRun>(
      key: ValueKey(_month),
      load: () => context.read<HrApi>().payroll(_month),
      topics: const {'payroll', 'employee'},
      header: header,
      builder: (context, run, _) {
        final t = run.totals;
        String m(num v) => Fmt.money(v, run.currency);
        final text = Theme.of(context).textTheme;
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            header,
            PageBody(
              children: [
                const SizedBox(height: 16),
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Total net pay',
                            style: text.bodyMedium?.copyWith(
                              color: AppColors.body,
                            ),
                          ),
                          const Spacer(),
                          StatusChip(run.status),
                        ],
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          m(t.netPay),
                          style: text.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${t.count} employee${t.count == 1 ? '' : 's'}',
                        style: text.labelMedium?.copyWith(
                          color: AppColors.muted,
                        ),
                      ),
                      const Divider(height: 26, color: AppColors.line),
                      AmountRow('Gross earnings', m(t.earnings)),
                      AmountRow(
                        'Deductions (no-pay, EPF, tax…)',
                        m(t.deductions),
                        color: AppColors.magenta,
                      ),
                      AmountRow('Employer EPF', m(t.employerEpf)),
                      AmountRow('Employer ETF', m(t.employerEtf)),
                      const Divider(height: 16, color: AppColors.line),
                      AmountRow(
                        'Total cost to company',
                        m(
                          t.earnings -
                              _noPay(run) +
                              t.employerEpf +
                              t.employerEtf,
                        ),
                        bold: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (run.status == 'none')
                  GradientButton(
                    label: 'Generate payroll',
                    icon: AppIcons.calculate,
                    loading: _busy,
                    onPressed: () => _generate(run),
                  )
                else if (run.status == 'draft')
                  Row(
                    children: [
                      Expanded(
                        child: OutlineBrandButton(
                          label: 'Recalculate',
                          onPressed: _busy ? null : () => _generate(run),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GradientButton(
                          label: 'Publish',
                          icon: AppIcons.send,
                          loading: _busy,
                          gradient: const LinearGradient(
                            colors: [AppColors.green, AppColors.lime],
                          ),
                          glowColor: AppColors.green,
                          onPressed: () => _publish(run),
                        ),
                      ),
                    ],
                  )
                else
                  Panel(
                    color: AppColors.green.withValues(alpha: 0.08),
                    child: const Row(
                      children: [
                        Icon(AppIcons.verified, color: AppColors.greenDark),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Published — employees can see their payslips in the app.',
                          ),
                        ),
                      ],
                    ),
                  ),
                if (run.isCurrentMonth && run.status != 'published') ...[
                  const SizedBox(height: 10),
                  const Text(
                    'This month is still running: absences are only counted up to today. '
                    'Recalculate at month-end before publishing.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 16),
                const _HowPayWorks(),
                SectionTitle(
                  'Payslips',
                  trailing: Text(
                    '${run.payslips.length}',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                ),
                if (run.payslips.isEmpty)
                  const Panel(
                    child: EmptyState(
                      icon: AppIcons.payslip,
                      title: 'No payslips yet',
                      message:
                          'Generate payroll to calculate everyone’s pay for this month.',
                    ),
                  )
                else
                  for (final p in run.payslips) ...[
                    PayslipTile(
                      payslip: p,
                      showEmployee: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              PayslipDetailScreen(payslip: p, canAdjust: true),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ].animate(interval: 30.ms).fadeIn(duration: 250.ms),
            ),
          ],
        );
      },
    );
  }

  /// No-pay is subtracted inside "deductions" but is not a payment, so it is
  /// removed again when computing what the company actually spends.
  double _noPay(PayrollRun run) =>
      run.payslips.fold(0, (s, p) => s + p.deduction('noPay'));
}

/// Plain-language summary of the payroll rule, so admins can trust the
/// numbers they publish.
class _HowPayWorks extends StatelessWidget {
  const _HowPayWorks();

  @override
  Widget build(BuildContext context) {
    Widget line(IconData icon, Color color, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.body,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'How pay is worked out',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 8),
          line(
            AppIcons.salary,
            AppColors.blue,
            'Monthly salary + fixed allowances, set per employee (tap a payslip, then Edit salary).',
          ),
          line(
            AppIcons.absent,
            AppColors.magenta,
            'Minus one day\'s pay for each absent day, unpaid leave day or day before joining.',
          ),
          line(
            AppIcons.overtime,
            AppColors.amber,
            'Plus overtime from check-in and check-out times.',
          ),
          line(
            AppIcons.calculate,
            AppColors.green,
            'Then EPF, ETF and income tax, using the rates in Settings.',
          ),
        ],
      ),
    );
  }
}
