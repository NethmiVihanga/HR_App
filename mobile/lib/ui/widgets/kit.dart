import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../data/services/avatar_cache.dart';
import '../../data/services/realtime_service.dart';
import 'buttons.dart';

// ---------------------------------------------------------------------------
// Status colours — one vocabulary for attendance, leave, payroll and accounts.
// ---------------------------------------------------------------------------
class StatusStyle {
  const StatusStyle(this.label, this.color, this.icon, {Color? text})
    : text = text ?? color;

  final String label;
  final Color color;
  final Color text;
  final IconData icon;

  static StatusStyle of(String status) => switch (status) {
    'present' => const StatusStyle(
      'Present',
      AppColors.green,
      AppIcons.success,
      text: AppColors.greenDark,
    ),
    'late' => const StatusStyle(
      'Late',
      AppColors.amber,
      AppIcons.time,
      text: AppColors.amberDark,
    ),
    'absent' => const StatusStyle('Absent', AppColors.magenta, AppIcons.absent),
    'leave' => const StatusStyle('On leave', AppColors.blue, AppIcons.leave),
    'holiday' => const StatusStyle('Holiday', AppColors.cyan, AppIcons.holiday),
    'weekend' => const StatusStyle(
      'Weekend',
      AppColors.muted,
      AppIcons.weekend,
    ),
    'upcoming' => const StatusStyle(
      'Upcoming',
      AppColors.muted,
      AppIcons.upcoming,
    ),
    'not_checked_in' => const StatusStyle(
      'Not checked in',
      AppColors.orange,
      AppIcons.signIn,
    ),
    'before_app' => const StatusStyle(
      'Before app',
      AppColors.muted,
      AppIcons.info,
    ),
    'not_employed' => const StatusStyle('—', AppColors.muted, AppIcons.minus),
    'pending' => const StatusStyle(
      'Pending',
      AppColors.amber,
      AppIcons.pending,
      text: AppColors.amberDark,
    ),
    'approved' => const StatusStyle(
      'Approved',
      AppColors.green,
      AppIcons.success,
      text: AppColors.greenDark,
    ),
    'rejected' => const StatusStyle(
      'Rejected',
      AppColors.error,
      AppIcons.rejected,
    ),
    'cancelled' => const StatusStyle(
      'Cancelled',
      AppColors.muted,
      AppIcons.cancelled,
    ),
    'draft' => const StatusStyle(
      'Draft',
      AppColors.amber,
      AppIcons.draft,
      text: AppColors.amberDark,
    ),
    'published' => const StatusStyle(
      'Published',
      AppColors.green,
      AppIcons.verified,
      text: AppColors.greenDark,
    ),
    'none' => const StatusStyle('Not run', AppColors.muted, AppIcons.notRun),
    'active' => const StatusStyle(
      'Active',
      AppColors.green,
      AppIcons.success,
      text: AppColors.greenDark,
    ),
    'inactive' => const StatusStyle(
      'Inactive',
      AppColors.muted,
      AppIcons.inactive,
    ),
    _ => StatusStyle(status, AppColors.muted, AppIcons.info),
  };
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key, this.label, this.dense = false});

  final String status;
  final String? label;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final s = StatusStyle.of(status);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 8 : 10,
        vertical: dense ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: s.color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(s.icon, size: dense ? 12 : 14, color: s.text),
          const SizedBox(width: 4),
          Text(
            label ?? s.label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: s.text,
              fontWeight: FontWeight.w600,
              fontSize: dense ? 10.5 : 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Surfaces
// ---------------------------------------------------------------------------
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.color,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    return Container(
      decoration: BoxDecoration(
        color: color ?? Colors.white,
        borderRadius: radius,
        border: Border.all(color: AppColors.line.withValues(alpha: 0.7)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(
    this.title, {
    super.key,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(4, 24, 4, 12),
  });

  final String title;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
    this.onTap,
    this.caption,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;
  final VoidCallback? onTap;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const Spacer(),
              if (onTap != null)
                const Icon(
                  AppIcons.chevronRight,
                  size: 18,
                  color: AppColors.muted,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: text.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: text.bodySmall?.copyWith(
              color: AppColors.body,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (caption != null)
            Text(
              caption!,
              style: text.labelSmall?.copyWith(color: AppColors.muted),
            ),
        ],
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.color = AppColors.blue,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: text.labelSmall?.copyWith(color: AppColors.muted),
                ),
                Text(
                  value,
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Two-column label/amount line used on payslips and summaries.
class AmountRow extends StatelessWidget {
  const AmountRow(
    this.label,
    this.value, {
    super.key,
    this.bold = false,
    this.color,
    this.caption,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? color;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final weight = bold ? FontWeight.w700 : FontWeight.w500;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: text.bodyMedium?.copyWith(
                    fontWeight: weight,
                    color: bold ? AppColors.ink : AppColors.body,
                  ),
                ),
                if (caption != null)
                  Text(
                    caption!,
                    style: text.labelSmall?.copyWith(color: AppColors.muted),
                  ),
              ],
            ),
          ),
          Text(
            value,
            style: text.bodyMedium?.copyWith(
              fontWeight: weight,
              color: color ?? AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(
    this.initials, {
    super.key,
    this.size = 44,
    this.seed,
    this.userId,
  });

  final String initials;
  final double size;
  final String? seed;

  /// When set, the person's profile photo is shown (initials until it loads,
  /// or when they have none).
  final String? userId;

  static const _palette = [
    AppColors.blue,
    AppColors.green,
    AppColors.magenta,
    AppColors.orange,
    AppColors.cyan,
    AppColors.amber,
  ];

  @override
  Widget build(BuildContext context) {
    final id = userId;
    final cache = id == null ? null : context.watch<AvatarCache?>();
    if (cache != null && id != null) {
      cache.ensure(id);
      final photo = cache.peek(id);
      if (photo != null) {
        return ClipOval(
          child: Image.memory(
            photo,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            semanticLabel: 'Profile photo',
          ),
        );
      }
    }
    final color =
        _palette[(seed ?? initials).codeUnits.fold(0, (a, b) => a + b) %
            _palette.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, Colors.black, 0.15)!],
        ),
      ),
      child: Text(
        initials,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.34,
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.blue.withValues(alpha: 0.08),
            ),
            child: Icon(icon, size: 34, color: AppColors.blue),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: AppColors.body),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    ).animate().fadeIn(duration: 300.ms);
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: AppIcons.offline,
    title: 'Something went wrong',
    message: message,
    action: OutlinedButton.icon(
      onPressed: onRetry,
      icon: const Icon(AppIcons.refresh),
      label: const Text('Try again'),
    ),
  );
}

