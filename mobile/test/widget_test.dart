import 'package:flutter_test/flutter_test.dart';
import 'package:i4matrix_hr/core/utils/validators.dart';
import 'package:i4matrix_hr/data/models/app_user.dart';

void main() {
  group('Validators', () {
    test('email', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('nope'), isNotNull);
      expect(Validators.email('jane@i4matrix.com'), isNull);
    });

    test('new password needs 8+ chars with a letter and a number', () {
      expect(Validators.newPassword('short1'), isNotNull);
      expect(Validators.newPassword('allletters'), isNotNull);
      expect(Validators.newPassword('12345678'), isNotNull);
      expect(Validators.newPassword('secure123'), isNull);
    });

    test('phone is optional but validated when present', () {
      expect(Validators.phone(''), isNull);
      expect(Validators.phone('abc'), isNotNull);
      expect(Validators.phone('+94 77 123 4567'), isNull);
    });

    test('mobile numbers are real Sri Lankan / international mobiles', () {
      expect(Validators.mobile(''), isNotNull);
      expect(Validators.mobile('12345'), isNotNull);
      expect(Validators.mobile('0771234'), isNotNull, reason: 'too short');
      expect(
        Validators.mobile('011 234 5678'),
        isNotNull,
        reason: 'Colombo landline, not a mobile',
      );
      expect(Validators.mobile('077 123 4567'), isNull);
      expect(Validators.mobile('+94 71 234 5678'), isNull);
      expect(Validators.normalizePhone('077 123 4567'), '+94771234567');
      expect(Validators.displayPhone('+94771234567'), startsWith('+94 77'));
    });

    test('emails must look deliverable', () {
      expect(Validators.email('jane@gmail'), isNotNull);
      expect(Validators.email('jane..p@gmail.com'), isNotNull);
      expect(Validators.email('jane perera@gmail.com'), isNotNull);
      expect(Validators.email('jane.perera@i4matrix.lk'), isNull);
      expect(Validators.maskEmail('jane@gmail.com'), 'j•••@gmail.com');
    });

    test('password strength scale', () {
      expect(Validators.passwordStrength(''), 0);
      expect(Validators.passwordStrength('abc'), 1);
      expect(Validators.passwordStrength('Secure123!'), 4);
    });
  });

  group('AppUser', () {
    test('parses API json and derives initials / first name', () {
      final user = AppUser.fromJson({
        'id': 'u1',
        'fullName': 'Jane Ann Perera',
        'email': 'jane@i4matrix.com',
        'employeeCode': 'I4M-ABC123',
        'role': 'employee',
        'department': 'Software Engineering',
        'createdAt': '2026-11-16T10:00:00.000Z',
      });
      expect(user.firstName, 'Jane');
      expect(user.initials, 'JA');
      expect(user.department, 'Software Engineering');
      expect(user.createdAt, isNotNull);
    });
  });
}
