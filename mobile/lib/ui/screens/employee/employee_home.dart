import '../../../core/theme/app_icons.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/hr_api.dart';
import '../../../state/auth_controller.dart';
import '../../widgets/buttons.dart';
import '../../notifications/notifications_screen.dart';
import '../../widgets/hr_widgets.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';
import '../common/announcements_screen.dart';
import '../common/payslip_detail_screen.dart';
import '../../letters/letters_screen.dart';
import 'employee_shell.dart';
import 'online_work_screen.dart';

String greeting() {
  final h = DateTime.now().hour;
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  return 'Good evening';
}

class EmployeeHomeTab extends StatelessWidget {
  const EmployeeHomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.read<HrApi>();
    final user = context.watch<AuthController>().user;
    if (user == null) return const SizedBox.shrink();

    return LiveLoader<EmployeeDashboard>(
      load: api.myDashboard,
      topics: const {
        'attendance',
        'leave',
        'payslip',
        'announcement',
        'settings',
        'holiday',
        'employee',
        'meeting_attendance',
        'meeting_absence',
        'work_log',
        'meeting_schedule',
      },
      header: _header(context, user, null),
      builder: (context, d, reload) => ListView(
        padding: EdgeInsets.zero,
        children: [
          _header(context, user, TodayCard(today: d.today, onChanged: reload)),
          PageBody(
            children: [
              const SizedBox(height: 20),
              _QuickLinks(
                links: [
                  _QuickLink(
                    AppIcons.leave,
                    'Request\nleave',
                    AppColors.cyan,
                    () => EmployeeShell.goTo(context, EmployeeShell.leave),
                  ),
                  _QuickLink(
                    AppIcons.calendar,
                    'My\nattendance',
                    AppColors.green,
                    () => EmployeeShell.goTo(context, EmployeeShell.attendance),
                  ),
                  if (!user.isIntern)
                    _QuickLink(
                      AppIcons.payslip,
                      'My\npayslips',
                      AppColors.magenta,
                      () => EmployeeShell.goTo(context, EmployeeShell.payslips),
                    ),
                  _QuickLink(
                    AppIcons.note,
                    'My\nletters',
                    AppColors.blue,
                    () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const MyLettersScreen(),
                      ),
                    ),
                  ),
                  if (user.isIntern)
                    _QuickLink(
                      AppIcons.video,
                      'Remote\nwork',
                      AppColors.orange,
                      () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const OnlineWorkScreen(),
                        ),
                      ),
                    ),
                ],
              ),
              if (user.isIntern && user.internshipEnd != null) ...[
                const SectionTitle('My internship'),
                _InternshipCard(
                  start: user.joinDate!,
                  end: user.internshipEnd!,
                ),
              ],
              SectionTitle(
                'This month',
                trailing: Text(
                  Fmt.month(d.month),
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12.5,
                  ),
                ),
              ),
              _MonthStats(summary: d.summary),
              SectionTitle(
                'Leave balance',
                trailing: TextButton(
                  onPressed: () =>
                      EmployeeShell.goTo(context, EmployeeShell.leave),
                  child: const Text('Request leave'),
                ),
              ),
              LeaveBalanceRow(balance: d.leaveBalance),
              if (!user.isIntern) const SectionTitle('Latest payslip'),
              if (user.isIntern)
                const SizedBox.shrink()
              else if (d.latestPayslip == null)
                const Panel(
                  child: EmptyState(
                    icon: AppIcons.payslip,
                    title: 'No payslips yet',
                    message:
                        'Your payslip appears here as soon as HR publishes payroll.',
                  ),
                )
              else
                _PayslipHighlight(payslip: d.latestPayslip!),
              SectionTitle(
                'Announcements',
                trailing: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AnnouncementsScreen(),
                    ),
                  ),
                  child: const Text('See all'),
                ),
              ),
              if (d.announcements.isEmpty)
                const Panel(
                  child: EmptyState(
                    icon: AppIcons.announcement,
                    title: 'No announcements',
                  ),
                )
              else
                for (final a in d.announcements) ...[
                  AnnouncementTile(item: a),
                  const SizedBox(height: 12),
                ],
            ].animate(interval: 40.ms).fadeIn(duration: 350.ms).slideY(begin: 0.06),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, AppUser user, Widget? today) =>
      BrandHeader(
        subtitle: greeting(),
        title: user.fullName,
        actions: const [NotificationBell()],
        bottom: today,
      );
}

