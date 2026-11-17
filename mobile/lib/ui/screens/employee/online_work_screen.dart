import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/hr_api.dart';
import '../../widgets/buttons.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';
import '../../widgets/proof_image.dart';
import 'online_work_dialogs.dart';

class OnlineWorkScreen extends StatefulWidget {
  const OnlineWorkScreen({super.key});

  @override
  State<OnlineWorkScreen> createState() => _OnlineWorkScreenState();
}

class _OnlineWorkScreenState extends State<OnlineWorkScreen> {
  void _openGoogleMeet(BuildContext context, String url) {
    Clipboard.setData(ClipboardData(text: url));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Google Meet link copied: $url'),
        action: SnackBarAction(label: 'OK', onPressed: () {}),
      ),
    );
  }

  void _showMeetingAttendanceDialog(
    BuildContext context,
    GoogleMeeting meeting,
    String date,
    MeetingAttendance? existing,
    VoidCallback reload,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SubmitMeetingAttendanceSheet(
        meeting: meeting,
        date: date,
        existingAttendance: existing,
        onSaved: reload,
      ),
    );
  }

  void _showAbsenceDialog(
    BuildContext context,
    GoogleMeeting meeting,
    String date,
    VoidCallback reload,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ReportMeetingAbsenceSheet(
        meeting: meeting,
        date: date,
        onSaved: reload,
      ),
    );
  }

  void _showWorkLogDialog(
    BuildContext context,
    String date,
    DailyWorkLog? existing,
    VoidCallback reload,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SubmitDailyWorkLogSheet(
        date: date,
        existingLog: existing,
        onSaved: reload,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<HrApi>();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text('Online Work & Verification'),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: LiveLoader<EmployeeOnlineWorkToday>(
        load: api.myOnlineWorkToday,
        topics: const {
          'meeting_attendance',
          'meeting_absence',
          'work_log',
          'meeting_schedule',
          'attendance',
        },
        builder: (context, data, reload) {
          final meeting = data.meetings.isNotEmpty
              ? data.meetings.first
              : const GoogleMeeting(
                  id: 'daily',
                  title: 'Daily Team Sync & Standup',
                  meetUrl: 'https://meet.google.com',
                  scheduledTime: '09:30',
                );

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Header Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1E88C7), Color(0xFF0F5A8A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1E88C7).withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(AppIcons.video, color: Colors.white, size: 22),
                            SizedBox(width: 8),
                            Text(
                              'Remote Office System',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            data.date,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Google Meet & Daily Work Verification',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Verify your presence on Google Meetings and submit your daily deliverables with proof in real-time.',
                      style: TextStyle(color: Colors.white70, fontSize: 12.5),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // SECTION 1: Google Meet Attendance
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '1. Google Meet Verification',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  if (data.meetingAttendance != null)
                    _statusBadge(
                      data.meetingAttendance!.status,
                      verifiedLabel: 'Verified Present',
                      pendingLabel: 'Under Verification',
                    )
                  else if (data.meetingAbsence != null)
                    _absenceBadge(data.meetingAbsence!.status)
                  else
                    const StatusChip('not_checked_in', label: 'Not Checked In'),
                ],
              ),
              const SizedBox(height: 10),

              // Google Meet Details Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.blue.shade50,
                          radius: 22,
                          child: const Icon(
                            AppIcons.video,
                            color: AppColors.primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                meeting.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Scheduled at ${meeting.scheduledTime} · Daily Sync',
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Google Meet link box
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            AppIcons.link,
                            size: 16,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              meeting.meetUrl,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              AppIcons.forward,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            tooltip: 'Copy / Open Meet Link',
                            onPressed: () =>
                                _openGoogleMeet(context, meeting.meetUrl),
                          ),
                        ],
                      ),
                    ),

                    // If attendance already submitted
                    if (data.meetingAttendance != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: data.meetingAttendance!.isVerified
                              ? Colors.green.shade50
                              : Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: data.meetingAttendance!.isVerified
                                ? Colors.green.shade200
                                : Colors.amber.shade200,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  data.meetingAttendance!.isVerified
                                      ? AppIcons.check
                                      : AppIcons.pending,
                                  color: data.meetingAttendance!.isVerified
                                      ? Colors.green.shade800
                                      : Colors.amber.shade800,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  data.meetingAttendance!.isVerified
                                      ? 'Presence Confirmed by ${data.meetingAttendance!.verifiedBy ?? "HR"}'
                                      : 'Submitted at ${data.meetingAttendance!.joinTime} · Pending Verification',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: data.meetingAttendance!.isVerified
                                        ? Colors.green.shade900
                                        : Colors.amber.shade900,
                                  ),
                                ),
                              ],
                            ),
                            if (data.meetingAttendance!.adminFeedback !=
                                null) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Manager Note: ${data.meetingAttendance!.adminFeedback}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.grey.shade800,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            ProofImage(
                              source: data.meetingAttendance!.screenshot,
                              height: 140,
                              width: double.infinity,
                            ),
                          ],
                        ),
                      ),
                    ],

                    // If absence reported
                    if (data.meetingAbsence != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.amber.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  AppIcons.warning,
                                  color: Colors.amber.shade900,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Informed Absence: ${data.meetingAbsence!.reasonCategoryLabel}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.amber.shade900,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              data.meetingAbsence!.reasonDetail,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                            if (data.meetingAbsence!.adminNote != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                'HR Response: ${data.meetingAbsence!.adminNote}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.blueGrey,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            icon: const Icon(AppIcons.upload, size: 16),
                            label: Text(
                              data.meetingAttendance == null
                                  ? 'Verify Presence'
                                  : 'Update Screenshot',
                            ),
                            onPressed: () => _showMeetingAttendanceDialog(
                              context,
                              meeting,
                              data.date,
                              data.meetingAttendance,
                              reload,
                            ),
                          ),
                        ),
                        if (data.meetingAttendance == null &&
                            data.meetingAbsence == null) ...[
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            icon: const Icon(
                              AppIcons.warning,
                              size: 16,
                              color: Colors.amber,
                            ),
                            label: const Text('Cannot Attend?'),
                            onPressed: () => _showAbsenceDialog(
                              context,
                              meeting,
                              data.date,
                              reload,
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.amber.shade900,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // SECTION 2: Daily Work & Deliverables
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '2. Daily Work & Deliverables',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  if (data.dailyWorkLog != null)
                    _statusBadge(
                      data.dailyWorkLog!.status,
                      verifiedLabel: 'Work Approved',
                      pendingLabel: 'Under Review',
                    )
                  else
                    const StatusChip('pending', label: 'Not Submitted'),
                ],
              ),
              const SizedBox(height: 10),

              // Daily Work Log Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (data.dailyWorkLog == null) ...[
                      const EmptyState(
                        icon: AppIcons.tasks,
                        title: 'No Work Report Submitted Today',
                        message:
                            'Upload what you worked on, assigned tasks completed, deliverables links, and work screenshots.',
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          icon: const Icon(AppIcons.add),
                          label: const Text('Log Today\'s Work & Deliverables'),
                          onPressed: () => _showWorkLogDialog(
                            context,
                            data.date,
                            null,
                            reload,
                          ),
                        ),
                      ),
                    ] else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                AppIcons.worked,
                                size: 18,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${data.dailyWorkLog!.hoursWorked.toStringAsFixed(1)} Hours Worked',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '${data.dailyWorkLog!.tasks.length} Tasks',
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      const Text(
                        'Assigned Tasks Summary:',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final task in data.dailyWorkLog!.tasks) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Icon(
                                task.status == 'completed'
                                    ? AppIcons.check
                                    : (task.status == 'blocked'
                                          ? AppIcons.rejected
                                          : AppIcons.pending),
                                size: 16,
                                color: task.status == 'completed'
                                    ? Colors.green
                                    : (task.status == 'blocked'
                                          ? Colors.redAccent
                                          : Colors.amber),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  task.title,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              if (task.hoursSpent != null)
                                Text(
                                  '${task.hoursSpent}h',
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      const Text(
                        'Work Description & Achievements:',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        data.dailyWorkLog!.summary,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                        ),
                      ),
                      if (data.dailyWorkLog!.deliverablesUrl != null &&
                          data.dailyWorkLog!.deliverablesUrl!.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(
                              AppIcons.link,
                              size: 16,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                data.dailyWorkLog!.deliverablesUrl!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (data.dailyWorkLog!.screenshots.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Work Proof Screenshots:',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          height: 100,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: data.dailyWorkLog!.screenshots.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (ctx, idx) => ProofImage(
                              source: data.dailyWorkLog!.screenshots[idx],
                              width: 140,
                              height: 100,
                            ),
                          ),
                        ),
                      ],
                      if (data.dailyWorkLog!.adminFeedback != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                AppIcons.info,
                                color: AppColors.primary,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Manager Feedback: ${data.dailyWorkLog!.adminFeedback}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.blueGrey,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          icon: const Icon(AppIcons.edit, size: 16),
                          label: const Text('Update Work Submission'),
                          onPressed: () => _showWorkLogDialog(
                            context,
                            data.date,
                            data.dailyWorkLog,
                            reload,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 30),
            ],
          );
        },
      ),
    );
  }

  Widget _statusBadge(
    String status, {
    required String verifiedLabel,
    required String pendingLabel,
  }) {
    if (status == 'verified') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.green.shade300),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(AppIcons.check, size: 12, color: Colors.green),
            const SizedBox(width: 4),
            Text(
              verifiedLabel,
              style: TextStyle(
                color: Colors.green.shade800,
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    } else if (status == 'needs_revision' || status == 'rejected') {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.red.shade300),
        ),
        child: Text(
          status == 'rejected' ? 'Rejected' : 'Needs Revision',
          style: TextStyle(
            color: Colors.red.shade800,
            fontSize: 11.5,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.amber.shade300),
      ),
      child: Text(
        pendingLabel,
        style: TextStyle(
          color: Colors.amber.shade900,
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _absenceBadge(String status) {
    final excused = status == 'excused';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: excused ? Colors.blue.shade50 : Colors.amber.shade50,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        excused ? 'Absence Excused' : 'Absence Informed',
        style: TextStyle(
          color: excused ? Colors.blue.shade800 : Colors.amber.shade900,
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
