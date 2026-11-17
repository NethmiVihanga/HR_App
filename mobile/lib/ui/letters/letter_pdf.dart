import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../data/models/hr_models.dart';

/// Renders an issued [Letter] as an A4 PDF on the company letterhead.
///
/// Everything printed comes from the letter's frozen snapshot, so the same
/// letter always looks the same, whoever opens it and whenever.
Future<Uint8List> buildLetterPdf(Letter l) async {
  Future<pw.Font> font(String file) async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/$file'));
  final regular = await font('Poppins-Regular.ttf');
  final medium = await font('Poppins-Medium.ttf');
  final bold = await font('Poppins-Bold.ttf');
  final logo = pw.MemoryImage(
    (await rootBundle.load('assets/images/mark.png')).buffer.asUint8List(),
  );

  const ink = PdfColor.fromInt(0xFF0F1B2D);
  const body = PdfColor.fromInt(0xFF3D4B60);
  const muted = PdfColor.fromInt(0xFF8A97AB);
  const blue = PdfColor.fromInt(0xFF1E88C7);
  const spectrum = [
    PdfColor.fromInt(0xFF0BA0D3),
    PdfColor.fromInt(0xFF1E88C7),
    PdfColor.fromInt(0xFF76B43A),
    PdfColor.fromInt(0xFFEDA324),
    PdfColor.fromInt(0xFFEB5A23),
    PdfColor.fromInt(0xFFDA1C7D),
  ];

  final longDate = DateFormat('d MMMM yyyy');
  String day(String ymd) => longDate.format(DateTime.parse(ymd));
  final money = NumberFormat('#,##0.00');

  final p = pw.TextStyle(
    font: regular,
    fontSize: 10.5,
    color: body,
    lineSpacing: 4,
  );
  final strong = p.copyWith(font: bold, color: ink);

  pw.Widget para(List<pw.InlineSpan> spans) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 11),
    child: pw.RichText(
      textAlign: pw.TextAlign.left,
      text: pw.TextSpan(style: p, children: spans),
    ),
  );
  pw.TextSpan t(String s) => pw.TextSpan(text: s);
  pw.TextSpan b(String s) => pw.TextSpan(text: s, style: strong);

  final name = l.employeeName;
  final first = name.trim().split(RegExp(r'\s+')).first;
  final role = l.designation ?? (l.isIntern ? 'Intern' : 'a member of staff');
  final dept = l.department;
  final inDept = dept == null ? '' : ' in the $dept department';
  final company = l.companyName;
  final idLabel = l.isIntern ? 'intern number' : 'employee number';
  final nic = (l.nic ?? '').isEmpty ? '' : ' (NIC/Passport ${l.nic})';

  String hours() {
    const names = [
      'Sunday',
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
    ];
    final d = [...l.workingDays]..sort();
    final consecutive = d.length > 1 && d.last - d.first == d.length - 1;
    final days = d.isEmpty
        ? 'on working days'
        : consecutive
        ? '${names[d.first]} to ${names[d.last]}'
        : d.map((i) => names[i]).join(', ');
    String time(String hhmm) =>
        DateFormat('h:mm a').format(DateFormat('HH:mm').parse(hhmm));
    return '${time(l.workStart)} to ${time(l.workEnd)}, $days';
  }

  // ---- letter text -----------------------------------------------------------
  final String title;
  final List<pw.Widget> paragraphs;
  final bool toEmployee = l.isAppointment;

  if (l.isAppointment && !l.isIntern) {
    title = 'Letter of Appointment';
    final pay = l.basicSalary > 0
        ? [
            t('Your monthly basic salary is '),
            b('${l.currency} ${money.format(l.basicSalary)}'),
            if (l.allowance > 0) ...[
              t(', together with fixed allowances of '),
              b('${l.currency} ${money.format(l.allowance)}'),
            ],
            t(
              ', payable monthly and subject to EPF, ETF and other statutory deductions.',
            ),
          ]
        : [
            t(
              'Your salary and benefits are as agreed with Human Resources and are paid monthly, subject to EPF, ETF and other statutory deductions.',
            ),
          ];
    paragraphs = [
      para([
        t('We are pleased to confirm your appointment as '),
        b(role),
        t('$inDept of $company, with effect from '),
        b(day(l.joinDate)),
        t('.'),
      ]),
      para([
        t('Your appointment is on a '),
        b('permanent'),
        t(' basis. Your $idLabel is '),
        b(l.employeeCode),
        t('.'),
      ]),
      para(pay),
      para([
        t(
          'Normal working hours are ${hours()}. Your attendance, leave and payslips are managed through the i4MatrixHR app.',
        ),
      ]),
      para([
        t(
          'We are delighted to welcome you to $company and wish you every success in your role.',
        ),
      ]),
    ];
  } else if (l.isAppointment) {
    title = 'Letter of Internship Appointment';
    paragraphs = [
      para([
        t('We are pleased to offer you an internship as '),
        b(role),
        t('$inDept of $company.'),
      ]),
      para([
        t('Your internship is for a period of '),
        b('six (6) months'),
        t(', from '),
        b(day(l.joinDate)),
        if (l.internshipEnd != null) ...[t(' to '), b(day(l.internshipEnd!))],
        t('. Your $idLabel is '),
        b(l.employeeCode),
        t('.'),
      ]),
      para([
        t('This is an '),
        b('unpaid internship'),
        t(': no salary or allowance is payable for this period.'),
      ]),
      para([
        t(
          'Working hours are ${hours()}. Your attendance and leave are managed through the i4MatrixHR app.',
        ),
      ]),
      para([
        t(
          'We look forward to working with you and hope this internship is a valuable learning experience.',
        ),
      ]),
    ];
  } else if (!l.isIntern) {
    title = 'Service Letter';
    paragraphs = [
      para([
        t('This is to certify that '),
        b(name),
        t('$nic, $idLabel '),
        b(l.employeeCode),
        t(', has been employed at $company as '),
        b(role),
        t('$inDept since '),
        b(day(l.joinDate)),
        t(
          ', on a permanent basis, and remains in our employment as of the date of this letter.',
        ),
      ]),
      para([
        t(
          'This letter is issued at the request of $first for the following purpose: ',
        ),
        b(l.purpose),
        t('. It carries no liability on the part of $company.'),
      ]),
    ];
  } else {
    title = 'Service Letter';
    paragraphs = [
      para([
        t('This is to certify that '),
        b(name),
        t('$nic, $idLabel '),
        b(l.employeeCode),
        t(', has been serving as '),
        b(role),
        t('$inDept of $company since '),
        b(day(l.joinDate)),
        t(' as an unpaid intern. The internship is for six (6) months'),
        if (l.internshipEnd != null) ...[
          t(' and is due to end on '),
          b(day(l.internshipEnd!)),
        ],
        t('.'),
      ]),
      para([
        t(
          'This letter is issued at the request of $first for the following purpose: ',
        ),
        b(l.purpose),
        t('. It carries no liability on the part of $company.'),
      ]),
    ];
  }

  // ---- layout ----------------------------------------------------------------
  final contact = [
    l.companyPhone,
    l.companyEmail,
    l.companyWebsite,
  ].where((s) => s.isNotEmpty).join('   |   ');

  pw.Widget strip() => pw.Row(
    children: [
      for (final c in spectrum)
        pw.Expanded(child: pw.Container(height: 4, color: c)),
    ],
  );

  final doc = pw.Document(
    title: '$title - $name',
    author: company,
    creator: 'i4MatrixHR',
  );
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          strip(),
          // Letterhead
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(48, 26, 48, 18),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Image(logo, width: 46, height: 46),
                pw.SizedBox(width: 14),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        company,
                        style: pw.TextStyle(
                          font: bold,
                          fontSize: 20,
                          color: ink,
                        ),
                      ),
                      if (l.companyAddress.isNotEmpty)
                        pw.Text(
                          l.companyAddress,
                          style: pw.TextStyle(
                            font: regular,
                            fontSize: 9,
                            color: muted,
                          ),
                        ),
                      if (contact.isNotEmpty)
                        pw.Text(
                          contact,
                          style: pw.TextStyle(
                            font: regular,
                            fontSize: 9,
                            color: muted,
                          ),
                        ),
                    ],
                  ),
                ),
                pw.Text(
                  'HUMAN RESOURCES',
                  style: pw.TextStyle(
                    font: medium,
                    fontSize: 8.5,
                    color: blue,
                    letterSpacing: 1.5,
                  ),
                ),
              ],
            ),
          ),
          pw.Container(
            margin: const pw.EdgeInsets.symmetric(horizontal: 48),
            height: 0.8,
            color: const PdfColor.fromInt(0xFFE3E9F1),
          ),
          // Body
          pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(48, 22, 48, 0),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    children: [
                      pw.Text(
                        'Ref: ${l.refNo}',
                        style: p.copyWith(fontSize: 9.5),
                      ),
                      pw.Spacer(),
                      pw.Text(
                        longDate.format(l.issuedAt),
                        style: p.copyWith(fontSize: 9.5),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 22),
                  if (toEmployee) ...[
                    pw.Text(name, style: strong),
                    if ((l.nic ?? '').isNotEmpty)
                      pw.Text('NIC/Passport: ${l.nic}', style: p),
                    if ((l.address ?? '').isNotEmpty)
                      pw.Text(l.address!, style: p),
                    pw.SizedBox(height: 16),
                    pw.Text('Dear $first,', style: p),
                  ] else
                    pw.Text('${l.addressedTo},', style: strong),
                  pw.SizedBox(height: 18),
                  pw.Center(
                    child: pw.Text(
                      title.toUpperCase(),
                      style: pw.TextStyle(
                        font: bold,
                        fontSize: 13,
                        color: ink,
                        letterSpacing: 1.2,
                        decoration: pw.TextDecoration.underline,
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 18),
                  ...paragraphs,
                  pw.SizedBox(height: 12),
                  pw.Text(
                    toEmployee ? 'Yours sincerely,' : 'Yours faithfully,',
                    style: p,
                  ),
                  pw.SizedBox(height: 46),
                  pw.Container(width: 170, height: 0.8, color: muted),
                  pw.SizedBox(height: 6),
                  if (l.signatoryName.isNotEmpty)
                    pw.Text(l.signatoryName, style: strong),
                  pw.Text(l.signatoryTitle, style: p),
                  pw.Text(company, style: p),
                ],
              ),
            ),
          ),
          // Footer
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(48, 0, 48, 14),
            child: pw.Text(
              'Issued through i4MatrixHR  |  Reference ${l.refNo}  |  '
              'To confirm this letter, contact $company Human Resources.',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(font: regular, fontSize: 7.5, color: muted),
            ),
          ),
          strip(),
        ],
      ),
    ),
  );
  return doc.save();
}
