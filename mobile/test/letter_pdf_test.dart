import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:i4matrix_hr/data/models/hr_models.dart';
import 'package:i4matrix_hr/ui/letters/letter_pdf.dart';

Letter letter({required String type, required bool intern}) => Letter({
  'id': 'l1',
  'type': type,
  'refNo': 'I4M/${type == 'appointment' ? 'AL' : 'SL'}/2026/K7Q2X',
  'purpose': 'Bank account',
  'addressedTo': 'To whom it may concern',
  'nic': '200012345678',
  'address': 'No. 5, Temple Road, Kandy',
  'issuedAt': '2026-11-16T09:00:00Z',
  'snapshot': {
    'employee': {
      'fullName': 'Kavindi Perera',
      'employeeCode': 'I4M-7KQ2XA',
      'designation': intern ? 'Intern' : 'Flutter Developer',
      'department': 'Mobile App Development',
      'joinDate': '2026-11-16',
      'employmentType': intern ? 'intern' : 'permanent',
      'internshipEnd': intern ? '2027-05-15' : null,
      'basicSalary': intern ? 0 : 120000,
      'allowance': intern ? 0 : 10000,
    },
    'company': {
      'name': 'i4Matrix',
      'address': 'No. 1, Galle Road, Colombo 03',
      'phone': '+94 11 234 5678',
      'email': 'hr@i4matrix.com',
      'website': '',
      'signatoryName': 'Nadeesha Silva',
      'signatoryTitle': 'Human Resources Manager',
      'currency': 'LKR',
      'workStart': '09:00',
      'workEnd': '17:00',
      'workingDays': [1, 2, 3, 4, 5],
    },
  },
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final type in ['appointment', 'service']) {
    for (final intern in [false, true]) {
      test(
        '$type letter for ${intern ? 'an intern' : 'permanent staff'} renders a PDF',
        () async {
          final bytes = await buildLetterPdf(
            letter(type: type, intern: intern),
          );
          expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
          expect(
            bytes.length,
            greaterThan(10000),
            reason: 'fonts and logo embedded',
          );
        },
      );
    }
  }

  test('letter model reads the frozen snapshot', () {
    final l = letter(type: 'service', intern: true);
    expect(l.title, 'Service letter');
    expect(l.isIntern, isTrue);
    expect(l.internshipEnd, '2027-05-15');
    expect(l.companyWebsite, '');
    expect(l.workingDays, [1, 2, 3, 4, 5]);
  });
}
