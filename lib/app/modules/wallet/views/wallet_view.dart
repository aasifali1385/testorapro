import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../../../config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/animated_money.dart';
import '../../../core/widgets/celebration.dart';
import '../../../core/widgets/withdraw_meter.dart';
import '../../../data/models/player_progress.dart';
import '../../../data/models/wallet_transaction.dart';
import '../controllers/wallet_controller.dart';

class WalletView extends GetView<WalletController> {
  const WalletView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'wallet.title'.tr,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Obx(
                () => _BalanceCard(
                  balancePaise: controller.balancePaise,
                  earnedTodayPaise: controller.earnedTodayPaise,
                  goalsToday: controller.goalsDoneToday,
                  canWithdraw: controller.canWithdraw,
                  onWithdraw: () => Get.bottomSheet<void>(
                    const _WithdrawSheet(),
                    isScrollControlled: true,
                  ),
                ),
              ).animate().fadeIn().slideY(begin: 0.15),
              const SizedBox(height: 24),
              Text(
                'wallet.transactions'.tr,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Obx(() {
                final days = controller.days;
                if (days.isEmpty) {
                  return _Empty(onStart: controller.openGames);
                }
                var index = 0;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final day in days) ...[
                      _DayHeader(day: day.day),
                      _DayCard(items: day.items)
                          .animate(delay: (80 * index++ + 150).ms)
                          .fadeIn(duration: 350.ms)
                          .slideY(begin: 0.1),
                    ],
                  ],
                );
              }),
            ],
          ),
          Obx(() => CelebrationLayer(reward: controller.reward.value)),
        ],
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.balancePaise,
    required this.earnedTodayPaise,
    required this.goalsToday,
    required this.canWithdraw,
    required this.onWithdraw,
  });

  final int balancePaise;
  final int earnedTodayPaise;
  final int goalsToday;
  final bool canWithdraw;
  final VoidCallback onWithdraw;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'wallet.available'.tr,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 6),
          AnimatedMoney(
            paise: balancePaise,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 38,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.today_rounded,
                  color: Colors.white70,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'home.today_line_one'.trPluralParams(
                      'home.today_line',
                      goalsToday,
                      {
                        'amount': formatRupees(
                          earnedTodayPaise,
                          alwaysShowPaise: true,
                        ),
                        'count': '$goalsToday',
                      },
                    ),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          WithdrawMeter(balancePaise: balancePaise),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: canWithdraw
                  ? ElevatedButton.icon(
                      key: const ValueKey('can'),
                      onPressed: onWithdraw,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: AppColors.textPrimary,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      icon: const Icon(Icons.account_balance_rounded),
                      label: Text('wallet.withdraw'.tr),
                    )
                  : OutlinedButton.icon(
                      key: const ValueKey('cannot'),
                      onPressed: null,
                      icon: const Icon(Icons.lock_rounded),
                      label: Text(
                        'wallet.withdraw_min'.trParams({
                          'min': formatRupees(PlayerProgress.minWithdrawPaise),
                        }),
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        disabledForegroundColor: Colors.white60,
                        side: const BorderSide(color: Colors.white38),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WithdrawSheet extends StatefulWidget {
  const _WithdrawSheet();

  @override
  State<_WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends State<_WithdrawSheet> {
  final _formKey = GlobalKey<FormState>();
  final _upi = TextEditingController();
  final WalletController _controller = Get.find<WalletController>();

  @override
  void dispose() {
    _upi.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await _controller.withdraw(_upi.text);
    if (ok && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        24,
        12,
        24,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'withdraw.title'.tr,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'withdraw.body'.trParams({
                'amount': formatRupees(
                  _controller.balancePaise,
                  alwaysShowPaise: true,
                ),
              }),
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _upi,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              validator: WalletController.validateUpi,
              decoration: InputDecoration(
                labelText: 'withdraw.upi_label'.tr,
                hintText: 'name@bank',
                prefixIcon: const Icon(Icons.qr_code_rounded),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onFieldSubmitted: (_) => _submit(),
            ),
            if (AppConfig.isDemo) ...[
              const SizedBox(height: 10),
              Text(
                'withdraw.demo_note'.tr,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 18),
            Obx(
              () => ElevatedButton(
                onPressed: _controller.withdrawing.value ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: _controller.withdrawing.value
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text('withdraw.confirm'.tr),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.day});

  final DateTime day;

  String get _label {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'common.today'.tr;
    if (diff == 1) return 'common.yesterday'.tr;
    return formatDate(day);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Text(
        _label,
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.items});

  final List<WalletTransaction> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 64),
            _TransactionTile(item: items[i]),
          ],
        ],
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.item});

  final WalletTransaction item;

  String get _time {
    final at = item.createdAt.toLocal();
    final hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final minute = at.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${at.hour < 12 ? 'AM' : 'PM'}';
  }

  (IconData, Color, String, String) get _display => switch (item.kind) {
    TransactionKind.goalReward => (
      Icons.emoji_events_rounded,
      AppColors.primary,
      item.title,
      item.subtitle,
    ),
    TransactionKind.dailyBonus => (
      Icons.local_fire_department_rounded,
      AppColors.streak,
      'tx.daily_bonus'.tr,
      'tx.day'.trParams({'day': item.title}),
    ),
    TransactionKind.referralBonus => (
      Icons.card_giftcard_rounded,
      const Color(0xFF6A4BC4),
      'tx.referral'.tr,
      item.subtitle == WalletTransaction.referralWelcome
          ? 'tx.referral_welcome'.trParams({'code': item.title})
          : 'tx.referral_friend'.trParams({'name': item.title}),
    ),
    TransactionKind.withdrawal => (
      Icons.account_balance_rounded,
      AppColors.error,
      'tx.withdrawal'.tr,
      'UPI · ${item.title}',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final (icon, color, title, subtitle) = _display;
    final amount = formatRupees(item.amountPaise.abs(), alwaysShowPaise: true);
    final balance = item.balanceAfterPaise;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  '$subtitle · $_time',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${item.isCredit ? '+' : '-'}$amount',
                style: TextStyle(
                  color: item.isCredit ? AppColors.primary : AppColors.error,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (balance != null)
                Text(
                  'tx.balance'.trParams({
                    'amount': formatRupees(balance, alwaysShowPaise: true),
                  }),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        children: [
          const Icon(
            Icons.receipt_long_rounded,
            size: 48,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 12),
          Text(
            'wallet.empty_title'.tr,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'wallet.empty_body'.tr,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: onStart,
            child: Text('wallet.find_games'.tr),
          ),
        ],
      ),
    ).animate().fadeIn();
  }
}
