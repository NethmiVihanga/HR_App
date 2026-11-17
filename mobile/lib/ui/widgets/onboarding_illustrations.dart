import '../../core/theme/app_icons.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_colors.dart';

/// Illustrations are drawn on a fixed 320×300 stage and scaled with FittedBox,
/// so they look identical on every screen size.
const _stageSize = Size(320, 300);

class _Stage extends StatelessWidget {
  const _Stage({required this.color, required this.children});

  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SizedBox.fromSize(
      size: _stageSize,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Container(
            width: 290,
            height: 290,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: color.withValues(alpha: 0.14),
                width: 1.2,
              ),
            ),
          ).animate().scale(
            begin: const Offset(0.85, 0.85),
            duration: 800.ms,
            curve: Curves.easeOutCubic,
          ),
          Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  color.withValues(alpha: 0.16),
                  color.withValues(alpha: 0.04),
                ],
              ),
            ),
          ).animate().scale(
            begin: const Offset(0.7, 0.7),
            duration: 700.ms,
            curve: Curves.easeOutCubic,
          ),
          ...children,
        ],
      ),
    );
  }
}

/// White pill with an icon badge; gently bobs up and down.
class FloatingChip extends StatelessWidget {
  const FloatingChip({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.delay = Duration.zero,
    this.bob = 5,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Duration delay;
  final double bob;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: AppColors.ink.withValues(alpha: 0.09),
                blurRadius: 26,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: text.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: text.labelSmall?.copyWith(
                      color: AppColors.muted,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
        )
        .animate(delay: delay)
        .fadeIn(duration: 450.ms)
        .scale(
          begin: const Offset(0.8, 0.8),
          curve: Curves.easeOutBack,
          duration: 550.ms,
        )
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .moveY(
          begin: -bob,
          end: bob,
          duration: 2400.ms,
          curve: Curves.easeInOut,
        );
  }
}

// ---------------------------------------------------------------------------
// 1. Team — avatars orbiting a central hub
// ---------------------------------------------------------------------------
class TeamIllustration extends StatefulWidget {
  const TeamIllustration({super.key});

  @override
  State<TeamIllustration> createState() => _TeamIllustrationState();
}

class _TeamIllustrationState extends State<TeamIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _orbit = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 28),
  )..repeat();

  static const _people = [
    ('AK', AppColors.green),
    ('SR', AppColors.amber),
    ('NP', AppColors.magenta),
    ('JD', AppColors.orange),
  ];

  @override
  void dispose() {
    _orbit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _Stage(
      color: AppColors.blue,
      children: [
        AnimatedBuilder(
          animation: _orbit,
          builder: (context, _) => Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < _people.length; i++)
                Transform.translate(
                  offset: Offset.fromDirection(
                    _orbit.value * 2 * math.pi + i * math.pi / 2 - math.pi / 4,
                    120,
                  ),
                  child: _Avatar(initials: _people[i].$1, color: _people[i].$2)
                      .animate(delay: (200 + i * 120).ms)
                      .fadeIn(duration: 400.ms)
                      .scale(
                        begin: const Offset(0.4, 0.4),
                        curve: Curves.easeOutBack,
                        duration: 500.ms,
                      ),
                ),
            ],
          ),
        ),
        Container(
          width: 128,
          height: 128,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppColors.headerGradient,
            border: Border.all(color: Colors.white, width: 6),
            boxShadow: [
              BoxShadow(
                color: AppColors.blue.withValues(alpha: 0.35),
                blurRadius: 32,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: const Icon(AppIcons.people, color: Colors.white, size: 58),
        ).animate().scale(
          begin: const Offset(0.5, 0.5),
          duration: 650.ms,
          curve: Curves.easeOutBack,
        ),
        const Positioned(
          left: -6,
          bottom: 14,
          child: FloatingChip(
            icon: AppIcons.badge,
            color: AppColors.blue,
            title: '248 Employees',
            subtitle: 'Across 12 teams',
            delay: Duration(milliseconds: 500),
          ),
        ),
        const Positioned(
          right: -6,
          top: 16,
          child: FloatingChip(
            icon: AppIcons.verified,
            color: AppColors.green,
            title: 'Profile verified',
            subtitle: 'Just now',
            delay: Duration(milliseconds: 700),
            bob: 4,
          ),
        ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.initials, required this.color});

  final String initials;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, Colors.black, 0.12)!],
        ),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Text(
        initials,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2. Attendance — calendar card with check-in and leave chips
// ---------------------------------------------------------------------------
enum _Day { present, leave, today, weekend, upcoming }

class AttendanceIllustration extends StatelessWidget {
  const AttendanceIllustration({super.key});

  static _Day _dayAt(int i) {
    final col = i % 7;
    if (col >= 5) return _Day.weekend;
    if (i == 17) return _Day.today;
    if (i == 10 || i == 11) return _Day.leave;
    return i < 17 ? _Day.present : _Day.upcoming;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return _Stage(
      color: AppColors.green,
      children: [
        Container(
              width: 214,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.ink.withValues(alpha: 0.10),
                    blurRadius: 34,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9),
                          gradient: const LinearGradient(
                            colors: [AppColors.green, AppColors.lime],
                          ),
                        ),
                        child: const Icon(
                          AppIcons.calendar,
                          color: Colors.white,
                          size: 17,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Text(
                        'Attendance',
                        style: text.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.green.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '98%',
                          style: text.labelSmall?.copyWith(
                            color: AppColors.greenDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                        SizedBox(
                          width: 22,
                          child: Text(
                            d,
                            textAlign: TextAlign.center,
                            style: text.labelSmall?.copyWith(
                              color: AppColors.muted,
                              fontSize: 10,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (var row = 0; row < 4; row++)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (var col = 0; col < 7; col++)
                            _DayCell(kind: _dayAt(row * 7 + col))
                                .animate(delay: (250 + (row * 7 + col) * 18).ms)
                                .fadeIn(duration: 250.ms)
                                .scale(
                                  begin: const Offset(0.4, 0.4),
                                  duration: 300.ms,
                                  curve: Curves.easeOutBack,
                                ),
                        ],
                      ),
                    ),
                ],
              ),
            )
            .animate()
            .fadeIn(duration: 400.ms)
            .slideY(begin: 0.08, curve: Curves.easeOutCubic),
        const Positioned(
          left: -14,
          top: -6,
          child: FloatingChip(
            icon: AppIcons.checkIn,
            color: AppColors.blue,
            title: 'Checked in',
            subtitle: '09:02 AM · On time',
            delay: Duration(milliseconds: 650),
            bob: 4,
          ),
        ),
        const Positioned(
          right: -8,
          bottom: 12,
          child: FloatingChip(
            icon: AppIcons.leave,
            color: AppColors.amber,
            title: 'Leave approved',
            subtitle: '2 days · Annual',
            delay: Duration(milliseconds: 850),
          ),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.kind});

  final _Day kind;

  @override
  Widget build(BuildContext context) {
    final (Color fill, Widget? child) = switch (kind) {
      _Day.present => (AppColors.green.withValues(alpha: 0.85), null),
      _Day.leave => (AppColors.amber, null),
      _Day.today => (
        AppColors.magenta,
        const Icon(AppIcons.check, color: Colors.white, size: 13),
      ),
      _Day.weekend => (AppColors.line.withValues(alpha: 0.6), null),
      _Day.upcoming => (AppColors.field, null),
    };
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(7),
        boxShadow: kind == _Day.today
            ? [
                BoxShadow(
                  color: AppColors.magenta.withValues(alpha: 0.45),
                  blurRadius: 10,
                ),
              ]
            : null,
      ),
      child: child,
    );
  }
}