/// Live clock + one-tap check-in / check-out.
class TodayCard extends StatefulWidget {
  const TodayCard({super.key, required this.today, required this.onChanged});

  final TodayStatus today;
  final Future<void> Function() onChanged;

  @override
  State<TodayCard> createState() => _TodayCardState();
}

class _TodayCardState extends State<TodayCard> {
  late final Timer _tick;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  int? _liveWorked(AttendanceDay d) {
    if (d.checkIn == null) return null;
    if (d.workedMinutes != null) return d.workedMinutes;
    final p = d.checkIn!.split(':').map(int.parse).toList();
    final now = DateTime.now();
    final mins = now
        .difference(DateTime(now.year, now.month, now.day, p[0], p[1]))
        .inMinutes;
    return mins < 0 ? null : mins;
  }

  Future<void> _act({required bool checkIn}) async {
    if (!checkIn) {
      final ok = await confirmAction(
        context,
        title: 'Check out now?',
        message:
            "You won't be able to check in again today. If you check out by mistake, HR can correct it.",
        confirmLabel: 'Check out',
      );
      if (!ok) return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    final api = context.read<HrApi>();
    try {
      final t = checkIn ? await api.checkIn() : await api.checkOut();
      if (!mounted) return;
      showSnack(
        context,
        checkIn
            ? 'Checked in at ${Fmt.time(t.day.checkIn)}${t.day.status == 'late' ? ' (late)' : ''}'
            : 'Checked out · worked ${Fmt.duration(t.day.workedMinutes)}',
      );
      await widget.onChanged();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final d = widget.today.day;
    final now = DateTime.now();
    final canCheckIn =
        d.checkIn == null &&
        !const ['leave', 'not_employed'].contains(d.status);
    final canCheckOut = d.checkIn != null && d.checkOut == null;

    final String hint = switch (d.status) {
      'weekend' => "It's the weekend — check in only if you're working today.",
      'holiday' =>
        '${d.holidayName ?? 'Holiday'} — check in only if you are working.',
      'leave' => 'You are on leave today. Enjoy your time off.',
      'not_employed' => 'Your employment starts soon.',
      _ =>
        'Office hours ${Fmt.time(widget.today.workStart)} – ${Fmt.time(widget.today.workEnd)}',
    };

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.blueDeep.withValues(alpha: 0.25),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        text: DateFormat('h:mm').format(now),
                        style: text.displaySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1,
                          color: AppColors.ink,
                        ),
                        children: [
                          TextSpan(
                            text:
                                ':${DateFormat('ss').format(now)} ${DateFormat('a').format(now)}',
                            style: text.titleSmall?.copyWith(
                              color: AppColors.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      Fmt.date(d.date),
                      style: text.bodySmall?.copyWith(color: AppColors.body),
                    ),
                  ],
                ),
              ),
              StatusChip(
                d.status,
                label: d.status == 'holiday' ? d.holidayName : null,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _TimeBox(
                label: 'In',
                value: Fmt.time(d.checkIn),
                icon: AppIcons.signIn,
                color: AppColors.green,
              ),
              const SizedBox(width: 10),
              _TimeBox(
                label: 'Out',
                value: Fmt.time(d.checkOut),
                icon: AppIcons.signOut,
                color: AppColors.orange,
              ),
              const SizedBox(width: 10),
              _TimeBox(
                label: 'Worked',
                value: Fmt.duration(_liveWorked(d)),
                icon: AppIcons.worked,
                color: AppColors.blue,
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (canCheckIn)
            GradientButton(
              label: 'Check in',
              icon: AppIcons.checkIn,
              loading: _busy,
              onPressed: () => _act(checkIn: true),
            )
          else if (canCheckOut)
            GradientButton(
              label: 'Check out',
              icon: AppIcons.signOut,
              loading: _busy,
              gradient: const LinearGradient(
                colors: [AppColors.orange, AppColors.magenta],
              ),
              glowColor: AppColors.magenta,
              onPressed: () => _act(checkIn: false),
            )
          else
            Container(
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: (d.checkOut != null ? AppColors.green : AppColors.blue)
                    .withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                d.checkOut != null ? 'Done for today. Great work!' : hint,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: d.checkOut != null
                      ? AppColors.greenDark
                      : AppColors.blue,
                ),
              ),
            ),
          if (canCheckIn || canCheckOut) ...[
            const SizedBox(height: 10),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: text.labelSmall?.copyWith(color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.field,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelSmall?.copyWith(color: AppColors.muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthStats extends StatelessWidget {
  const _MonthStats({required this.summary});

  final AttendanceSummary summary;

  @override
  Widget build(BuildContext context) {
    void open() => EmployeeShell.goTo(context, EmployeeShell.attendance);
    return TileGrid(
      children: [
        StatTile(
          label: 'Days present',
          value: '${summary.present}',
          color: AppColors.green,
          icon: AppIcons.success,
          onTap: open,
        ),
        StatTile(
          label: 'Late arrivals',
          value: '${summary.late}',
          color: AppColors.amber,
          icon: AppIcons.time,
          onTap: open,
        ),
        StatTile(
          label: 'Absent days',
          value: '${summary.absent}',
          color: AppColors.magenta,
          icon: AppIcons.absent,
          onTap: open,
        ),
        StatTile(
          label: 'Overtime',
          value: Fmt.duration(summary.overtimeMinutes),
          color: AppColors.blue,
          icon: AppIcons.overtime,
          onTap: open,
        ),
      ],
    );
  }
}

class _PayslipHighlight extends StatelessWidget {
  const _PayslipHighlight({required this.payslip});

  final Payslip payslip;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.blue, AppColors.green],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.green.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PayslipDetailScreen(payslip: payslip),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Fmt.month(payslip.month),
                        style: text.bodyMedium?.copyWith(color: Colors.white70),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        Fmt.money(payslip.netPay, payslip.currency),
                        style: text.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Net pay',
                        style: text.labelSmall?.copyWith(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    children: [
                      Text(
                        'View',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(AppIcons.forward, color: Colors.white, size: 18),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickLink {
  const _QuickLink(this.icon, this.label, this.color, this.onTap);

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
}

/// One row of shortcuts to the places employees go most.
class _QuickLinks extends StatelessWidget {
  const _QuickLinks({required this.links});

  final List<_QuickLink> links;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
    child: Row(
      children: [
        for (final l in links)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: l.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: l.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(l.icon, color: l.color, size: 24),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l.label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Internship timeline: start, end and how much is left (interns are unpaid,
/// 6 months).
class _InternshipCard extends StatelessWidget {
  const _InternshipCard({required this.start, required this.end});

  final String start;
  final String end;

  @override
  Widget build(BuildContext context) {
    final s = DateTime.parse(start);
    final e = DateTime.parse(end);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final total = e.difference(s).inDays + 1;
    final done = (today.difference(s).inDays + 1).clamp(0, total);
    final left = e.difference(today).inDays;
    final progress = total <= 0 ? 1.0 : done / total;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.amber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(AppIcons.badge, color: AppColors.amberDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      left >= 0
                          ? '$left day${left == 1 ? '' : 's'} left'
                          : 'Internship completed',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const Text(
                      '6-month unpaid internship',
                      style: TextStyle(color: AppColors.body, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 8,
                color: AppColors.amber,
                backgroundColor: AppColors.field,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                Fmt.date(start),
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const Spacer(),
              Text(
                Fmt.date(end),
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
