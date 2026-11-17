import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../data/services/realtime_service.dart';
import '../state/auth_controller.dart';
import 'router.dart';

class I4MatrixApp extends StatefulWidget {
  const I4MatrixApp({super.key});

  @override
  State<I4MatrixApp> createState() => _I4MatrixAppState();
}

class _I4MatrixAppState extends State<I4MatrixApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Coming back to the app: refresh anything that changed meanwhile.
    final realtime = context.read<RealtimeService>();
    _lifecycle = AppLifecycleListener(onResume: realtime.resumed);
    // If the server rejects our session (expired, or HR deactivated the
    // account), go back to the login screen from wherever the user is.
    context.read<AuthController>().onExpired = () => navigatorKey.currentState
        ?.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'i4MatrixHR',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: AppTheme.light(),
      initialRoute: AppRoutes.splash,
      onGenerateRoute: onGenerateRoute,
      // Auth-gated app: always boot through the splash, even when the web URL
      // carries a deep link like /#/welcome (otherwise the splash would sit
      // underneath that page and navigate over it a few seconds later).
      onGenerateInitialRoutes: (_) => [
        onGenerateRoute(const RouteSettings(name: AppRoutes.splash)),
      ],
    );
  }
}
