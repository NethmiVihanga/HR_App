import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// A Monday-first month calendar. Each day is drawn by [cell]; [onTap]
/// makes days tappable.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.month,
    required this.cell,
    this.onTap,
    this.semanticsLabel,
  });

  /// Any day in the month to show.
  final DateTime month;
  final Widget Function(DateTime day) cell;
  final ValueChanged<DateTime>? onTap;

  /// Read aloud for each day, e.g. "Tuesday 24, Full Moon Poya Day".
  final String Function(DateTime day)? semanticsLabel;

  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final lead = first.weekday - 1; // Monday = 0
    final cells = lead + days;
    final rows = (cells / 7).ceil();

    return Column(
      children: [
        Row(
          children: [
            for (final w in _weekdays)
              Expanded(
                child: Center(
                  child: Text(
                    w,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (var r = 0; r < rows; r++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Builder(
                        builder: (context) {
                          final index = r * 7 + c - lead;
                          if (index < 0 || index >= days) {
                            return const SizedBox.shrink();
                          }
                          final day = DateTime(
                            month.year,
                            month.month,
                            index + 1,
                          );
                          final child = Padding(
                            padding: const EdgeInsets.all(2),
                            child: cell(day),
                          );
                          return Semantics(
                            button: onTap != null,
                            label: semanticsLabel?.call(day),
                            excludeSemantics: semanticsLabel != null,
                            child: onTap == null
                                ? child
                                : InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => onTap!(day),
                                    child: child,
                                  ),
                          );
                        },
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
