import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../data/services/hr_api.dart';
import '../../data/services/realtime_service.dart';
import '../../state/auth_controller.dart';
import '../widgets/brand_logo.dart';
import '../widgets/kit.dart' show SoftGlow;

/// Branded launch screen: navy, the i4Matrix mark on a white tile, the name
/// and a quiet loader while the saved session is restored.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const _minDisplay = Duration(milliseconds: 2400);

  @override
  void initState() {
    super.initState();
    _boot();
  }

  bool _slow = false;

  Future<void> _boot() async {
    final auth = context.read<AuthController>();
    final api = context.read<HrApi>();
    final realtime = context.read<RealtimeService>();
    // If the server is waking up (free hosting), say so instead of looking
    // frozen.
    final slow = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _slow = true);
    });
    await Future.wait([
      api
          .wakeServer()
          .then((health) {
            // How live updates arrive from this server (socket or push).
            realtime.viaPush = health?['live'] == 'push';
            return auth.restoreSession();
          })
          .catchError((_) {}),
      Future<void>.delayed(_minDisplay),
    ]);
    slow.cancel();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(
      auth.isAuthenticated
          ? AppRoutes.homeFor(isAdmin: auth.isAdmin)
          : AppRoutes.welcome,
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.navy,
      ),
      child: Scaffold(
        backgroundColor: AppColors.navy,
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.navy, Color(0xFF0B3A66)],
            ),
          ),
          child: Stack(
            children: [
              const Positioned(
                right: -120,
                top: -100,
                child: SoftGlow(
                  size: 380,
                  color: AppColors.cyan,
                  opacity: 0.22,
                ),
              ),
              const Positioned(
                left: -140,
                bottom: -160,
                child: SoftGlow(
                  size: 380,
                  color: AppColors.blue,
                  opacity: 0.22,
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                          width: 112,
                          height: 112,
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(30),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.28),
                                blurRadius: 40,
                                offset: const Offset(0, 18),
                              ),
                            ],
                          ),
                          child: const BrandMark(size: 68),
                        )
                        .animate()
                        .fadeIn(duration: 500.ms)
                        .scale(
                          begin: const Offset(0.86, 0.86),
                          duration: 650.ms,
                          curve: Curves.easeOutBack,
                        ),
                    const SizedBox(height: 28),
                    const Text(
                          'i4Matrix',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                          ),
                        )
                        .animate(delay: 250.ms)
                        .fadeIn(duration: 500.ms)
                        .slideY(begin: 0.3, curve: Curves.easeOutCubic),
                    const SizedBox(height: 6),
                    Text(
                          'HUMAN RESOURCES',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.65),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 4,
                          ),
                        )
                        .animate(delay: 400.ms)
                        .fadeIn(duration: 500.ms)
                        .slideY(begin: 0.4, curve: Curves.easeOutCubic),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 36 + bottom,
                child: Column(
                  children: [
                    SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white.withValues(alpha: 0.7),
                        semanticsLabel: 'Loading',
                      ),
                    ),
                    const SizedBox(height: 16),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Text(
                        _slow
                            ? 'Connecting to i4MatrixHR...'
                            : '© ${DateTime.now().year} i4Matrix',
                        key: ValueKey(_slow),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ).animate(delay: 600.ms).fadeIn(duration: 500.ms),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
