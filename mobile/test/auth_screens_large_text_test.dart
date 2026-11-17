import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:i4matrix_hr/core/theme/app_theme.dart';
import 'package:i4matrix_hr/data/services/api_client.dart';
import 'package:i4matrix_hr/data/services/hr_api.dart';
import 'package:i4matrix_hr/data/services/realtime_service.dart';
import 'package:i4matrix_hr/data/services/session_storage.dart';
import 'package:i4matrix_hr/state/auth_controller.dart';
import 'package:i4matrix_hr/ui/screens/login_screen.dart';
import 'package:i4matrix_hr/ui/screens/register_screen.dart';

/// Sign-in and sign-up must not overflow on a 360dp phone with large system
/// text (a real phone showed yellow/black overflow stripes at ×1.3).
void main() {
  Widget app(Widget screen, double scale) {
    final client = ApiClient(baseUrl: 'http://127.0.0.1:9');
    final api = HrApi(client);
    final realtime = RealtimeService();
    return MultiProvider(
      providers: [
        Provider<HrApi>.value(value: api),
        ChangeNotifierProvider<RealtimeService>.value(value: realtime),
        ChangeNotifierProvider(
          create: (_) =>
              AuthController(client, api, SessionStorage(), realtime),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(360, 800),
            padding: const EdgeInsets.only(top: 24),
            textScaler: TextScaler.linear(scale),
          ),
          child: screen,
        ),
      ),
    );
  }

  for (final scale in [1.0, 1.3, 1.6]) {
    for (final (name, screen) in [
      ('sign-in', const LoginScreen()),
      ('sign-up', const RegisterScreen()),
    ]) {
      testWidgets('$name fits at 360dp with text ×$scale', (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(app(screen, scale));
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
