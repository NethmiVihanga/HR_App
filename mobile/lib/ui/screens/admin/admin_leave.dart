import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/hr_api.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/hr_widgets.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';

class AdminLeaveTab extends StatefulWidget {
  const AdminLeaveTab({super.key});

  @override
  State<AdminLeaveTab> createState() => _AdminLeaveTabState();
}

class _AdminLeaveTabState extends State<AdminLeaveTab> {
  String _status = 'pending';

  Future<void> _review(LeaveRequest l, {required bool approve}) async {
    String? note;
    if (!approve) {
      final controller = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text('Reject ${l.employeeName.split(' ').first}’s leave?'),
          content: AppTextField(
            label: 'Reason',
            optional: true,
            icon: AppIcons.note,
            controller: controller,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(
                'Reject',
                style: TextStyle(color: AppColors.error),
              ),
            ),
          ],
        ),
      );
      note = controller.text;
      controller.dispose();
      if (ok != true) return;
    }
    if (!mounted) return;
    try {
      await context.read<HrApi>().reviewLeave(
        l.id,
        approve: approve,
        note: note,
      );
      if (mounted) {
        showSnack(context, approve ? 'Leave approved' : 'Leave rejected');
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final header = BrandHeader(
      title: 'Leave requests',
      subtitle: 'Approve or reject time off',
      actions: const [LiveBadge()],
      bottom: Row(
        children: [
          for (final (s, label) in const [
            ('pending', 'Pending'),
            ('approved', 'Approved'),
            ('rejected', 'Rejected'),
            ('all', 'All'),
          ])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Material(
                  color: _status == s
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _status = s),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Center(
                        child: Text(
                          label,
                          style: TextStyle(
                            color: _status == s ? AppColors.blue : Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    return LiveLoader<List<LeaveRequest>>(
      key: ValueKey(_status),
      load: () => context.read<HrApi>().leaveRequests(
        status: _status == 'all' ? null : _status,
      ),
      topics: const {'leave'},
      header: header,
      builder: (context, list, _) => ListView(
        padding: EdgeInsets.zero,
        children: [
          header,
          PageBody(
            children:
                [
                      const SizedBox(height: 16),
                      if (list.isEmpty)
                        Panel(
                          child: EmptyState(
                            icon: AppIcons.inbox,
                            title: _status == 'pending'
                                ? 'All caught up!'
                                : 'Nothing here',
                            message: _status == 'pending'
                                ? 'New leave requests appear here instantly.'
                                : null,
                          ),
                        )
                      else
                        for (final l in list) ...[
                          LeaveCard(
                            leave: l,
                            showEmployee: true,
                            actions: l.status != 'pending'
                                ? null
                                : Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed: () =>
                                              _review(l, approve: false),
                                          icon: const Icon(AppIcons.close),
                                          label: const Text('Reject'),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: AppColors.error,
                                            side: BorderSide(
                                              color: AppColors.error.withValues(
                                                alpha: 0.4,
                                              ),
                                            ),
                                            minimumSize: const Size.fromHeight(
                                              46,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: FilledButton.icon(
                                          onPressed: () =>
                                              _review(l, approve: true),
                                          icon: const Icon(AppIcons.check),
                                          label: const Text('Approve'),
                                          style: FilledButton.styleFrom(
                                            backgroundColor: AppColors.green,
                                            minimumSize: const Size.fromHeight(
                                              46,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                          const SizedBox(height: 12),
                        ],
                    ]
                    .animate(interval: 30.ms)
                    .fadeIn(duration: 250.ms)
                    .slideY(begin: 0.05),
          ),
        ],
      ),
    );
  }
}
