import '../../core/theme/app_icons.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/hr_models.dart';
import 'kit.dart';

// ---------------------------------------------------------------------------
// Month calendar coloured by attendance status
// ---------------------------------------------------------------------------
class AttendanceCalendar extends StatelessWidget {
  const AttendanceCalendar({
    super.key,
    required this.days,
    required this.today,
    this.onDayTap,
  });

  final List<AttendanceDay> days;
  final String today;
  final ValueChanged<AttendanceDay>? onDayTap;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final leading = days.first.dateTime.weekday - 1; // Monday-first grid
    final cells = <AttendanceDay?>[...List.filled(leading, null), ...days];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    return Column(
      children: [
        Row(
          children: [
            for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
              Expanded(
                child: Center(
                  child: Text(
                    d,
                    style: text.labelSmall?.copyWith(
                      color: AppColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (var r = 0; r < cells.length ~/ 7; r++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: cells[r * 7 + c] == null
                          ? const AspectRatio(aspectRatio: 1, child: SizedBox())
                          : _DayCell(
                              day: cells[r * 7 + c]!,
                              isToday: cells[r * 7 + c]!.date == today,
                              onTap: onDayTap,
                            ),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        const Wrap(
          spacing: 14,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            _Legend('Present', AppColors.green),
            _Legend('Late', AppColors.amber),
            _Legend('Absent', AppColors.magenta),
            _Legend('Leave', AppColors.blue),
            _Legend('Holiday', AppColors.cyan),
          ],
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.isToday, this.onTap});

  final AttendanceDay day;
  final bool isToday;
  final ValueChanged<AttendanceDay>? onTap;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (day.status) {
      'present' => (AppColors.green, Colors.white),
      'late' => (AppColors.amber, Colors.white),
      'absent' => (AppColors.magenta, Colors.white),
      'leave' => (AppColors.blue, Colors.white),
      'holiday' => (AppColors.cyan.withValues(alpha: 0.18), AppColors.blueDeep),
      'not_checked_in' => (
        AppColors.orange.withValues(alpha: 0.15),
        AppColors.orange,
      ),
      'upcoming' => (AppColors.field, AppColors.body),
      _ => (Colors.transparent, AppColors.muted.withValues(alpha: 0.7)),
    };
    return AspectRatio(
      aspectRatio: 1,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap == null ? null : () => onTap!(day),
          child: Container(
            alignment: Alignment.center,
            decoration: isToday
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.ink, width: 2),
                  )
                : null,
            child: Text(
              '${day.dateTime.day}',
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 5),
      Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: AppColors.body),
      ),
    ],
  );
}

/// Bottom sheet with the details of one attendance day.
void showDayDetails(BuildContext context, AttendanceDay day) {
  showAppSheet<void>(
    context,
    title: Fmt.date(day.date),
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: StatusChip(day.status, label: _dayLabel(day)),
        ),
        const SizedBox(height: 12),
        if (day.checkIn != null) ...[
          InfoRow(
            icon: AppIcons.signIn,
            label: 'Checked in',
            value: Fmt.time(day.checkIn),
            color: AppColors.green,
          ),
          InfoRow(
            icon: AppIcons.signOut,
            label: 'Checked out',
            value: day.checkOut == null
                ? 'Not checked out'
                : Fmt.time(day.checkOut),
            color: AppColors.orange,
          ),
          InfoRow(
            icon: AppIcons.worked,
            label: 'Worked',
            value: Fmt.duration(day.workedMinutes),
          ),
          if (day.overtimeMinutes > 0)
            InfoRow(
              icon: AppIcons.overtime,
              label: 'Overtime',
              value: Fmt.duration(day.overtimeMinutes),
              color: AppColors.magenta,
            ),
        ],
        if (day.note != null)
          InfoRow(icon: AppIcons.note, label: 'Note from HR', value: day.note!),
        if (day.status == 'absent')
          Text(
            'No check-in was recorded and there is no approved leave for this day. '
            'If this is wrong, ask HR to correct it.',
            style: Theme.of(
              ctx,
            ).textTheme.bodyMedium?.copyWith(color: AppColors.body),
          ),
      ],
    ),
  );
}

String _dayLabel(AttendanceDay d) => switch (d.status) {
  'leave' => '${LeaveTypes.label(d.leaveType ?? '')} leave',
  'holiday' => d.holidayName ?? 'Holiday',
  _ => StatusStyle.of(d.status).label,
};

