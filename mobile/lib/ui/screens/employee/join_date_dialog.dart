import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/hr_api.dart';
import '../../../state/auth_controller.dart';
import '../../widgets/auth_header.dart' show FormErrorBanner;
import '../../widgets/buttons.dart';
import '../common/holidays_screen.dart' show DateField;

/// Asked once of employees who signed up before the app asked for their real
/// join date, so internships and attendance are counted from the right day.
class JoinDateDialog extends StatefulWidget {
  const JoinDateDialog({super.key});

  @override
  State<JoinDateDialog> createState() => _JoinDateDialogState();
}

class _JoinDateDialogState extends State<JoinDateDialog> {
  DateTime? _date;
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    if (_date == null) {
      return setState(() => _error = 'Choose the date you joined.');
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await context.read<HrApi>().confirmJoinDate(Fmt.ymd(_date!));
      if (!mounted) return;
      context.read<AuthController>().setUser(user);
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final intern = context.watch<AuthController>().user?.isIntern ?? false;
    final text = Theme.of(context).textTheme;
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.blue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    AppIcons.date,
                    color: AppColors.blue,
                    size: 28,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'When did you join i4Matrix?',
                textAlign: TextAlign.center,
                style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                intern
                    ? 'Your 6-month internship is counted from this date, even if it was before you started using the app.'
                    : 'Your first working day at i4Matrix, even if it was before you started using the app.',
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(
                  color: AppColors.body,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              DateField(
                label: 'Join date',
                value: _date,
                first: DateTime(2010),
                last: DateTime.now(),
                onPick: (d) => setState(() {
                  _date = d;
                  _error = null;
                }),
              ),
              const SizedBox(height: 8),
              Text(
                'You can set this once. After that, HR can change it.',
                style: text.bodySmall?.copyWith(color: AppColors.muted),
              ),
              const SizedBox(height: 18),
              FormErrorBanner(message: _error),
              GradientButton(label: 'Save', loading: _busy, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
