import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../../data/models/game_offer.dart';
import '../theme/app_colors.dart';

/// Small "HOT" / "NEW" / "HIGH REWARD" badge with a slow shimmer.
class TagBadge extends StatelessWidget {
  const TagBadge({super.key, required this.tag, this.onDark = false});

  final GameTag tag;

  /// Use on colored backgrounds.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (tag) {
      GameTag.hot => ('tag.hot'.tr, AppColors.streak),
      GameTag.newGame => ('tag.new'.tr, const Color(0xFF4D9DE0)),
      GameTag.highReward => ('tag.high_reward'.tr, AppColors.accentDark),
    };
    return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: onDark ? Colors.white : color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
            ),
          ),
        )
        .animate(onPlay: (c) => c.repeat())
        .shimmer(delay: 2500.ms, duration: 1200.ms, color: Colors.white70);
  }
}
