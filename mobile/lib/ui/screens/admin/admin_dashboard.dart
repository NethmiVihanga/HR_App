import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/hr_api.dart';
import '../../../state/auth_controller.dart';
import '../../notifications/notifications_screen.dart';
import '../../widgets/hr_widgets.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';
import '../common/announcements_screen.dart';
import '../employee/employee_home.dart' show greeting;
import 'admin_online_work.dart';
import 'admin_shell.dart';
import 'employee_form.dart';

/// The admin's overview, top to bottom in order of urgency:
/// today at a glance → quick actions → what needs attention → payroll →
/// team today → trend → live check-ins → teams → announcements.
class AdminDashboardTab extends StatelessWidget {
  const AdminDashboardTab({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.read<HrApi>();
    final name = context.watch<AuthController>().user?.firstName ?? '';

    BrandHeader header(AdminDashboard? d) => BrandHeader(
      subtitle: '${greeting()}, $name',
      title: 'Dashboard',
      actions: const [NotificationBell()],
      bottom: d == null ? null : _TodayHero(d: d),
    );

    void push(Widget page) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));

    return LiveLoader<AdminDashboard>(
      load: api.adminDashboard,
      topics: const {
        'attendance',
        'leave',
        'employee',
        'payroll',
        'announcement',
        'holiday',
        'settings',
        'meeting_attendance',
        'meeting_absence',
        'work_log',
        'meeting_schedule',
      },
      header: header(null),
      builder: (context, d, _) => ListView(
        padding: EdgeInsets.zero,
        children: [
          header(d),
          PageBody(
            children: [
              const SizedBox(height: 20),
              _QuickActions(
                actions: [
                  _QuickAction(
                    AppIcons.addPerson,
                    'Add\nemployee',
                    AppColors.blue,
                    () => push(const EmployeeFormScreen()),
                  ),
                  _QuickAction(
                    AppIcons.attendance,
                    'Mark\nattendance',
                    AppColors.green,
                    () => AdminShell.goTo(context, AdminShell.attendance),
                  ),
                  _QuickAction(
                    AppIcons.calculate,
                    'Run\npayroll',
                    AppColors.magenta,
                    () => AdminShell.goTo(context, AdminShell.payroll),
                  ),
                  _QuickAction(
                    AppIcons.announcement,
                    'Post\nnews',
                    AppColors.orange,
                    () => push(const AnnouncementsScreen()),
                  ),
                ],
              ),
              const SectionTitle('Needs your attention'),
              _Attention(
                items: [
                  if (d.pendingLeaves > 0)
                    _AttentionItem(
                      icon: AppIcons.leave,
                      color: AppColors.amber,
                      title:
                          '${d.pendingLeaves} leave request${d.pendingLeaves == 1 ? '' : 's'}',
                      subtitle: 'Waiting for your decision',
                      onTap: () => AdminShell.goTo(context, AdminShell.leave),
                    ),
                  if (d.remoteWorkPending > 0)
                    _AttentionItem(
                      icon: AppIcons.video,
                      color: AppColors.orange,
                      title:
                          '${d.remoteWorkPending} remote work item${d.remoteWorkPending == 1 ? '' : 's'}',
                      subtitle: 'Check-ins and work logs to verify',
                      onTap: () => push(const AdminOnlineWorkScreen()),
                    ),
                  if (d.internshipsEnding > 0)
                    _AttentionItem(
                      icon: AppIcons.badge,
                      color: AppColors.amber,
                      title:
                          '${d.internshipsEnding} internship${d.internshipsEnding == 1 ? '' : 's'} ending soon',
                      subtitle:
                          'Ends within 30 days - make permanent or deactivate',
                      onTap: () => AdminShell.goTo(
                        context,
                        AdminShell.employees,
                        employeeStatus: 'active',
                      ),
                    ),
                  if (d.payrollStatus != 'published')
                    _AttentionItem(
                      icon: AppIcons.payroll,
                      color: AppColors.magenta,
                      title: d.payrollStatus == 'none'
                          ? 'Payroll not generated yet'
                          : 'Payroll is still a draft',
                      subtitle: d.payrollStatus == 'none'
                          ? '${Fmt.month(d.payrollMonth)} - generate from attendance'
                          : '${Fmt.month(d.payrollMonth)} - review and publish',
                      onTap: () => AdminShell.goTo(context, AdminShell.payroll),
                    ),
                ],
              ),
              SectionTitle('Payroll - ${Fmt.month(d.payrollMonth)}'),
              _PayrollCard(
                d: d,
                onTap: () => AdminShell.goTo(context, AdminShell.payroll),
              ),
              const SectionTitle('Team today'),
              TileGrid(
                children: [
                  StatTile(
                    label: 'Employees',
                    value: '${d.employees}',
                    color: AppColors.blue,
                    icon: AppIcons.people,
                    onTap: () => AdminShell.goTo(
                      context,
                      AdminShell.employees,
                      employeeStatus: 'active',
                    ),
                  ),
                  StatTile(
                    label: 'Present',
                    value: '${d.counts.present}',
                    caption: d.counts.late > 0 ? '${d.counts.late} late' : null,
                    color: AppColors.green,
                    icon: AppIcons.approvals,
                    onTap: () =>
                        AdminShell.goTo(context, AdminShell.attendance),
                  ),
                  StatTile(
                    label: d.lateCutoffPassed ? 'Not in today' : 'Not in yet',
                    value: '${d.counts.absent + d.counts.notCheckedIn}',
                    caption: d.counts.absent > 0
                        ? '${d.counts.absent} absent'
                        : null,
                    color: AppColors.magenta,
                    icon: AppIcons.personOff,
                    onTap: () =>
                        AdminShell.goTo(context, AdminShell.attendance),
                  ),
                  StatTile(
                    label: 'On leave',
                    value: '${d.counts.onLeave}',
                    color: AppColors.cyan,
                    icon: AppIcons.leave,
                    onTap: () => AdminShell.goTo(context, AdminShell.leave),
                  ),
                ],
              ),
              const SectionTitle('Attendance - last 7 days'),
              Panel(child: TrendChart(points: d.trend)),
              const SectionTitle(
                'Live check-ins',
                trailing: LiveBadge(onDark: false),
              ),
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                child: d.recentCheckIns.isEmpty
                    ? const EmptyState(
                        icon: AppIcons.signIn,
                        title: 'No check-ins yet today',
                        message:
                            'They appear here the moment someone checks in.',
                      )
                    : Column(
                        children: [
                          for (final r in d.recentCheckIns)
                            ListTile(
                              leading: Avatar(
                                r.employee.initials,
                                size: 40,
                                seed: r.employee.id,
                                userId: r.employee.id,
                              ),
                              title: Text(
                                r.employee.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                r.day.checkOut == null
                                    ? 'In at ${Fmt.time(r.day.checkIn)}'
                                    : '${Fmt.time(r.day.checkIn)} - ${Fmt.time(r.day.checkOut)}',
                                style: const TextStyle(
                                  color: AppColors.body,
                                  fontSize: 12.5,
                                ),
                              ),
                              trailing: StatusChip(r.day.status, dense: true),
                            ),
                        ],
                      ),
              ),
              if (d.departments.isNotEmpty) ...[
                const SectionTitle('Teams'),
                Panel(child: _Departments(items: d.departments)),
              ],
              SectionTitle(
                'Announcements',
                trailing: TextButton(
                  onPressed: () => push(const AnnouncementsScreen()),
                  child: const Text('Manage'),
                ),
              ),
              if (d.announcements.isEmpty)
                const Panel(
                  child: EmptyState(
                    icon: AppIcons.announcement,
                    title: 'Nothing posted yet',
                  ),
                )
              else
                for (final a in d.announcements.take(2)) ...[
                  AnnouncementTile(item: a),
                  const SizedBox(height: 12),
                ],
            ].animate(interval: 30.ms).fadeIn(duration: 300.ms).slideY(begin: 0.04),
          ),
        ],
      ),
    );
  }
}

