import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i4matrix_hr/ui/widgets/auth_header.dart';

/// The auth header must never overflow, whatever the screen width or the
/// user's system font size (a fixed-height version overflowed by 2px).
void main() {
  const cases = [
    // (title, subtitle, min height) — as used by the login and register screens
    (
      'Welcome back!',
      'Sign in to continue to your\ni4Matrix HR workspace.',
      270.0,
    ),
    (
      'Create your account',
      'Join your team on i4Matrix HR\nin less than a minute.',
      256.0,
    ),
  ];

  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final (title, subtitle, height) in cases) {
        testWidgets('"$title" fits at ${width.toInt()}px, text ×$scale', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 900),
                  padding: const EdgeInsets.only(top: 40), // status bar
                  textScaler: TextScaler.linear(scale),
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: AuthHeader(
                      title: title,
                      subtitle: subtitle,
                      height: height,
                      onBack: () {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump(
            const Duration(seconds: 2),
          ); // let entrance animations finish

          expect(tester.takeException(), isNull);
          // The header sizes itself to its content and shows everything.
          expect(find.text(title), findsOneWidget);
          final header = tester.getRect(find.byType(AuthHeader));
          final titleRect = tester.getRect(find.text(title));
          expect(header.contains(titleRect.bottomRight), isTrue);

          await tester.pumpWidget(
            const SizedBox(),
          ); // dispose repeating animations
        });
      }
    }
  }
}
