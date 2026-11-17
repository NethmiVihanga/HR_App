import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_icons.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/hr_api.dart';
import '../../../state/auth_controller.dart';
import '../../widgets/hr_widgets.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';
import '../common/payslip_detail_screen.dart';

class MyPayslipsTab extends StatelessWidget {
  const MyPayslipsTab({super.key});

  @override
  Widget build(BuildContext context) {
    const header = BrandHeader(
      title: 'Payslips',
      subtitle: 'Your salary, month by month',
      actions: [LiveBadge()],
    );
    if (context.watch<AuthController>().user?.isIntern ?? false) {
      return ListView(
        padding: EdgeInsets.zero,
        children: const [
          header,
          PageBody(
            children: [
              SizedBox(height: 16),
              Panel(
                child: EmptyState(
                  icon: AppIcons.badge,
                  title: 'Internships are unpaid',
                  message:
                      'As an intern you are not paid, so there are no payslips. '
                      'You can still get appointment and service letters from Letters.',
                ),
              ),
            ],
          ),
        ],
      );
    }
    return LiveLoader<List<Payslip>>(
      load: context.read<HrApi>().myPayslips,
      topics: const {'payslip'},
      header: header,
      builder: (context, slips, _) => ListView(
        padding: EdgeInsets.zero,
        children: [
          header,
          PageBody(
            children: [
              const SizedBox(height: 16),
              if (slips.isEmpty)
                const Panel(
                  child: EmptyState(
                    icon: AppIcons.payslip,
                    title: 'No payslips yet',
                    message:
                        'Payslips appear here as soon as HR publishes the monthly payroll.',
                  ),
                )
              else
                for (final p in slips) ...[
                  PayslipTile(
                    payslip: p,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PayslipDetailScreen(payslip: p),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
            ].animate(interval: 40.ms).fadeIn(duration: 300.ms).slideY(begin: 0.08),
          ),
        ],
      ),
    );
  }
}
