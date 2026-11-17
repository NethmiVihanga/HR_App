import 'package:flutter/foundation.dart';

abstract final class ApiConfig {
  /// Override at build time:
  /// `flutter run --dart-define=API_BASE_URL=http://192.168.1.20:4000`
  static const _override = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    // The Android emulator reaches the host machine through 10.0.2.2.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:4000';
    }
    return 'http://localhost:4000';
  }

  /// Live-update socket on the same server: ws(s)://host:port/ws
  static String get wsUrl =>
      '${baseUrl.replaceFirst(RegExp(r'^http'), 'ws')}/ws';

  static const timeout = Duration(seconds: 30);

  /// A free hosted server sleeps when unused and takes up to a minute to
  /// wake; the splash screen waits this long for it.
  static const wakeTimeout = Duration(seconds: 90);
}
