import '../../core/theme/app_icons.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../widgets/brand_backdrop.dart';
import '../widgets/brand_logo.dart';
import '../widgets/buttons.dart';
import '../widgets/onboarding_illustrations.dart';

class _Slide {
  const _Slide({
    required this.lead,
    required this.accent,
    this.tail = '',
    required this.body,
    required this.color,
    required this.textColor,
    required this.illustration,
  });

  final String lead;
  final String accent;
  final String tail;
  final String body;
  final Color color;
  final Color textColor;
  final Widget illustration;
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  static const _slides = [
    _Slide(
      lead: 'Your entire ',
      accent: 'workforce',
      tail: ',\nin one place',
      body:
          'Profiles, teams and documents — beautifully organised and always at your fingertips.',
      color: AppColors.blue,
      textColor: AppColors.blue,
      illustration: TeamIllustration(),
    ),
    _Slide(
      lead: 'Attendance & leave,\nmade ',
      accent: 'effortless',
      body:
          'Check in with a tap, request time off in seconds and follow approvals in real time.',
      color: AppColors.green,
      textColor: AppColors.greenDark,
      illustration: AttendanceIllustration(),
    ),
    _Slide(
      lead: 'Payroll & insights\n',
      accent: 'at a glance',
      body:
          'Download payslips anytime and see how you and your team are growing.',
      color: AppColors.magenta,
      textColor: AppColors.magenta,
      illustration: InsightsIllustration(),
    ),
  ];

  final _pages = PageController();
  Timer? _autoplay;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _restartAutoplay();
  }

  @override
  void dispose() {
    _autoplay?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _restartAutoplay() {
    _autoplay?.cancel();
    _autoplay = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_pages.hasClients) return;
      _pages.animateToPage(
        (_index + 1) % _slides.length,
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void _go(String route) {
    _autoplay?.cancel();
    Navigator.of(context).pushNamed(route).then((_) {
      if (mounted) _restartAutoplay();
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final slide = _slides[_index];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(
          children: [
            const Positioned.fill(child: BrandBackdrop(intensity: 0.75)),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    children: [
                      // Top bar
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                        child: Row(
                          children: [
                            const BrandMark(size: 34),
                            const SizedBox(width: 8),
                            const BrandWordmark(height: 21),
                            const Spacer(),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              transitionBuilder: (c, a) => FadeTransition(
                                opacity: a,
                                child: SlideTransition(
                                  position: Tween(
                                    begin: const Offset(0, 0.4),
                                    end: Offset.zero,
                                  ).animate(a),
                                  child: c,
                                ),
                              ),
                              child: Text(
                                '0${_index + 1}',
                                key: ValueKey(_index),
                                style: text.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              ' / 0${_slides.length}',
                              style: text.titleMedium?.copyWith(
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 500.ms).slideY(begin: -0.3),

                      // Slides
                      Expanded(
                        child: PageView.builder(
                          controller: _pages,
                          itemCount: _slides.length,
                          onPageChanged: (i) {
                            setState(() => _index = i);
                            _restartAutoplay();
                          },
                          itemBuilder: (context, i) =>
                              _SlideView(slide: _slides[i]),
                        ),
                      ),

                      // Page indicator
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < _slides.length; i++)
                            GestureDetector(
                              onTap: () => _pages.animateToPage(
                                i,
                                duration: const Duration(milliseconds: 500),
                                curve: Curves.easeInOutCubic,
                              ),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 350),
                                curve: Curves.easeOutCubic,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                width: i == _index ? 30 : 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: i == _index
                                      ? slide.color
                                      : AppColors.line,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 28),

                      // Actions
                      Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              children: [
                                GradientButton(
                                  label: 'Get Started',
                                  icon: AppIcons.forward,
                                  onPressed: () => _go(AppRoutes.register),
                                ),
                                const SizedBox(height: 12),
                                OutlineBrandButton(
                                  label: 'I already have an account',
                                  onPressed: () => _go(AppRoutes.login),
                                ),
                              ],
                            ),
                          )
                          .animate()
                          .fadeIn(delay: 300.ms, duration: 500.ms)
                          .slideY(begin: 0.25),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});

  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final titleStyle = text.headlineSmall?.copyWith(
      fontWeight: FontWeight.w700,
      height: 1.25,
      letterSpacing: -0.3,
    );

    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(36, 12, 36, 0),
            child: FittedBox(child: slide.illustration),
          ),
        ),
        const SizedBox(height: 18),
        Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Text.rich(
                TextSpan(
                  text: slide.lead,
                  children: [
                    TextSpan(
                      text: slide.accent,
                      style: TextStyle(color: slide.textColor),
                    ),
                    TextSpan(text: slide.tail),
                  ],
                ),
                textAlign: TextAlign.center,
                style: titleStyle,
              ),
            )
            .animate()
            .fadeIn(delay: 150.ms, duration: 500.ms)
            .slideY(begin: 0.25, curve: Curves.easeOutCubic),
        const SizedBox(height: 12),
        Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: Text(
                slide.body,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(
                  color: AppColors.body,
                  height: 1.55,
                ),
              ),
            )
            .animate()
            .fadeIn(delay: 280.ms, duration: 500.ms)
            .slideY(begin: 0.25, curve: Curves.easeOutCubic),
        const SizedBox(height: 22),
      ],
    );
  }
}