/// Today at a glance, on the header: attendance ring + the three numbers
/// that matter.
class _TodayHero extends StatelessWidget {
  const _TodayHero({required this.d});

  final AdminDashboard d;

  Widget _ring(double rate, TextTheme text) => SizedBox.square(
    dimension: 78,
    child: Stack(
      alignment: Alignment.center,
      children: [
        SizedBox.expand(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: rate),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => CircularProgressIndicator(
              value: v,
              strokeWidth: 8,
              strokeCap: StrokeCap.round,
              color: AppColors.lime,
              backgroundColor: Colors.white.withValues(alpha: 0.16),
            ),
          ),
        ),
        Text(
          '${(rate * 100).round()}%',
          style: text.titleMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final total = d.counts.total;
    final rate = total == 0 ? 0.0 : d.counts.present / total;

    Widget figure(String label, int value, Color color) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '$value',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Semantics(
                container: true,
                label: 'Attendance today',
                value: '${(rate * 100).round()}% checked in',
                child: ExcludeSemantics(child: _ring(rate, text)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      !d.working
                          ? (d.holidayName ?? 'Weekend')
                          : '${Fmt.dateShort(d.today)}  ·  ${Fmt.time(d.time)}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${d.counts.present} of $total checked in',
                      style: text.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      d.working
                          ? 'Attendance today'
                          : 'No work scheduled today',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              figure('Late', d.counts.late, AppColors.amber),
              const SizedBox(width: 8),
              figure(
                d.lateCutoffPassed ? 'Not in' : 'Not in yet',
                d.counts.absent + d.counts.notCheckedIn,
                AppColors.magenta,
              ),
              const SizedBox(width: 8),
              figure('On leave', d.counts.onLeave, AppColors.cyan),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickAction {
  const _QuickAction(this.icon, this.label, this.color, this.onTap);

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.actions});

  final List<_QuickAction> actions;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Row(
        children: [
          for (final a in actions)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: a.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: a.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(a.icon, color: a.color, size: 24),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        a.label,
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
}

class _AttentionItem {
  const _AttentionItem({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

class _Attention extends StatelessWidget {
  const _Attention({required this.items});

  final List<_AttentionItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Panel(
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.green.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(AppIcons.success, color: AppColors.greenDark),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'All caught up',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  Text(
                    'No requests are waiting for you.',
                    style: TextStyle(color: AppColors.body, fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          for (final (i, item) in items.indexed) ...[
            if (i > 0)
              const Divider(height: 1, indent: 72, color: AppColors.line),
            InkWell(
              onTap: item.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: item.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(item.icon, color: item.color, size: 21),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                          Text(
                            item.subtitle,
                            style: const TextStyle(
                              color: AppColors.body,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(AppIcons.chevronRight, color: AppColors.muted),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// This month's payroll on a dark card: net pay, cost to company, status.
class _PayrollCard extends StatelessWidget {
  const _PayrollCard({required this.d, required this.onTap});

  final AdminDashboard d;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = d.payrollTotals;
    final notRun = d.payrollStatus == 'none';
    final cost = t.earnings + t.employerEpf + t.employerEtf;

    Widget figure(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white60, fontSize: 11.5),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.navy, Color(0xFF16466F)],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.25),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              const Positioned(
                right: -50,
                top: -60,
                child: SoftGlow(
                  size: 200,
                  color: AppColors.magenta,
                  opacity: 0.28,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            AppIcons.payroll,
                            color: Colors.white,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Total net pay',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        _StatusPill(status: d.payrollStatus),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      notRun ? 'Not run yet' : Fmt.money(t.netPay, d.currency),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                      ),
                    ),
                    Text(
                      notRun
                          ? 'Generate payslips from this month\'s attendance'
                          : '${t.count} payslip${t.count == 1 ? '' : 's'} from attendance and salaries',
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 12.5,
                      ),
                    ),
                    if (!notRun) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          figure(
                            'Gross earnings',
                            Fmt.moneyCompact(t.earnings, d.currency),
                          ),
                          figure(
                            'Deductions',
                            Fmt.moneyCompact(t.deductions, d.currency),
                          ),
                          figure(
                            'Cost to company',
                            Fmt.moneyCompact(cost, d.currency),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'published' => ('Published', AppColors.lime),
      'draft' => ('Draft', AppColors.amber),
      _ => ('Not run', Colors.white70),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _Departments extends StatelessWidget {
  const _Departments({required this.items});

  final List<(String, int)> items;

  static const _colors = [
    AppColors.blue,
    AppColors.green,
    AppColors.magenta,
    AppColors.orange,
    AppColors.cyan,
    AppColors.amber,
  ];

  @override
  Widget build(BuildContext context) {
    final max = items.fold<int>(1, (m, e) => e.$2 > m ? e.$2 : m);
    return Column(
      children: [
        for (final (i, (name, count)) in items.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      '$count',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: count / max),
                    duration: const Duration(milliseconds: 800),
                    builder: (_, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 8,
                      color: _colors[i % _colors.length],
                      backgroundColor: AppColors.field,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
