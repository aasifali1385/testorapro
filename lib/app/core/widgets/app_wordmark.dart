import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'logo_mark.dart';

/// The app name as a logo: "Testora" with a gold PRO badge, and optionally
/// the controller mark in front.
class AppWordmark extends StatelessWidget {
  const AppWordmark({
    super.key,
    this.fontSize = 22,
    this.showMark = true,
    this.onDark = false,
  });

  final double fontSize;

  /// Shows the controller in a green tile before the name.
  final bool showMark;

  /// White text, for colored backgrounds.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Testora Pro',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showMark) ...[
            Container(
              width: fontSize * 1.45,
              height: fontSize * 1.45,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(fontSize * 0.4),
              ),
              child: LogoMark(size: fontSize * 1.1),
            ),
            SizedBox(width: fontSize * 0.4),
          ],
          Text(
            'Testora',
            style: TextStyle(
              color: onDark ? Colors.white : AppColors.primaryDark,
              fontSize: fontSize,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.3,
            ),
          ),
          SizedBox(width: fontSize * 0.3),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: fontSize * 0.3,
              vertical: fontSize * 0.08,
            ),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFD54F), AppColors.accent],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(fontSize * 0.3),
            ),
            child: Text(
              'PRO',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: fontSize * 0.55,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
