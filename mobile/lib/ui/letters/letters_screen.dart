import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/hr_models.dart';
import '../../data/services/api_client.dart';
import '../../data/services/hr_api.dart';
import '../../state/auth_controller.dart';
import '../widgets/app_text_field.dart';
import '../widgets/auth_header.dart' show FormErrorBanner;
import '../widgets/buttons.dart';
import '../widgets/kit.dart';
import '../widgets/live_loader.dart';
import 'letter_pdf.dart';

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

// ---------------------------------------------------------------------------
// Employee: my letters + request a new one
// ---------------------------------------------------------------------------
class MyLettersScreen extends StatelessWidget {
  const MyLettersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const header = BrandHeader(
      title: 'Letters',
      subtitle: 'Appointment and service letters',
      showBack: true,
    );
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: LiveLoader<List<Letter>>(
        load: context.read<HrApi>().myLetters,
        topics: const {'letter'},
        header: header,
        builder: (context, letters, _) => ListView(
          padding: EdgeInsets.zero,
          children: [
            header,
            PageBody(
              children: [
                const SectionTitle('Get a letter'),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _LetterTypeCard(
                          icon: AppIcons.badge,
                          title: 'Appointment letter',
                          description: 'Your role, start date and terms',
                          color: AppColors.blue,
                          onTap: () => _open(
                            context,
                            const LetterRequestScreen(type: 'appointment'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _LetterTypeCard(
                          icon: AppIcons.verified,
                          title: 'Service letter',
                          description:
                              'Proof you work here, for banks, visas or studies',
                          color: AppColors.green,
                          onTap: () => _open(
                            context,
                            const LetterRequestScreen(type: 'service'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SectionTitle(
                  'My letters',
                  trailing: Text(
                    '${letters.length}',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                ),
                if (letters.isEmpty)
                  const Panel(
                    child: EmptyState(
                      icon: AppIcons.note,
                      title: 'No letters yet',
                      message:
                          'Fill a short form and your letter is ready as a PDF straight away.',
                    ),
                  )
                else
                  for (final l in letters) ...[
                    LetterTile(letter: l),
                    const SizedBox(height: 10),
                  ],
              ].animate(interval: 30.ms).fadeIn(duration: 300.ms),
            ),
          ],
        ),
      ),
    );
  }
}

class _LetterTypeCard extends StatelessWidget {
  const _LetterTypeCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
        ),
        const SizedBox(height: 4),
        Text(
          description,
          style: const TextStyle(
            color: AppColors.body,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              'Request',
              style: TextStyle(
                color: color == AppColors.green ? AppColors.greenDark : color,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              AppIcons.forward,
              size: 15,
              color: color == AppColors.green ? AppColors.greenDark : color,
            ),
          ],
        ),
      ],
    ),
  );
}

/// One issued letter in a list; opens the PDF.
class LetterTile extends StatelessWidget {
  const LetterTile({
    super.key,
    required this.letter,
    this.showEmployee = false,
  });

  final Letter letter;
  final bool showEmployee;

  @override
  Widget build(BuildContext context) {
    final l = letter;
    final color = l.isAppointment ? AppColors.blue : AppColors.green;
    return Panel(
      onTap: () => _open(context, LetterViewScreen(letter: l)),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          if (showEmployee)
            Avatar(
              _initials(l.employeeName),
              size: 44,
              seed: l.employeeCode,
              userId: l.userId,
            )
          else
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                l.isAppointment ? AppIcons.badge : AppIcons.verified,
                color: color,
                size: 22,
              ),
            ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  showEmployee ? l.employeeName : l.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                Text(
                  [if (showEmployee) l.title, l.purpose].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.body, fontSize: 12.5),
                ),
                Text(
                  '${l.refNo} · ${DateFormat('d MMM yyyy').format(l.issuedAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          if (l.isIntern) ...[
            const StatusChip('pending', label: 'Intern', dense: true),
            const SizedBox(width: 4),
          ],
          const Icon(AppIcons.chevronRight, color: AppColors.muted),
        ],
      ),
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.take(2).map((p) => p.isEmpty ? '' : p[0]).join().toUpperCase();
  }
}

// ---------------------------------------------------------------------------
// The form
// ---------------------------------------------------------------------------
class LetterRequestScreen extends StatefulWidget {
  const LetterRequestScreen({super.key, this.type = 'service'});

  final String type;

  @override
  State<LetterRequestScreen> createState() => _LetterRequestScreenState();
}

class _LetterRequestScreenState extends State<LetterRequestScreen> {
  final _form = GlobalKey<FormState>();
  late String _type = widget.type;
  final _purpose = TextEditingController();
  final _to = TextEditingController();
  final _nic = TextEditingController();
  final _address = TextEditingController();
  bool _busy = false;
  String? _error;

  static const _purposes = [
    'Bank account',
    'Bank loan',
    'Visa application',
    'Higher studies',
    'Personal records',
  ];

