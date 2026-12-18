import 'package:flutter/material.dart';

import '../utils/money.dart';

/// Counts up (or down) to [paise] whenever it changes.
class AnimatedMoney extends StatelessWidget {
  const AnimatedMoney({
    super.key,
    required this.paise,
    this.style,
    this.alwaysShowPaise = true,
    this.duration = const Duration(milliseconds: 900),
  });

  final int paise;
  final TextStyle? style;
  final bool alwaysShowPaise;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: paise.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => Text(
        formatRupees(value.round(), alwaysShowPaise: alwaysShowPaise),
        style: style,
      ),
    );
  }
}
