import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/hr_api.dart';
import '../../widgets/auth_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';
import '../common/holidays_screen.dart' show DateField;

/// Company policies: working hours, overtime, EPF/ETF, tax and leave.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const header = BrandHeader(
      showBack: true,
      title: 'Company settings',
      subtitle: 'Hours, payroll & leave policy',
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        body: LiveLoader<CompanySettings>(
          load: context.read<HrApi>().settings,
          header: header,
          builder: (context, s, _) => ListView(
            padding: EdgeInsets.zero,
            children: [
              header,
              _SettingsForm(initial: s),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsForm extends StatefulWidget {
  const _SettingsForm({required this.initial});

  final CompanySettings initial;

  @override
  State<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends State<_SettingsForm> {
  late final CompanySettings s = CompanySettings(
    widget.initial.toJson()..['timezone'] = widget.initial.timezone,
  );
  bool _busy = false;
  String? _error;

  Future<void> _pickTime(bool start) async {
    final p = (start ? s.workStart : s.workEnd)
        .split(':')
        .map(int.parse)
        .toList();
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: p[0], minute: p[1]),
    );
    if (t == null) return;
    final v =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    setState(() => start ? s.workStart = v : s.workEnd = v);
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<HrApi>().saveSettings(s);
      if (!mounted) return;
      showSnack(context, 'Settings saved — applied everywhere instantly');
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageBody(
      children: [
        const SectionTitle('Company'),
        Panel(
          child: Column(
            children: [
              _TextSetting(
                label: 'Company name',
                value: s.companyName,
                onChanged: (v) => s.companyName = v,
              ),
              const SizedBox(height: 12),
              _TextSetting(
                label: 'Currency',
                value: s.currency,
                onChanged: (v) => s.currency = v.toUpperCase(),
              ),
              const SizedBox(height: 8),
              Text(
                'Time zone: ${s.timezone}',
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        const SectionTitle('Letterhead'),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Printed on appointment and service letters. Empty lines are left out.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 12),
              _TextSetting(
                label: 'Company address',
                value: s.companyAddress,
                onChanged: (v) => s.companyAddress = v,
              ),
              const SizedBox(height: 12),
              _TextSetting(
                label: 'Phone',
                value: s.companyPhone,
                onChanged: (v) => s.companyPhone = v,
              ),
              const SizedBox(height: 12),
              _TextSetting(
                label: 'Email',
                value: s.companyEmail,
                onChanged: (v) => s.companyEmail = v,
              ),
              const SizedBox(height: 12),
              _TextSetting(
                label: 'Website',
                value: s.companyWebsite,
                onChanged: (v) => s.companyWebsite = v,
              ),
              const SizedBox(height: 12),
              _TextSetting(
                label: 'Signed by (name)',
                value: s.signatoryName,
                onChanged: (v) => s.signatoryName = v,
              ),
              const SizedBox(height: 12),
              _TextSetting(
                label: 'Signed by (title)',
                value: s.signatoryTitle,
                onChanged: (v) => s.signatoryTitle = v,
              ),
            ],
          ),
        ),
        const SectionTitle('Working time'),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DateField(
                label: 'Attendance tracked from',
                value: s.trackingStartDate == null
                    ? null
                    : DateTime.parse(s.trackingStartDate!),
                first: DateTime(2020),
                last: DateTime.now().add(const Duration(days: 365)),
                onPick: (d) => setState(() => s.trackingStartDate = Fmt.ymd(d)),
              ),
              const SizedBox(height: 6),
              const Text(
                'The day the company started using the app. Working days before it are paid and never marked absent.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _TimeSetting(
                    label: 'Starts',
                    value: s.workStart,
                    onTap: () => _pickTime(true),
                  ),
                  const SizedBox(width: 12),
                  _TimeSetting(
                    label: 'Ends',
                    value: s.workEnd,
                    onTap: () => _pickTime(false),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _NumSetting(
                      label: 'Late after (minutes)',
                      value: s.graceMinutes,
                      onChanged: (v) => s.graceMinutes = v.toInt(),
                      integer: true,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _NumSetting(
                      label: 'Standard hours / day',
                      value: s.standardHours,
                      onChanged: (v) => s.standardHours = v,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Working days',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in const [1, 2, 3, 4, 5, 6, 0])
                    FilterChip(
                      selected: s.workingDays.contains(d),
                      onSelected: (on) => setState(
                        () =>
                            on ? s.workingDays.add(d) : s.workingDays.remove(d),
                      ),
                      label: Text(weekdayLabels[d]),
                      selectedColor: AppColors.blue.withValues(alpha: 0.15),
                      checkmarkColor: AppColors.blue,
                      side: const BorderSide(color: AppColors.line),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SectionTitle('Payroll'),
        Panel(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _NumSetting(
                      label: 'Overtime × rate',
                      value: s.overtimeMultiplier,
                      onChanged: (v) => s.overtimeMultiplier = v,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _NumSetting(
                      label: 'EPF employee %',
                      value: s.epfEmployeeRate,
                      onChanged: (v) => s.epfEmployeeRate = v,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _NumSetting(
                      label: 'EPF employer %',
                      value: s.epfEmployerRate,
                      onChanged: (v) => s.epfEmployerRate = v,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _NumSetting(
                      label: 'ETF employer %',
                      value: s.etfRate,
                      onChanged: (v) => s.etfRate = v,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SectionTitle('Income tax (APIT)'),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: s.taxEnabled,
                onChanged: (v) => setState(() => s.taxEnabled = v),
                title: const Text(
                  'Deduct income tax',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (s.taxEnabled) ...[
                _NumSetting(
                  label: 'Tax-free per month',
                  value: s.taxFreeMonthly,
                  onChanged: (v) => s.taxFreeMonthly = v,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Monthly bands above the tax-free amount',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                for (final (i, b) in s.taxBrackets.indexed)
                  Padding(
                    key: ObjectKey(b),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: i == s.taxBrackets.length - 1
                              ? Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: AppColors.field,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Text(
                                    'Everything above',
                                    style: TextStyle(color: AppColors.body),
                                  ),
                                )
                              : _NumSetting(
                                  label: 'Next amount',
                                  value: b.width ?? 0,
                                  onChanged: (v) => b.width = v,
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: _NumSetting(
                            label: 'Rate %',
                            value: b.rate,
                            onChanged: (v) => b.rate = v,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove band',
                          onPressed: s.taxBrackets.length <= 1
                              ? null
                              : () => setState(() => s.taxBrackets.removeAt(i)),
                          icon: const Icon(
                            AppIcons.deduction,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(
                      () => s.taxBrackets.insert(
                        s.taxBrackets.length - 1,
                        TaxBracket(width: 50000, rate: 0),
                      ),
                    ),
                    icon: const Icon(AppIcons.add),
                    label: const Text('Add band'),
                  ),
                ),
                const Text(
                  'Defaults follow the Sri Lankan APIT schedule. Please confirm current rates with your accountant.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        const SectionTitle('Leave per year'),
        Panel(
          child: Row(
            children: [
              for (final (i, type) in const [
                'annual',
                'casual',
                'sick',
              ].indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _NumSetting(
                    label: '${LeaveTypes.label(type)} days',
                    value: s.leaveEntitlements[type] ?? 0,
                    integer: true,
                    onChanged: (v) => s.leaveEntitlements[type] = v.toInt(),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        FormErrorBanner(message: _error),
        GradientButton(
          label: 'Save settings',
          icon: AppIcons.save,
          loading: _busy,
          onPressed: _save,
        ),
        const SizedBox(height: 8),
        Text(
          'Changes apply to new attendance and future payroll runs. Existing payslips keep the rates they were calculated with.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),
      ],
    );
  }
}

class _TimeSetting extends StatelessWidget {
  const _TimeSetting({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.field,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(AppIcons.time, color: AppColors.blue, size: 20),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11.5,
                  ),
                ),
                Text(
                  Fmt.time(value),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _NumSetting extends StatelessWidget {
  const _NumSetting({
    required this.label,
    required this.value,
    required this.onChanged,
    this.integer = false,
  });

  final String label;
  final num value;
  final ValueChanged<double> onChanged;
  final bool integer;

  @override
  Widget build(BuildContext context) => TextFormField(
    initialValue: value % 1 == 0 ? value.toInt().toString() : value.toString(),
    keyboardType: TextInputType.numberWithOptions(decimal: !integer),
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp(integer ? r'[0-9]' : r'[0-9.]')),
    ],
    onChanged: (v) => onChanged(double.tryParse(v) ?? 0),
    decoration: InputDecoration(
      labelText: label,
      floatingLabelBehavior: FloatingLabelBehavior.always,
    ),
  );
}

class _TextSetting extends StatelessWidget {
  const _TextSetting({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextFormField(
    initialValue: value,
    onChanged: onChanged,
    decoration: InputDecoration(
      labelText: label,
      floatingLabelBehavior: FloatingLabelBehavior.always,
    ),
  );
}
