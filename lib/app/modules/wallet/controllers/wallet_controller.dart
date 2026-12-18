import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../../core/mixins/watches_progress.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/celebration.dart';
import '../../../data/models/player_progress.dart';
import '../../../data/models/wallet_transaction.dart';

/// Transactions that happened on the same calendar day (device time).
class TransactionDay {
  const TransactionDay(this.day, this.items);
  final DateTime day;
  final List<WalletTransaction> items;
}

class WalletController extends GetxController with WatchesProgress {
  final RxBool withdrawing = false.obs;

  /// Set to show the reward popup.
  final Rxn<Reward> reward = Rxn<Reward>();

  PlayerProgress get _p => progress.value;

  int get balancePaise => _p.balancePaise;
  int get earnedTodayPaise => _p.earnedOn(now);
  int get goalsDoneToday => _p.goalsDoneOn(now);
  bool get canWithdraw => _p.canWithdraw;

  /// Wallet history grouped by day, newest first.
  List<TransactionDay> get days => groupByDay(_p.transactions);

  /// Checks a UPI ID such as `name@bank`. Returns an error, or null if valid.
  static String? validateUpi(String? value) {
    final upi = value?.trim() ?? '';
    if (upi.isEmpty) return 'withdraw.upi_required'.tr;
    if (!RegExp(r'^[a-zA-Z0-9.\-_]{2,256}@[a-zA-Z]{2,64}$').hasMatch(upi)) {
      return 'withdraw.upi_invalid'.tr;
    }
    return null;
  }

  /// DEMO: simulated payout; no money moves.
  Future<bool> withdraw(String upiId) async {
    if (withdrawing.value || !canWithdraw) return false;
    withdrawing.value = true;
    try {
      final tx = await repository.withdraw(upiId.trim());
      syncProgress();
      reward.value = Reward(
        title: 'withdraw.success_title'.tr,
        amountPaise: -tx.amountPaise,
        payout: true,
        caption: 'withdraw.success_body'.trParams({
          'amount': formatRupees(-tx.amountPaise, alwaysShowPaise: true),
          'upi': upiId.trim(),
        }),
        note: 'reward.balance_left'.trParams({
          'balance': formatRupees(_p.balancePaise),
        }),
      );
      return true;
    } catch (e, st) {
      debugPrint('Withdraw failed: $e\n$st');
      AppSnackbar.error('common.try_again'.tr);
      return false;
    } finally {
      withdrawing.value = false;
    }
  }

  /// Back to the game list on Home.
  void openGames() => Get.back();
}

/// Groups newest-first [items] by local calendar day.
List<TransactionDay> groupByDay(List<WalletTransaction> items) {
  final result = <TransactionDay>[];
  for (final item in items) {
    final at = item.createdAt.toLocal();
    final day = DateTime(at.year, at.month, at.day);
    if (result.isNotEmpty && result.last.day == day) {
      result.last.items.add(item);
    } else {
      result.add(TransactionDay(day, [item]));
    }
  }
  return result;
}
