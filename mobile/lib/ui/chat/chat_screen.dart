import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../data/models/app_user.dart';
import '../../data/models/hr_models.dart';
import '../../data/services/api_client.dart';
import '../../data/services/hr_api.dart';
import '../../data/services/realtime_service.dart';
import '../../state/auth_controller.dart';
import '../widgets/kit.dart';

/// One group chat for everyone at i4Matrix, updating live (like a WhatsApp
/// group). New messages also arrive as phone notifications.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  List<ChatMessage>? _messages;
  String? _error;
  bool _sending = false;
  StreamSubscription<RealtimeEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = context
        .read<RealtimeService>()
        .events
        .where((e) => e.type == 'chat' || e.type == 'reconnected')
        .listen((_) => _load());
  }

  @override
  void dispose() {
    _sub?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await context.read<HrApi>().chatMessages();
      if (mounted) {
        setState(() {
          _messages = list;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await context.read<HrApi>().sendChat(text);
      _input.clear();
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete(ChatMessage m) async {
    final ok = await confirmAction(
      context,
      title: 'Delete this message?',
      message: 'It is removed for everyone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<HrApi>().deleteChat(m.id);
      await _load();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthController>().user;
    final messages = _messages;
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          const BrandHeader(
            title: 'Team chat',
            subtitle: 'Everyone at i4Matrix',
            showBack: true,
            actions: [LiveBadge()],
          ),
          Expanded(
            child: messages == null
                ? Center(
                    child: _error == null
                        ? const CircularProgressIndicator()
                        : ErrorView(message: _error!, onRetry: _load),
                  )
                : messages.isEmpty
                ? const EmptyState(
                    icon: AppIcons.chat,
                    title: 'Say hello to the team',
                    message: 'Messages here are seen by everyone at i4Matrix.',
                  )
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                    itemCount: messages.length,
                    itemBuilder: (context, i) {
                      // reverse: index 0 is the newest message
                      final m = messages[messages.length - 1 - i];
                      final older = i + 1 < messages.length
                          ? messages[messages.length - 2 - i]
                          : null;
                      final newDay =
                          older == null ||
                          !_sameDay(older.createdAt, m.createdAt);
                      final sameAuthor = !newDay && older.userId == m.userId;
                      final mine = m.userId == me?.id;
                      return Column(
                        children: [
                          if (newDay) _DaySeparator(date: m.createdAt),
                          _Bubble(
                            message: m,
                            mine: mine,
                            showName: !mine && !sameAuthor,
                            onLongPress: mine || (me?.isAdmin ?? false)
                                ? () => _delete(m)
                                : null,
                          ),
                        ],
                      );
                    },
                  ),
          ),
          _InputBar(controller: _input, sending: _sending, onSend: _send),
        ],
      ),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(date.year, date.month, date.day);
    final label = d == today
        ? 'Today'
        : d == today.subtract(const Duration(days: 1))
        ? 'Yesterday'
        : DateFormat('EEE, d MMM').format(date);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.line),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.body,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.mine,
    required this.showName,
    this.onLongPress,
  });

  final ChatMessage message;
  final bool mine;
  final bool showName;
  final VoidCallback? onLongPress;

  static const _nameColors = [
    AppColors.blue,
    AppColors.greenDark,
    AppColors.magenta,
    AppColors.orange,
    AppColors.cyan,
    AppColors.amberDark,
  ];

  @override
  Widget build(BuildContext context) {
    final m = message;
    final time = DateFormat('h:mm a').format(m.createdAt);
    final nameColor =
        _nameColors[m.userId.codeUnits.fold(0, (a, b) => a + b) %
            _nameColors.length];
    final bubble = GestureDetector(
      onLongPress: onLongPress,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.74,
        ),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
        decoration: BoxDecoration(
          gradient: mine ? AppColors.buttonGradient : null,
          color: mine ? null : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 6),
            bottomRight: Radius.circular(mine ? 6 : 18),
          ),
          border: mine ? null : Border.all(color: AppColors.line),
        ),
        // As wide as the message (no wider), up to 74% of the screen.
        child: IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showName)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    m.role == 'admin' ? '${m.name} · HR' : m.name,
                    style: TextStyle(
                      color: nameColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              Text(
                m.text,
                style: TextStyle(
                  color: mine ? Colors.white : AppColors.ink,
                  fontSize: 14.5,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                time,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 10.5,
                  color: mine ? Colors.white70 : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(top: showName || mine ? 6 : 2),
      child: Row(
        mainAxisAlignment: mine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!mine) ...[
            SizedBox(
              width: 34,
              child: showName
                  ? Avatar(
                      initialsOf(m.name),
                      size: 32,
                      seed: m.userId,
                      userId: m.userId,
                    )
                  : null,
            ),
            const SizedBox(width: 6),
          ],
          Flexible(child: bubble),
        ],
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Message',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: const BorderSide(color: AppColors.blue),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: 'Send',
                child: Material(
                  color: AppColors.blue,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: sending ? null : onSend,
                    child: SizedBox.square(
                      dimension: 48,
                      child: sending
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              AppIcons.send,
                              color: Colors.white,
                              size: 22,
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
