import 'package:flutter/material.dart';

import '../utils/money.dart';

/// Counts up (or down) to [rupees] whenever it changes.
class AnimatedMoney extends StatelessWidget {
  const AnimatedMoney({
    super.key,
    required this.rupees,
    this.style,
    this.duration = const Duration(milliseconds: 900),
  });

  final int rupees;
  final TextStyle? style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: rupees.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, _) =>
          Text(formatRupees(value.round()), style: style),
    );
  }
}
