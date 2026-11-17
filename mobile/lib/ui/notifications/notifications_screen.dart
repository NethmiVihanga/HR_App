import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/hr_models.dart';
import '../../data/services/hr_api.dart';
import '../../data/services/realtime_service.dart';
import '../widgets/buttons.dart';
import '../widgets/kit.dart';
import '../widgets/live_loader.dart';

/// Bell for the page headers, with a live unread count.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  int _unread = 0;
  StreamSubscription<RealtimeEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = context
        .read<RealtimeService>()
        .events
        .where((e) => e.type == 'notification' || e.type == 'reconnected')
        .listen((_) => _load());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final page = await context.read<HrApi>().notifications();
      if (mounted) setState(() => _unread = page.unread);
    } catch (_) {
      // Offline: keep the last count.
    }
  }

  Future<void> _open() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        GlassIconButton(
          icon: AppIcons.bell,
          tooltip: _unread == 0
              ? 'Notifications'
              : 'Notifications, $_unread unread',
          onPressed: _open,
        ),
        if (_unread > 0)
          Positioned(
            right: -4,
            top: -4,
            child: IgnorePointer(
              child: Container(
                constraints: const BoxConstraints(minWidth: 20),
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.magenta,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text(
                  _unread > 99 ? '99+' : '$_unread',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ).animate().scale(duration: 250.ms, curve: Curves.easeOutBack),
            ),
          ),
      ],
    );
  }
}

/// Everything that happened for this person, newest first, updating live.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  static (IconData, Color) _look(String type) => switch (type) {
    'leave' => (AppIcons.leave, AppColors.cyan),
    'letter' => (AppIcons.note, AppColors.blue),
    'payslip' => (AppIcons.payslip, AppColors.magenta),
    'announcement' => (AppIcons.announcement, AppColors.amber),
    'holiday' => (AppIcons.holiday, AppColors.cyan),
    'attendance' => (AppIcons.attendance, AppColors.green),
    'employee' => (AppIcons.addPerson, AppColors.green),
    _ => (AppIcons.info, AppColors.blue),
  };

  @override
  Widget build(BuildContext context) {
    final api = context.read<HrApi>();
    const header = BrandHeader(
      title: 'Notifications',
      subtitle: 'Updates for you',
      showBack: true,
    );
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: LiveLoader<NotificationsPage>(
        load: api.notifications,
        topics: const {'notification'},
        header: header,
        builder: (context, page, reload) => ListView(
          padding: EdgeInsets.zero,
          children: [
            header,
            PageBody(
              children: [
                SectionTitle(
                  page.unread == 0 ? 'All caught up' : '${page.unread} new',
                  trailing: page.unread == 0
                      ? null
                      : TextButton(
                          onPressed: () async {
                            await api.markNotificationsRead();
                            await reload();
                          },
                          child: const Text('Mark all as read'),
                        ),
                ),
                if (page.items.isEmpty)
                  const Panel(
                    child: EmptyState(
                      icon: AppIcons.bell,
                      title: 'No notifications yet',
                      message:
                          'Leave decisions, payslips, letters and company news appear here and on your phone.',
                    ),
                  )
                else
                  Panel(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        for (final (i, n) in page.items.indexed) ...[
                          if (i > 0)
                            const Divider(
                              height: 1,
                              indent: 70,
                              color: AppColors.line,
                            ),
                          _NotificationTile(
                            item: n,
                            look: _look(n.type),
                            onTap: n.read
                                ? null
                                : () async {
                                    await api.markNotificationsRead(n.id);
                                    await reload();
                                  },
                          ),
                        ],
                      ],
                    ),
                  ),
              ].animate(interval: 30.ms).fadeIn(duration: 250.ms),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item, required this.look, this.onTap});

  final AppNotification item;
  final (IconData, Color) look;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = look;
    return InkWell(
      onTap: onTap,
      child: Container(
        color: item.read
            ? Colors.transparent
            : AppColors.blue.withValues(alpha: 0.05),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: color, size: 21),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: TextStyle(
                            fontWeight: item.read
                                ? FontWeight.w600
                                : FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                      if (!item.read)
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(left: 8),
                          decoration: const BoxDecoration(
                            color: AppColors.magenta,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.body,
                    style: const TextStyle(
                      color: AppColors.body,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    Fmt.ago(item.createdAt),
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
