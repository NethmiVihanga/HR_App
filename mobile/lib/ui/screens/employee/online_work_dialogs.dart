import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/hr_api.dart';
import '../../widgets/buttons.dart';
import '../../widgets/kit.dart';
import '../../widgets/proof_image.dart';

/// Modal to record and verify Google Meet attendance with screenshot proof.
class SubmitMeetingAttendanceSheet extends StatefulWidget {
  const SubmitMeetingAttendanceSheet({
    super.key,
    required this.meeting,
    required this.date,
    this.existingAttendance,
    required this.onSaved,
  });

  final GoogleMeeting meeting;
  final String date;
  final MeetingAttendance? existingAttendance;
  final VoidCallback onSaved;

  @override
  State<SubmitMeetingAttendanceSheet> createState() =>
      _SubmitMeetingAttendanceSheetState();
}

class _SubmitMeetingAttendanceSheetState
    extends State<SubmitMeetingAttendanceSheet> {
  final _formKey = GlobalKey<FormState>();
  late String _joinTime;
  late TextEditingController _notesController;
  String? _screenshot;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _joinTime =
        widget.existingAttendance?.joinTime ??
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    _notesController = TextEditingController(
      text: widget.existingAttendance?.notes ?? '',
    );
    _screenshot = widget.existingAttendance?.screenshot;
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_screenshot == null || _screenshot!.isEmpty) {
      setState(
        () => _error = 'Please attach a screenshot proof of the Google Meet.',
      );
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final api = context.read<HrApi>();
      await api.submitMeetingAttendance(
        meetingId: widget.meeting.id,
        meetingTitle: widget.meeting.title,
        date: widget.date,
        joinTime: _joinTime,
        screenshot: _screenshot!,
        notes: _notesController.text.trim(),
      );
      if (mounted) {
        widget.onSaved();
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Meeting attendance proof submitted in real-time for verification!',
            ),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted)
        setState(() => _error = 'Failed to submit attendance proof: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Google Meet Verification',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.meeting.title,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(AppIcons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 24),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.redAccent.withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        AppIcons.error,
                        color: Colors.redAccent,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Meeting Date',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.canvas,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.line),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                AppIcons.calendar,
                                size: 16,
                                color: AppColors.muted,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                widget.date,
                                style: const TextStyle(fontSize: 13.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Join Time (HH:mm)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          initialValue: _joinTime,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(AppIcons.time, size: 16),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (v) => _joinTime = v.trim(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              ScreenshotPickerField(
                initialValue: _screenshot,
                label: 'Meeting Screenshot Proof',
                helper:
                    'Attach screenshot showing you inside the Google Meet (camera on).',
                onChanged: (val) {
                  setState(() {
                    _screenshot = val;
                    if (val != null) _error = null;
                  });
                },
              ),
              const SizedBox(height: 18),
              const Text(
                'Meeting Notes & Updates (Optional)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText:
                      'Brief summary of what you reported or discussed...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(AppIcons.check),
                  label: Text(
                    _loading ? 'Submitting...' : 'Submit Verification Proof',
                  ),
                  onPressed: _loading ? null : _submit,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// Modal to inform manager/HR of inability to attend the Google Meet.
class ReportMeetingAbsenceSheet extends StatefulWidget {
  const ReportMeetingAbsenceSheet({
    super.key,
    required this.meeting,
    required this.date,
    required this.onSaved,
  });

  final GoogleMeeting meeting;
  final String date;
  final VoidCallback onSaved;

  @override
  State<ReportMeetingAbsenceSheet> createState() =>
      _ReportMeetingAbsenceSheetState();
}

class _ReportMeetingAbsenceSheetState extends State<ReportMeetingAbsenceSheet> {
  String _reasonCategory = 'internet_outage';
  final _detailController = TextEditingController();
  String? _proof;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _detailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final detail = _detailController.text.trim();
    if (detail.length < 5) {
      setState(
        () => _error = 'Please provide a clear reason (at least 5 characters).',
      );
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final api = context.read<HrApi>();
      await api.submitMeetingAbsence(
        meetingId: widget.meeting.id,
        meetingTitle: widget.meeting.title,
        date: widget.date,
        reasonCategory: _reasonCategory,
        reasonDetail: detail,
        proofAttachment: _proof,
      );

      if (mounted) {
        widget.onSaved();
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Absence notification sent to HR & manager in real-time.',
            ),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Failed to submit notice: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Inform Meeting Absence',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Notify HR if you cannot attend Google Meet',
                      style: TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(AppIcons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const Divider(height: 24),
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                ),
              ),
              const SizedBox(height: 14),
            ],
            const Text(
              'Reason for Absence',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: _reasonCategory,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(
                  value: 'internet_outage',
                  child: Text('Internet / Fiber Outage'),
                ),
                DropdownMenuItem(
                  value: 'power_failure',
                  child: Text('Power Interruption / Load Shedding'),
                ),
                DropdownMenuItem(
                  value: 'illness',
                  child: Text('Medical / Health Emergency'),
                ),
                DropdownMenuItem(
                  value: 'client_emergency',
                  child: Text('Urgent Client Call / Deployment'),
                ),
                DropdownMenuItem(
                  value: 'other',
                  child: Text('Personal Emergency / Other'),
                ),
              ],
              onChanged: (v) => setState(() => _reasonCategory = v!),
            ),
            const SizedBox(height: 16),
            const Text(
              'Detailed Explanation',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _detailController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText:
                    'e.g. Internet line down in my area, ISP says restoration by 11:30 AM...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            ScreenshotPickerField(
              initialValue: _proof,
              label: 'Optional Proof / Screenshot',
              helper:
                  'Attach ISP outage notification, SMS, or photo if applicable.',
              required: false,
              onChanged: (val) => setState(() => _proof = val),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(AppIcons.send),
                label: Text(
                  _loading ? 'Sending Notice...' : 'Send Absence Notification',
                ),
                onPressed: _loading ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.amber.shade800,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

/// Modal to record what was done today (tasks, hours, deliverables, work screenshots).
class SubmitDailyWorkLogSheet extends StatefulWidget {
  const SubmitDailyWorkLogSheet({
    super.key,
    required this.date,
    this.existingLog,
    required this.onSaved,
  });

  final String date;
  final DailyWorkLog? existingLog;
  final VoidCallback onSaved;

  @override
  State<SubmitDailyWorkLogSheet> createState() =>
      _SubmitDailyWorkLogSheetState();
}

class _SubmitDailyWorkLogSheetState extends State<SubmitDailyWorkLogSheet> {
  final _tasks = <WorkTask>[];
  final _summaryController = TextEditingController();
  final _deliverablesController = TextEditingController();
  final _blockersController = TextEditingController();
  double _hoursWorked = 8.0;
  final _screenshots = <String>[];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.existingLog != null) {
      _tasks.addAll(widget.existingLog!.tasks);
      _summaryController.text = widget.existingLog!.summary;
      _deliverablesController.text = widget.existingLog!.deliverablesUrl ?? '';
      _blockersController.text = widget.existingLog!.blockers ?? '';
      _hoursWorked = widget.existingLog!.hoursWorked;
      _screenshots.addAll(widget.existingLog!.screenshots);
    } else {
      _tasks.add(
        const WorkTask(
          id: 'task_1',
          title: '',
          status: 'completed',
          hoursSpent: 4.0,
        ),
      );
    }
  }

  @override
  void dispose() {
    _summaryController.dispose();
    _deliverablesController.dispose();
    _blockersController.dispose();
    super.dispose();
  }

  void _addTask() {
    setState(() {
      _tasks.add(
        WorkTask(
          id: 'task_${_tasks.length + 1}',
          title: '',
          status: 'completed',
          hoursSpent: 2.0,
        ),
      );
    });
  }

  void _removeTask(int index) {
    if (_tasks.length > 1) {
      setState(() => _tasks.removeAt(index));
    }
  }

  Future<void> _submit() async {
    final validTasks = _tasks.where((t) => t.title.trim().isNotEmpty).toList();
    if (validTasks.isEmpty) {
      setState(
        () => _error = 'Please add at least one task you worked on today.',
      );
      return;
    }

    final summary = _summaryController.text.trim();
    if (summary.length < 10) {
      setState(
        () => _error =
            'Please describe what you accomplished today (at least 10 chars).',
      );
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final api = context.read<HrApi>();
      await api.submitDailyWorkLog(
        date: widget.date,
        tasks: validTasks,
        summary: summary,
        deliverablesUrl: _deliverablesController.text.trim(),
        screenshots: _screenshots,
        blockers: _blockersController.text.trim(),
        hoursWorked: _hoursWorked,
      );

      if (mounted) {
        widget.onSaved();
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Daily work report submitted in real-time for manager verification!',
            ),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Failed to submit work log: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Daily Work & Deliverables',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Report for ${widget.date}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(AppIcons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const Divider(height: 24),
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                ),
              ),
              const SizedBox(height: 14),
            ],
            // Tasks Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Assigned Tasks Worked On',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                TextButton.icon(
                  icon: const Icon(AppIcons.add, size: 16),
                  label: const Text('Add Task'),
                  onPressed: _addTask,
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (int i = 0; i < _tasks.length; i++) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.line),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            initialValue: _tasks[i].title,
                            decoration: InputDecoration(
                              hintText: 'Task #${i + 1} title...',
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                            onChanged: (v) {
                              _tasks[i] = WorkTask(
                                id: _tasks[i].id,
                                title: v,
                                status: _tasks[i].status,
                                hoursSpent: _tasks[i].hoursSpent,
                                deliverable: _tasks[i].deliverable,
                              );
                            },
                          ),
                        ),
                        if (_tasks.length > 1)
                          IconButton(
                            icon: const Icon(
                              AppIcons.delete,
                              color: Colors.redAccent,
                              size: 20,
                            ),
                            onPressed: () => _removeTask(i),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _tasks[i].status,
                            isDense: true,
                            decoration: const InputDecoration(
                              labelText: 'Status',
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'completed',
                                child: Text('Completed'),
                              ),
                              DropdownMenuItem(
                                value: 'in_progress',
                                child: Text('In Progress'),
                              ),
                              DropdownMenuItem(
                                value: 'blocked',
                                child: Text('Blocked'),
                              ),
                            ],
                            onChanged: (v) {
                              setState(() {
                                _tasks[i] = WorkTask(
                                  id: _tasks[i].id,
                                  title: _tasks[i].title,
                                  status: v ?? 'completed',
                                  hoursSpent: _tasks[i].hoursSpent,
                                  deliverable: _tasks[i].deliverable,
                                );
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 100,
                          child: TextFormField(
                            initialValue: (_tasks[i].hoursSpent ?? 2.0)
                                .toString(),
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              isDense: true,
                              labelText: 'Hours',
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (v) {
                              _tasks[i] = WorkTask(
                                id: _tasks[i].id,
                                title: _tasks[i].title,
                                status: _tasks[i].status,
                                hoursSpent: double.tryParse(v) ?? 2.0,
                                deliverable: _tasks[i].deliverable,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Daily Work Summary & Achievements *',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _summaryController,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText:
                    'Describe what you accomplished today, key milestones, features completed...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Deliverables Link (GitHub PR, Figma, Drive, Docs)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _deliverablesController,
              decoration: const InputDecoration(
                prefixIcon: Icon(AppIcons.link, size: 18),
                hintText: 'https://github.com/... or https://figma.com/...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            // Work Proof Screenshot
            ScreenshotPickerField(
              initialValue: _screenshots.isNotEmpty ? _screenshots.first : null,
              label: 'Work Proof Screenshot (Optional)',
              helper:
                  'Attach screenshot of your completed work, code, or dashboard.',
              required: false,
              onChanged: (val) {
                setState(() {
                  _screenshots.clear();
                  if (val != null && val.isNotEmpty) _screenshots.add(val);
                });
              },
            ),
            const SizedBox(height: 16),
            const Text(
              'Blockers / Challenges (Optional)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _blockersController,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'Any obstacles, missing access, or dependencies...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text(
                  'Total Hours Worked Today:',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                ),
                const Spacer(),
                Text(
                  '${_hoursWorked.toStringAsFixed(1)} hrs',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            Slider(
              value: _hoursWorked,
              min: 1.0,
              max: 14.0,
              divisions: 26,
              label: '${_hoursWorked.toStringAsFixed(1)}h',
              onChanged: (v) => setState(() => _hoursWorked = v),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(AppIcons.check),
                label: Text(
                  _loading
                      ? 'Submitting Work...'
                      : 'Submit Work Report for Verification',
                ),
                onPressed: _loading ? null : _submit,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
