import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../state/auth_controller.dart';
import 'router.dart';

class I4MatrixApp extends StatefulWidget {
  const I4MatrixApp({super.key});

  @override
  State<I4MatrixApp> createState() => _I4MatrixAppState();
}

class _I4MatrixAppState extends State<I4MatrixApp> {
  @override
  void initState() {
    super.initState();
    // If the server rejects our session (expired, or HR deactivated the
    // account), go back to the login screen from wherever the user is.
    context.read<AuthController>().onExpired = () => navigatorKey.currentState
        ?.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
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
