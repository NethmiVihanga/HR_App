import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Soft, slowly drifting colour glows in the logo palette.
class BrandBackdrop extends StatefulWidget {
  const BrandBackdrop({super.key, this.intensity = 1});

  final double intensity;

  @override
  State<BrandBackdrop> createState() => _BrandBackdropState();
}

class _BrandBackdropState extends State<BrandBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            final h = box.maxHeight;
            return AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final t = _c.value * 2 * math.pi;
                return Stack(
                  children: [
                    _blob(
                      AppColors.cyan,
                      w * 0.05 + math.sin(t) * 24,
                      h * 0.06 + math.cos(t) * 28,
                      w * 0.95,
                    ),
                    _blob(
                      AppColors.green,
                      w * 0.98 + math.cos(t) * 26,
                      h * 0.32 + math.sin(t) * 22,
                      w * 0.8,
                    ),
                    _blob(
                      AppColors.magenta,
                      w * 0.02 + math.cos(t + 1) * 22,
                      h * 0.86 + math.sin(t) * 30,
                      w * 0.85,
                    ),
                    _blob(
                      AppColors.amber,
                      w * 0.92 + math.sin(t + 2) * 30,
                      h * 0.98 + math.cos(t) * 20,
                      w * 0.75,
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _blob(Color color, double cx, double cy, double size) {
    final a = 0.20 * widget.intensity;
    return Positioned(
      left: cx - size / 2,
      top: cy - size / 2,
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: a),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}
