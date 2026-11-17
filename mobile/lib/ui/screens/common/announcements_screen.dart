import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../data/models/hr_models.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/hr_api.dart';
import '../../../state/auth_controller.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_header.dart';
import '../../widgets/buttons.dart';
import '../../widgets/hr_widgets.dart';
import '../../widgets/kit.dart';
import '../../widgets/live_loader.dart';

class AnnouncementsScreen extends StatelessWidget {
  const AnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AuthController>().isAdmin;
    const header = BrandHeader(
      showBack: true,
      title: 'Announcements',
      subtitle: 'News from HR',
      actions: [LiveBadge()],
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        floatingActionButton: isAdmin
            ? FloatingActionButton.extended(
                onPressed: () => showAppSheet<void>(
                  context,
                  title: 'New announcement',
                  builder: (_) => const _PostForm(),
                ),
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
                icon: const Icon(AppIcons.announcement),
                label: const Text('Post'),
              )
            : null,
        body: LiveLoader<List<Announcement>>(
          load: context.read<HrApi>().announcements,
          topics: const {'announcement'},
          header: header,
          builder: (context, list, reload) => ListView(
            padding: EdgeInsets.zero,
            children: [
              header,
              PageBody(
                children: [
                  const SizedBox(height: 16),
                  if (list.isEmpty)
                    const Panel(
                      child: EmptyState(
                        icon: AppIcons.announcement,
                        title: 'No announcements yet',
                      ),
                    )
                  else
                    for (final a in list) ...[
                      AnnouncementTile(
                        item: a,
                        onDelete: isAdmin
                            ? () => _delete(context, a, reload)
                            : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                  const SizedBox(height: 70),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    Announcement a,
    Future<void> Function() reload,
  ) async {
    final ok = await confirmAction(
      context,
      title: 'Delete announcement?',
      message: a.title,
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await context.read<HrApi>().deleteAnnouncement(a.id);
      await reload();
    } on ApiException catch (e) {
      if (context.mounted) showSnack(context, e.message, error: true);
    }
  }
}

class _PostForm extends StatefulWidget {
  const _PostForm();

  @override
  State<_PostForm> createState() => _PostFormState();
}

class _PostFormState extends State<_PostForm> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    if (_title.text.trim().length < 3 || _body.text.trim().isEmpty) {
      return setState(() => _error = 'Add a title and a message.');
    }
    setState(() => _busy = true);
    try {
      await context.read<HrApi>().addAnnouncement(
        _title.text.trim(),
        _body.text.trim(),
      );
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, 'Announcement posted to everyone');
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
      AppTextField(
        label: 'Title',
        icon: AppIcons.title,
        controller: _title,
        textCapitalization: TextCapitalization.sentences,
      ),
      const SizedBox(height: 16),
      const FieldLabel('Message'),
      const SizedBox(height: 8),
      TextField(
        controller: _body,
        minLines: 4,
        maxLines: 8,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(),
      ),
      const SizedBox(height: 20),
      FormErrorBanner(message: _error),
      GradientButton(
        label: 'Post announcement',
        icon: AppIcons.send,
        loading: _busy,
        onPressed: _post,
      ),
    ],
  );
}
