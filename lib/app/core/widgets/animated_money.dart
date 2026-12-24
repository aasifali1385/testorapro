import 'package:flutter/material.dart';

import '../utils/money.dart';

/// Counts up (or down) to [rupees] whenever it changes.
class AnimatedMoney extends StatelessWidget {
  const AnimatedMoney({super.key, required this.rupees, this.style});

  final int rupees;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: rupees.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) =>
          Text(formatRupees(value.round()), style: style),
    );
  }
}
