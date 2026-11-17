import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../data/models/app_user.dart';
import '../../../data/services/hr_api.dart';
import '../../widgets/buttons.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';
import '../common/directory_screen.dart' show SearchField;
import 'employee_detail.dart';
import 'employee_form.dart';

class EmployeesTab extends StatefulWidget {
  const EmployeesTab({super.key, required this.filter});

  /// Status filter (null = everyone); the dashboard can preset it.
  final ValueNotifier<String?> filter;

  @override
  State<EmployeesTab> createState() => _EmployeesTabState();
}

class _EmployeesTabState extends State<EmployeesTab> {
  String _q = '';

  @override
  void initState() {
    super.initState();
    widget.filter.addListener(_onFilter);
  }

  @override
  void dispose() {
    widget.filter.removeListener(_onFilter);
    super.dispose();
  }

  void _onFilter() => setState(() {});

  void _open(AppUser u) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EmployeeDetailScreen(employeeId: u.id),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final status = widget.filter.value;

    BrandHeader header(List<AppUser> all) {
      int count(String? s) =>
          s == null ? all.length : all.where((u) => u.status == s).length;
      return BrandHeader(
        title: 'People',
        subtitle: 'Employees & accounts',
        actions: [
          GlassIconButton(
            icon: AppIcons.addPerson,
            tooltip: 'Add employee',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const EmployeeFormScreen(),
              ),
            ),
          ),
        ],
        bottom: Column(
          children: [
            SearchField(
              hint: 'Search name, ID, team…',
              onChanged: (v) => setState(() => _q = v.toLowerCase()),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (value, label) in const [
                    (null, 'All'),
                    ('active', 'Active'),
                    ('inactive', 'Inactive'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _HeaderChip(
                        label: '$label · ${count(value)}',
                        selected: status == value,
                        onTap: () => widget.filter.value = value,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return LiveLoader<List<AppUser>>(
      load: () => context.read<HrApi>().employees(),
      topics: const {'employee'},
      header: header(const []),
      builder: (context, all, _) {
        final shown = all.where((u) {
          if (status != null && u.status != status) return false;
          if (_q.isEmpty) return true;
          return [
            u.fullName,
            u.email,
            u.employeeCode,
            u.department,
            u.designation,
          ].whereType<String>().any((v) => v.toLowerCase().contains(_q));
        }).toList();

        return ListView(
          padding: EdgeInsets.zero,
          children: [
            header(all),
            PageBody(
              children: [
                const SizedBox(height: 16),
                if (shown.isEmpty)
                  Panel(
                    child: EmptyState(
                      icon: AppIcons.people,
                      title: 'No one found',
                    ),
                  )
                else
                  for (final u in shown) ...[
                    Panel(
                      onTap: () => _open(u),
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Avatar(
                            u.initials,
                            seed: u.id,
                            userId: u.id,
                            size: 46,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  u.fullName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  u.headline.isEmpty ? u.email : u.headline,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.body,
                                    fontSize: 12.5,
                                  ),
                                ),
                                Text(
                                  u.employeeCode,
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!u.isActive)
                            StatusChip(u.status, dense: true)
                          else if (u.isAdmin)
                            const StatusChip(
                              'approved',
                              label: 'Admin',
                              dense: true,
                            ),
                          const Icon(
                            AppIcons.chevronRight,
                            color: AppColors.muted,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ].animate(interval: 25.ms).fadeIn(duration: 250.ms),
            ),
          ],
        );
      },
    );
  }
}

class _HeaderChip extends StatelessWidget {
  const _HeaderChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? Colors.white : Colors.white.withValues(alpha: 0.14),
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.blue : Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 12.5,
          ),
        ),
      ),
    ),
  );
}
