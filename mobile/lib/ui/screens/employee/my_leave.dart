import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../core/constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/hr_api.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/hr_widgets.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';

typedef _LeaveData = ({List<LeaveRequest> leaves, LeaveBalance balance});

class MyLeaveTab extends StatelessWidget {
  const MyLeaveTab({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.read<HrApi>();

    BrandHeader header(LeaveBalance? balance) => BrandHeader(
      title: 'Leave',
      subtitle: 'Plan your time off',
      actions: const [LiveBadge()],
      bottom: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: balance == null
              ? null
              : () => showApplyLeaveSheet(context, balance),
          style: FilledButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: AppColors.blue,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
          icon: const Icon(AppIcons.add),
          label: const Text('Request leave'),
        ),
      ),
    );

    return LiveLoader<_LeaveData>(
      load: api.myLeaves,
      topics: const {'leave', 'settings', 'holiday'},
      header: header(null),
      builder: (context, data, reload) => ListView(
        padding: EdgeInsets.zero,
        children: [
          header(data.balance),
          PageBody(
            children: [
              const SectionTitle('Balance this year'),
              LeaveBalanceRow(balance: data.balance),
              SectionTitle(
                'My requests',
                trailing: Text(
                  '${data.leaves.length}',
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
              if (data.leaves.isEmpty)
                const Panel(
                  child: EmptyState(
                    icon: AppIcons.leave,
                    title: 'No leave requests yet',
                    message: 'Tap “Request leave” to plan some time off.',
                  ),
                )
              else
                for (final l in data.leaves) ...[
                  LeaveCard(
                    leave: l,
                    actions: l.status == 'pending'
                        ? Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => _cancel(context, l, reload),
                              icon: const Icon(AppIcons.cancelled, size: 18),
                              label: const Text('Cancel request'),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.error,
                              ),
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                ],
            ].animate(interval: 40.ms).fadeIn(duration: 300.ms),
          ),
        ],
      ),
    );
  }

  Future<void> _cancel(
    BuildContext context,
    LeaveRequest l,
    Future<void> Function() reload,
  ) async {
    final ok = await confirmAction(
      context,
      title: 'Cancel this request?',
      message:
          '${LeaveTypes.label(l.type)} leave · ${Fmt.range(l.startDate, l.endDate)}',
      confirmLabel: 'Cancel request',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await context.read<HrApi>().cancelLeave(l.id);
      if (context.mounted) showSnack(context, 'Leave request cancelled');
      await reload();
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }
}

Future<void> showApplyLeaveSheet(BuildContext context, LeaveBalance balance) {
  return showAppSheet<void>(
    context,
    title: 'Request leave',
    builder: (ctx) => _ApplyLeaveForm(balance: balance),
  );
}

class _ApplyLeaveForm extends StatefulWidget {
  const _ApplyLeaveForm({required this.balance});

  final LeaveBalance balance;

  @override
  State<_ApplyLeaveForm> createState() => _ApplyLeaveFormState();
}

class _ApplyLeaveFormState extends State<_ApplyLeaveForm> {
  final _reason = TextEditingController();
  String _type = 'annual';
  DateTimeRange? _range;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _range,
      helpText: 'Select leave dates',
    );
    if (picked != null) setState(() => _range = picked);
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (_range == null) {
      return setState(() => _error = 'Choose the dates for your leave.');
    }
    if (_reason.text.trim().length < 3) {
      return setState(() => _error = 'Please give a short reason.');
    }
    setState(() => _busy = true);
    try {
      await context.read<HrApi>().applyLeave(
        type: _type,
        startDate: Fmt.ymd(_range!.start),
        endDate: Fmt.ymd(_range!.end),
        reason: _reason.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, 'Leave request sent to HR');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Leave type'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in LeaveTypes.all)
              ChoiceChip(
                selected: _type == t,
                onSelected: (_) => setState(() => _type = t),
                avatar: Icon(
                  LeaveTypes.icon(t),
                  size: 18,
                  color: _type == t ? Colors.white : LeaveTypes.color(t),
                ),
                label: Text(
                  t == 'unpaid'
                      ? 'Unpaid'
                      : '${LeaveTypes.label(t)} · ${widget.balance[t]?.remaining ?? 0} left',
                ),
                labelStyle: TextStyle(
                  color: _type == t ? Colors.white : AppColors.ink,
                  fontWeight: FontWeight.w600,
                ),
                selectedColor: LeaveTypes.color(t),
                backgroundColor: AppColors.field,
                showCheckmark: false,
                side: BorderSide.none,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
          ],
        ),
        if (_type == 'unpaid') ...[
          const SizedBox(height: 8),
          Text(
            'Unpaid leave days are deducted from your salary.',
            style: text.labelSmall?.copyWith(color: AppColors.orange),
          ),
        ],
        const SizedBox(height: 18),
        const FieldLabel('Dates'),
        const SizedBox(height: 8),
        InkWell(
          onTap: _pickRange,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.field,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(AppIcons.date, color: AppColors.blue),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _range == null
                        ? 'Choose start and end date'
                        : Fmt.range(
                            Fmt.ymd(_range!.start),
                            Fmt.ymd(_range!.end),
                          ),
                    style: text.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: _range == null ? AppColors.muted : AppColors.ink,
                    ),
                  ),
                ),
                const Icon(AppIcons.chevronRight, color: AppColors.muted),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Weekends and company holidays are not counted.',
          style: text.labelSmall?.copyWith(color: AppColors.muted),
        ),
        const SizedBox(height: 18),
        AppTextField(
          label: 'Reason',
          icon: AppIcons.note,
          controller: _reason,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 20),
        FormErrorBanner(message: _error),
        GradientButton(
          label: 'Send request',
          icon: AppIcons.send,
          loading: _busy,
          onPressed: _submit,
        ),
      ],
    );
  }
}
