import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/hr_api.dart';
import '../../../state/auth_controller.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';
import '../../widgets/month_grid.dart';

typedef _CalendarData = ({List<Holiday> holidays, Set<int> workingDays});

/// Company calendar: weekly days off (e.g. Saturday and Sunday), public and
/// full moon (Poya) holidays. Everyone sees it; only HR / admins change it.
class HolidaysScreen extends StatefulWidget {
  const HolidaysScreen({super.key});

  @override
  State<HolidaysScreen> createState() => _HolidaysScreenState();
}

class _HolidaysScreenState extends State<HolidaysScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  Future<_CalendarData> _load() async {
    final api = context.read<HrApi>();
    final results = await Future.wait([
      api.holidays(_month.year),
      api.settings(),
    ]);
    return (
      holidays: results[0] as List<Holiday>,
      workingDays: (results[1] as CompanySettings).workingDays,
    );
  }

  void _shift(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AuthController>().isAdmin;
    final header = BrandHeader(
      showBack: true,
      title: 'Company calendar',
      subtitle: 'Holidays and days off',
      bottom: PeriodSwitcher(
        label: Fmt.month(Fmt.ym(_month)),
        onPrev: () => _shift(-1),
        onNext: () => _shift(1),
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        floatingActionButton: isAdmin
            ? FloatingActionButton.extended(
                onPressed: () => _add(context, null),
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
                icon: const Icon(AppIcons.add),
                label: const Text('Add holiday'),
              )
            : null,
        body: LiveLoader<_CalendarData>(
          key: ValueKey(_month.year),
          load: _load,
          topics: const {'holiday', 'settings'},
          header: header,
          builder: (context, data, reload) {
            final byDate = {for (final h in data.holidays) h.date: h};
            final thisMonth = data.holidays
                .where((h) => h.date.startsWith(Fmt.ym(_month)))
                .toList();
            final today = Fmt.ymd(DateTime.now());
            bool off(DateTime d) => !data.workingDays.contains(d.weekday % 7);

            return ListView(
              padding: EdgeInsets.zero,
              children: [
                header,
                PageBody(
                  children: [
                    const SizedBox(height: 16),
                    Panel(
                      padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
                      child: Column(
                        children: [
                          MonthGrid(
                            month: _month,
                            onTap: (d) => _tapDay(context, d, byDate),
                            semanticsLabel: (d) {
                              final h = byDate[Fmt.ymd(d)];
                              return [
                                Fmt.date(Fmt.ymd(d)),
                                if (h != null) h.name,
                                if (h == null && off(d)) 'Day off',
                              ].join(', ');
                            },
                            cell: (d) => _DayCell(
                              day: d.day,
                              holiday: byDate.containsKey(Fmt.ymd(d)),
                              off: off(d),
                              today: Fmt.ymd(d) == today,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Wrap(
                            spacing: 14,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              _Legend(AppColors.cyan, 'Holiday'),
                              _Legend(AppColors.muted, 'Day off'),
                              _Legend(AppColors.blue, 'Today', ring: true),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (isAdmin) ...[
                      const SizedBox(height: 12),
                      OutlineBrandButton(
                        label: 'Add full moon (Poya) days for ${_month.year}',
                        onPressed: () => _addFullMoons(context, reload),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Tap a day to add or remove a holiday. Weekly days off are set in Company settings.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                    ],
                    SectionTitle(
                      'Holidays in ${Fmt.month(Fmt.ym(_month)).split(' ').first}',
                      trailing: Text(
                        '${thisMonth.length}',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ),
                    if (thisMonth.isEmpty)
                      const Panel(
                        child: EmptyState(
                          icon: AppIcons.holiday,
                          title: 'No holidays this month',
                        ),
                      )
                    else
                      Panel(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          children: [
                            for (final h in thisMonth)
                              ListTile(
                                leading: _DateBadge(date: h.date),
                                title: Text(
                                  h.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(Fmt.dayName(h.date)),
                                trailing: isAdmin
                                    ? IconButton(
                                        tooltip: 'Remove ${h.name}',
                                        icon: const Icon(
                                          AppIcons.delete,
                                          color: AppColors.muted,
                                        ),
                                        onPressed: () =>
                                            _delete(context, h, reload),
                                      )
                                    : null,
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 80),
                  ].animate(interval: 30.ms).fadeIn(duration: 250.ms),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _tapDay(BuildContext context, DateTime d, Map<String, Holiday> byDate) {
    final h = byDate[Fmt.ymd(d)];
    final isAdmin = context.read<AuthController>().isAdmin;
    if (!isAdmin) {
      if (h != null) showSnack(context, '${h.name} - ${Fmt.date(h.date)}');
      return;
    }
    if (h != null) {
      _delete(context, h, null);
    } else {
      _add(context, d);
    }
  }

  void _add(BuildContext context, DateTime? date) => showAppSheet<void>(
    context,
    title: 'Add holiday',
    builder: (_) => _AddHolidayForm(initialDate: date),
  );

  Future<void> _addFullMoons(
    BuildContext context,
    Future<void> Function() reload,
  ) async {
    final year = _month.year;
    final ok = await confirmAction(
      context,
      title: 'Add full moon (Poya) days for $year?',
      message:
          'Every full moon day of $year is added as a holiday. Check them against the government calendar; you can rename or remove any of them.',
      confirmLabel: 'Add',
    );
    if (!ok || !context.mounted) return;
    try {
      final added = await context.read<HrApi>().addFullMoons(year);
      await reload();
      if (context.mounted) {
        showSnack(
          context,
          added == 0
              ? 'All full moon days for $year are already on the calendar'
              : '$added full moon (Poya) days added',
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }

  Future<void> _delete(
    BuildContext context,
    Holiday h,
    Future<void> Function()? reload,
  ) async {
    final ok = await confirmAction(
      context,
      title: 'Remove ${h.name}?',
      message: '${Fmt.date(h.date)} will be a normal working day again.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await context.read<HrApi>().deleteHoliday(h.date);
      await reload?.call();
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.holiday,
    required this.off,
    required this.today,
  });

  final int day;
  final bool holiday;
  final bool off;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final Color bg = holiday
        ? AppColors.cyan.withValues(alpha: 0.16)
        : off
        ? AppColors.field
        : Colors.transparent;
    final Color fg = holiday
        ? AppColors.blueDeep
        : off
        ? AppColors.muted
        : AppColors.ink;
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: today ? Border.all(color: AppColors.blue, width: 2) : null,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(
            '$day',
            style: TextStyle(
              color: fg,
              fontWeight: holiday || today ? FontWeight.w700 : FontWeight.w500,
              fontSize: 14,
            ),
          ),
          if (holiday)
            Positioned(
              bottom: 5,
              child: Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                  color: AppColors.cyan,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.color, this.label, {this.ring = false});

  final Color color;
  final String label;
  final bool ring;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: ring ? null : color.withValues(alpha: 0.25),
          border: ring ? Border.all(color: color, width: 2) : null,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(color: AppColors.body, fontSize: 12)),
    ],
  );
}

class _DateBadge extends StatelessWidget {
  const _DateBadge({required this.date});

  final String date;

  @override
  Widget build(BuildContext context) => Container(
    width: 46,
    padding: const EdgeInsets.symmetric(vertical: 4),
    decoration: BoxDecoration(
      color: AppColors.cyan.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      children: [
        Text(
          Fmt.dateShort(date).split(' ').last,
          style: const TextStyle(fontSize: 10.5, color: AppColors.blueDeep),
        ),
        Text(
          Fmt.dateShort(date).split(' ').first,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.blueDeep,
          ),
        ),
      ],
    ),
  );
}

class _AddHolidayForm extends StatefulWidget {
  const _AddHolidayForm({this.initialDate});

  final DateTime? initialDate;

  @override
  State<_AddHolidayForm> createState() => _AddHolidayFormState();
}

class _AddHolidayFormState extends State<_AddHolidayForm> {
  final _name = TextEditingController();
  late DateTime? _date = widget.initialDate;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_date == null || _name.text.trim().length < 2) {
      return setState(() => _error = 'Pick a date and enter a name.');
    }
    setState(() => _busy = true);
    try {
      await context.read<HrApi>().addHoliday(
        Fmt.ymd(_date!),
        _name.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, 'Holiday added');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DateField(
        label: 'Date',
        value: _date,
        onPick: (d) => setState(() => _date = d),
        first: DateTime(DateTime.now().year - 1),
        last: DateTime(DateTime.now().year + 2, 12, 31),
      ),
      const SizedBox(height: 16),
      AppTextField(
        label: 'Holiday name',
        icon: AppIcons.holiday,
        controller: _name,
        textInputAction: TextInputAction.done,
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final s in const [
            'Full Moon Poya Day',
            'Public holiday',
            'Company holiday',
          ])
            ActionChip(
              label: Text(s),
              labelStyle: const TextStyle(fontSize: 12.5),
              backgroundColor: AppColors.field,
              side: BorderSide.none,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              onPressed: () => setState(() => _name.text = s),
            ),
        ],
      ),
      const SizedBox(height: 20),
      FormErrorBanner(message: _error),
      GradientButton(
        label: 'Add holiday',
        icon: AppIcons.add,
        loading: _busy,
        onPressed: _save,
      ),
    ],
  );
}

/// Tap-to-pick date field matching the app's text fields.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onPick,
    required this.first,
    required this.last,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onPick;
  final DateTime first;
  final DateTime last;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label),
        const SizedBox(height: 8),
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              firstDate: first,
              lastDate: last,
              initialDate:
                  value ??
                  (DateTime.now().isAfter(last) ? last : DateTime.now()),
            );
            if (picked != null) onPick(picked);
          },
          child: Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: AppColors.field,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(AppIcons.date, color: AppColors.muted, size: 21),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    value == null ? 'Choose a date' : Fmt.date(Fmt.ymd(value!)),
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: value == null ? AppColors.muted : AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
