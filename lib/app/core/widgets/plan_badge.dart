import 'package:flutter/material.dart';

import '../../data/models/plan.dart';

/// Colored tile with the plan's icon.
class PlanBadge extends StatelessWidget {
  const PlanBadge({super.key, required this.plan, this.size = 48});

  final Plan plan;
  final double size;

  static IconData _icon(String id) => switch (id) {
    'starter' => Icons.eco_rounded,
    'silver' => Icons.shield_rounded,
    'gold' => Icons.workspace_premium_rounded,
    'platinum' => Icons.diamond_rounded,
    _ => Icons.star_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final color = Color(plan.color);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(color, Colors.white, 0.3)!, color],
        ),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(_icon(plan.id), color: Colors.white, size: size * 0.54),
    );
  }
}