  @override
  void dispose() {
    for (final c in [_purpose, _to, _nic, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final letter = await context.read<HrApi>().requestLetter(
        type: _type,
        purpose: _purpose.text.trim(),
        addressedTo: _type == 'service' ? _to.text.trim() : '',
        nic: _nic.text.trim(),
        address: _type == 'appointment' ? _address.text.trim() : '',
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => LetterViewScreen(letter: letter, justIssued: true),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    final text = Theme.of(context).textTheme;
    final appointment = _type == 'appointment';

    Widget detail(String label, String? value) => AmountRow(
      label,
      (value == null || value.isEmpty) ? 'Not set' : value,
      color: (value == null || value.isEmpty) ? AppColors.magenta : null,
    );

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const BrandHeader(
            title: 'Request a letter',
            subtitle: 'Ready as a PDF straight away',
            showBack: true,
          ),
          Form(
            key: _form,
            child: PageBody(
              children: [
                const SectionTitle('Which letter?'),
                ChoiceSegment<String>(
                  value: _type,
                  onChanged: (v) => setState(() => _type = v),
                  options: const [
                    ChoiceOption(
                      'appointment',
                      'Appointment',
                      subtitle: 'Role, start date, terms',
                      icon: AppIcons.badge,
                    ),
                    ChoiceOption(
                      'service',
                      'Service',
                      subtitle: 'Proof of employment',
                      icon: AppIcons.verified,
                    ),
                  ],
                ),
                const SectionTitle('About the letter'),
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                        label: 'What is it for?',
                        icon: AppIcons.note,
                        controller: _purpose,
                        textCapitalization: TextCapitalization.sentences,
                        validator: (v) => (v ?? '').trim().length < 2
                            ? 'Tell us what the letter is for'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final p in _purposes)
                            ActionChip(
                              label: Text(p),
                              labelStyle: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                              backgroundColor: AppColors.field,
                              side: BorderSide.none,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              onPressed: () =>
                                  setState(() => _purpose.text = p),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (!appointment) ...[
                        AppTextField(
                          label: 'Addressed to',
                          optional: true,
                          icon: AppIcons.email,
                          controller: _to,
                          textCapitalization: TextCapitalization.words,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Leave empty for "To whom it may concern", or enter e.g. "The Manager, Bank of Ceylon".',
                          style: text.bodySmall?.copyWith(
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],
                      AppTextField(
                        label: 'NIC or passport number',
                        optional: true,
                        icon: AppIcons.badge,
                        controller: _nic,
                        textCapitalization: TextCapitalization.characters,
                      ),
                      if (appointment) ...[
                        const SizedBox(height: 18),
                        AppTextField(
                          label: 'Your home address',
                          optional: true,
                          icon: AppIcons.department,
                          controller: _address,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                        ),
                      ],
                    ],
                  ),
                ),
                const SectionTitle('Printed from your HR record'),
                Panel(
                  child: Column(
                    children: [
                      detail('Name', user?.fullName),
                      detail('Employee ID', user?.employeeCode),
                      detail('Job title', user?.designation),
                      detail('Department', user?.department),
                      detail(
                        'Joined',
                        user?.joinDate == null
                            ? null
                            : Fmt.date(user!.joinDate!),
                      ),
                      detail(
                        'Employment',
                        user == null
                            ? null
                            : user.isIntern
                            ? 'Intern (unpaid, 6 months)'
                            : 'Permanent',
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Something wrong or missing? Ask HR to update your profile before requesting.',
                        style: text.bodySmall?.copyWith(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                FormErrorBanner(message: _error),
                GradientButton(
                  label: 'Get my letter',
                  icon: AppIcons.forward,
                  loading: _busy,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// The PDF
// ---------------------------------------------------------------------------
class LetterViewScreen extends StatelessWidget {
  const LetterViewScreen({
    super.key,
    required this.letter,
    this.justIssued = false,
  });

  final Letter letter;
  final bool justIssued;

  @override
  Widget build(BuildContext context) {
    final file =
        'i4Matrix-${letter.isAppointment ? 'Appointment' : 'Service'}-Letter-${letter.employeeCode}.pdf';
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          BrandHeader(
            title: letter.title,
            subtitle: justIssued ? 'Issued just now' : letter.refNo,
            showBack: true,
          ),
          Expanded(
            child: PdfPreview(
              build: (_) => buildLetterPdf(letter),
              pdfFileName: file,
              canChangePageFormat: false,
              canChangeOrientation: false,
              canDebug: false,
              allowPrinting: true,
              allowSharing: true,
              scrollViewDecoration: const BoxDecoration(
                color: AppColors.canvas,
              ),
              pdfPreviewPageDecoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.navy.withValues(alpha: 0.12),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              loadingWidget: const CircularProgressIndicator(),
              onError: (context, error) {
                debugPrint('Letter PDF failed: $error');
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: EmptyState(
                    icon: AppIcons.error,
                    title: 'Could not show the letter',
                    message:
                        'Please try again. If it keeps happening, tell HR.',
                    action: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                          builder: (_) => LetterViewScreen(letter: letter),
                        ),
                      ),
                      icon: const Icon(AppIcons.refresh),
                      label: const Text('Try again'),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Admin: every letter issued
// ---------------------------------------------------------------------------
class AdminLettersScreen extends StatelessWidget {
  const AdminLettersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const header = BrandHeader(
      title: 'Letters',
      subtitle: 'Every letter issued to the team',
      showBack: true,
    );
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: LiveLoader<List<Letter>>(
        load: context.read<HrApi>().allLetters,
        topics: const {'letter'},
        header: header,
        builder: (context, letters, _) => ListView(
          padding: EdgeInsets.zero,
          children: [
            header,
            PageBody(
              children: [
                const SizedBox(height: 16),
                if (letters.isEmpty)
                  const Panel(
                    child: EmptyState(
                      icon: AppIcons.note,
                      title: 'No letters issued yet',
                      message:
                          'Employees request appointment and service letters from the app; they show up here.',
                    ),
                  )
                else
                  for (final l in letters) ...[
                    LetterTile(letter: l, showEmployee: true),
                    const SizedBox(height: 10),
                  ],
              ].animate(interval: 30.ms).fadeIn(duration: 300.ms),
            ),
          ],
        ),
      ),
    );
  }
}
