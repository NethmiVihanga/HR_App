import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../state/auth_controller.dart';
import '../../chat/chat_screen.dart';
import '../../letters/letters_screen.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/kit.dart';
import '../common/announcements_screen.dart';
import '../common/directory_screen.dart';
import '../common/holidays_screen.dart';
import '../common/profile_screen.dart';
import 'employee_home.dart';
import 'my_attendance.dart';
import 'my_leave.dart';
import 'my_payslips.dart';
import 'join_date_dialog.dart';
import 'online_work_screen.dart';

/// Employee home: three main tabs at the bottom, everything else in the
/// side menu (opened from the menu button in each header).
class EmployeeShell extends StatefulWidget {
  const EmployeeShell({super.key});

  /// Bottom-bar tabs first, then pages reached from the side menu.
  static const home = 0, attendance = 1, profile = 2, leave = 3, payslips = 4;

  /// Switch section from anywhere inside the shell.
  static void goTo(BuildContext context, int tab) =>
      context.findAncestorStateOfType<_EmployeeShellState>()?._select(tab);

  @override
  State<EmployeeShell> createState() => _EmployeeShellState();
}

class _EmployeeShellState extends State<EmployeeShell> {
  final _scaffold = GlobalKey<ScaffoldState>();
  int _index = 0;

  void _select(int i) => setState(() => _index = i);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _askJoinDate());
  }

  /// Employees who signed up before the app asked for their real join date
  /// set it once, so internship and attendance are counted correctly.
  Future<void> _askJoinDate() async {
    final user = context.read<AuthController>().user;
    if (!mounted || user == null || user.isAdmin || user.joinDateConfirmed) {
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const JoinDateDialog(),
    );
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
  Widget build(BuildContext context) {
    final intern = context.watch<AuthController>().user?.isIntern ?? false;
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
            DrawerSection('Main', [
              _section(
                EmployeeShell.home,
                AppIcons.home,
                'Home',
                AppColors.blue,
              ),
              _section(
                EmployeeShell.attendance,
                AppIcons.calendar,
                'Attendance',
                AppColors.green,
              ),
              _section(
                EmployeeShell.profile,
                AppIcons.person,
                'My profile',
                AppColors.magenta,
              ),
            ]),
            DrawerSection('My work', [
              _section(
                EmployeeShell.leave,
                AppIcons.leave,
                'Leave',
                AppColors.cyan,
              ),
              // Interns work unpaid, so they have no payslips.
              if (!intern)
                _section(
                  EmployeeShell.payslips,
                  AppIcons.payslip,
                  'Payslips',
                  AppColors.magenta,
                ),
              DrawerEntry(
                icon: AppIcons.note,
                label: 'Letters',
                color: AppColors.blue,
                onTap: () => _push(const MyLettersScreen()),
              ),
              DrawerEntry(
                icon: AppIcons.video,
                label: 'Remote work',
                color: AppColors.orange,
                onTap: () => _push(const OnlineWorkScreen()),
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
          ],
        ),
        body: ShellScope(
          openMenu: () => _scaffold.currentState?.openDrawer(),
          child: IndexedStack(
            index: _index,
            children: const [
              EmployeeHomeTab(),
              MyAttendanceTab(),
              ProfileScreen(),
              MyLeaveTab(),
              MyPayslipsTab(),
            ],
          ),
        ),
        bottomNavigationBar: AppBottomBar(
          index: _index < 3 ? _index : -1,
          onTap: _select,
          items: const [
            BottomItem(AppIcons.home, AppIcons.homeFill, 'Home'),
            BottomItem(AppIcons.calendar, AppIcons.calendarFill, 'Attendance'),
            BottomItem(AppIcons.person, AppIcons.personFill, 'My profile'),
          ],
        ),
      ),
    );
  }
}
