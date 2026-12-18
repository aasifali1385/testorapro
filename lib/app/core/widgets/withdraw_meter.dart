import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../data/models/player_progress.dart';
import '../utils/money.dart';
import 'animated_bar.dart';

/// "₹16 of ₹30 to withdraw" bar, for use on the green wallet cards.
class WithdrawMeter extends StatelessWidget {
  const WithdrawMeter({super.key, required this.balancePaise});

  final int balancePaise;

  @override
  Widget build(BuildContext context) {
    const min = PlayerProgress.minWithdrawPaise;
    final ready = balancePaise >= min;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedBar(
          value: balancePaise / min,
          color: const Color(0xFFFFB300),
          background: Colors.white24,
          height: 6,
        ),
        const SizedBox(height: 6),
        Text(
          ready
              ? 'wallet.ready_to_withdraw'.tr
              : 'wallet.to_withdraw'.trParams({
                  'left': formatRupees(min - balancePaise),
                  'min': formatRupees(min),
                }),
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }
}
