import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/hr_api.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';

class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({super.key});

  @override
  State<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends State<DirectoryScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final header = BrandHeader(
      showBack: true,
      title: 'Team directory',
      subtitle: 'Everyone at the company',
      bottom: SearchField(
        hint: 'Search people, roles, teams',
        onChanged: (v) => setState(() => _q = v.toLowerCase()),
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        body: LiveLoader<List<Person>>(
          load: context.read<HrApi>().directory,
          topics: const {'employee'},
          header: header,
          builder: (context, people, _) {
            final shown = people
                .where(
                  (p) => [p.fullName, p.designation, p.department, p.email]
                      .whereType<String>()
                      .any((v) => v.toLowerCase().contains(_q)),
                )
                .toList();
            return ListView(
              padding: EdgeInsets.zero,
              children: [
                header,
                PageBody(
                  children: [
                    SectionTitle('${shown.length} people'),
                    if (shown.isEmpty)
                      const Panel(
                        child: EmptyState(
                          icon: AppIcons.noResults,
                          title: 'No one matches your search',
                        ),
                      )
                    else
                      Panel(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          children: [
                            for (final p in shown)
                              ListTile(
                                onTap: () => _show(context, p),
                                leading: Avatar(
                                  p.initials,
                                  seed: p.id,
                                  userId: p.id,
                                ),
                                title: Text(
                                  p.fullName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  p.headline.isEmpty ? p.email : p.headline,
                                ),
                                trailing: p.role == 'admin'
                                    ? const StatusChip(
                                        'approved',
                                        label: 'HR',
                                        dense: true,
                                      )
                                    : null,
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _show(BuildContext context, Person p) => showAppSheet<void>(
    context,
    title: p.fullName,
    builder: (_) => Column(
      children: [
        if (p.headline.isNotEmpty)
          InfoRow(icon: AppIcons.badge, label: 'Role', value: p.headline),
        InfoRow(
          icon: AppIcons.email,
          label: 'Email',
          value: p.email,
          color: AppColors.green,
        ),
        InfoRow(
          icon: AppIcons.phone,
          label: 'Phone',
          value: p.phone == null
              ? 'Not shared'
              : Validators.displayPhone(p.phone!),
          color: AppColors.magenta,
        ),
        InfoRow(
          icon: AppIcons.employeeCode,
          label: 'Employee ID',
          value: p.employeeCode,
          color: AppColors.orange,
        ),
      ],
    ),
  );
}

/// White rounded search box for gradient headers.
class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    onChanged: onChanged,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      hintText: hint,
      fillColor: Colors.white,
      prefixIcon: const Icon(AppIcons.search),
      contentPadding: const EdgeInsets.symmetric(vertical: 14),
    ),
  );
}
