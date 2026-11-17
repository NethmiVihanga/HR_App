import 'package:flutter/material.dart';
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
import '../../widgets/buttons.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';
import 'absence_calendar.dart';

/// Who is in, late, absent or on leave — for any date.
class AdminAttendanceTab extends StatefulWidget {
  const AdminAttendanceTab({super.key});

  @override
  State<AdminAttendanceTab> createState() => _AdminAttendanceTabState();
}

class _AdminAttendanceTabState extends State<AdminAttendanceTab> {
  final String _today = Fmt.ymd(DateTime.now());
  late String _date = _today;
  String _filter = 'all';

  static const _filters = [
    ('all', 'All'),
    ('in', 'Present'),
    ('late', 'Late'),
    ('absent', 'Absent'),
    ('not_checked_in', 'Not in yet'),
    ('leave', 'On leave'),
  ];

  bool _matches(BoardRow r) => switch (_filter) {
    'all' => true,
    'in' => r.day.isPresent,
    _ => r.day.status == _filter,
  };

  int _count(DayBoard b, String f) => switch (f) {
    'all' => b.counts.total,
    'in' => b.counts.present,
    'late' => b.counts.late,
    'absent' => b.counts.absent,
    'not_checked_in' => b.counts.notCheckedIn,
    _ => b.counts.onLeave,
  };

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDate: DateTime.parse(_date),
    );
    if (picked != null) setState(() => _date = Fmt.ymd(picked));
  }

  /// Month view; tapping a day there opens that day's board here.
  Future<void> _openMonth() async {
    final picked = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => AbsenceCalendarScreen(initialDate: _date),
      ),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final header = BrandHeader(
      title: 'Attendance',
      subtitle: Fmt.date(_date),
      actions: [
        GlassIconButton(
          icon: AppIcons.calendar,
          tooltip: 'Absence calendar',
          onPressed: _openMonth,
        ),
      ],
      bottom: PeriodSwitcher(
        label: _date == _today ? 'Today' : Fmt.dateShort(_date),
        onPrev: () => setState(() => _date = Fmt.shiftDay(_date, -1)),
        onNext: _date.compareTo(_today) < 0
            ? () => setState(() => _date = Fmt.shiftDay(_date, 1))
            : null,
        onTapLabel: _pickDate,
      ),
    );

    return LiveLoader<DayBoard>(
      key: ValueKey(_date),
      load: () => context.read<HrApi>().attendanceBoard(_date),
      topics: const {'attendance', 'leave', 'employee', 'holiday', 'settings'},
      header: header,
      builder: (context, b, reload) {
        final rows = b.rows.where(_matches).toList();
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            header,
            PageBody(
              children: [
                const SizedBox(height: 14),
                if (!b.working)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Panel(
                      color: AppColors.cyan.withValues(alpha: 0.08),
                      child: Row(
                        children: [
                          const Icon(AppIcons.holiday, color: AppColors.cyan),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              b.holidayName != null
                                  ? '${b.holidayName} — a company holiday. No one is marked absent.'
                                  : 'Weekend — no attendance is expected. Anyone who works earns overtime.',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (f, label) in _filters)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            selected: _filter == f,
                            onSelected: (_) => setState(() => _filter = f),
                            label: Text('$label  ${_count(b, f)}'),
                            labelStyle: TextStyle(
                              color: _filter == f
                                  ? Colors.white
                                  : AppColors.ink,
                              fontWeight: FontWeight.w600,
                            ),
                            selectedColor: AppColors.blue,
                            backgroundColor: Colors.white,
                            showCheckmark: false,
                            side: const BorderSide(color: AppColors.line),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (rows.isEmpty)
                  const Panel(
                    child: EmptyState(
                      icon: AppIcons.people,
                      title: 'No one in this list',
                    ),
                  )
                else
                  Panel(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 6,
                    ),
                    child: Column(
                      children: [
                        for (final (i, r) in rows.indexed) ...[
                          if (i > 0)
                            const Divider(
                              height: 1,
                              color: AppColors.line,
                              indent: 66,
                            ),
                          ListTile(
                            onTap: () => showEditAttendanceSheet(
                              context,
                              userId: r.employee.id,
                              name: r.employee.fullName,
                              day: r.day,
                            ),
                            leading: Avatar(
                              r.employee.initials,
                              size: 42,
                              seed: r.employee.id,
                              userId: r.employee.id,
                            ),
                            title: Text(
                              r.employee.fullName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              r.day.checkIn == null
                                  ? (r.employee.department ?? '')
                                  : '${Fmt.time(r.day.checkIn)} – ${r.day.checkOut == null ? 'still in' : Fmt.time(r.day.checkOut)}',
                            ),
                            trailing: StatusChip(r.day.status, dense: true),
                          ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                const Text(
                  'Tap anyone to correct their times or mark them absent.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ].animate(interval: 30.ms).fadeIn(duration: 250.ms),
            ),
          ],
        );
      },
    );
  }
}

/// Admin correction of one employee's attendance on one day.
Future<void> showEditAttendanceSheet(
  BuildContext context, {
  required String userId,
  required String name,
  required AttendanceDay day,
}) {
  return showAppSheet<void>(
    context,
    title: '$name · ${Fmt.dateShort(day.date)}',
    builder: (_) => _EditAttendanceForm(userId: userId, day: day),
  );
}

class _EditAttendanceForm extends StatefulWidget {
  const _EditAttendanceForm({required this.userId, required this.day});

  final String userId;
  final AttendanceDay day;

  @override
  State<_EditAttendanceForm> createState() => _EditAttendanceFormState();
}

class _EditAttendanceFormState extends State<_EditAttendanceForm> {
  late String? _in = widget.day.checkIn;
  late String? _out = widget.day.checkOut;
  late final _note = TextEditingController(text: widget.day.note);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick(bool isIn) async {
    final current = (isIn ? _in : _out) ?? (isIn ? '09:00' : '17:00');
    final p = current.split(':').map(int.parse).toList();
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: p[0], minute: p[1]),
    );
    if (t == null) return;
    final v =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    setState(() => isIn ? _in = v : _out = v);
  }

  Future<void> _submit({required bool clear}) async {
    if (!clear && _in == null) {
      return setState(
        () => _error = 'Set a check-in time, or mark the day as absent.',
      );
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<HrApi>().setAttendance(
        widget.userId,
        widget.day.date,
        checkIn: clear ? null : _in,
        checkOut: clear ? null : _out,
        note: _note.text,
      );
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, clear ? 'Marked as absent' : 'Attendance saved');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget timeBox(String label, String? value, bool isIn) => Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _pick(isIn),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.field,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                Fmt.time(value),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: StatusChip(widget.day.status),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            timeBox('Check in', _in, true),
            const SizedBox(width: 12),
            timeBox('Check out', _out, false),
          ],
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
          label: 'Save attendance',
          icon: AppIcons.check,
          loading: _busy,
          onPressed: () => _submit(clear: false),
        ),
        if (widget.day.checkIn != null) ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy ? null : () => _submit(clear: true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Remove record (mark absent)'),
          ),
        ],
      ],
    );
  }
}