// ---------------------------------------------------------------------------
// 3. Payroll & insights — bar chart in the logo spectrum
// ---------------------------------------------------------------------------
class InsightsIllustration extends StatelessWidget {
  const InsightsIllustration({super.key});

  static const _bars = [
    ('Jun', 0.45, AppColors.cyan),
    ('Jul', 0.62, AppColors.blue),
    ('Aug', 0.52, AppColors.green),
    ('Sep', 0.78, AppColors.amber),
    ('Oct', 0.66, AppColors.orange),
    ('Nov', 0.94, AppColors.magenta),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return _Stage(
      color: AppColors.magenta,
      children: [
        Container(
              width: 224,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.ink.withValues(alpha: 0.10),
                    blurRadius: 34,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Monthly overview',
                        style: text.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.green.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '+18%',
                          style: text.labelSmall?.copyWith(
                            color: AppColors.greenDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Payroll & performance',
                    style: text.labelSmall?.copyWith(color: AppColors.muted),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 112,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var i = 0; i < _bars.length; i++)
                          Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Container(
                                    width: 20,
                                    height: 88 * _bars[i].$2,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(7),
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          _bars[i].$3,
                                          _bars[i].$3.withValues(alpha: 0.55),
                                        ],
                                      ),
                                    ),
                                  )
                                  .animate(delay: (250 + i * 90).ms)
                                  .scaleY(
                                    begin: 0,
                                    end: 1,
                                    alignment: Alignment.bottomCenter,
                                    duration: 700.ms,
                                    curve: Curves.easeOutBack,
                                  ),
                              const SizedBox(height: 6),
                              Text(
                                _bars[i].$1,
                                style: text.labelSmall?.copyWith(
                                  color: AppColors.muted,
                                  fontSize: 9.5,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .animate()
            .fadeIn(duration: 400.ms)
            .slideY(begin: 0.08, curve: Curves.easeOutCubic),
        const Positioned(
          right: -10,
          top: 6,
          child: FloatingChip(
            icon: AppIcons.payslip,
            color: AppColors.amber,
            title: 'Payslip ready',
            subtitle: 'Tap to download',
            delay: Duration(milliseconds: 750),
            bob: 4,
          ),
        ),
        const Positioned(
          left: -10,
          bottom: 8,
          child: FloatingChip(
            icon: AppIcons.trendUp,
            color: AppColors.magenta,
            title: 'Top performer',
            subtitle: 'Q4 review',
            delay: Duration(milliseconds: 950),
          ),
        ),
      ],
    );
  }
}
