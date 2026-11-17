import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/hr_api.dart';
import '../../widgets/hr_widgets.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';

class MyAttendanceTab extends StatefulWidget {
  const MyAttendanceTab({super.key});

  @override
  State<MyAttendanceTab> createState() => _MyAttendanceTabState();
}

class _MyAttendanceTabState extends State<MyAttendanceTab> {
  String _month = Fmt.ym(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final api = context.read<HrApi>();
    final header = BrandHeader(
      title: 'My attendance',
      subtitle: 'Every check-in, absence and leave',
      actions: const [LiveBadge()],
      bottom: PeriodSwitcher(
        label: Fmt.month(_month),
        onPrev: () => setState(() => _month = Fmt.shiftMonth(_month, -1)),
        onNext: () => setState(() => _month = Fmt.shiftMonth(_month, 1)),
      ),
    );

    return LiveLoader<MonthAttendance>(
      key: ValueKey(_month),
      load: () => api.myAttendance(_month),
      topics: const {'attendance', 'leave', 'holiday', 'settings'},
      header: header,
      builder: (context, m, _) => ListView(
        padding: EdgeInsets.zero,
        children: [
          header,
          PageBody(
            children: [
              const SizedBox(height: 16),
              AttendanceSummaryPanel(summary: m.summary),
              const SectionTitle('Calendar'),
              Panel(
                child: AttendanceCalendar(
                  days: m.days,
                  today: m.today,
                  onDayTap: (d) => showDayDetails(context, d),
                ),
              ),
              const SectionTitle('Day by day'),
              ..._dayList(context, m),
            ],
          ).animate().fadeIn(duration: 300.ms),
        ],
      ),
    );
  }

  List<Widget> _dayList(BuildContext context, MonthAttendance m) {
    final days = m.days
        .where(
          (d) =>
              d.date.compareTo(m.today) <= 0 &&
              !const ['weekend', 'upcoming', 'not_employed'].contains(d.status),
        )
        .toList()
        .reversed
        .toList();
    if (days.isEmpty) {
      return [
        const Panel(
          child: EmptyState(
            icon: AppIcons.dateCheck,
            title: 'Nothing recorded yet',
          ),
        ),
      ];
    }
    return [
      Panel(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          children: [
            for (final (i, d) in days.indexed) ...[
              if (i > 0) const Divider(height: 1, color: AppColors.line),
              AttendanceDayTile(
                day: d,
                onTap: () => showDayDetails(context, d),
              ),
            ],
          ],
        ),
      ),
    ];
  }
}

/// Attendance rate ring + key numbers for a month.
class AttendanceSummaryPanel extends StatelessWidget {
  const AttendanceSummaryPanel({super.key, required this.summary});

  final AttendanceSummary summary;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final s = summary;
    Widget stat(String label, String value, Color color) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: text.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          Text(label, style: text.labelSmall?.copyWith(color: AppColors.muted)),
        ],
      ),
    );

    return Panel(
      child: Column(
        children: [
          Row(
            children: [
              SizedBox.square(
                dimension: 92,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: s.attendanceRate),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, _) => CircularProgressIndicator(
                          value: v,
                          strokeWidth: 9,
                          strokeCap: StrokeCap.round,
                          color: AppColors.green,
                          backgroundColor: AppColors.magenta.withValues(
                            alpha: 0.15,
                          ),
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(s.attendanceRate * 100).round()}%',
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'attendance',
                          style: text.labelSmall?.copyWith(
                            color: AppColors.muted,
                            fontSize: 9.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AmountRow(
                      'Working days so far',
                      '${s.workingDaysSoFar} of ${s.workingDays}',
                    ),
                    AmountRow('Hours worked', Fmt.duration(s.workedMinutes)),
                    AmountRow(
                      'Overtime',
                      Fmt.duration(s.overtimeMinutes),
                      color: AppColors.blue,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 28, color: AppColors.line),
          Row(
            children: [
              stat('Present', '${s.present}', AppColors.greenDark),
              stat('Late', '${s.late}', AppColors.amberDark),
              stat('Absent', '${s.absent}', AppColors.magenta),
              stat('Leave', '${s.leave}', AppColors.blue),
            ],
          ),
        ],
      ),
    );
  }
}
