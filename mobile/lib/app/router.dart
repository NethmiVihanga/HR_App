import 'package:flutter/material.dart';

import '../ui/screens/admin/admin_shell.dart';
import '../ui/screens/employee/employee_shell.dart';
import '../ui/screens/login_screen.dart';
import '../ui/screens/register_screen.dart';
import '../ui/screens/splash_screen.dart';
import '../ui/screens/welcome_screen.dart';

/// Lets non-widget code (e.g. session expiry) navigate.
final navigatorKey = GlobalKey<NavigatorState>();

abstract final class AppRoutes {
  static const splash = '/';
  static const welcome = '/welcome';
  static const login = '/login';
  static const register = '/register';
  static const employee = '/employee';
  static const admin = '/admin';

  static String homeFor({required bool isAdmin}) => isAdmin ? admin : employee;
}

Route<dynamic> onGenerateRoute(RouteSettings settings) {
  switch (settings.name) {
    case AppRoutes.welcome:
      return _fade(settings, const WelcomeScreen());
    case AppRoutes.employee:
      return _fade(settings, const EmployeeShell());
    case AppRoutes.admin:
      return _fade(settings, const AdminShell());
    case AppRoutes.login:
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => const LoginScreen(),
      );
    case AppRoutes.register:
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => RegisterScreen(
          initialRole: settings.arguments is String
              ? settings.arguments! as String
              : 'employee',
        ),
      );
    case AppRoutes.splash:
    default:
      return _fade(settings, const SplashScreen());
  }
}

/// Soft fade + rise, used when the whole context changes (splash → app).
PageRouteBuilder<void> _fade(RouteSettings settings, Widget page) {
  return PageRouteBuilder<void>(
    settings: settings,
    transitionDuration: const Duration(milliseconds: 550),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}
