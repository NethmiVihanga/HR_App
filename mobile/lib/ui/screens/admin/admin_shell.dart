import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../chat/chat_screen.dart';
import '../../letters/letters_screen.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/kit.dart';
import '../common/announcements_screen.dart';
import '../common/directory_screen.dart';
import '../common/holidays_screen.dart';
import '../common/profile_screen.dart';
import 'admin_attendance.dart';
import 'admin_dashboard.dart';
import 'admin_leave.dart';
import 'admin_online_work.dart';
import 'admin_payroll.dart';
import 'employees_tab.dart';
import 'settings_screen.dart';

/// Admin home: Dashboard, People and Payroll at the bottom; everything else
/// in the side menu (opened from the menu button in each header).
class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  /// Bottom-bar tabs first, then sections reached from the side menu.
  static const dashboard = 0,
      employees = 1,
      payroll = 2,
      attendance = 3,
      leave = 4;

  /// Switch section from anywhere inside the shell; optionally pre-filter
  /// the employee list.
  static void goTo(BuildContext context, int tab, {String? employeeStatus}) =>
      context.findAncestorStateOfType<_AdminShellState>()?._select(
        tab,
        employeeStatus: employeeStatus,
      );

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  final _scaffold = GlobalKey<ScaffoldState>();
  int _index = 0;
  final _employeeFilter = ValueNotifier<String?>(null);

  void _select(int i, {String? employeeStatus}) {
    if (i == AdminShell.employees && employeeStatus != null) {
      _employeeFilter.value = employeeStatus;
    }
    setState(() => _index = i);
  }

  void _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  DrawerEntry _section(int i, IconData icon, String label, Color color) =>
      DrawerEntry(
        icon: icon,
        label: label,
        color: color,
        selected: _index == i,
        onTap: () => _select(i),
      );

  @override
  void dispose() {
    _employeeFilter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        key: _scaffold,
        backgroundColor: AppColors.canvas,
        drawer: AppDrawer(
          onSignOut: () => ProfileScreen.signOut(context),
          sections: [
            DrawerSection('Overview', [
              _section(
                AdminShell.dashboard,
                AppIcons.dashboard,
                'Dashboard',
                AppColors.blue,
              ),
              _section(
                AdminShell.employees,
                AppIcons.people,
                'People',
                AppColors.green,
              ),
              _section(
                AdminShell.payroll,
                AppIcons.payroll,
                'Payroll',
                AppColors.magenta,
              ),
            ]),
            DrawerSection('Daily operations', [
              _section(
                AdminShell.attendance,
                AppIcons.attendance,
                'Attendance',
                AppColors.cyan,
              ),
              _section(
                AdminShell.leave,
                AppIcons.leave,
                'Leave requests',
                AppColors.amber,
              ),
              DrawerEntry(
                icon: AppIcons.video,
                label: 'Remote work',
                color: AppColors.orange,
                onTap: () => _push(const AdminOnlineWorkScreen()),
              ),
            ]),
            DrawerSection('Company', [
              DrawerEntry(
                icon: AppIcons.chat,
                label: 'Team chat',
                color: AppColors.green,
                onTap: () => _push(const ChatScreen()),
              ),
              DrawerEntry(
                icon: AppIcons.note,
                label: 'Letters',
                color: AppColors.magenta,
                onTap: () => _push(const AdminLettersScreen()),
              ),
              DrawerEntry(
                icon: AppIcons.announcement,
                label: 'Announcements',
                color: AppColors.amber,
                onTap: () => _push(const AnnouncementsScreen()),
              ),
              DrawerEntry(
                icon: AppIcons.holiday,
                label: 'Holidays',
                color: AppColors.cyan,
                onTap: () => _push(const HolidaysScreen()),
              ),
              DrawerEntry(
                icon: AppIcons.directory,
                label: 'Team directory',
                color: AppColors.green,
                onTap: () => _push(const DirectoryScreen()),
              ),
            ]),
            DrawerSection('Account', [
              DrawerEntry(
                icon: AppIcons.settings,
                label: 'Company settings',
                color: AppColors.blue,
                onTap: () => _push(const SettingsScreen()),
              ),
              DrawerEntry(
                icon: AppIcons.person,
                label: 'My profile',
                color: AppColors.magenta,
                onTap: () => _push(const ProfileScreen(asPage: true)),
              ),
            ]),
          ],
        ),
        body: ShellScope(
          openMenu: () => _scaffold.currentState?.openDrawer(),
          child: IndexedStack(
            index: _index,
            children: [
              const AdminDashboardTab(),
              EmployeesTab(filter: _employeeFilter),
              const AdminPayrollTab(),
              const AdminAttendanceTab(),
              const AdminLeaveTab(),
            ],
          ),
        ),
        bottomNavigationBar: AppBottomBar(
          index: _index < 3 ? _index : -1,
          onTap: _select,
          items: const [
            BottomItem(AppIcons.dashboard, AppIcons.dashboardFill, 'Dashboard'),
            BottomItem(AppIcons.people, AppIcons.peopleFill, 'People'),
            BottomItem(AppIcons.payroll, AppIcons.payrollFill, 'Payroll'),
          ],
        ),
      ),
    );
  }
}
