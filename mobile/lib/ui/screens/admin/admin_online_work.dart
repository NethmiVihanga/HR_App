import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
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
import '../../widgets/proof_image.dart';

class AdminOnlineWorkScreen extends StatefulWidget {
  const AdminOnlineWorkScreen({super.key});

  @override
  State<AdminOnlineWorkScreen> createState() => _AdminOnlineWorkScreenState();
}

class _AdminOnlineWorkScreenState extends State<AdminOnlineWorkScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late String _selectedDate;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _selectedDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _verifyAttendance(
    BuildContext context,
    MeetingAttendance att,
    String status,
    VoidCallback reload,
  ) {
    final feedbackController = TextEditingController();

    if (status == 'rejected') {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Reject Attendance Proof'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Please specify reason for rejection (e.g. blurry screenshot, camera was off, wrong meeting time):',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: feedbackController,
                maxLines: 2,
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: () async {
                Navigator.of(ctx).pop();
                try {
                  final api = context.read<HrApi>();
                  await api.verifyMeetingAttendance(
                    att.id,
                    status: 'rejected',
                    adminFeedback: feedbackController.text.trim(),
                  );
                  reload();
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text('Error: $e')));
                  }
                }
              },
              child: const Text('Reject'),
            ),
          ],
        ),
      );
      return;
    }

    // Direct 1-tap verify
    () async {
      try {
        final api = context.read<HrApi>();
        await api.verifyMeetingAttendance(att.id, status: 'verified');
        reload();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Attendance verified for ${att.userName}!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: $e')));
        }
      }
    }();
  }

  void _verifyWorkLog(
    BuildContext context,
    DailyWorkLog log,
    String status,
    VoidCallback reload,
  ) {
    final feedbackController = TextEditingController();

    if (status == 'needs_revision') {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Request Work Log Revision'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Please provide feedback or instructions for the employee:',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: feedbackController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText:
                      'e.g. Please link the PR or attach the Figma mockup...',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.orange.shade800,
              ),
              onPressed: () async {
                Navigator.of(ctx).pop();
                try {
                  final api = context.read<HrApi>();
                  await api.verifyDailyWorkLog(
                    log.id,
                    status: 'needs_revision',
                    adminFeedback: feedbackController.text.trim(),
                  );
                  reload();
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text('Error: $e')));
                  }
                }
              },
              child: const Text('Send Feedback'),
            ),
          ],
        ),
      );
      return;
    }

    // 1-tap approve work log
    () async {
      try {
        final api = context.read<HrApi>();
        await api.verifyDailyWorkLog(log.id, status: 'verified');
        reload();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Daily work approved for ${log.userName}!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: $e')));
        }
      }
    }();
  }

  void _reviewAbsence(
    BuildContext context,
    MeetingAbsence abs,
    String status,
    VoidCallback reload,
  ) async {
    try {
      final api = context.read<HrApi>();
      await api.reviewMeetingAbsence(
        abs.id,
        status: status,
        adminNote: status == 'excused'
            ? 'Absence accepted by HR.'
            : 'Unexcused absence.',
      );
      reload();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              status == 'excused'
                  ? 'Meeting absence excused for ${abs.userName}.'
                  : 'Absence marked unexcused.',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  void _showEditMeetingDialog(
    BuildContext context,
    GoogleMeeting? meeting,
    VoidCallback reload,
  ) {
    final titleController = TextEditingController(
      text: meeting?.title ?? 'Daily Team Sync & Standup',
    );
    final meetUrlController = TextEditingController(
      text: meeting?.meetUrl ?? 'https://meet.google.com/xyz-i4matrix-meet',
    );
    final timeController = TextEditingController(
      text: meeting?.scheduledTime ?? '09:30',
    );
    final descController = TextEditingController(
      text:
          meeting?.description ??
          'Daily standup. Join with camera on and upload screenshot.',
    );

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          meeting == null ? 'Schedule Google Meet' : 'Edit Google Meeting',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Meeting Title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: meetUrlController,
                decoration: const InputDecoration(
                  labelText: 'Google Meet Link / URL',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: timeController,
                decoration: const InputDecoration(
                  labelText: 'Scheduled Time (HH:mm)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Instructions / Description',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                final api = context.read<HrApi>();
                await api.saveAdminMeeting(
                  GoogleMeeting(
                    id: meeting?.id ?? '',
                    title: titleController.text.trim(),
                    meetUrl: meetUrlController.text.trim(),
                    scheduledTime: timeController.text.trim(),
                    description: descController.text.trim(),
                  ),
                );
                reload();
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text('Error: $e')));
                }
              }
            },
            child: const Text('Save Meeting'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<HrApi>();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Online Work Verification'),
        backgroundColor: Colors.white,
        elevation: 0.5,
        actions: [
          IconButton(
            icon: const Icon(AppIcons.calendar),
            tooltip: 'Pick Date',
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: DateTime.parse(_selectedDate),
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
              );
              if (picked != null) {
                setState(
                  () => _selectedDate = DateFormat('yyyy-MM-dd').format(picked),
                );
              }
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(icon: Icon(AppIcons.video), text: 'Meeting Proofs'),
            Tab(icon: Icon(AppIcons.tasks), text: 'Daily Work Logs'),
            Tab(icon: Icon(AppIcons.warning), text: 'Absences'),
            Tab(icon: Icon(AppIcons.settings), text: 'Meetings Config'),
          ],
        ),
      ),
      body: LiveLoader<AdminOnlineOverview>(
        load: () => api.getAdminOnlineOverview(_selectedDate),
        topics: const {
          'meeting_attendance',
          'meeting_absence',
          'work_log',
          'meeting_schedule',
          'attendance',
        },
        builder: (context, data, reload) {
          final pendingAttendances = data.attendances
              .where((a) => a.isPending)
              .length;
          final pendingWorkLogs = data.workLogs
              .where((w) => w.isSubmitted)
              .length;

          return Column(
            children: [
              // Real-Time Stats Banner
              Container(
                color: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Text(
                      'Date: ${data.date}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const Spacer(),
                    if (pendingAttendances > 0)
                      Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$pendingAttendances Meet Pending',
                          style: TextStyle(
                            color: Colors.amber.shade900,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    if (pendingWorkLogs > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$pendingWorkLogs Logs Review',
                          style: TextStyle(
                            color: Colors.blue.shade900,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Overview Cards Strip
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(
                  children: [
                    _metricCard(
                      'Online Staff',
                      '${data.rows.length}',
                      Colors.blueGrey,
                    ),
                    const SizedBox(width: 8),
                    _metricCard(
                      'Meet Verified',
                      '${data.counts['meetingVerified'] ?? 0}/${data.rows.length}',
                      Colors.green,
                    ),
                    const SizedBox(width: 8),
                    _metricCard(
                      'Work Logs',
                      '${data.counts['workLogsVerified'] ?? 0}/${data.workLogs.length}',
                      Colors.blue,
                    ),
                    const SizedBox(width: 8),
                    _metricCard(
                      'Absences',
                      '${data.absences.length}',
                      Colors.orange,
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              // Tab Views
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Tab 1: Meeting Attendance Proofs
                    _buildMeetingProofsTab(context, data, reload),

                    // Tab 2: Daily Work Logs
                    _buildWorkLogsTab(context, data, reload),

                    // Tab 3: Absence Notices
                    _buildAbsencesTab(context, data, reload),

                    // Tab 4: Meetings Config
                    _buildMeetingsConfigTab(context, data, reload),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _metricCard(String title, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: TextStyle(fontSize: 10.5, color: Colors.grey.shade700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  // ---- TAB 1: Meeting Attendance Proofs --------------------------------------
  Widget _buildMeetingProofsTab(
    BuildContext context,
    AdminOnlineOverview data,
    VoidCallback reload,
  ) {
    if (data.attendances.isEmpty) {
      return const EmptyState(
        icon: AppIcons.video,
        title: 'No Meeting Proofs Submitted',
        message:
            'No employees have submitted Google Meet attendance screenshots for this date yet.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: data.attendances.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (ctx, idx) {
        final att = data.attendances[idx];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    backgroundColor: AppColors.primary.withOpacity(0.15),
                    child: Text(
                      att.userName.isNotEmpty
                          ? att.userName[0].toUpperCase()
                          : 'E',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          att.userName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          '${att.department ?? "General"} · Joined at ${att.joinTime}',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _badge(att.status),
                ],
              ),
              if (att.notes != null && att.notes!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Notes: ${att.notes}',
                  style: const TextStyle(fontSize: 12.5, color: Colors.black87),
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'Submitted Screenshot Proof (Tap to view full screen):',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
              ),
              const SizedBox(height: 6),
              ProofImage(
                source: att.screenshot,
                width: double.infinity,
                height: 180,
              ),
              if (att.adminFeedback != null) ...[
                const SizedBox(height: 8),
                Text(
                  'HR Feedback: ${att.adminFeedback}',
                  style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (att.status != 'verified') ...[
                    OutlinedButton.icon(
                      icon: const Icon(
                        AppIcons.close,
                        size: 16,
                        color: Colors.redAccent,
                      ),
                      label: const Text('Reject Proof'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                      ),
                      onPressed: () =>
                          _verifyAttendance(context, att, 'rejected', reload),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      icon: const Icon(AppIcons.check, size: 16),
                      label: const Text('Verify Presence'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.green,
                      ),
                      onPressed: () =>
                          _verifyAttendance(context, att, 'verified', reload),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        const Icon(
                          AppIcons.verified,
                          color: Colors.green,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Verified by ${att.verifiedBy ?? "HR"}',
                          style: TextStyle(
                            color: Colors.green.shade800,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // ---- TAB 2: Daily Work Logs -----------------------------------------------
  Widget _buildWorkLogsTab(
    BuildContext context,
    AdminOnlineOverview data,
    VoidCallback reload,
  ) {
    if (data.workLogs.isEmpty) {
      return const EmptyState(
        icon: AppIcons.tasks,
        title: 'No Work Logs Submitted',
        message:
            'No employees have submitted daily work logs for this date yet.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: data.workLogs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (ctx, idx) {
        final log = data.workLogs[idx];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppColors.primary.withOpacity(0.15),
                    child: Text(
                      log.userName.isNotEmpty
                          ? log.userName[0].toUpperCase()
                          : 'E',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          log.userName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          '${log.department ?? "General"} · ${log.hoursWorked.toStringAsFixed(1)} Hours Worked',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _badge(log.status),
                ],
              ),
              const Divider(height: 20),
              const Text(
                'Assigned Tasks Breakdown:',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 6),
              for (final task in log.tasks) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Icon(
                        task.status == 'completed'
                            ? AppIcons.check
                            : (task.status == 'blocked'
                                  ? AppIcons.rejected
                                  : AppIcons.pending),
                        size: 14,
                        color: task.status == 'completed'
                            ? Colors.green
                            : (task.status == 'blocked'
                                  ? Colors.redAccent
                                  : Colors.amber),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          task.title,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                      if (task.hoursSpent != null)
                        Text(
                          '${task.hoursSpent}h',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.muted,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              const Text(
                'Work Summary:',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(log.summary, style: const TextStyle(fontSize: 12.5)),
              if (log.deliverablesUrl != null &&
                  log.deliverablesUrl!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      AppIcons.link,
                      size: 14,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        log.deliverablesUrl!,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
              if (log.screenshots.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text(
                  'Work Screenshots:',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 100,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: log.screenshots.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (c, i) => ProofImage(
                      source: log.screenshots[i],
                      width: 140,
                      height: 100,
                    ),
                  ),
                ),
              ],
              if (log.adminFeedback != null) ...[
                const SizedBox(height: 8),
                Text(
                  'HR Feedback: ${log.adminFeedback}',
                  style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (log.status != 'verified') ...[
                    OutlinedButton.icon(
                      icon: const Icon(AppIcons.edit, size: 16),
                      label: const Text('Request Revision'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.orange.shade800,
                      ),
                      onPressed: () => _verifyWorkLog(
                        context,
                        log,
                        'needs_revision',
                        reload,
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      icon: const Icon(AppIcons.check, size: 16),
                      label: const Text('Approve Work'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.green,
                      ),
                      onPressed: () =>
                          _verifyWorkLog(context, log, 'verified', reload),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        const Icon(
                          AppIcons.verified,
                          color: Colors.green,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Approved by ${log.verifiedBy ?? "HR"}',
                          style: TextStyle(
                            color: Colors.green.shade800,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // ---- TAB 3: Absences (Unable to Attend) ------------------------------------
  Widget _buildAbsencesTab(
    BuildContext context,
    AdminOnlineOverview data,
    VoidCallback reload,
  ) {
    if (data.absences.isEmpty) {
      return const EmptyState(
        icon: AppIcons.check,
        title: 'No Absences Reported',
        message:
            'No employees have reported inability to attend meetings for this date.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: data.absences.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (ctx, idx) {
        final abs = data.absences[idx];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.amber.shade100,
                    child: Icon(AppIcons.warning, color: Colors.amber.shade900),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          abs.userName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          '${abs.department ?? "General"} · Reason: ${abs.reasonCategoryLabel}',
                          style: TextStyle(
                            color: Colors.amber.shade900,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: abs.isExcused
                          ? Colors.green.shade50
                          : Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      abs.isExcused ? 'Excused' : 'Reported',
                      style: TextStyle(
                        color: abs.isExcused
                            ? Colors.green.shade800
                            : Colors.amber.shade900,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Explanation: ${abs.reasonDetail}',
                style: const TextStyle(fontSize: 13),
              ),
              if (abs.proofAttachment != null &&
                  abs.proofAttachment!.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text(
                  'Attached Proof:',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                ),
                const SizedBox(height: 6),
                ProofImage(
                  source: abs.proofAttachment!,
                  height: 140,
                  width: double.infinity,
                ),
              ],
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (!abs.isExcused) ...[
                    OutlinedButton(
                      onPressed: () =>
                          _reviewAbsence(context, abs, 'unexcused', reload),
                      child: const Text('Mark Unexcused'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.green,
                      ),
                      onPressed: () =>
                          _reviewAbsence(context, abs, 'excused', reload),
                      child: const Text('Excuse Absence'),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        const Icon(
                          AppIcons.check,
                          color: Colors.green,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Excused by ${abs.reviewedBy ?? "HR"}',
                          style: TextStyle(
                            color: Colors.green.shade800,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // ---- TAB 4: Google Meetings Config ----------------------------------------
  Widget _buildMeetingsConfigTab(
    BuildContext context,
    AdminOnlineOverview data,
    VoidCallback reload,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Configured Google Meetings',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            FilledButton.icon(
              icon: const Icon(AppIcons.add, size: 16),
              label: const Text('Add Meeting'),
              onPressed: () => _showEditMeetingDialog(context, null, reload),
            ),
          ],
        ),
        const SizedBox(height: 14),
        for (final m in data.meetings) ...[
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      m.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(AppIcons.edit, size: 18),
                          onPressed: () =>
                              _showEditMeetingDialog(context, m, reload),
                        ),
                        if (!m.isDefault)
                          IconButton(
                            icon: const Icon(
                              AppIcons.delete,
                              size: 18,
                              color: Colors.redAccent,
                            ),
                            onPressed: () async {
                              final api = context.read<HrApi>();
                              await api.deleteAdminMeeting(m.id);
                              reload();
                            },
                          ),
                      ],
                    ),
                  ],
                ),
                Text(
                  'Scheduled Time: ${m.scheduledTime}',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Google Meet Link: ${m.meetUrl}',
                  style: const TextStyle(fontSize: 13, color: Colors.blueGrey),
                ),
                if (m.description != null && m.description!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    m.description!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _badge(String status) {
    if (status == 'verified') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'Verified',
          style: TextStyle(
            color: Colors.green.shade800,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    } else if (status == 'needs_revision' || status == 'rejected') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          status == 'rejected' ? 'Rejected' : 'Needs Revision',
          style: TextStyle(
            color: Colors.red.shade800,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'Pending Review',
        style: TextStyle(
          color: Colors.amber.shade900,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
