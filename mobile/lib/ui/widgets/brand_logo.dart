import 'package:flutter/material.dart';

abstract final class BrandAssets {
  static const mark = 'assets/images/mark.png';
  static const wordmark = 'assets/images/wordmark.png';
  static const logoFull = 'assets/images/logo_full.png';
  static const markBlue = 'assets/images/mark_blue.png';
  static const markGreen = 'assets/images/mark_green.png';
  static const markWarm = 'assets/images/mark_warm.png';
  static const markMagenta = 'assets/images/mark_magenta.png';
}

/// The i4Matrix "M" mark.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 48, this.color});

  final double size;

  /// Tints the mark (e.g. white watermark) when set.
  final Color? color;

  @override
  Widget build(BuildContext context) => Image.asset(
    BrandAssets.mark,
    width: size,
    height: size,
    color: color,
    colorBlendMode: color == null ? null : BlendMode.srcIn,
    filterQuality: FilterQuality.medium,
  );
}

/// The app name: "i4Matrix" wordmark followed by an "HR" badge.
class BrandAppName extends StatelessWidget {
  const BrandAppName({super.key, this.height = 24});

  final double height;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      BrandWordmark(height: height),
      SizedBox(width: height * 0.22),
      Container(
        padding: EdgeInsets.symmetric(
          horizontal: height * 0.22,
          vertical: height * 0.05,
        ),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF1E88C7), Color(0xFF76B43A)],
          ),
          borderRadius: BorderRadius.circular(height * 0.22),
        ),
        child: Text(
          'HR',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: height * 0.55,
            height: 1.15,
            letterSpacing: 0.5,
          ),
        ),
      ),
    ],
  );
}

/// The "i4Matrix" wordmark.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.height = 24});

  final double height;

  @override
  Widget build(BuildContext context) => Image.asset(
    BrandAssets.wordmark,
    height: height,
    filterQuality: FilterQuality.medium,
  );
}