/// One row in a day-by-day attendance list.
class AttendanceDayTile extends StatelessWidget {
  const AttendanceDayTile({super.key, required this.day, this.onTap});

  final AttendanceDay day;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dt = day.dateTime;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 46,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.field,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    Fmt.weekdayShort(day.date),
                    style: text.labelSmall?.copyWith(color: AppColors.muted),
                  ),
                  Text(
                    '${dt.day}',
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    day.checkIn == null
                        ? _dayLabel(day)
                        : '${Fmt.time(day.checkIn)}  →  ${day.checkOut == null ? '…' : Fmt.time(day.checkOut)}',
                    style: text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (day.checkIn != null)
                    Text(
                      [
                        'Worked ${Fmt.duration(day.workedMinutes)}',
                        if (day.overtimeMinutes > 0)
                          'OT ${Fmt.duration(day.overtimeMinutes)}',
                      ].join('  ·  '),
                      style: text.labelSmall?.copyWith(color: AppColors.muted),
                    ),
                ],
              ),
            ),
            StatusChip(
              day.status,
              dense: true,
              label: day.status == 'leave' ? 'Leave' : null,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Admin: 7-day attendance trend (stacked bars)
// ---------------------------------------------------------------------------
class TrendChart extends StatelessWidget {
  const TrendChart({super.key, required this.points});

  final List<TrendPoint> points;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final maxTotal = points.fold<int>(
      1,
      (m, p) => math.max(m, p.present + p.absent + p.onLeave),
    );
    const barHeight = 120.0;
    return Column(
      children: [
        SizedBox(
          height: barHeight + 22,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, p) in points.indexed)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (!p.working && p.present == 0)
                        Text(
                          'Off',
                          style: text.labelSmall?.copyWith(
                            color: AppColors.muted,
                          ),
                        )
                      else
                        Text(
                          '${p.present}',
                          style: text.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      const SizedBox(height: 4),
                      SizedBox(
                            width: 22,
                            height:
                                barHeight *
                                (p.present + p.absent + p.onLeave) /
                                maxTotal,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: Column(
                                children: [
                                  if (p.absent > 0)
                                    Expanded(
                                      flex: p.absent,
                                      child: Container(
                                        color: AppColors.magenta,
                                      ),
                                    ),
                                  if (p.onLeave > 0)
                                    Expanded(
                                      flex: p.onLeave,
                                      child: Container(color: AppColors.blue),
                                    ),
                                  if (p.present > 0)
                                    Expanded(
                                      flex: p.present,
                                      child: Container(color: AppColors.green),
                                    ),
                                ],
                              ),
                            ),
                          )
                          .animate(delay: (i * 70).ms)
                          .scaleY(
                            begin: 0,
                            alignment: Alignment.bottomCenter,
                            duration: 600.ms,
                            curve: Curves.easeOutCubic,
                          ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final p in points)
              Expanded(
                child: Center(
                  child: Text(
                    Fmt.weekdayShort(p.date),
                    style: text.labelSmall?.copyWith(color: AppColors.muted),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Wrap(
          spacing: 14,
          children: [
            _Legend('Present', AppColors.green),
            _Legend('Leave', AppColors.blue),
            _Legend('Absent', AppColors.magenta),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Leave
// ---------------------------------------------------------------------------
class LeaveBalanceRow extends StatelessWidget {
  const LeaveBalanceRow({super.key, required this.balance});

  final LeaveBalance balance;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        for (final (i, type) in const ['annual', 'casual', 'sick'].indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: Panel(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              child: Column(
                children: [
                  SizedBox.square(
                    dimension: 58,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(
                            begin: 0,
                            end: (balance[type]?.entitled ?? 0) == 0
                                ? 0
                                : balance[type]!.remaining /
                                      balance[type]!.entitled,
                          ),
                          duration: const Duration(milliseconds: 900),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, _) => CircularProgressIndicator(
                            value: v,
                            strokeWidth: 6,
                            strokeCap: StrokeCap.round,
                            color: LeaveTypes.color(type),
                            backgroundColor: LeaveTypes.color(
                              type,
                            ).withValues(alpha: 0.12),
                          ),
                        ),
                        Text(
                          '${balance[type]?.remaining ?? 0}',
                          style: text.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    LeaveTypes.label(type),
                    style: text.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'of ${balance[type]?.entitled ?? 0} days left',
                    style: text.labelSmall?.copyWith(color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class LeaveCard extends StatelessWidget {
  const LeaveCard({
    super.key,
    required this.leave,
    this.showEmployee = false,
    this.actions,
  });

  final LeaveRequest leave;
  final bool showEmployee;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final color = LeaveTypes.color(leave.type);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (showEmployee)
                Avatar(
                  _initials(leave.employeeName),
                  size: 42,
                  seed: leave.userId,
                  userId: leave.userId,
                )
              else
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    LeaveTypes.icon(leave.type),
                    color: color,
                    size: 21,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      showEmployee
                          ? leave.employeeName
                          : '${LeaveTypes.label(leave.type)} leave',
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      showEmployee
                          ? [
                              leave.employeeCode,
                              leave.department,
                            ].whereType<String>().join(' · ')
                          : 'Requested ${Fmt.ago(leave.createdAt)}',
                      style: text.labelSmall?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              StatusChip(leave.status, dense: true),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.field,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(AppIcons.date, size: 18, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    Fmt.range(leave.startDate, leave.endDate),
                    style: text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '${leave.days} day${leave.days == 1 ? '' : 's'}',
                  style: text.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (showEmployee) ...[
            const SizedBox(height: 10),
            Text(
              '${LeaveTypes.label(leave.type)} leave · ${Fmt.ago(leave.createdAt)}',
              style: text.labelMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            leave.reason,
            style: text.bodyMedium?.copyWith(color: AppColors.body),
          ),
          if (leave.reviewNote != null || leave.reviewerName != null) ...[
            const SizedBox(height: 8),
            Text(
              [
                if (leave.reviewerName != null)
                  'Reviewed by ${leave.reviewerName}',
                if (leave.reviewNote != null) '“${leave.reviewNote}”',
              ].join(' — '),
              style: text.labelMedium?.copyWith(
                color: AppColors.muted,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          if (actions != null) ...[const SizedBox(height: 12), actions!],
        ],
      ),
    );
  }
}

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  return parts.take(2).map((p) => p[0].toUpperCase()).join();
}

// ---------------------------------------------------------------------------
// Announcements & payslips
// ---------------------------------------------------------------------------
class AnnouncementTile extends StatelessWidget {
  const AnnouncementTile({super.key, required this.item, this.onDelete});

  final Announcement item;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Panel(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.amber, AppColors.orange],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              AppIcons.announcement,
              color: Colors.white,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  item.body,
                  style: text.bodyMedium?.copyWith(
                    color: AppColors.body,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${item.authorName} · ${Fmt.ago(item.createdAt)}',
                  style: text.labelSmall?.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Delete',
              onPressed: onDelete,
              icon: const Icon(AppIcons.delete, color: AppColors.muted),
            ),
        ],
      ),
    );
  }
}

class PayslipTile extends StatelessWidget {
  const PayslipTile({
    super.key,
    required this.payslip,
    required this.onTap,
    this.showEmployee = false,
  });

  final Payslip payslip;
  final VoidCallback onTap;
  final bool showEmployee;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = payslip;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          if (showEmployee)
            Avatar(
              _initials(p.employeeName),
              size: 44,
              seed: p.userId,
              userId: p.userId,
            )
          else
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: AppColors.wordmarkGradient,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                AppIcons.payslip,
                color: Colors.white,
                size: 22,
              ),
            ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  showEmployee ? p.employeeName : Fmt.month(p.month),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  showEmployee
                      ? [
                          '${p.input('presentDays') + p.input('leaveDays') - p.input('unpaidLeaveDays')}/${p.input('workingDays')} days paid',
                          if (p.input('unpaidDays') > 0)
                            '${p.input('unpaidDays')} unpaid',
                          if (p.input('overtimeMinutes') > 0)
                            'OT ${Fmt.duration(p.input('overtimeMinutes'))}',
                        ].join(' · ')
                      : p.publishedAt == null
                      ? 'Draft'
                      : 'Published ${Fmt.ago(p.publishedAt!)}',
                  style: text.labelSmall?.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Fmt.money(p.netPay, p.currency),
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                'Net pay',
                style: text.labelSmall?.copyWith(color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(width: 4),
          const Icon(AppIcons.chevronRight, color: AppColors.muted),
        ],
      ),
    );
  }
}
