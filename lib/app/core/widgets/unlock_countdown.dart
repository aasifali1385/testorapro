import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../data/models/player_progress.dart';

/// "5 h 12 min", or "12 min" under an hour, in the current language.
String formatTimeLeft(Duration left) {
  final minutes = left.inMinutes.clamp(1, 24 * 60);
  final h = minutes ~/ 60, m = minutes % 60;
  return h == 0
      ? 'time.m'.trParams({'minutes': '$m'})
      : 'time.hm'.trParams({'hours': '$h', 'minutes': '$m'});
}

/// Shows the time left until midnight, when the next daily goal unlocks.
/// Ticks every 30 seconds and calls [onElapsed] once the day changes.
class UnlockCountdown extends StatefulWidget {
  const UnlockCountdown({
    super.key,
    required this.clock,
    required this.builder,
    this.onElapsed,
  });

  final DateTime Function() clock;
  final Widget Function(BuildContext context, String timeLeft) builder;
  final VoidCallback? onElapsed;

  @override
  State<UnlockCountdown> createState() => _UnlockCountdownState();
}

class _UnlockCountdownState extends State<UnlockCountdown> {
  Timer? _timer;
  late DateTime _started;

  @override
  void initState() {
    super.initState();
    _started = widget.clock();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _tick());
  }

  void _tick() {
    final now = widget.clock();
    if (!DateUtils.isSameDay(now, _started)) {
      _started = now;
      widget.onElapsed?.call();
    }
    setState(() {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = PlayerProgress.untilTomorrow(widget.clock());
    return widget.builder(context, formatTimeLeft(left));
  }
}