/// Small pulsing dot showing whether live updates are connected.
class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key, this.onDark = true});

  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final live = context.watch<RealtimeService>().connected;
    final color = live ? AppColors.lime : AppColors.amber;
    final dot = Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
    return Tooltip(
      message: live ? 'Live updates on' : 'Reconnecting…',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: (onDark ? Colors.white : AppColors.ink).withValues(
            alpha: 0.12,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            live
                ? dot
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .fade(begin: 1, end: 0.35, duration: 900.ms)
                : dot,
            const SizedBox(width: 6),
            Text(
              live ? 'Live' : 'Offline',
              style: TextStyle(
                color: onDark ? Colors.white : AppColors.ink,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// App shell scope — lets any tab inside the shell open the side menu.
// ---------------------------------------------------------------------------
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required this.openMenu, required super.child});

  final VoidCallback openMenu;

  static ShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellScope>();

  @override
  bool updateShouldNotify(ShellScope oldWidget) => false;
}

/// A soft radial light used to give gradient headers depth.
class SoftGlow extends StatelessWidget {
  const SoftGlow({
    super.key,
    required this.size,
    required this.color,
    this.opacity = 0.3,
  });

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: 0),
          ],
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Page header — gradient block at the top of every main tab.
// ---------------------------------------------------------------------------
class BrandHeader extends StatelessWidget {
  const BrandHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.bottom,
    this.showBack = false,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> actions;
  final Widget? bottom;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final top = MediaQuery.paddingOf(context).top;
    final shell = showBack ? null : ShellScope.maybeOf(context);
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: AppColors.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned(
            right: -70,
            top: -60,
            child: SoftGlow(size: 240, color: AppColors.cyan, opacity: 0.35),
          ),
          const Positioned(
            left: -90,
            bottom: -110,
            child: SoftGlow(size: 220, color: AppColors.green, opacity: 0.14),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              top + 14,
              20,
              bottom == null ? 26 : 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (showBack) ...[
                      GlassIconButton(
                        icon: AppIcons.back,
                        tooltip: 'Back',
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 12),
                    ] else if (shell != null) ...[
                      GlassIconButton(
                        icon: AppIcons.menu,
                        tooltip: 'Menu',
                        onPressed: shell.openMenu,
                      ),
                      const SizedBox(width: 12),
                    ],
                    if (leading != null) ...[
                      leading!,
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodyMedium?.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 22,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final a in actions) ...[const SizedBox(width: 8), a],
                  ],
                ),
                if (bottom != null) ...[const SizedBox(height: 18), bottom!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Prev / label / next selector that sits on a gradient header.
class PeriodSwitcher extends StatelessWidget {
  const PeriodSwitcher({
    super.key,
    required this.label,
    required this.onPrev,
    this.onNext,
    this.onTapLabel,
  });

  final String label;
  final VoidCallback onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onTapLabel;

  @override
  Widget build(BuildContext context) {
    Widget arrow(IconData icon, VoidCallback? onTap) => IconButton(
      onPressed: onTap,
      icon: Icon(icon, color: onTap == null ? Colors.white38 : Colors.white),
    );
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          arrow(AppIcons.chevronLeft, onPrev),
          Expanded(
            child: InkWell(
              onTap: onTapLabel,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (onTapLabel != null) ...[
                      const Icon(
                        AppIcons.calendar,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          arrow(AppIcons.chevronRight, onNext),
        ],
      ),
    );
  }
}

/// Page body padding under a [BrandHeader].
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Feedback helpers
// ---------------------------------------------------------------------------
void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              error ? AppIcons.error : AppIcons.success,
              color: error ? const Color(0xFFFF8FA8) : AppColors.lime,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel', style: TextStyle(color: AppColors.body)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(
            confirmLabel,
            style: TextStyle(
              color: destructive ? AppColors.error : AppColors.blue,
            ),
          ),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Celebratory confirmation with a big check mark and one button.
Future<void> showSuccessDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String buttonLabel,
  Widget? extra,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: AppColors.ink.withValues(alpha: 0.5),
    transitionDuration: const Duration(milliseconds: 380),
    transitionBuilder: (_, a, _, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(
        scale: Tween(
          begin: 0.85,
          end: 1.0,
        ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
        child: child,
      ),
    ),
    pageBuilder: (ctx, _, _) {
      final text = Theme.of(ctx).textTheme;
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 6,
                    decoration: const BoxDecoration(
                      gradient: AppColors.spectrum,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(28, 30, 28, 28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [AppColors.lime, AppColors.green],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.green.withValues(alpha: 0.4),
                                blurRadius: 28,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child:
                              const Icon(
                                    AppIcons.check,
                                    color: Colors.white,
                                    size: 48,
                                  )
                                  .animate(delay: 250.ms)
                                  .scale(
                                    begin: const Offset(0, 0),
                                    duration: 450.ms,
                                    curve: Curves.easeOutBack,
                                  ),
                        ).animate().scale(
                          begin: const Offset(0.4, 0.4),
                          duration: 550.ms,
                          curve: Curves.easeOutBack,
                        ),
                        const SizedBox(height: 20),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          message,
                          textAlign: TextAlign.center,
                          style: text.bodyMedium?.copyWith(
                            color: AppColors.body,
                            height: 1.5,
                          ),
                        ),
                        if (extra != null) ...[
                          const SizedBox(height: 18),
                          extra,
                        ],
                        const SizedBox(height: 24),
                        GradientButton(
                          label: buttonLabel,
                          icon: AppIcons.forward,
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Rounded bottom sheet that resizes with the keyboard.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext) builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    constraints: const BoxConstraints(maxWidth: 640),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: Theme.of(
                ctx,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 18),
            builder(ctx),
          ],
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Two-way (or three-way) choice — a compact segmented switch.
// ---------------------------------------------------------------------------
class ChoiceOption<T> {
  const ChoiceOption(this.value, this.title, {this.subtitle, this.icon});

  final T value;
  final String title;
  final String? subtitle;
  final IconData? icon;
}

class ChoiceSegment<T> extends StatelessWidget {
  const ChoiceSegment({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final List<ChoiceOption<T>> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(16),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final o in options)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: o.value == value,
                  label: [o.title, ?o.subtitle].join('. '),
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(o.value),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: o.value == value
                            ? Colors.white
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: o.value == value
                            ? [
                                BoxShadow(
                                  color: AppColors.navy.withValues(alpha: 0.08),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        children: [
                          if (o.icon != null) ...[
                            Icon(
                              o.icon,
                              size: 20,
                              color: o.value == value
                                  ? AppColors.blue
                                  : AppColors.muted,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  o.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                    color: o.value == value
                                        ? AppColors.ink
                                        : AppColors.body,
                                  ),
                                ),
                                if (o.subtitle != null)
                                  Text(
                                    o.subtitle!,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.muted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Two-column grid whose rows grow with their content, so tiles never clip
/// on phones with large text (unlike a fixed-aspect GridView).
class TileGrid extends StatelessWidget {
  const TileGrid({
    super.key,
    required this.children,
    this.columns = 2,
    this.spacing = 12,
  });

  final List<Widget> children;
  final int columns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final cells = <Widget>[];
      for (var c = 0; c < columns; c++) {
        if (c > 0) cells.add(SizedBox(width: spacing));
        final index = i + c;
        cells.add(
          Expanded(
            child: index < children.length
                ? children[index]
                : const SizedBox.shrink(),
          ),
        );
      }
      if (rows.isNotEmpty) rows.add(SizedBox(height: spacing));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: cells,
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}
