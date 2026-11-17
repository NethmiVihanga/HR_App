import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// Form validators. Rules mirror the backend (backend/src/validation/schemas.js).
abstract final class Validators {
  // Letters/digits/._%+- before @, a dotted domain, and a 2+ letter TLD.
  static final _email = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}$',
  );

  /// Numbers without a country code are read as Sri Lankan (077 123 4567).
  static const defaultCountry = IsoCode.LK;

  static String? fullName(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return 'Please enter your full name';
    if (value.length < 2) return 'Name is too short';
    if (value.length > 80) return 'Name is too long';
    return null;
  }

  static String? email(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return 'Please enter your email';
    if (!_email.hasMatch(value) || value.contains('..')) {
      return 'Enter a valid email address';
    }
    return null;
  }

  static PhoneNumber? _parse(String value) {
    try {
      return PhoneNumber.parse(value, callerCountry: defaultCountry);
    } catch (_) {
      return null;
    }
  }

  /// A real mobile number (required).
  static String? mobile(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return 'Please enter your mobile number';
    final p = _parse(value);
    if (p == null || !p.isValid(type: PhoneNumberType.mobile)) {
      return 'Enter a valid mobile number, e.g. 077 123 4567';
    }
    return null;
  }

  /// Any valid phone number, or empty.
  static String? phone(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return null;
    final p = _parse(value);
    if (p == null || !p.isValid()) return 'Enter a valid phone number';
    return null;
  }

  /// '077 123 4567' → '+94771234567' (what the API stores).
  static String normalizePhone(String value) =>
      _parse(value.trim())?.international ?? value.trim();

  /// '+94771234567' → '+94 77 123 4567' for display.
  static String displayPhone(String value) {
    final p = _parse(value);
    if (p == null) return value;
    return '+${p.countryCode} ${p.formatNsn(format: NsnFormat.national).replaceFirst(RegExp(r'^0'), '')}';
  }

  static String? loginPassword(String? v) {
    if ((v ?? '').isEmpty) return 'Please enter your password';
    return null;
  }

  static String? newPassword(String? v) {
    final value = v ?? '';
    if (value.isEmpty) return 'Please create a password';
    if (value.length < 8) return 'Use at least 8 characters';
    if (!RegExp(r'[A-Za-z]').hasMatch(value) ||
        !RegExp(r'\d').hasMatch(value)) {
      return 'Include at least one letter and one number';
    }
    return null;
  }

  /// 0 (empty) to 4 (strong).
  static int passwordStrength(String value) {
    if (value.isEmpty) return 0;
    var score = 0;
    if (value.length >= 8) score++;
    final mixedCase =
        RegExp(r'[a-z]').hasMatch(value) && RegExp(r'[A-Z]').hasMatch(value);
    if (mixedCase) score++;
    if (RegExp(r'\d').hasMatch(value)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(value)) score++;
    if (value.length < 6) score = 1;
    return score.clamp(1, 4);
  }

  /// 'jane.perera@gmail.com' → 'j•••••••••@gmail.com'
  static String maskEmail(String email) {
    final at = email.indexOf('@');
    if (at <= 1) return email;
    return '${email[0]}${'•' * (at - 1)}${email.substring(at)}';
  }
}
