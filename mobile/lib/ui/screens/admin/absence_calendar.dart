import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/hr_api.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';
import '../../widgets/month_grid.dart';

/// HR's month view of attendance: each day shows how many people were
/// absent. Tapping a day returns it so the attendance board can open it.
class AbsenceCalendarScreen extends StatefulWidget {
  const AbsenceCalendarScreen({super.key, required this.initialDate});

  final String initialDate;

  @override
  State<AbsenceCalendarScreen> createState() => _AbsenceCalendarScreenState();
}

class _AbsenceCalendarScreenState extends State<AbsenceCalendarScreen> {
  late DateTime _month = DateTime.parse(widget.initialDate);
  final _thisMonth = DateTime(DateTime.now().year, DateTime.now().month);

  void _shift(int m) =>
      setState(() => _month = DateTime(_month.year, _month.month + m));

  @override
  Widget build(BuildContext context) {
    final ym = Fmt.ym(_month);
    final header = BrandHeader(
      title: 'Absence calendar',
      subtitle: 'Tap a day to see who was in',
      showBack: true,
      bottom: PeriodSwitcher(
        label: Fmt.month(ym),
        onPrev: () => _shift(-1),
        onNext: DateTime(_month.year, _month.month).isBefore(_thisMonth)
            ? () => _shift(1)
            : null,
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: LiveLoader<List<TrendPoint>>(
        key: ValueKey(ym),
        load: () => context.read<HrApi>().attendanceMonth(ym),
        topics: const {'attendance', 'leave', 'holiday', 'employee'},
        header: header,
        builder: (context, days, _) {
          final byDate = {for (final d in days) d.date: d};
          final workDays = days.where((d) => d.working).toList();
          final absences = workDays.fold<int>(0, (s, d) => s + d.absent);
          final today = Fmt.ymd(DateTime.now());
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              header,
              PageBody(
                children: [
                  const SizedBox(height: 16),
                  TileGrid(
                    children: [
                      StatTile(
                        label: 'Absences this month',
                        value: '$absences',
                        color: AppColors.magenta,
                        icon: AppIcons.absent,
                      ),
                      StatTile(
                        label: 'Working days so far',
                        value: '${workDays.length}',
                        color: AppColors.blue,
                        icon: AppIcons.calendar,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Panel(
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
                    child: Column(
                      children: [
                        MonthGrid(
                          month: _month,
                          onTap: (d) {
                            final key = Fmt.ymd(d);
                            if (key.compareTo(today) > 0) return;
                            Navigator.of(context).pop(key);
                          },
                          semanticsLabel: (d) {
                            final p = byDate[Fmt.ymd(d)];
                            if (p == null) return Fmt.date(Fmt.ymd(d));
                            if (!p.working) {
                              return '${Fmt.date(p.date)}, day off';
                            }
                            return '${Fmt.date(p.date)}, ${p.absent} absent, ${p.present} present, ${p.onLeave} on leave';
                          },
                          cell: (d) => _Cell(
                            day: d.day,
                            point: byDate[Fmt.ymd(d)],
                            today: Fmt.ymd(d) == today,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Wrap(
                          spacing: 14,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            _Key(AppColors.magenta, 'People absent'),
                            _Key(AppColors.green, 'Everyone in'),
                            _Key(AppColors.muted, 'Day off'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ].animate(interval: 30.ms).fadeIn(duration: 250.ms),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.day, required this.point, required this.today});

  final int day;
  final TrendPoint? point;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final p = point;
    final off = p != null && !p.working;
    final absent = p?.absent ?? 0;
    final Color bg = p == null
        ? Colors.transparent
        : off
        ? AppColors.field
        : absent > 0
        ? AppColors.magenta.withValues(alpha: 0.12)
        : AppColors.green.withValues(alpha: 0.12);
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: today ? Border.all(color: AppColors.blue, width: 2) : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$day',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: p == null || off ? AppColors.muted : AppColors.ink,
            ),
          ),
          if (p != null && !off)
            Text(
              absent > 0 ? '$absent' : '-',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: absent > 0 ? AppColors.magenta : AppColors.greenDark,
              ),
            ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key(this.color, this.label);

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(color: AppColors.body, fontSize: 12)),
    ],
  );
}
